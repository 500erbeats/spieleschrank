import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/score_store.dart';
import '../theme.dart';
import '../widgets/dialogs.dart';

class ScorePage extends StatefulWidget {
  const ScorePage({super.key});
  @override
  State<ScorePage> createState() => _ScorePageState();
}

class _ScorePageState extends State<ScorePage> {
  Scoreboard? _b;
  final List<TextEditingController> _inputs = [];

  @override
  void initState() {
    super.initState();
    Scoreboard.load().then((b) {
      if (mounted) setState(() => _b = b);
    });
  }

  @override
  void dispose() {
    for (final c in _inputs) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _input(int i) {
    while (_inputs.length <= i) {
      _inputs.add(TextEditingController());
    }
    return _inputs[i];
  }

  void _changed(VoidCallback fn) {
    setState(fn);
    _b!.save();
  }

  /// Rechnet die eingegebene Zahl auf den Punktestand (sign = +1 oder -1)
  void _apply(int i, int sign) {
    final n = int.tryParse(_input(i).text.trim());
    if (n == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erst Punkte eingeben')),
      );
      return;
    }
    _input(i).clear();
    FocusScope.of(context).unfocus();
    _changed(() => _b!.scores[i] += sign * n);
  }

  Future<void> _addPlayer() async {
    final name =
        await promptText(context, title: 'Spieler hinzufügen', label: 'Name');
    if (name == null || name.trim().isEmpty) return;
    _changed(() {
      _b!.names.add(name.trim());
      _b!.scores.add(0);
    });
  }

  Future<void> _rename(int i) async {
    final name = await promptText(context,
        title: 'Umbenennen', initial: _b!.names[i], label: 'Name');
    if (name == null || name.trim().isEmpty) return;
    _changed(() => _b!.names[i] = name.trim());
  }

  Future<void> _setScore(int i) async {
    final s = await promptText(
      context,
      title: _b!.names[i],
      initial: '${_b!.scores[i]}',
      label: 'Punktestand direkt setzen',
      keyboard: const TextInputType.numberWithOptions(signed: true),
    );
    final n = int.tryParse((s ?? '').trim());
    if (n != null) _changed(() => _b!.scores[i] = n);
  }

  Future<void> _remove(int i) async {
    final ok = await confirmDialog(
      context,
      title: 'Spieler entfernen?',
      text: '„${_b!.names[i]}“ wird aus dem Block entfernt.',
      ok: 'Entfernen',
    );
    if (!ok) return;
    if (i < _inputs.length) _inputs.removeAt(i).dispose();
    _changed(() {
      _b!.names.removeAt(i);
      _b!.scores.removeAt(i);
    });
  }

  Future<void> _resetScores() async {
    final ok = await confirmDialog(
      context,
      title: 'Punkte zurücksetzen?',
      text: 'Alle Punktestände werden auf 0 gesetzt, die Namen bleiben.',
      ok: 'Zurücksetzen',
    );
    if (!ok) return;
    _changed(() {
      for (var i = 0; i < _b!.scores.length; i++) {
        _b!.scores[i] = 0;
      }
    });
  }

  Future<void> _clearAll() async {
    final ok = await confirmDialog(
      context,
      title: 'Alle Spieler entfernen?',
      text: 'Namen und Punkte werden gelöscht.',
      ok: 'Löschen',
    );
    if (!ok) return;
    for (final c in _inputs) {
      c.dispose();
    }
    _inputs.clear();
    _changed(() {
      _b!.names.clear();
      _b!.scores.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spieleblock'),
        flexibleSpace: const WoodBackground(),
        actions: [
          if (b != null && b.names.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'reset' ? _resetScores() : _clearAll(),
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'reset', child: Text('Punkte zurücksetzen')),
                PopupMenuItem(
                    value: 'clear', child: Text('Alle Spieler entfernen')),
              ],
            ),
        ],
      ),
      floatingActionButton: b == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _addPlayer,
              icon: const Icon(Icons.person_add),
              label: const Text('Spieler'),
            ),
      body: b == null
          ? const Center(child: CircularProgressIndicator())
          : _body(b),
    );
  }

  Widget _body(Scoreboard b) {
    final maxScore =
        b.scores.isEmpty ? 0 : b.scores.reduce((a, c) => a > c ? a : c);
    return ListView(
      padding: pagePadding(context, extraBottom: 96),
      children: [
        if (b.names.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Noch keine Spieler.\nTipp auf „Spieler“, um Namen hinzuzufügen.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        for (var i = 0; i < b.names.length; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: (maxScore > 0 && b.scores[i] == maxScore)
                            ? const Icon(Icons.emoji_events,
                                color: Colors.amber)
                            : null,
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => _rename(i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              b.names[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          switch (v) {
                            case 'rename':
                              _rename(i);
                            case 'set':
                              _setScore(i);
                            case 'remove':
                              _remove(i);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'rename', child: Text('Umbenennen')),
                          PopupMenuItem(
                              value: 'set',
                              child: Text('Punktestand direkt setzen')),
                          PopupMenuItem(
                              value: 'remove', child: Text('Entfernen')),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      // aktueller Punktestand
                      Expanded(
                        child: Text(
                          '${b.scores[i]}',
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      // Eingabe: X Punkte, dann plus oder minus
                      SizedBox(
                        width: 96,
                        child: TextField(
                          controller: _input(i),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          textAlign: TextAlign.center,
                          decoration: const InputDecoration(
                            hintText: 'Punkte',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _apply(i, 1),
                        ),
                      ),
                      IconButton.filledTonal(
                        icon: const Icon(Icons.remove),
                        tooltip: 'abziehen',
                        onPressed: () => _apply(i, -1),
                      ),
                      IconButton.filled(
                        icon: const Icon(Icons.add),
                        tooltip: 'addieren',
                        onPressed: () => _apply(i, 1),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (b.names.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Punkte eintippen und mit + oder − verrechnen. Auf den Namen tippen zum Umbenennen.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
