import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import '../db/game_db.dart';
import '../db/tag_store.dart';
import '../models/game.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/dialogs.dart';
import '../widgets/number_stepper.dart';
import 'tags_page.dart';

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
  late int _minP;
  late int _maxP;
  late double _duration;
  late Complexity _complexity;
  late double _age;
  late Set<int> _tags;
  List<Play> _plays = [];
  bool _allPlays = false;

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
    _minP = (g?.minPlayers ?? 2).clamp(1, 12).toInt();
    _maxP = (g?.maxPlayers ?? 4).clamp(1, 13).toInt(); // 13 = mehr als 12
    if (_maxP < _minP) _maxP = _minP;
    _duration = (g?.durationMin ?? 30).clamp(5, 240).toDouble();
    _complexity = g?.complexity ?? Complexity.locker;
    _age = (g?.minAge ?? 6).clamp(3, 18).toDouble();
    final brett = TagStore.instance.idByName('Brett');
    _tags = {...(g?.tags ?? <int>{if (brett != null) brett})};
    if (g?.id != null) _loadPlays();
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadPlays() async {
    final pl = await GameDb.instance.playsFor(widget.game!.id!);
    if (mounted) setState(() => _plays = pl);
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

  Future<void> _newTag() async {
    final name = await promptText(context, title: 'Neues Tag', label: 'Name');
    if (name == null || name.trim().isEmpty) return;
    final id = await TagStore.instance.add(name);
    if (id != null && mounted) setState(() => _tags.add(id));
  }

  Future<void> _addPlay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Gespielt am',
    );
    if (picked == null) return;
    await GameDb.instance.addPlay(widget.game!.id!, picked);
    _loadPlays();
  }

  Future<void> _removePlay(Play pl) async {
    final ok = await confirmDialog(
      context,
      title: 'Partie löschen?',
      text: 'Die Partie vom ${fmtDate(pl.date)} wird entfernt.',
      ok: 'Löschen',
    );
    if (!ok) return;
    await GameDb.instance.deletePlay(pl.id);
    _loadPlays();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final g = widget.game ?? Game(name: name);
    g
      ..name = name
      ..imagePath = _image
      ..minPlayers = _minP
      ..maxPlayers = _maxP
      ..durationMin = _duration.round()
      ..complexity = _complexity
      ..minAge = _age.round()
      ..tags = _tags
      ..notes = _notes.text.trim();
    await GameDb.instance.save(g);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final g = widget.game!;
    final ok = await confirmDialog(
      context,
      title: 'Spiel löschen?',
      text: '„${g.name}“ wird aus dem Spieleschrank entfernt.',
      ok: 'Löschen',
    );
    if (!ok) return;
    final dates = await GameDb.instance.delete(g.id!);
    if (mounted) Navigator.pop(context, DeletedGame(g, dates));
  }

  @override
  Widget build(BuildContext context) {
    final img = imageFile(_image);
    final shownPlays = _allPlays ? _plays : _plays.take(5).toList();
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
        padding: pagePadding(context),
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
          const SizedBox(height: 12),
          NumberStepper(
            label: 'Spieler von',
            value: _minP,
            min: 1,
            max: 12,
            onChanged: (v) => setState(() {
              _minP = v;
              if (_maxP < v) _maxP = v;
            }),
          ),
          NumberStepper(
            label: 'Spieler bis',
            value: _maxP,
            min: 1,
            max: 13,
            format: playerCountLabel,
            onChanged: (v) => setState(() {
              _maxP = v;
              if (_minP > v) _minP = v;
            }),
          ),
          const SizedBox(height: 8),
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
          Row(
            children: [
              const Expanded(child: Text('Tags')),
              TextButton(
                onPressed: () async {
                  await Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const TagsPage()));
                  // gelöschte Tags aus der Auswahl nehmen
                  final valid = TagStore.instance.tags.map((t) => t.id).toSet();
                  if (mounted) setState(() => _tags.retainAll(valid));
                },
                child: const Text('Tags verwalten'),
              ),
            ],
          ),
          ListenableBuilder(
            listenable: TagStore.instance,
            builder: (context, _) => Wrap(
              spacing: 8,
              children: [
                for (final t in TagStore.instance.tags)
                  FilterChip(
                    label: Text(t.name),
                    selected: _tags.contains(t.id),
                    onSelected: (on) => setState(() {
                      on ? _tags.add(t.id) : _tags.remove(t.id);
                    }),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: const Text('Neu'),
                  onPressed: _newTag,
                ),
              ],
            ),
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
          if (widget.game != null) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text('Gespielt: ${_plays.length}×',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                TextButton.icon(
                  onPressed: _addPlay,
                  icon: const Icon(Icons.add),
                  label: const Text('Partie eintragen'),
                ),
              ],
            ),
            for (final pl in shownPlays)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event),
                title: Text(fmtDate(pl.date)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Partie löschen',
                  onPressed: () => _removePlay(pl),
                ),
              ),
            if (_plays.length > 5)
              TextButton(
                onPressed: () => setState(() => _allPlays = !_allPlays),
                child: Text(
                    _allPlays ? 'Weniger anzeigen' : 'Alle ${_plays.length} anzeigen'),
              ),
          ],
        ],
      ),
    );
  }
}
