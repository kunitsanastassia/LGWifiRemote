import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:lg_wifi_remote/discovery.dart';

String answer(String host, {String target = netCastSearchTarget}) =>
    'HTTP/1.1 200 OK\r\nLoCaTiOn: http://$host:8080/udap/api/data?target=netrcu.xml\r\n'
    'ST: $target\r\n\r\n';

void main() {
  test('builds multicast and broadcast requests for LG only', () {
    final multicast = ascii.decode(netCastSearchPacket(broadcast: false));
    final broadcast = ascii.decode(netCastSearchPacket(broadcast: true));
    expect(
      multicast,
      startsWith('M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900'),
    );
    expect(
      broadcast,
      startsWith('B-SEARCH * HTTP/1.1\r\nHOST: 255.255.255.255:1990'),
    );
    expect(multicast, endsWith('ST: $netCastSearchTarget\r\n\r\n'));
    expect(broadcast, endsWith('ST: $netCastSearchTarget\r\n\r\n'));
  });

  test(
    'identifies an LG responder and rejects unrelated and mismatched hosts',
    () {
      const ip = '192.168.1.25';
      expect(netCastResponseAddress(answer(ip), ip), ip);
      expect(
        netCastResponseAddress(answer(ip, target: 'udap:rootservice'), ip),
        ip,
      );
      expect(
        netCastResponseAddress(answer(ip, target: 'upnp:rootdevice'), ip),
        isNull,
      );
      expect(netCastResponseAddress(answer('192.168.1.99'), ip), isNull);
      expect(netCastResponseAddress(answer('8.8.8.8'), '8.8.8.8'), isNull);
      expect(
        netCastResponseAddress(answer(ip).replaceFirst(':8080', ':80'), ip),
        isNull,
      );
      expect(
        netCastResponseAddress(
          answer(ip).replaceFirst('200 OK', '500 Error'),
          ip,
        ),
        isNull,
      );
    },
  );
}
