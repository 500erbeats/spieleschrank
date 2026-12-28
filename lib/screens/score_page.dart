import 'package:flutter/material.dart';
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

  @override
  void initState() {
    super.initState();
    Scoreboard.load().then((b) {
      if (mounted) setState(() => _b = b);
    });
  }

  void _changed(VoidCallback fn) {
    setState(fn);
    _b!.save();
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
      label: 'Punkte',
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
                PopupMenuItem(value: 'reset', child: Text('Punkte zurücksetzen')),
                PopupMenuItem(value: 'clear', child: Text('Alle Spieler entfernen')),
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
        Row(
          children: [
            const Text('Schritt:'),
            const SizedBox(width: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final s in const [1, 2, 5, 10])
                  ChoiceChip(
                    label: Text('$s'),
                    selected: b.step == s,
                    onSelected: (_) => _changed(() => b.step = s),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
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
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: (maxScore > 0 && b.scores[i] == maxScore)
                        ? const Icon(Icons.emoji_events, color: Colors.amber)
                        : null,
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => _rename(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          b.names[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => _changed(() => b.scores[i] -= b.step),
                  ),
                  InkWell(
                    onTap: () => _setScore(i),
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 64,
                      child: Center(
                        child: Text(
                          '${b.scores[i]}',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => _changed(() => b.scores[i] += b.step),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) => v == 'rename' ? _rename(i) : _remove(i),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'rename', child: Text('Umbenennen')),
                      PopupMenuItem(value: 'remove', child: Text('Entfernen')),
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
              'Tipp: Auf die Punktzahl tippen, um sie direkt einzugeben.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
