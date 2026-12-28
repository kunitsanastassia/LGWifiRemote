import 'package:flutter/material.dart';
import 'netcast.dart';

void main() => runApp(RemoteApp(client: NetCast()));

class RemoteApp extends StatelessWidget {
  const RemoteApp({super.key, required this.client});
  final NetCast client;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Пульт LG',
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff6952d4),
      brightness: Brightness.dark,
      useMaterial3: true,
    ),
    home: RemoteScreen(client: client),
  );
}

class RemoteScreen extends StatefulWidget {
  const RemoteScreen({super.key, required this.client});
  final NetCast client;
  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  final ip = TextEditingController();
  final code = TextEditingController();
  bool busy = false;
  bool requested = false;
  String? paired;
  String status = 'Подключи телефон и телевизор к одному роутеру.';

  @override
  void dispose() {
    ip.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } on TvException catch (error) {
      if (mounted) setState(() => status = error.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget key(String label, TvKey button, {IconData? icon}) =>
      FilledButton.tonal(
        style: FilledButton.styleFrom(
          minimumSize: const Size(54, 52),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        onPressed: busy || paired == null
            ? null
            : () => run(() async {
                await widget.client.sendKey(paired!, button);
                if (mounted) setState(() => status = 'Подключено к $paired');
              }),
        child: icon == null ? Text(label) : Icon(icon, semanticLabel: label),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Пульт LG')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (paired == null) ...[
                  const Text(
                    'LG 47LA691S · NetCast',
                    style: TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ip,
                    enabled: !busy,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'IP телевизора',
                      hintText: '192.168.1.25',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (requested) {
                        setState(() {
                          requested = false;
                          code.clear();
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            final address = ip.text.trim();
                            await widget.client.showCode(address);
                            if (mounted) {
                              setState(() {
                                requested = true;
                                code.clear();
                                status = 'Посмотри код на экране телевизора.';
                              });
                            }
                          }),
                    child: const Text('Показать код на телевизоре'),
                  ),
                  if (requested) ...[
                    TextField(
                      controller: code,
                      enabled: !busy,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Код с экрана',
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () => run(() async {
                              final address = ip.text.trim();
                              await widget.client.pair(
                                address,
                                code.text.trim(),
                              );
                              if (mounted) {
                                setState(() {
                                  paired = address;
                                  code.clear();
                                  status = 'Подключено к $address';
                                });
                              }
                            }),
                      child: const Text('Подключить'),
                    ),
                  ],
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Semantics(liveRegion: true, child: Text(status)),
                ),
                if (busy) const LinearProgressIndicator(),
                if (paired != null) ...[
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      key('Smart / Home', TvKey.home),
                      key('Меню', TvKey.settings),
                      key('Назад', TvKey.back),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: key(
                      'Вверх',
                      TvKey.up,
                      icon: Icons.keyboard_arrow_up,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      key('Влево', TvKey.left, icon: Icons.keyboard_arrow_left),
                      const SizedBox(width: 8),
                      key('OK', TvKey.ok),
                      const SizedBox(width: 8),
                      key(
                        'Вправо',
                        TvKey.right,
                        icon: Icons.keyboard_arrow_right,
                      ),
                    ],
                  ),
                  Center(
                    child: key(
                      'Вниз',
                      TvKey.down,
                      icon: Icons.keyboard_arrow_down,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      key('Громкость −', TvKey.volumeDown),
                      key('Без звука', TvKey.mute),
                      key('Громкость +', TvKey.volumeUp),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      key('Канал −', TvKey.channelDown),
                      key('Канал +', TvKey.channelUp),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            paired = null;
                            requested = false;
                            status = 'Запроси код для подключения.';
                          }),
                    child: const Text('Переподключить телевизор'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
