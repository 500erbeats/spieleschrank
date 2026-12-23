import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'dart:io';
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
  String? _image;
  late RangeValues _players;
  late double _duration;
  late Complexity _complexity;
  late double _age;
  late Set<GameType> _types;

  static const _typeLabels = {
    GameType.karten: 'Karten',
    GameType.brett: 'Brett',
    GameType.penAndPaper: 'Pen & Paper',
    GameType.wuerfel: 'Würfel',
  };
  static const _complexityLabels = {
    Complexity.einfach: 'Einfach',
    Complexity.mittel: 'Mittel',
    Complexity.komplex: 'Komplex',
  };

  @override
  void initState() {
    super.initState();
    final g = widget.game;
    _name = TextEditingController(text: g?.name ?? '');
    _image = g?.imagePath;
    _players = RangeValues(
        (g?.minPlayers ?? 2).toDouble(), (g?.maxPlayers ?? 4).toDouble());
    _duration = (g?.durationMin ?? 30).toDouble();
    _complexity = g?.complexity ?? Complexity.einfach;
    _age = (g?.minAge ?? 6).toDouble();
    _types = {...(g?.types ?? {GameType.brett})};
  }

  @override
  void dispose() {
    _name.dispose();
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
              onTap: () { Navigator.pop(context); _pick(ImageSource.camera); },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Aus Galerie'),
              onTap: () { Navigator.pop(context); _pick(ImageSource.gallery); },
            ),
          ]),
        ),
      );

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
      ..types = _types;
    await GameDb.instance.save(g);
    if (mounted) Navigator.pop(context, true);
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
              height: 180,
              decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(12),
                image: img != null && img.existsSync()
                    ? DecorationImage(image: FileImage(img), fit: BoxFit.cover)
                    : null,
              ),
              child: img == null
                  ? const Center(child: Icon(Icons.add_a_photo, size: 40))
                  : null,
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
            values: _players, min: 1, max: 12, divisions: 11,
            onChanged: (v) => setState(() => _players = v),
          ),
          Text('Spieldauer: ${_duration.round()} Min.'),
          Slider(
            value: _duration, min: 5, max: 240, divisions: 47,
            onChanged: (v) => setState(() => _duration = v),
          ),
          Text('Ab ${_age.round()} Jahren'),
          Slider(
            value: _age, min: 3, max: 18, divisions: 15,
            onChanged: (v) => setState(() => _age = v),
          ),
          const SizedBox(height: 8),
          const Text('Komplexität'),
          const SizedBox(height: 8),
          SegmentedButton<Complexity>(
            segments: [
              for (final c in Complexity.values)
                ButtonSegment(value: c, label: Text(_complexityLabels[c]!)),
            ],
            selected: {_complexity},
            onSelectionChanged: (s) => setState(() => _complexity = s.first),
          ),
          const SizedBox(height: 16),
          const Text('Spielart'),
          Wrap(
            spacing: 8,
            children: [
              for (final t in GameType.values)
                FilterChip(
                  label: Text(_typeLabels[t]!),
                  selected: _types.contains(t),
                  onSelected: (on) => setState(() {
                    on ? _types.add(t) : _types.remove(t);
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }
}