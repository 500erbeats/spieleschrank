import 'package:flutter/material.dart';
import '../db/tag_store.dart';
import '../models/game.dart';
import '../models/game_filter.dart';
import '../util.dart';

/// Filter für Liste, Randomizer und Statistik. Ändert das übergebene
/// [GameFilter]-Objekt direkt und ruft danach [onChanged] auf.
class FilterPanel extends StatefulWidget {
  final GameFilter filter;
  final VoidCallback onChanged;
  final bool showNeverPlayed;

  const FilterPanel({
    super.key,
    required this.filter,
    required this.onChanged,
    this.showNeverPlayed = true,
  });

  @override
  State<FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<FilterPanel> {
  GameFilter get f => widget.filter;

  void _change(VoidCallback fn) {
    setState(fn);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final playersLabelText =
        f.players == null ? 'egal' : playerCountLabel(f.players!);
    final durLabel =
        f.maxDuration >= 240 ? 'egal' : 'bis ${f.maxDuration.round()} Min.';
    final ageLabel = f.youngest == 0 ? 'egal' : '${f.youngest.round()} Jahre';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Filter',
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            TextButton.icon(
              onPressed: f.active ? () => _change(f.reset) : null,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Zurücksetzen'),
            ),
          ],
        ),
        // 0 = egal, 1..12, 13 = mehr als 12
        Text('Spieleranzahl: $playersLabelText'),
        Slider(
          value: (f.players ?? 0).toDouble(),
          min: 0,
          max: 13,
          divisions: 13,
          label: playersLabelText,
          onChanged: (v) => _change(() {
            final n = v.round();
            f.players = n == 0 ? null : n;
          }),
        ),
        Text('Spieldauer: $durLabel'),
        Slider(
          value: f.maxDuration,
          min: 15,
          max: 240,
          divisions: 15,
          onChanged: (v) => _change(() => f.maxDuration = v),
        ),
        // Wie im Spielformular 3–18; ganz links = egal
        Text('Jüngste Person: $ageLabel'),
        Slider(
          value: f.youngest == 0 ? 2 : f.youngest,
          min: 2,
          max: 18,
          divisions: 16,
          label: ageLabel,
          onChanged: (v) => _change(() => f.youngest = v < 3 ? 0 : v),
        ),
        const SizedBox(height: 8),
        const Text('Komplexität (leer = alle)'),
        Wrap(
          spacing: 8,
          children: [
            for (final c in Complexity.values)
              FilterChip(
                avatar: Icon(Icons.circle, size: 12, color: c.color),
                label: Text(c.label),
                showCheckmark: false,
                selected: f.complexities.contains(c),
                onSelected: (on) => _change(
                    () => on ? f.complexities.add(c) : f.complexities.remove(c)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('Tags (leer = alle)'),
        ListenableBuilder(
          listenable: TagStore.instance,
          builder: (context, _) => Wrap(
            spacing: 8,
            children: [
              for (final t in TagStore.instance.tags)
                FilterChip(
                  label: Text(t.name),
                  selected: f.tagIds.contains(t.id),
                  onSelected: (on) => _change(
                      () => on ? f.tagIds.add(t.id) : f.tagIds.remove(t.id)),
                ),
            ],
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Nur Favoriten'),
          value: f.onlyFavs,
          onChanged: (v) => _change(() => f.onlyFavs = v),
        ),
        if (widget.showNeverPlayed)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Nur noch nie gespielte'),
            value: f.onlyNeverPlayed,
            onChanged: (v) => _change(() => f.onlyNeverPlayed = v),
          ),
      ],
    );
  }
}
