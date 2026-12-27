import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import '../db/game_db.dart';
import '../models/game.dart';

class GameFormPage extends StatefulWidget {
  final Game? game;
  const GameFormPage({super.key, this.game});
  @override
  State<GameFormPage> createState() => _GameFormPageState();
}

class _GameFormPageState extends State<GameFormPage> {
  late final TextEditingController _name;
  late final TextEditingController _notes;
  String? _image;
  late RangeValues _players;
  late double _duration;
  late Complexity _complexity;
  late double _age;
  late Set<GameType> _types;

  static const _helpTexts = [
    (
      'Erklärzeit unter 5 Min.',
      'Intuitiv, keine Ausnahmen, sofort losspielen. Man kann sich nebenbei gut unterhalten.'
    ),
    (
      'Erklärzeit 5–10 Min.',
      '1–2 klare Kernmechaniken, wenig Nachschlagen. Nach der ersten Runde hat es jeder drin.'
    ),
    (
      'Erklärzeit 15–30 Min.',
      'Mehrere verzahnte Mechanismen, Vorausplanung nötig. Man sollte ausgeschlafen sein.'
    ),
    (
      'Erklärzeit über 30 Min.',
      'Viele Detailregeln, lange Spielzeit, hohe Fehlerkosten. Das einzige Spiel für den Abend.'
    ),
  ];

  @override
  void initState() {
    super.initState();
    final g = widget.game;
    _name = TextEditingController(text: g?.name ?? '');
    _notes = TextEditingController(text: g?.notes ?? '');
    _image = g?.imagePath;
    // clamp: Werte aus einem CSV-Import können außerhalb der Regler liegen
    final lo = (g?.minPlayers ?? 2).clamp(1, 12);
    final hi = (g?.maxPlayers ?? 4).clamp(1, 12);
    _players = RangeValues(lo.toDouble(), (hi < lo ? lo : hi).toDouble());
    _duration = (g?.durationMin ?? 30).clamp(5, 240).toDouble();
    _complexity = g?.complexity ?? Complexity.locker;
    _age = (g?.minAge ?? 6).clamp(3, 18).toDouble();
    _types = {...(g?.types ?? {GameType.brett})};
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    final x = await ImagePicker()
        .pickImage(source: src, maxWidth: 1200, imageQuality: 85);
    if (x == null) return;
    final name = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(x.path).copy(p.join(imagesDir, name));
    setState(() => _image = name);
  }

  void _photoSheet() => showModalBottomSheet(
        context: context,
        builder: (_) => SafeArea(
          child: Wrap(children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Foto aufnehmen'),
              onTap: () {
                Navigator.pop(context);
                _pick(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Aus Galerie'),
              onTap: () {
                Navigator.pop(context);
                _pick(ImageSource.gallery);
              },
            ),
          ]),
        ),
      );

  void _complexityHelp() => showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Komplexität'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                    'Bewertet wird nicht, wie schwer es ist zu gewinnen, sondern wie hoch die Hürde beim Losspielen ist.'),
                const SizedBox(height: 12),
                for (final c in Complexity.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 4, right: 8),
                          child: Icon(Icons.circle, size: 12, color: c.color),
                        ),
                        Expanded(
                          child: Text.rich(TextSpan(children: [
                            TextSpan(
                              text: '${c.label} (${_helpTexts[c.index].$1})\n',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            TextSpan(text: _helpTexts[c.index].$2),
                          ])),
                        ),
                      ],
                    ),
                  ),
                const Divider(),
                const Text(
                    'Im Zweifel eine Stufe höher. Viel Kartentext fühlt sich für Wenigspieler schwerer an, ebenfalls hochstufen. '
                    'Erweiterungen zählen mit; Unterschiede am besten in den Notizen vermerken, z. B. „Basis: Familie / mit Erw.: Kenner“.'),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK')),
          ],
        ),
      );

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final g = widget.game ?? Game(name: name);
    g
      ..name = name
      ..imagePath = _image
      ..minPlayers = _players.start.round()
      ..maxPlayers = _players.end.round()
      ..durationMin = _duration.round()
      ..complexity = _complexity
      ..minAge = _age.round()
      ..types = _types
      ..notes = _notes.text.trim();
    await GameDb.instance.save(g);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final g = widget.game!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Spiel löschen?'),
        content: Text('„${g.name}“ wird aus dem Spieleschrank entfernt.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await GameDb.instance.delete(g.id!);
    if (mounted) Navigator.pop(context, g); // Liste zeigt dann "Rückgängig"
  }

  @override
  Widget build(BuildContext context) {
    final img = imageFile(_image);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.game == null ? 'Neues Spiel' : 'Spiel bearbeiten'),
        actions: [
          if (widget.game != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Löschen',
              onPressed: _delete,
            ),
          IconButton(icon: const Icon(Icons.check), onPressed: _save),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _photoSheet,
            child: Container(
              height: 220,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(12),
              ),
              child: img != null && img.existsSync()
                  ? Image.file(img, fit: BoxFit.contain)
                  : const Center(child: Icon(Icons.add_a_photo, size: 40)),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 16),
          Text('Spieler: ${_players.start.round()} – ${_players.end.round()}'),
          RangeSlider(
            values: _players,
            min: 1,
            max: 12,
            divisions: 11,
            onChanged: (v) => setState(() => _players = v),
          ),
          Text('Spieldauer: ${_duration.round()} Min.'),
          Slider(
            value: _duration,
            min: 5,
            max: 240,
            divisions: 47,
            onChanged: (v) => setState(() => _duration = v),
          ),
          Text('Ab ${_age.round()} Jahren'),
          Slider(
            value: _age,
            min: 3,
            max: 18,
            divisions: 15,
            onChanged: (v) => setState(() => _age = v),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Komplexität'),
              IconButton(
                icon: const Icon(Icons.help_outline, size: 20),
                tooltip: 'Was bedeuten die Stufen?',
                onPressed: _complexityHelp,
              ),
            ],
          ),
          SegmentedButton<Complexity>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
            ),
            segments: [
              for (final c in Complexity.values)
                ButtonSegment(
                  value: c,
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 10, color: c.color),
                      const SizedBox(width: 4),
                      Text(c.label),
                    ],
                  ),
                ),
            ],
            selected: {_complexity},
            onSelectionChanged: (s) => setState(() => _complexity = s.first),
          ),
          const SizedBox(height: 16),
          const Text('Tags'),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              for (final t in GameType.values)
                FilterChip(
                  label: Text(t.label),
                  selected: _types.contains(t),
                  onSelected: (on) => setState(() {
                    on ? _types.add(t) : _types.remove(t);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notizen',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
