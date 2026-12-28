import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../theme.dart';
import '../widgets/number_stepper.dart';

class TimerPage extends StatefulWidget {
  const TimerPage({super.key});
  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> {
  static const _presets = [1, 2, 3, 5, 10, 15, 20, 30];

  Duration _total = const Duration(minutes: 5);
  Duration _remaining = const Duration(minutes: 5);
  DateTime? _endAt;
  Timer? _ticker;
  Timer? _alarm;
  bool _running = false;
  bool _finished = false;

  @override
  void dispose() {
    _ticker?.cancel();
    _alarm?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  void _stopAll() {
    _ticker?.cancel();
    _alarm?.cancel();
    WakelockPlus.disable();
  }

  void _setTotal(Duration d) {
    _stopAll();
    setState(() {
      _total = d;
      _remaining = d;
      _running = false;
      _finished = false;
    });
  }

  void _start() {
    _alarm?.cancel();
    if (_remaining <= Duration.zero) _remaining = _total;
    _endAt = DateTime.now().add(_remaining);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
    WakelockPlus.enable(); // Bildschirm bleibt an, solange der Timer läuft
    setState(() {
      _running = true;
      _finished = false;
    });
  }

  void _tick() {
    final left = _endAt!.difference(DateTime.now());
    if (left <= Duration.zero) {
      _finish();
    } else {
      setState(() => _remaining = left);
    }
  }

  void _pause() {
    _ticker?.cancel();
    final left = _endAt?.difference(DateTime.now()) ?? _remaining;
    WakelockPlus.disable();
    setState(() {
      _remaining = left > Duration.zero ? left : Duration.zero;
      _running = false;
    });
  }

  void _finish() {
    _ticker?.cancel();
    WakelockPlus.disable();
    setState(() {
      _running = false;
      _finished = true;
      _remaining = Duration.zero;
    });
    var n = 0;
    _alarm?.cancel();
    _alarm = Timer.periodic(const Duration(milliseconds: 800), (t) {
      HapticFeedback.vibrate();
      SystemSound.play(SystemSoundType.alert);
      if (++n >= 8) t.cancel();
    });
  }

  void _reset() {
    _stopAll();
    setState(() {
      _remaining = _total;
      _running = false;
      _finished = false;
    });
  }

  Future<void> _custom() async {
    var min = _total.inMinutes;
    var sec = _total.inSeconds % 60;
    final d = await showDialog<Duration>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Eigene Zeit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NumberStepper(
                  label: 'Minuten',
                  value: min,
                  min: 0,
                  max: 600,
                  onChanged: (v) => setD(() => min = v)),
              NumberStepper(
                  label: 'Sekunden',
                  value: sec,
                  min: 0,
                  max: 59,
                  onChanged: (v) => setD(() => sec = v)),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Abbrechen')),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, Duration(minutes: min, seconds: sec)),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
    if (d != null && d > Duration.zero) _setTotal(d);
  }

  String _fmt(Duration d) {
    final s = (d.inMilliseconds / 1000).ceil();
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final r = s % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = r.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = _total.inMilliseconds == 0
        ? 0.0
        : (_remaining.inMilliseconds / _total.inMilliseconds).clamp(0.0, 1.0);
    final color = _finished ? Colors.red : scheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timer'),
        flexibleSpace: const WoodBackground(),
      ),
      body: ListView(
        padding: pagePadding(context),
        children: [
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              width: 260,
              height: 260,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 260,
                    height: 260,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 12,
                      color: color,
                      backgroundColor: color.withValues(alpha: 0.15),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _fmt(_remaining),
                        style: TextStyle(
                          fontSize: 60,
                          fontWeight: FontWeight.bold,
                          color: color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (_finished)
                        const Text('Zeit abgelaufen!',
                            style: TextStyle(
                                color: Colors.red,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 52,
                width: 160,
                child: FilledButton.icon(
                  onPressed:
                      _running ? _pause : (_finished ? _reset : _start),
                  icon: Icon(_running
                      ? Icons.pause
                      : (_finished ? Icons.check : Icons.play_arrow)),
                  label: Text(
                      _running ? 'Pause' : (_finished ? 'OK' : 'Start'),
                      style: const TextStyle(fontSize: 18)),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Zurück'),
              ),
            ],
          ),
          const SizedBox(height: 32),
          const Text('Schnellwahl'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final m in _presets)
                ChoiceChip(
                  label: Text('$m Min.'),
                  selected: !_running && _total == Duration(minutes: m),
                  onSelected:
                      _running ? null : (_) => _setTotal(Duration(minutes: m)),
                ),
              ActionChip(
                avatar: const Icon(Icons.edit, size: 18),
                label: const Text('Eigene Zeit'),
                onPressed: _running ? null : _custom,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Der Bildschirm bleibt an, solange der Timer läuft. '
            'Wird die App in den Hintergrund geschoben, ertönt der Alarm erst beim Zurückkehren.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
