/// 传输抽象 + 内存总线（测试用）。真实 WS/UDP 适配在 app/lib/net。
library;

import 'protocol.dart';

/// 主机侧 IO：发送、持久化、时钟、ID 生成。
abstract class HostIO {
  void sendTo(String connId, Envelope env);
  void persist(Map<String, Object?> snapshot);
  int nowMs();
  String newId();
}

/// 客户端侧 IO：发送 action、接收事件回调由适配器注入。
abstract class ClientIO {
  void send(Envelope env);
  int nowMs();
}

/// 内存总线：把主机与多个客户端连起来，用于确定性测试（无真实网络）。
class MemoryBus {
  final Map<String, void Function(Envelope)> _clientHandlers = {};
  void Function(String connId, Envelope)? hostHandler;

  void registerClient(String connId, void Function(Envelope) onMsg) => _clientHandlers[connId] = onMsg;
  void unregisterClient(String connId) => _clientHandlers.remove(connId);

  /// 客户端→主机
  void toHost(String connId, Envelope env) => hostHandler?.call(connId, env);

  /// 主机→客户端
  void toClient(String connId, Envelope env) => _clientHandlers[connId]?.call(env);
}

class MemoryHostIO implements HostIO {
  final MemoryBus bus;
  final List<Map<String, Object?>> snapshots = [];
  int _clock = 0;
  int _idc = 0;
  MemoryHostIO(this.bus);
  void tick(int ms) => _clock += ms;
  @override
  void sendTo(String connId, Envelope env) => bus.toClient(connId, env);
  @override
  void persist(Map<String, Object?> snapshot) => snapshots.add(snapshot);
  @override
  int nowMs() => _clock;
  @override
  String newId() => 'id${_idc++}';
}
