import 'dart:async';
import 'dart:io';
import 'dart:convert';

enum TvKey {
  up(12),
  down(13),
  left(14),
  right(15),
  ok(20),
  home(21),
  back(23),
  volumeUp(24),
  volumeDown(25),
  mute(26),
  channelUp(27),
  channelDown(28),
  settings(405);

  const TvKey(this.code);
  final int code;
}

class TvException implements Exception {
  const TvException(this.message);
  final String message;
  @override
  String toString() => message;
}

class NetCast {
  NetCast({
    int port = 8080,
    Duration timeout = const Duration(seconds: 4),
    HttpClient Function()? clientFactory,
  }) : _port = port,
       _timeout = timeout,
       _clientFactory = clientFactory ?? HttpClient.new;
  final int _port;
  final Duration _timeout;
  final HttpClient Function() _clientFactory;

  static bool isLocalAddress(String address) {
    final parts = address.split('.');
    if (parts.length != 4 ||
        parts.any((p) => !RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(p))) {
      return false;
    }
    final a = int.parse(parts[0]);
    final b = int.parse(parts[1]);
    return parts.every((p) => int.parse(p) <= 255) &&
        (a == 10 ||
            (a == 172 && b >= 16 && b <= 31) ||
            (a == 192 && b == 168) ||
            (a == 169 && b == 254));
  }

  Future<void> showCode(String address) => _send(address, 'pairing', 'showKey');

  Future<void> pair(String address, String code) {
    if (!RegExp(r'^[0-9]{4,8}$').hasMatch(code)) {
      throw const TvException('Введи код с экрана телевизора.');
    }
    return _send(address, 'pairing', 'hello', value: code);
  }

  Future<void> sendKey(String address, TvKey key) =>
      _send(address, 'command', 'HandleKeyInput', value: '${key.code}');

  Future<void> _send(
    String address,
    String kind,
    String command, {
    String? value,
  }) async {
    if (!isLocalAddress(address)) {
      throw const TvException(
        'Введи локальный IP телевизора, например 192.168.1.25.',
      );
    }
    final client = _clientFactory()..connectionTimeout = _timeout;
    final valueElement = value == null ? '' : '<value>$value</value>';
    final body =
        '<?xml version="1.0" encoding="utf-8"?>'
        '<envelope><api type="$kind"><name>$command</name>'
        '$valueElement</api></envelope>';
    try {
      final request = await client
          .postUrl(
            Uri(
              scheme: 'http',
              host: address,
              port: _port,
              path: '/udap/api/$kind',
            ),
          )
          .timeout(_timeout);
      request.followRedirects = false;
      request.persistentConnection = false;
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'LGWifiRemote/0.1 UDAP/2.0',
      );
      request.headers.contentType = ContentType(
        'text',
        'xml',
        charset: 'utf-8',
      );
      request.add(utf8.encode(body));
      final response = await request.close().timeout(_timeout);
      await response.drain<void>().timeout(_timeout);
      if (response.statusCode == 401) {
        throw TvException(
          kind == 'pairing'
              ? 'Код не принят. Запроси новый код и попробуй снова.'
              : 'Телевизор потерял подключение. Запроси новый код.',
        );
      }
      if (response.statusCode != 200) {
        throw TvException(
          'Телевизор отклонил запрос (HTTP ${response.statusCode}).',
        );
      }
    } on TimeoutException {
      throw const TvException(
        'Телевизор не ответил. Проверь IP и домашний Wi-Fi.',
      );
    } on IOException {
      throw const TvException(
        'Не удалось связаться с ТВ. Проверь IP, Wi-Fi и питание.',
      );
    } finally {
      client.close(force: true);
    }
  }
}
