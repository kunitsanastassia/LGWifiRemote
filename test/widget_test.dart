import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lg_wifi_remote/discovery.dart';
import 'package:lg_wifi_remote/main.dart';
import 'package:lg_wifi_remote/netcast.dart';

class FakeTv extends NetCast {
  final commands = <TvKey>[];
  String? codeAddress;
  String? pairedAddress;
  @override
  Future<void> showCode(String address) async => codeAddress = address;
  @override
  Future<void> pair(String address, String code) async =>
      pairedAddress = address;
  @override
  Future<void> sendKey(String address, TvKey key) async => commands.add(key);
}

class FakeDiscovery extends NetCastDiscovery {
  const FakeDiscovery(this.found);
  final List<String> found;
  @override
  Future<List<String>> find() async => found;
}

void main() {
  testWidgets('pairs from discovery without an IP field', (tester) async {
    final tv = FakeTv();
    await tester.pumpWidget(
      RemoteApp(client: tv, discovery: const FakeDiscovery(['192.168.1.25'])),
    );
    expect(find.text('IP телевизора'), findsNothing);
    await tester.tap(find.text('Найти телевизор'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Телевизор LG · 192.168.1.25'));
    await tester.pumpAndSettle();
    expect(tv.codeAddress, '192.168.1.25');
    final code = find.widgetWithText(TextField, 'Код с экрана');
    expect(
      tester.widget<TextField>(code).decoration?.border,
      isA<OutlineInputBorder>(),
    );
    await tester.enterText(code, '123456');
    await tester.tap(find.text('Подключить'));
    await tester.pumpAndSettle();
    expect(tv.pairedAddress, '192.168.1.25');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Громкость +'));
    await tester.tap(find.text('Громкость +'));
    await tester.pumpAndSettle();
    expect(tv.commands, [TvKey.ok, TvKey.volumeUp]);
  });

  testWidgets('manual fallback and large controls fit a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final tv = FakeTv();
    await tester.pumpWidget(
      RemoteApp(client: tv, discovery: const FakeDiscovery([])),
    );
    await tester.tap(find.text('Найти телевизор'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Не нашла телевизор'), findsOneWidget);
    await tester.tap(find.text('Ввести IP вручную'));
    await tester.pumpAndSettle();
    final ip = find.widgetWithText(TextField, 'IP телевизора');
    await tester.enterText(ip, '192.168.1.25');
    await tester.tap(find.text('Показать код на телевизоре'));
    await tester.pumpAndSettle();
    final code = find.widgetWithText(TextField, 'Код с экрана');
    await tester.ensureVisible(code);
    await tester.enterText(code, '123456');
    await tester.ensureVisible(find.text('Подключить'));
    await tester.tap(find.text('Подключить'));
    await tester.pumpAndSettle();
    final ok = find.widgetWithText(FilledButton, 'OK');
    expect(tester.getSize(ok).height, greaterThanOrEqualTo(66));
    expect(tester.getSize(ok).width, greaterThanOrEqualTo(80));
    final volume = find.widgetWithText(FilledButton, 'Громкость +');
    expect(tester.getSize(volume).height, greaterThanOrEqualTo(66));
    expect(tester.takeException(), isNull);
  });
}
