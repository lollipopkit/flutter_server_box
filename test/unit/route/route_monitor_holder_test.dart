import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_dial_service.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);
  tearDown(RouteDialService.resetPoolsForTesting);

  test('a dropped lease is acquired afresh; a released holder is done', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      if (await answerAgentHealth(request)) return;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'token': 'token'}));
      await request.response.close();
    });
    final fx = monitorServerFixture(
      id: 'holder',
      name: 'holder',
      url: 'http://${server.address.address}:${server.port}',
      pwd: 'password',
    );
    final holder = RouteMonitorHolder(
      (cancel) => RouteDialService.acquireMonitor(
        fx.spi,
        graph: fx.graph,
        cancel: cancel,
      ),
    );

    final first = await holder.current();
    holder.dropLease();
    expect(first.isReleased, isTrue);
    expect(holder.currentLease, isNull);

    final second = await holder.current();
    expect(identical(second, first), isFalse);
    expect(second.isAlive, isTrue);

    holder.release();
    expect(second.isReleased, isTrue);
    await expectLater(holder.current(), throwsStateError);
  });

  test('a lease dropped while still being acquired is never handed out', () async {
    final gate = Completer<void>();
    var logins = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      if (await answerAgentHealth(request)) return;
      if (request.uri.path.endsWith('/login') && ++logins == 1) {
        await gate.future;
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'token': 'token-$logins'}));
      await request.response.close();
    });
    final fx = monitorServerFixture(
      id: 'holder-race',
      name: 'holder-race',
      url: 'http://${server.address.address}:${server.port}',
      pwd: 'password',
    );
    final holder = RouteMonitorHolder(
      (cancel) => RouteDialService.acquireMonitor(
        fx.spi,
        graph: fx.graph,
        cancel: cancel,
      ),
    );
    addTearDown(holder.release);

    final before = holder.current();
    while (logins == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    holder.dropLease();
    final after = holder.current();
    gate.complete();

    final lease = await after;
    expect(lease.isAlive, isTrue);
    expect(identical(await before, lease), isTrue);
    expect(identical(holder.currentLease, lease), isTrue);
    expect(logins, 2, reason: 'the drop starts a fresh sign-in');
  });
}
