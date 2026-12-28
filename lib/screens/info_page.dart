import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';

/// Hier deine Datenschutz-URL eintragen
const privacyUrl = 'https://DEINE-DATENSCHUTZ-URL';

/// Dezenter grauer Versionstext (leicht dunkler als der Hintergrund)
class VersionText extends StatelessWidget {
  const VersionText({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snap) {
        final i = snap.data;
        return Text(
          i == null ? '' : 'Version ${i.version} (${i.buildNumber})',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
          ),
        );
      },
    );
  }
}

class InfoPage extends StatelessWidget {
  const InfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Info'),
        flexibleSpace: const WoodBackground(),
      ),
      body: ListView(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
        children: [
          const ListTile(
            leading: Icon(Icons.casino),
            title: Text('Spieleschrank'),
            subtitle: Text(
                'Alle Daten (Spiele und Fotos) bleiben auf deinem Gerät. Es werden keine Daten übertragen.'),
          ),
          const ListTile(
            leading: Icon(Icons.tag),
            title: Text('Version'),
            trailing: VersionText(),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Datenschutzerklärung'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => launchUrl(Uri.parse(privacyUrl),
                mode: LaunchMode.externalApplication),
          ),
        ],
      ),
    );
  }
}
