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

  /// aus -> einschließen -> ausschließen -> aus
  void _cycle<T>(T v, Set<T> inc, Set<T> exc) {
    _change(() {
      if (inc.contains(v)) {
        inc.remove(v);
        exc.add(v);
      } else if (exc.contains(v)) {
        exc.remove(v);
      } else {
        inc.add(v);
      }
    });
  }

  Widget _chip<T>({
    required String label,
    required T value,
    required Set<T> inc,
    required Set<T> exc,
    Widget? avatar,
    bool check = true,
  }) {
    final excluded = exc.contains(value);
    final included = inc.contains(value);
    return FilterChip(
      avatar: excluded
          ? const Icon(Icons.block, size: 16, color: Colors.red)
          : avatar,
      label: Text(
        label,
        style: excluded
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      showCheckmark: check && included,
      selected: included || excluded,
      selectedColor: excluded ? Colors.red.withValues(alpha: 0.22) : null,
      onSelected: (_) => _cycle(value, inc, exc),
    );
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
        Text(
          'Chips: 1× antippen = nur diese, 2× = alle außer diese, 3× = aus.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        const Text('Komplexität (leer = alle)'),
        Wrap(
          spacing: 8,
          children: [
            for (final c in Complexity.values)
              _chip<Complexity>(
                label: c.label,
                value: c,
                inc: f.complexities,
                exc: f.excludedComplexities,
                avatar: Icon(Icons.circle, size: 12, color: c.color),
                check: false,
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
                _chip<int>(
                  label: t.name,
                  value: t.id,
                  inc: f.tagIds,
                  exc: f.excludedTagIds,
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