import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:server_box/data/terminal/persistent_shell.dart';

import 'fake_stream_sink.dart';

/// Answers each command written to it with the next of [responses], under
/// the matching exit code. A null response closes the shell instead.
final class FakePersistentShellSession implements PersistentShellSession {
  final stdoutController = StreamController<Uint8List>();
  final stderrController = StreamController<Uint8List>();
  final List<String?> responses;
  final List<int> exitCodes;
  final writes = <String>[];
  int responseIndex = 0;

  FakePersistentShellSession({required this.responses, List<int>? exitCodes})
    : exitCodes = exitCodes ?? List.filled(responses.length, 0);

  @override
  StreamSink<Uint8List> get stdin => FakeStreamSink((data) {
    writes.add(utf8.decode(data));
    final response = _nextResponse();
    if (response == null) {
      close();
    } else {
      stdoutController.add(utf8.encode(response));
    }
  });

  @override
  Stream<Uint8List> get stdout => stdoutController.stream;

  @override
  Stream<Uint8List> get stderr => stderrController.stream;

  @override
  void close() {
    unawaited(stdoutController.close());
    unawaited(stderrController.close());
  }

  String? _nextResponse() {
    final response = responses[responseIndex];
    if (response == null) return null;
    final exitCode = exitCodes[responseIndex++];
    final commandId = RegExp(
      r'__SERVER_BOX_DONE__(\d+):%s',
    ).firstMatch(writes.last)?.group(1);
    return '$response\n__SERVER_BOX_DONE__$commandId:$exitCode\n';
  }
}
