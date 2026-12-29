/// arthur厕所 2.1 需求 4：服务器中转去配对码。
/// 设置页删配对 UI 只显状态；启动后台自动注册领票据；
/// 令牌只存本机安全存储、不硬编码。实现由主工程注入，
/// 片段不含任何服务器地址、配对码与令牌常量。
library;

enum RelayRegistrationStatus { idle, registering, registered, failed }

/// 设置页状态展示模型：不再有配对码输入 UI。
class RelayStatusView {
  const RelayStatusView(this.status, {this.detail = ''});

  final RelayRegistrationStatus status;
  final String detail;

  /// 配对 UI 恒不显示（需求 4：删配对 UI 只显状态）。
  bool get showsPairingUi => false;
  bool get isRegistered => status == RelayRegistrationStatus.registered;

  String get label {
    switch (status) {
      case RelayRegistrationStatus.idle:
        return '未连接';
      case RelayRegistrationStatus.registering:
        return '正在连接…';
      case RelayRegistrationStatus.registered:
        return '已连接';
      case RelayRegistrationStatus.failed:
        return '连接失败';
    }
  }
}

/// 本机安全存储抽象：实现由主工程接 flutter_secure_storage 等，片段不写死。
abstract class RelayTokenStore {
  Future<String?> read();
  Future<void> save(String token);
  Future<void> clear();
}

/// 启动后台自动注册领票据；注册地址由主工程实现注入。
abstract class RelayTicketRegistrar {
  Future<String> register();
}

/// 冷启动自动注册：已有令牌直接置已连接，没有才后台注册领票据。
class RelayAutoRegister {
  RelayAutoRegister({required this.store, required this.registrar});

  final RelayTokenStore store;
  final RelayTicketRegistrar registrar;
  RelayStatusView _status = const RelayStatusView(RelayRegistrationStatus.idle);

  RelayStatusView get status => _status;
  bool get inProgress => _status.status == RelayRegistrationStatus.registering;

  Future<RelayStatusView> start() async {
    if (inProgress) return _status;
    final existing = await store.read();
    if (existing != null && existing.isNotEmpty) {
      _status = const RelayStatusView(RelayRegistrationStatus.registered);
      return _status;
    }
    _status = const RelayStatusView(RelayRegistrationStatus.registering);
    try {
      final token = await registrar.register();
      if (token.isEmpty) throw StateError('注册返回空票据');
      // 只进本机安全存储，不落日志、不硬编码。
      await store.save(token);
      _status = const RelayStatusView(RelayRegistrationStatus.registered);
    } catch (_) {
      _status = const RelayStatusView(RelayRegistrationStatus.failed);
    }
    return _status;
  }

  /// 失败后可重试。
  Future<RelayStatusView> retry() => start();

  Future<void> reset() async {
    await store.clear();
    _status = const RelayStatusView(RelayRegistrationStatus.idle);
  }
}
