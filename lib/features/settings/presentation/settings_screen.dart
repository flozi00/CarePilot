import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/application/carepilot_controller.dart';
import '../../../core/widgets/async_snapshot_view.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Einstellungen')),
    body: AsyncSnapshotView(
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _Section(
            title: 'Datenschutz',
            children: [
              const ListTile(
                leading: Icon(Icons.cloud_off),
                title: Text('Kein CarePilot-Backend'),
                subtitle: Text(
                  'Keine Konten, Werbung, Telemetrie oder automatische Cloud-Sicherung.',
                ),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.qr_code),
                title: const Text('Open Food Facts erlauben'),
                subtitle: const Text(
                  'Nur der gescannte GTIN-Barcode wird pro Anfrage übertragen.',
                ),
                value: snapshot.openFoodFactsEnabled,
                onChanged: (value) => ref
                    .read(carePilotControllerProvider.notifier)
                    .setOpenFoodFactsEnabled(value),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Lokale Erinnerungen',
            children: [
              ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Benachrichtigungen erlauben'),
                subtitle: const Text(
                  'Erinnerungen enthalten standardmäßig keine Medikamentennamen.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _requestNotifications(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Portables, verschlüsseltes Backup',
            children: [
              ListTile(
                leading: const Icon(Icons.lock_clock_outlined),
                title: const Text('Backup exportieren'),
                subtitle: const Text(
                  'Argon2id und AES-256-GCM; Zielort wird von dir gewählt.',
                ),
                onTap: () => _export(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.settings_backup_restore),
                title: const Text('Backup importieren'),
                subtitle: const Text(
                  'Import wird nur nach erfolgreicher Entschlüsselung ausgeführt.',
                ),
                onTap: () => _import(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: 'Datenkontrolle',
            children: [
              ListTile(
                leading: Icon(
                  Icons.delete_forever,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Alle lokalen Daten löschen'),
                subtitle: const Text(
                  'Der Geräteschlüssel wird zuerst vernichtet. Dies kann nicht rückgängig gemacht werden.',
                ),
                onTap: () => _deleteAll(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text('CarePilot 0.1.0 · lokale Entwicklungsversion'),
          ),
        ],
      ),
    ),
  );

  Future<void> _requestNotifications(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final granted = await ref
        .read(carePilotControllerProvider.notifier)
        .requestReminderPermission();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            granted
                ? 'Benachrichtigungen erlaubt.'
                : 'Benachrichtigungen nicht erlaubt. Einnahmepläne funktionieren weiterhin lokal.',
          ),
        ),
      );
    }
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final passphrase = await _askPassphrase(context, confirm: true);
    if (passphrase == null || !context.mounted) return;
    try {
      final bytes = await ref.read(backupServiceProvider).export(passphrase);
      final directory = await getTemporaryDirectory();
      final file = File(
        path.join(
          directory.path,
          'carepilot-${DateTime.now().millisecondsSinceEpoch}.carepilot-backup',
        ),
      );
      await file.writeAsBytes(bytes, flush: true);
      if (!context.mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          title: 'Verschlüsseltes CarePilot-Backup',
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } on Object catch (error) {
      if (context.mounted) _showError(context, error);
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'CarePilot Backup', extensions: ['carepilot-backup']),
      ],
    );
    if (file == null || !context.mounted) return;
    final passphrase = await _askPassphrase(context);
    if (passphrase == null || !context.mounted) return;
    try {
      await ref
          .read(backupServiceProvider)
          .import(await file.readAsBytes(), passphrase);
      await ref.read(carePilotControllerProvider.notifier).refresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup erfolgreich importiert.')),
        );
      }
    } on Object catch (error) {
      if (context.mounted) _showError(context, error);
    }
  }

  Future<void> _deleteAll(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Alle lokalen Daten löschen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Dieser Vorgang vernichtet den lokalen Schlüssel und alle CarePilot-Daten. Tippe LÖSCHEN zur Bestätigung.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(labelText: 'Bestätigung'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, controller.text == 'LÖSCHEN'),
            child: const Text('Endgültig löschen'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (confirmed == true) {
      await ref.read(carePilotControllerProvider.notifier).resetAllData();
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  Future<String?> _askPassphrase(
    BuildContext context, {
    bool confirm = false,
  }) async {
    final first = TextEditingController();
    final second = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          confirm ? 'Backup-Passphrase festlegen' : 'Backup-Passphrase',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: first,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mindestens 12 Zeichen',
              ),
            ),
            if (confirm) ...[
              const SizedBox(height: 12),
              TextField(
                controller: second,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Wiederholen'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () {
              if (first.text.length >= 12 &&
                  (!confirm || first.text == second.text)) {
                Navigator.pop(context, first.text);
              }
            },
            child: const Text('Weiter'),
          ),
        ],
      ),
    );
    first.dispose();
    second.dispose();
    return result;
  }

  void _showError(BuildContext context, Object error) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Vorgang fehlgeschlagen: $error')));
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      Card(child: Column(children: children)),
    ],
  );
}
