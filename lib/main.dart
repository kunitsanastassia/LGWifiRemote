import 'dart:io';
import 'package:flutter/material.dart';
import 'discovery.dart';
import 'netcast.dart';

void main() => runApp(RemoteApp(client: NetCast()));

class RemoteApp extends StatelessWidget {
  const RemoteApp({
    super.key,
    required this.client,
    this.discovery = const NetCastDiscovery(),
  });
  final NetCast client;
  final NetCastDiscovery discovery;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Пульт LG',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xffa993ff),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xff171421),
      useMaterial3: true,
    ),
    home: RemoteScreen(client: client, discovery: discovery),
  );
}

class RemoteScreen extends StatefulWidget {
  const RemoteScreen({
    super.key,
    required this.client,
    required this.discovery,
  });
  final NetCast client;
  final NetCastDiscovery discovery;
  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  final ip = TextEditingController();
  final code = TextEditingController();
  bool busy = false;
  bool manual = false;
  String? pending;
  String? paired;
  List<String> devices = [];
  String? status;

  @override
  void dispose() {
    ip.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = null;
    });
    try {
      await work();
    } on TvException catch (error) {
      if (mounted) setState(() => status = error.message);
    } on IOException {
      if (mounted) {
        setState(
          () =>
              status = 'Поиск недоступен. Проверь Wi-Fi или введи IP вручную.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> findTv() => run(() async {
    setState(() {
      devices = [];
      pending = null;
      code.clear();
    });
    final result = await widget.discovery.find();
    if (!mounted) return;
    setState(() {
      devices = result;
      status = result.isEmpty
          ? 'Не нашла телевизор. Проверь, что он включён и подключён к тому же роутеру. Можно ввести IP вручную.'
          : 'Выбери телевизор, чтобы показать код на экране.';
    });
  });

  Future<void> requestCode(String address) => run(() async {
    setState(() {
      pending = null;
      code.clear();
    });
    await widget.client.showCode(address);
    if (!mounted) return;
    setState(() {
      pending = address;
      code.clear();
      status = 'Код появился на телевизоре. Введи его ниже.';
    });
  });

  Future<void> pair() => run(() async {
    final address = pending!;
    await widget.client.pair(address, code.text.trim());
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      paired = address;
      pending = null;
      code.clear();
    });
  });

  Widget remoteKey(
    String label,
    TvKey button, {
    IconData? icon,
    bool center = false,
  }) {
    final title = icon == null
        ? Text(label, textAlign: TextAlign.center)
        : Icon(icon, size: 33, semanticLabel: label);
    final style = FilledButton.styleFrom(
      minimumSize: Size(center ? 80 : 68, 66),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
    final isOk = button == TvKey.ok;
    Future<void> press() => run(() => widget.client.sendKey(paired!, button));
    return isOk
        ? FilledButton(
            onPressed: busy ? null : press,
            style: style,
            child: title,
          )
        : FilledButton.tonal(
            onPressed: busy ? null : press,
            style: style,
            child: title,
          );
  }

  Widget buttonRow(List<Widget> buttons) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      for (var i = 0; i < buttons.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: buttons[i]),
      ],
    ],
  );

  Widget remote() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      buttonRow([
        remoteKey('Smart / Home', TvKey.home),
        remoteKey('Меню', TvKey.settings),
        remoteKey('Назад', TvKey.back),
      ]),
      const SizedBox(height: 17),
      DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              remoteKey(
                'Вверх',
                TvKey.up,
                icon: Icons.keyboard_arrow_up_rounded,
              ),
              const SizedBox(height: 7),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  remoteKey(
                    'Влево',
                    TvKey.left,
                    icon: Icons.keyboard_arrow_left_rounded,
                  ),
                  const SizedBox(width: 8),
                  remoteKey('OK', TvKey.ok, center: true),
                  const SizedBox(width: 8),
                  remoteKey(
                    'Вправо',
                    TvKey.right,
                    icon: Icons.keyboard_arrow_right_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 7),
              remoteKey(
                'Вниз',
                TvKey.down,
                icon: Icons.keyboard_arrow_down_rounded,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 17),
      buttonRow([
        remoteKey('Громкость −', TvKey.volumeDown),
        remoteKey('Без звука', TvKey.mute),
        remoteKey('Громкость +', TvKey.volumeUp),
      ]),
      const SizedBox(height: 8),
      buttonRow([
        remoteKey('Канал −', TvKey.channelDown),
        remoteKey('Канал +', TvKey.channelUp),
      ]),
      const SizedBox(height: 12),
      TextButton(
        onPressed: busy
            ? null
            : () => setState(() {
                paired = null;
                status = null;
              }),
        child: const Text('Выбрать или переподключить телевизор'),
      ),
    ],
  );

  Widget connection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Включи телевизор. Телефон и ТВ должны быть в одной домашней сети.',
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58)),
        onPressed: busy ? null : findTv,
        icon: const Icon(Icons.wifi_find_rounded),
        label: const Text('Найти телевизор'),
      ),
      for (final address in devices)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: busy ? null : () => requestCode(address),
            icon: const Icon(Icons.tv_rounded),
            label: Text('Телевизор LG · $address'),
          ),
        ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: busy ? null : () => setState(() => manual = !manual),
        child: Text(manual ? 'Скрыть ручной ввод' : 'Ввести IP вручную'),
      ),
      if (manual) ...[
        const SizedBox(height: 8),
        TextField(
          controller: ip,
          enabled: !busy,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'IP телевизора',
            hintText: '192.168.1.25',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: busy ? null : () => requestCode(ip.text.trim()),
          child: const Text('Показать код на телевизоре'),
        ),
      ],
      if (pending != null) ...[
        const SizedBox(height: 18),
        TextField(
          controller: code,
          enabled: !busy,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Код с экрана',
            hintText: 'Введи цифры',
            prefixIcon: Icon(Icons.pin_outlined),
            border: OutlineInputBorder(),
          ),
          onSubmitted: busy ? null : (_) => pair(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          onPressed: busy ? null : pair,
          child: const Text('Подключить'),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Пульт LG'),
      leading: const Icon(Icons.settings_remote_rounded),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  paired == null ? 'Подключение' : 'Телевизор подключён',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (paired != null) Text('LG · $paired'),
                const SizedBox(height: 12),
                if (status != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(liveRegion: true, child: Text(status!)),
                  ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: LinearProgressIndicator(),
                  ),
                if (paired == null) connection() else remote(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
