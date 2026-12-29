/// 需求 4：去配对码、启动后台自动注册领票据、令牌只存本机安全存储。
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:yayahouse/services/toilet_relay_token.dart';

class _MemoryTokenStore implements RelayTokenStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> save(String token) async => value = token;

  @override
  Future<void> clear() async => value = null;
}

class _FakeRegistrar implements RelayTicketRegistrar {
  int calls = 0;
  bool fail = false;
  String ticket = 'ticket-from-server';

  @override
  Future<String> register() async {
    calls++;
    if (fail) throw StateError('offline');
    return ticket;
  }
}

void main() {
  test('状态展示模型：删配对 UI 只显状态', () {
    const view = RelayStatusView(RelayRegistrationStatus.registered);
    expect(view.showsPairingUi, isFalse);
    expect(view.isRegistered, isTrue);
    expect(view.label, '已连接');
    expect(view.label, isNot(contains('配对')));
    expect(
      const RelayStatusView(RelayRegistrationStatus.failed).label,
      '连接失败',
    );
    expect(
      const RelayStatusView(RelayRegistrationStatus.registering).label,
      '正在连接…',
    );
  });

  test('冷启动自动注册领票据，令牌只进本机 store', () async {
    final store = _MemoryTokenStore();
    final registrar = _FakeRegistrar();
    final relay = RelayAutoRegister(store: store, registrar: registrar);
    expect(relay.status.status, RelayRegistrationStatus.idle);
    final status = await relay.start();
    expect(status.status, RelayRegistrationStatus.registered);
    expect(registrar.calls, 1);
    expect(store.value, 'ticket-from-server');
    expect(relay.status.isRegistered, isTrue);
  });

  test('已有令牌不重复注册', () async {
    final store = _MemoryTokenStore()..value = 'saved-ticket';
    final registrar = _FakeRegistrar();
    final relay = RelayAutoRegister(store: store, registrar: registrar);
    expect((await relay.start()).isRegistered, isTrue);
    expect(registrar.calls, 0);
  });

  test('注册失败转 failed，可重试成功', () async {
    final store = _MemoryTokenStore();
    final registrar = _FakeRegistrar()..fail = true;
    final relay = RelayAutoRegister(store: store, registrar: registrar);
    expect((await relay.start()).status, RelayRegistrationStatus.failed);
    expect(store.value, isNull);
    registrar.fail = false;
    expect((await relay.retry()).status, RelayRegistrationStatus.registered);
    expect(store.value, 'ticket-from-server');
  });

  test('空票据不算成功', () async {
    final store = _MemoryTokenStore();
    final registrar = _FakeRegistrar()..ticket = '';
    final relay = RelayAutoRegister(store: store, registrar: registrar);
    expect((await relay.start()).status, RelayRegistrationStatus.failed);
    expect(store.value, isNull);
  });

  test('reset 清令牌并回到 idle', () async {
    final store = _MemoryTokenStore();
    final registrar = _FakeRegistrar();
    final relay = RelayAutoRegister(store: store, registrar: registrar);
    await relay.start();
    await relay.reset();
    expect(store.value, isNull);
    expect(relay.status.status, RelayRegistrationStatus.idle);
  });
}
