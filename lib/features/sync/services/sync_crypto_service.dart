import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// 零知识加解密异常（如放映密钥错误导致 GCM 认证标签校验失败）
class SyncCryptoException implements Exception {
  const SyncCryptoException(this.message);

  final String message;

  @override
  String toString() => 'SyncCryptoException: $message';
}

/// 放映室 ReelLog 零知识端到端加密核心
///
/// 安全设计：
/// 1. `generateSyncCode()` 使用 `Random.secure()` 生成高强度放映密钥（如 `REEL-8F9A-3C2B-7E1D-4A9C`）；
/// 2. `deriveUserHash()` 本地对密钥计算 `SHA-256` 并取前 32 位十六进制作为云端 R2 目录前缀（明文永不离开设备）；
/// 3. `deriveAesKey()` 基于 `PBKDF2-HMAC-SHA256` 从密钥派生 256-bit `AES-256-GCM` 对称密钥；
/// 4. 文本增量包经过 `JSON -> Gzip -> AES-256-GCM (AAD = user_hash)` 后再上传；
/// 5. WebP 剧照截图经过 `AES-256-GCM (AAD = user_hash)` 加密为 `.enc` 二进制再上传至 R2。
class SyncCryptoService {
  SyncCryptoService({this.pbkdf2Iterations = 20000});

  static final List<int> _jsonMagic = utf8.encode('RLG1');
  static final List<int> _mediaMagic = utf8.encode('RLM1');
  static const int _nonceLength = 12;
  static const int _macLength = 16;

  final int pbkdf2Iterations;
  final Sha256 _sha256 = Sha256();
  final AesGcm _aesGcm = AesGcm.with256bits();

  final Map<String, SecretKey> _keyCache = <String, SecretKey>{};
  final Map<String, String> _hashCache = <String, String>{};

  /// 使用密码学安全随机数生成格式化放映密钥（如 `REEL-8F9A-3C2B-7E1D-4A9C`）
  static String generateSyncCode() {
    final rng = Random.secure();
    String hexBlock() {
      final value = rng.nextInt(0x10000);
      return value.toRadixString(16).toUpperCase().padLeft(4, '0');
    }

    return 'REEL-${hexBlock()}-${hexBlock()}-${hexBlock()}-${hexBlock()}';
  }

  /// 计算密钥的 SHA-256 哈希并取前 32 位小写十六进制作为云端 `user_hash`
  Future<String> deriveUserHash(String syncCode) async {
    final normalized = syncCode.trim();
    if (normalized.isEmpty) {
      throw const SyncCryptoException('放映密钥不能为空');
    }
    final cached = _hashCache[normalized];
    if (cached != null) return cached;

    final digest = await _sha256.hash(utf8.encode(normalized));
    final fullHex = digest.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final hash32 = fullHex.substring(0, 32);
    _hashCache[normalized] = hash32;
    return hash32;
  }

  /// 基于放映密钥派生 256 位 AES-GCM 密钥（按会话缓存避免重复 PBKDF2 开销）
  Future<SecretKey> deriveAesKey(String syncCode) async {
    final normalized = syncCode.trim();
    if (normalized.isEmpty) {
      throw const SyncCryptoException('放映密钥不能为空');
    }
    final cached = _keyCache[normalized];
    if (cached != null) return cached;

    final userHash = await deriveUserHash(normalized);
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: pbkdf2Iterations,
      bits: 256,
    );
    final derived = await pbkdf2.deriveKeyFromPassword(
      password: normalized,
      nonce: utf8.encode('reellog.zk.aes256gcm.v1:$userHash'),
    );
    _keyCache[normalized] = derived;
    return derived;
  }

  /// 将增量 JSON Map 执行 Gzip 压缩 + AES-256-GCM 加密，输出 Base64 密文包
  Future<String> encryptJsonPayload({
    required String syncCode,
    required Map<String, Object?> payload,
  }) async {
    final jsonBytes = utf8.encode(jsonEncode(payload));
    final compressed = Uint8List.fromList(gzip.encode(jsonBytes));
    final encrypted = await _encryptWithMagic(
      syncCode: syncCode,
      plainBytes: compressed,
      magic: _jsonMagic,
    );
    return base64Encode(encrypted);
  }

  /// 将 Base64 密文包执行 AES-256-GCM 解密 + Gzip 解压，还原为 JSON Map
  Future<Map<String, dynamic>> decryptJsonPayload({
    required String syncCode,
    required String encoded,
  }) async {
    final Uint8List raw;
    try {
      raw = base64Decode(encoded.trim());
    } catch (_) {
      throw const SyncCryptoException('云端密文包 Base64 格式损坏');
    }

    final compressed = await _decryptWithMagic(
      syncCode: syncCode,
      encryptedBytes: raw,
      expectedMagic: _jsonMagic,
    );

    try {
      final jsonBytes = gzip.decode(compressed);
      final decoded = jsonDecode(utf8.decode(jsonBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const SyncCryptoException('解密后的同步数据结构异常');
      }
      return decoded;
    } on SyncCryptoException {
      rethrow;
    } catch (_) {
      throw const SyncCryptoException('Gzip 解压或 JSON 解析失败');
    }
  }

  /// 将压缩后的 WebP 截图字节加密为 `.enc` 密文字节
  Future<Uint8List> encryptMediaBytes({
    required String syncCode,
    required Uint8List plainBytes,
  }) {
    return _encryptWithMagic(
      syncCode: syncCode,
      plainBytes: plainBytes,
      magic: _mediaMagic,
    );
  }

  /// 将 R2 拉取的 `.enc` 密文字节解密还原为 WebP 图片字节
  Future<Uint8List> decryptMediaBytes({
    required String syncCode,
    required Uint8List encryptedBytes,
  }) {
    return _decryptWithMagic(
      syncCode: syncCode,
      encryptedBytes: encryptedBytes,
      expectedMagic: _mediaMagic,
    );
  }

  Future<Uint8List> _encryptWithMagic({
    required String syncCode,
    required Uint8List plainBytes,
    required List<int> magic,
  }) async {
    final userHash = await deriveUserHash(syncCode);
    final key = await deriveAesKey(syncCode);
    final nonce = _aesGcm.newNonce();

    final secretBox = await _aesGcm.encrypt(
      plainBytes,
      secretKey: key,
      nonce: nonce,
      aad: utf8.encode(userHash),
    );

    final out = BytesBuilder(copy: false)
      ..add(magic)
      ..add(secretBox.nonce)
      ..add(secretBox.cipherText)
      ..add(secretBox.mac.bytes);
    return out.toBytes();
  }

  Future<Uint8List> _decryptWithMagic({
    required String syncCode,
    required Uint8List encryptedBytes,
    required List<int> expectedMagic,
  }) async {
    final minLen = expectedMagic.length + _nonceLength + _macLength;
    if (encryptedBytes.length < minLen) {
      throw const SyncCryptoException('密文长度不足或文件已截断');
    }

    for (var i = 0; i < expectedMagic.length; i++) {
      if (encryptedBytes[i] != expectedMagic[i]) {
        throw const SyncCryptoException('密文协议头不匹配');
      }
    }

    final nonceStart = expectedMagic.length;
    final cipherStart = nonceStart + _nonceLength;
    final macStart = encryptedBytes.length - _macLength;

    final nonce = encryptedBytes.sublist(nonceStart, cipherStart);
    final cipherText = encryptedBytes.sublist(cipherStart, macStart);
    final macBytes = encryptedBytes.sublist(macStart);

    final userHash = await deriveUserHash(syncCode);
    final key = await deriveAesKey(syncCode);

    try {
      final plain = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
        secretKey: key,
        aad: utf8.encode(userHash),
      );
      return Uint8List.fromList(plain);
    } on SecretBoxAuthenticationError {
      throw const SyncCryptoException('放映密钥错误或云端密文已被篡改');
    }
  }
}
