import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'netcast.dart';

const netCastSearchTarget = 'urn:schemas-udap:service:netrcu:1';

String? netCastResponseAddress(String response, String sender) {
  if (!NetCast.isLocalAddress(sender)) return null;
  final lines = const LineSplitter().convert(response);
  if (lines.isEmpty ||
      !RegExp(r'^HTTP/1\.[01] 200(?: |$)').hasMatch(lines.first.trim())) {
    return null;
  }
  final headers = <String, String>{};
  for (final line in lines.skip(1)) {
    if (line.trim().isEmpty) break;
    final colon = line.indexOf(':');
    if (colon > 0) {
      headers[line.substring(0, colon).trim().toLowerCase()] = line
          .substring(colon + 1)
          .trim();
    }
  }
  final service = headers['st']?.toLowerCase();
  if (service != netCastSearchTarget && service != 'udap:rootservice') {
    return null;
  }
  final location = Uri.tryParse(headers['location'] ?? '');
  if (location == null ||
      location.scheme != 'http' ||
      location.host != sender ||
      location.port != 8080 ||
      location.userInfo.isNotEmpty ||
      !location.path.startsWith('/udap/')) {
    return null;
  }
  return sender;
}

List<int> netCastSearchPacket({required bool broadcast}) {
  final method = broadcast ? 'B-SEARCH' : 'M-SEARCH';
  final host = broadcast ? '255.255.255.255:1990' : '239.255.255.250:1900';
  return ascii.encode(
    '$method * HTTP/1.1\r\nHOST: $host\r\nMAN: "ssdp:discover"\r\n'
    'MX: 2\r\nST: $netCastSearchTarget\r\n\r\n',
  );
}

class NetCastDiscovery {
  const NetCastDiscovery();

  Future<List<String>> find() async {
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;
    final found = <String>{};
    final listener = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      Datagram? data;
      while ((data = socket.receive()) != null) {
        final packet = data!;
        final address = netCastResponseAddress(
          latin1.decode(packet.data),
          packet.address.address,
        );
        if (address != null) found.add(address);
      }
    });
    try {
      socket.send(
        netCastSearchPacket(broadcast: false),
        InternetAddress('239.255.255.250'),
        1900,
      );
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      if (found.isEmpty) {
        socket.send(
          netCastSearchPacket(broadcast: true),
          InternetAddress('255.255.255.255'),
          1990,
        );
        await Future<void>.delayed(const Duration(milliseconds: 2200));
      }
      return found.toList()..sort();
    } finally {
      await listener.cancel();
      socket.close();
    }
  }
}
