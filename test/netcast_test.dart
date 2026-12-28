import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:lg_wifi_remote/netcast.dart';

void main() {
  test('accepts only local dotted quad addresses', () {
    for (final allowed in ['192.168.1.25', '10.0.0.20', '172.31.0.9']) {
      expect(NetCast.isLocalAddress(allowed), isTrue);
    }
    for (final denied in [
      '8.8.8.8',
      '172.32.0.1',
      '192.168.1.256',
      '192.168.1.01',
      '192.168.1.2:8080',
      'http://192.168.1.2',
    ]) {
      expect(NetCast.isLocalAddress(denied), isFalse);
    }
  });

  test('validates input without network', () async {
    final tv = NetCast(
      clientFactory: () => throw StateError('unexpected network'),
    );
    await expectLater(tv.showCode('8.8.8.8'), throwsA(isA<TvException>()));
    expect(() => tv.pair('192.168.1.25', '<bad>'), throwsA(isA<TvException>()));
  });

  test(
    'requests code, pairs and sends key codes with documented paths',
    () async {
      final mockTv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => mockTv.close(force: true));
      final requests = <(String, String, String)>[];
      mockTv.listen((request) async {
        final body = await utf8.decoder.bind(request).join();
        requests.add((request.method, request.uri.path, body));
        request.response.statusCode = body.contains('000000') ? 401 : 200;
        await request.response.close();
      });
      final tv = NetCast(
        clientFactory: () => HttpClient()
          ..connectionFactory = (uri, proxyHost, proxyPort) =>
              Socket.startConnect(InternetAddress.loopbackIPv4, mockTv.port),
      );
      const host = '192.168.1.25';
      await tv.showCode(host);
      await tv.pair(host, '123456');
      await tv.sendKey(host, TvKey.ok);
      await tv.sendKey(host, TvKey.volumeUp);
      await expectLater(tv.pair(host, '000000'), throwsA(isA<TvException>()));
      expect(requests, hasLength(5));
      expect(requests[0].$1, 'POST');
      expect(requests[0].$2, '/udap/api/pairing');
      expect(requests[0].$3, contains('<name>showKey</name>'));
      expect(
        requests[1].$3,
        contains('<name>hello</name><value>123456</value>'),
      );
      expect(requests[2].$2, '/udap/api/command');
      expect(
        requests[2].$3,
        contains('<name>HandleKeyInput</name><value>20</value>'),
      );
      expect(requests[3].$3, contains('<value>24</value>'));
    },
  );
}
