import 'package:flutter/material.dart';
import '../db/game_db.dart';
import '../db/tag_store.dart';
import '../models/game.dart';
import '../theme.dart';
import '../widgets/dialogs.dart';

class TagsPage extends StatefulWidget {
  const TagsPage({super.key});
  @override
  State<TagsPage> createState() => _TagsPageState();
}

class _TagsPageState extends State<TagsPage> {
  Map<int, int> _usage = {};

  @override
  void initState() {
    super.initState();
    _loadUsage();
  }

  Future<void> _loadUsage() async {
    final games = await GameDb.instance.all();
    final m = <int, int>{};
    for (final g in games) {
      for (final t in g.tags) {
        m[t] = (m[t] ?? 0) + 1;
      }
    }
    if (mounted) setState(() => _usage = m);
  }

  Future<void> _add() async {
    final name = await promptText(context, title: 'Neues Tag', label: 'Name');
    if (name == null || name.trim().isEmpty) return;
    await TagStore.instance.add(name);
    _loadUsage();
  }

  Future<void> _rename(Tag t) async {
    final name = await promptText(context,
        title: 'Tag umbenennen', initial: t.name, label: 'Name');
    if (name == null || name.trim().isEmpty) return;
    final ok = await TagStore.instance.rename(t.id, name);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dieser Name ist schon vergeben')),
      );
    }
  }

  Future<void> _delete(Tag t) async {
    final n = _usage[t.id] ?? 0;
    final ok = await confirmDialog(
      context,
      title: 'Tag löschen?',
      text: n == 0
          ? '„${t.name}“ wird gelöscht.'
          : '„${t.name}“ wird gelöscht und bei $n ${n == 1 ? 'Spiel' : 'Spielen'} entfernt.',
      ok: 'Löschen',
    );
    if (!ok) return;
    await TagStore.instance.remove(t.id);
    _loadUsage();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tags verwalten'),
        flexibleSpace: const WoodBackground(),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        tooltip: 'Neues Tag',
        child: const Icon(Icons.add),
      ),
      body: ListenableBuilder(
        listenable: TagStore.instance,
        builder: (context, _) {
          final tags = TagStore.instance.tags;
          if (tags.isEmpty) {
            return const Center(child: Text('Noch keine Tags.'));
          }
          return ListView(
            padding: EdgeInsets.only(
                bottom: 96 + MediaQuery.viewPaddingOf(context).bottom),
            children: [
              for (final t in tags)
                ListTile(
                  title: Text(t.name),
                  subtitle: Text(() {
                    final n = _usage[t.id] ?? 0;
                    return n == 1 ? '1 Spiel' : '$n Spiele';
                  }()),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Umbenennen',
                        onPressed: () => _rename(t),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Löschen',
                        onPressed: () => _delete(t),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
