// Hot reload / restart via the Dart VM service (works with background `flutter run`).
// Usage: dart hot_reload.dart <vm-service-http-uri> [restart]
//   e.g. dart hot_reload.dart http://127.0.0.1:54321/AbCdEf=/
// Connects to the VM service, reloads sources on the root isolate, then reassembles
// the Flutter widget tree. Pass "restart" for a hot restart instead.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('need vm-service uri');
    exit(2);
  }
  final restart = args.length > 1 && args[1] == 'restart';
  var base = args[0];
  if (base.endsWith('/')) base = base.substring(0, base.length - 1);
  final wsUrl = '${base.replaceFirst('http', 'ws')}/ws';
  final ws = await WebSocket.connect(wsUrl);
  var nextId = 0;
  final pending = <int, Completer<Map<String, Object?>>>{};
  ws.listen((data) {
    final msg = jsonDecode(data as String) as Map<String, Object?>;
    final id = msg['id'];
    if (id is int && pending.containsKey(id)) {
      pending.remove(id)!.complete(msg);
    }
  });
  Future<Map<String, Object?>> call(String method, [Map<String, Object?>? params]) {
    final id = ++nextId;
    final c = Completer<Map<String, Object?>>();
    pending[id] = c;
    ws.add(jsonEncode({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params ?? {}}));
    return c.future.timeout(const Duration(seconds: 30));
  }

  final vm = await call('getVM');
  final isolates = (vm['result']?['isolates'] as List?) ?? [];
  // Root isolate: name 'main' (flutter). Fall back to first.
  Map<String, Object?>? root;
  for (final iso in isolates) {
    final m = iso as Map<String, Object?>;
    if (m['name'] == 'main') { root = m; break; }
  }
  root ??= isolates.isNotEmpty ? isolates.first as Map<String, Object?> : null;
  if (root == null) { stderr.writeln('no isolate'); await ws.close(); exit(3); }
  final isoId = root['id'] as String;

  if (restart) {
    // Hot restart: reload sources with force + reassemble is not a true restart;
    // use the flutter service extension if present, else reloadSources(force).
    final r = await call('reloadSources', {'isolateId': isoId, 'force': true});
    stdout.writeln('reload(force): ${r['result']?['type'] ?? r['error']}');
  } else {
    final r = await call('reloadSources', {'isolateId': isoId});
    final ok = r['result']?['type'] == 'ReloadReport' && r['result']?['success'] == true;
    stdout.writeln('reload: ${ok ? 'OK' : r['result'] ?? r['error']}');
  }
  final ra = await call('ext.flutter.reassemble', {'isolateId': isoId});
  stdout.writeln('reassemble: ${ra['result']?['type'] ?? ra['error']}');
  await ws.close();
}
