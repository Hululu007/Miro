import '../app_database.dart';

/// 首次启动初始化服务（已关闭默认示范数据写入，保证新装应用干干净净）
class DemoSeedService {
  const DemoSeedService._();

  static Future<bool> seedIfEmpty(AppDatabase db) async {
    return false;
  }
}
