import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../theme.dart';
import '../widgets/number_stepper.dart';

/// Hält den Bildschirm an, solange mindestens ein Zähler läuft
class _Awake {
  static int _n = 0;
  static void on() {
    _n++;
    WakelockPlus.enable();
  }

  static void off() {
    if (_n > 0) _n--;
    if (_n == 0) WakelockPlus.disable();
  }
}

class ClockPage extends StatelessWidget {
  const ClockPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Uhr'),
          flexibleSpace: const WoodBackground(),
          bottom: const TabBar(
            labelColor: Color(0xFFF4EBDD),
            unselectedLabelColor: Color(0xB3F4EBDD),
            indicatorColor: Color(0xFFC8963E),
            tabs: [Tab(text: 'Timer'), Tab(text: 'Stoppuhr')],
          ),
        ),
        body: const TabBarView(children: [_TimerTab(), _StopwatchTab()]),
      ),
    );
  }
}

// ======================================================================
// Timer
// ======================================================================

class _TimerTab extends StatefulWidget {
  const _TimerTab();
  @override
  State<_TimerTab> createState() => _TimerTabState();
}

class _TimerTabState extends State<_TimerTab>
    with AutomaticKeepAliveClientMixin {
  static const _presets = [1, 2, 3, 5, 10, 15, 20, 30];

  final _player = AudioPlayer();
  Duration _total = const Duration(minutes: 5);
  Duration _remaining = const Duration(minutes: 5);
  DateTime? _endAt;
  Timer? _ticker;
  Timer? _alarm;
  bool _running = false;
  bool _finished = false;
  bool _holding = false;

  @override
  bool get wantKeepAlive => true;

  void _hold(bool on) {
    if (on == _holding) return;
    _holding = on;
    on ? _Awake.on() : _Awake.off();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _alarm?.cancel();
    _player.dispose();
    _hold(false);
    super.dispose();
  }

  Future<void> _startAlarm() async {
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(AssetSource('sounds/timer.wav'));
    } catch (_) {
      // Ton nicht verfügbar, Vibration läuft trotzdem
    }
    var n = 0;
    _alarm?.cancel();
    _alarm = Timer.periodic(const Duration(seconds: 1), (t) {
      HapticFeedback.vibrate();
      if (++n >= 30) {
        t.cancel();
        _player.stop();
      }
    });
  }

  void _stopAlarm() {
    _alarm?.cancel();
    _player.stop();
  }

  void _setTotal(Duration d) {
    final wasActive = _running || _finished;
    _stopAlarm();
    _ticker?.cancel();
    _hold(false);
    setState(() {
      _total = d;
      _remaining = d;
      _running = false;
      _finished = false;
    });
    if (wasActive) _start(); // läuft schon etwas: neue Zeit sofort starten
  }

  void _start() {
    _stopAlarm();
    if (_remaining <= Duration.zero) _remaining = _total;
    _endAt = DateTime.now().add(_remaining);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
    _hold(true);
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
    _hold(false);
    setState(() {
      _remaining = left > Duration.zero ? left : Duration.zero;
      _running = false;
    });
  }

  void _finish() {
    _ticker?.cancel();
    _hold(false);
    setState(() {
      _running = false;
      _finished = true;
      _remaining = Duration.zero;
    });
    _startAlarm();
  }

  /// Sofort wieder von der vollen Zeit starten
  void _restart() {
    _ticker?.cancel();
    _remaining = _total;
    _start();
  }

  void _reset() {
    _stopAlarm();
    _ticker?.cancel();
    _hold(false);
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
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    final progress = _total.inMilliseconds == 0
        ? 0.0
        : (_remaining.inMilliseconds / _total.inMilliseconds).clamp(0.0, 1.0);
    final color = _finished ? Colors.red : scheme.primary;

    return ListView(
      padding: pagePadding(context),
      children: [
        const SizedBox(height: 8),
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
              width: 150,
              child: FilledButton.icon(
                onPressed:
                    _running ? _pause : (_finished ? _restart : _start),
                icon: Icon(_running
                    ? Icons.pause
                    : (_finished ? Icons.replay : Icons.play_arrow)),
                label: Text(
                    _running ? 'Pause' : (_finished ? 'Nochmal' : 'Start'),
                    style: const TextStyle(fontSize: 18)),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _restart,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Neustart'),
              ),
            ),
          ],
        ),
        Center(
          child: TextButton(
            onPressed: _reset,
            child: Text(_finished ? 'Alarm aus' : 'Zurücksetzen'),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Schnellwahl'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final m in _presets)
              ChoiceChip(
                label: Text('$m Min.'),
                selected: _total == Duration(minutes: m),
                onSelected: (_) => _setTotal(Duration(minutes: m)),
              ),
            ActionChip(
              avatar: const Icon(Icons.edit, size: 18),
              label: const Text('Eigene Zeit'),
              onPressed: _custom,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Der Bildschirm bleibt an, solange der Timer läuft. Beim Ablauf klingelt und vibriert das Gerät, bis du „Alarm aus“ oder „Nochmal“ tippst. '
          'Ist die App im Hintergrund, kommt der Alarm erst beim Zurückkehren.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

// ======================================================================
// Stoppuhr
// ======================================================================

class _StopwatchTab extends StatefulWidget {
  const _StopwatchTab();
  @override
  State<_StopwatchTab> createState() => _StopwatchTabState();
}

class _StopwatchTabState extends State<_StopwatchTab>
    with AutomaticKeepAliveClientMixin {
  final _sw = Stopwatch();
  Timer? _ticker;
  final List<Duration> _laps = []; // Gesamtzeit zum Zeitpunkt jeder Runde
  bool _holding = false;

  @override
  bool get wantKeepAlive => true;

  void _hold(bool on) {
    if (on == _holding) return;
    _holding = on;
    on ? _Awake.on() : _Awake.off();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _hold(false);
    super.dispose();
  }

  void _start() {
    _sw.start();
    _ticker?.cancel();
    _ticker = Timer.periodic(
        const Duration(milliseconds: 50), (_) => setState(() {}));
    _hold(true);
    setState(() {});
  }

  void _stop() {
    _sw.stop();
    _ticker?.cancel();
    _hold(false);
    setState(() {});
  }

  void _lap() {
    if (!_sw.isRunning) return;
    HapticFeedback.selectionClick();
    setState(() => _laps.add(_sw.elapsed));
  }

  void _reset() {
    _sw.reset();
    _laps.clear();
    setState(() {});
  }

  /// Sofort bei 0 neu starten
  void _restart() {
    _sw.reset();
    _laps.clear();
    _start();
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    final c = (d.inMilliseconds % 1000) ~/ 10;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    final cc = c.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss.$cc' : '$mm:$ss.$cc';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final running = _sw.isRunning;
    final elapsed = _sw.elapsed;
    final theme = Theme.of(context);

    return ListView(
      padding: pagePadding(context),
      children: [
        const SizedBox(height: 24),
        Center(
          child: Text(
            _fmt(elapsed),
            style: TextStyle(
              fontSize: 56,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 52,
              width: 150,
              child: FilledButton.icon(
                onPressed: running ? _stop : _start,
                icon: Icon(running ? Icons.pause : Icons.play_arrow),
                label: Text(running ? 'Stopp' : 'Start',
                    style: const TextStyle(fontSize: 18)),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: running ? _lap : null,
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Runde'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton.icon(
              onPressed: _restart,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Neustart'),
            ),
            TextButton(
              onPressed: (!running && elapsed > Duration.zero) ? _reset : null,
              child: const Text('Zurücksetzen'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_laps.isNotEmpty) ...[
          const Divider(),
          for (var i = _laps.length - 1; i >= 0; i--)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Text('Runde ${i + 1}', style: theme.textTheme.bodyMedium),
              title: Text(
                _fmt(i == 0 ? _laps[0] : _laps[i] - _laps[i - 1]),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              trailing: Text('gesamt ${_fmt(_laps[i])}',
                  style: theme.textTheme.bodySmall),
            ),
        ],
      ],
    );
  }
}
