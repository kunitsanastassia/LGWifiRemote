import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lg_wifi_remote/main.dart';
import 'package:lg_wifi_remote/netcast.dart';

class FakeTv extends NetCast {
  final commands = <TvKey>[];
  @override
  Future<void> showCode(String address) async {}
  @override
  Future<void> pair(String address, String code) async {}
  @override
  Future<void> sendKey(String address, TvKey key) async => commands.add(key);
}

void main() {
  testWidgets('pairs via the screen and routes OK and volume', (tester) async {
    final tv = FakeTv();
    await tester.pumpWidget(RemoteApp(client: tv));
    expect(find.text('OK'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '192.168.1.25');
    await tester.tap(find.text('Показать код на телевизоре'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.text('Подключить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Громкость +'));
    await tester.tap(find.text('Громкость +'));
    await tester.pumpAndSettle();
    expect(tv.commands, [TvKey.ok, TvKey.volumeUp]);
  });
}
