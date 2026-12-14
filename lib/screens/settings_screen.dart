import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../main.dart'
    show ImportMode, askImportMode, showMessage, weekdayLabel;
import '../models.dart';
import '../services/backup_service.dart';
import '../services/reminder_service.dart';
import '../services/sync_result.dart';
import '../services/sync_service.dart';
import '../store.dart';
import '../theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;
  SyncService? _sync;

  AppStore get store => widget.store;

  @override
  void dispose() {
    _sync?.stop();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _exportFile() async {
    await _run(() async {
      final TransferResult result =
          await BackupService.exportFile(store.exportData());
      if (mounted) {
        showMessage(context, result.message ?? 'Export terminé.');
      }
    });
  }

  Future<void> _importIncoming(AppData incoming) async {
    final ImportMode? mode = await askImportMode(context);
    if (mode == null || !mounted) {
      return;
    }
    final ImportOutcome outcome = store.importData(
      incoming,
      merge: mode == ImportMode.merge,
    );
    if (mounted) {
      showMessage(context, outcome.message);
    }
  }

  Future<void> _importFile() async {
    await _run(() async {
      final AppData? data = await BackupService.pickImportFile();
      if (!mounted) {
        return;
      }
      if (data == null) {
        showMessage(context, 'Aucune donnée valide dans ce fichier.');
        return;
      }
      await _importIncoming(data);
    });
  }

  Future<void> _copyText() async {
    final String text = BackupService.encodeText(store.data);
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      showMessage(
        context,
        'Plan et liste copiés. Colle-les dans un message ou un e-mail.',
      );
    }
  }

  Future<void> _pasteText() async {
    final ClipboardData? clipboard =
        await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) {
      return;
    }
    final String? text = clipboard?.text;
    if (text == null || text.trim().isEmpty) {
      showMessage(context, 'Le presse-papiers est vide.');
      return;
    }
    final AppData? data = BackupService.decodeText(text);
    if (data == null) {
      showMessage(context, 'Ce texte ne contient pas de plan valide.');
      return;
    }
    await _importIncoming(data);
  }

  Future<void> _showQr() async {
    final String payload = BackupService.qrPayload(store.data, store.weekStart);
    if (payload.length > 2600) {
      showMessage(
        context,
        'La liste est trop longue pour un QR code. Utilise « Copier en texte ».',
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Liste de courses',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  color: Colors.white,
                  child: QrImageView(
                    data: payload,
                    version: QrVersions.auto,
                    size: 280,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Colors.black,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Colors.black,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Scanne ce QR code avec l\'autre appareil pour lire la liste.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Fermer'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _startSync() async {
    await _run(() async {
      try {
        final SyncService service = await SyncService.start(
          store: store,
          onSynced: (ImportOutcome outcome) {
            if (!mounted) {
              return;
            }
            setState(() {});
            showMessage(
              context,
              'Synchronisation reçue : ${outcome.dishCount} plats et '
              '${outcome.mealCount} repas.',
            );
          },
        );
        if (!mounted) {
          await service.stop();
          return;
        }
        setState(() => _sync = service);
        if (service.urls.isEmpty) {
          showMessage(context, 'Aucune adresse réseau trouvée. Vérifie le Wi-Fi.');
        }
      } catch (error) {
        if (mounted) {
          showMessage(context, 'Réception impossible : $error');
        }
      }
    });
  }

  Future<void> _stopSync() async {
    final SyncService? service = _sync;
    setState(() => _sync = null);
    await service?.stop();
    if (mounted) {
      showMessage(context, 'Réception arrêtée.');
    }
  }

  Future<void> _sendToOther() async {
    final SyncTarget? target = await showDialog<SyncTarget>(
      context: context,
      builder: (BuildContext context) => const _SendDialog(),
    );
    if (target == null || !mounted) {
      return;
    }
    await _run(() async {
      final SyncSendResult result = await SyncService.send(
        data: store.exportData(),
        address: target.address,
        code: target.code,
      );
      if (!mounted) {
        return;
      }
      if (!result.isOk) {
        showMessage(context, result.message ?? 'Échec de la synchronisation.');
        return;
      }
      final ImportOutcome outcome =
          store.importData(result.data!, merge: true);
      showMessage(
        context,
        'Synchronisation terminée : ${outcome.dishCount} plats et '
        '${outcome.mealCount} repas.',
      );
    });
  }

  Future<void> _toggleReminder(bool value) async {
    await _run(() => store.setReminderEnabled(value));
    if (!mounted || !value) {
      return;
    }
    final ReminderStatus status = store.reminderStatus;
    if (status.state == ReminderState.scheduled) {
      showMessage(
        context,
        'Rappel programmé le ${weekdayLabel(store.data.settings.reminderDay)} '
        'à ${_timeLabel(store.data.settings.reminderHour, store.data.settings.reminderMinute)}.',
      );
    } else if (status.message != null) {
      showMessage(context, status.message!);
    }
  }

  static String _timeLabel(int hour, int minute) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(hour)}:${two(minute)}';
  }

  Future<void> _pickTime() async {
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: store.data.settings.reminderHour,
        minute: store.data.settings.reminderMinute,
      ),
      helpText: 'Heure du rappel',
      cancelText: 'Annuler',
      confirmText: 'Choisir',
    );
    if (time != null) {
      await store.setReminderTime(time.hour, time.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppSettings settings = store.data.settings;
    return Stack(
      children: <Widget>[
        ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _Section(
              title: 'Portions de la maison',
              icon: Icons.people_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      IconButton.filledTonal(
                        onPressed: settings.servings > 1
                            ? () => store.setServings(settings.servings - 1)
                            : null,
                        icon: const Icon(Icons.remove),
                        tooltip: 'Moins',
                      ),
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            Text(
                              '${settings.servings} portions',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Les quantités des recettes sont adaptées.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: settings.servings < 10
                            ? () => store.setServings(settings.servings + 1)
                            : null,
                        icon: const Icon(Icons.add),
                        tooltip: 'Plus',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'Ordre des rayons',
              icon: Icons.reorder,
              child: ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: settings.aisleOrder.length,
                onReorderItem: (int oldIndex, int newIndex) {
                  final List<Aisle> order =
                      List<Aisle>.of(settings.aisleOrder);
                  final Aisle moved = order.removeAt(oldIndex);
                  order.insert(newIndex, moved);
                  store.setAisleOrder(order);
                },
                itemBuilder: (BuildContext context, int index) {
                  final Aisle aisle = settings.aisleOrder[index];
                  final AisleStyle style = aisleStyle(aisle);
                  return ListTile(
                    key: ValueKey<Aisle>(aisle),
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: style.color.withValues(alpha: 0.18),
                      child: Icon(style.icon, size: 18, color: style.color),
                    ),
                    title: Text(aisle.label),
                    trailing: ReorderableDragStartListener(
                      index: index,
                      child: const Icon(Icons.drag_handle),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'Rappel des courses',
              icon: Icons.notifications_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Activer le rappel'),
                    subtitle: const Text(
                      'Une notification locale, sans internet.',
                    ),
                    value: settings.reminderEnabled,
                    onChanged: _toggleReminder,
                  ),
                  if (settings.reminderEnabled) ...<Widget>[
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: settings.reminderDay,
                      decoration: const InputDecoration(labelText: 'Jour'),
                      items: List<int>.generate(7, (int index) => index + 1)
                          .map((int day) => DropdownMenuItem<int>(
                                value: day,
                                child: Text(weekdayLabel(day)),
                              ))
                          .toList(),
                      onChanged: (int? value) {
                        if (value != null) {
                          store.setReminderDay(value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickTime,
                            icon: const Icon(Icons.schedule, size: 18),
                            label: Text(
                              'Heure : ${_timeLabel(settings.reminderHour, settings.reminderMinute)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _ReminderBanner(store: store),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'Transférer les données',
              icon: Icons.swap_horiz,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Cette application ne se synchronise pas toute seule. '
                      'Exporte pour transférer tes données.',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _exportFile,
                        icon: const Icon(Icons.save_alt, size: 18),
                        label: const Text('Exporter un fichier'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _importFile,
                        icon: const Icon(Icons.file_open_outlined, size: 18),
                        label: const Text('Importer un fichier'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _copyText,
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('Copier en texte'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _pasteText,
                        icon: const Icon(Icons.content_paste, size: 18),
                        label: const Text('Coller du texte'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _showQr,
                        icon: const Icon(Icons.qr_code_2, size: 18),
                        label: const Text('Afficher un QR code'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'Synchroniser deux appareils',
              icon: Icons.sync,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Les deux appareils doivent être sur le même Wi-Fi. Les '
                    'données passent directement de l\'un à l\'autre, sans '
                    'internet et sans compte. Elles sont chiffrées avec le '
                    'code : un autre appareil du Wi-Fi ne peut pas les lire.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (!SyncService.supported)
                    const Text(
                      'La synchronisation marche dans l\'application '
                      'installée (Android, iOS, Windows, macOS, Linux). Dans le '
                      'navigateur, utilise un fichier ou le texte.',
                      style: TextStyle(fontSize: 13),
                    )
                  else if (_sync == null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        FilledButton.tonalIcon(
                          onPressed: _busy ? null : _startSync,
                          icon: const Icon(Icons.wifi_tethering, size: 18),
                          label: const Text('Recevoir sur cet appareil'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _sendToOther,
                          icon: const Icon(Icons.send, size: 18),
                          label: const Text('Envoyer vers un autre appareil'),
                        ),
                      ],
                    )
                  else ...<Widget>[
                    _SyncAddress(sync: _sync!),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _stopSync,
                      icon: const Icon(Icons.stop_circle_outlined, size: 18),
                      label: const Text('Arrêter la réception'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'Apparence',
              icon: Icons.contrast,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mode sombre'),
                value: settings.darkMode,
                onChanged: (bool value) => store.setDarkMode(value),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.lock_outline, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Aucun compte, aucune publicité, aucune donnée envoyée '
                        'à l\'extérieur. Tout reste sur cet appareil.',
                        style: TextStyle(
                          fontSize: 12,
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
        if (_busy)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x33000000),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _ReminderBanner extends StatelessWidget {
  const _ReminderBanner({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final ReminderStatus status = store.reminderStatus;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool problem = status.state == ReminderState.blocked ||
        status.state == ReminderState.unsupported ||
        status.state == ReminderState.error;

    final String message;
    switch (status.state) {
      case ReminderState.scheduled:
        message = 'Rappel programmé. Les notifications fonctionnent hors ligne.';
      case ReminderState.disabled:
        message = 'Le rappel est désactivé.';
      case ReminderState.blocked:
        message = status.message ??
            'Les notifications sont bloquées. Autorise-les dans les réglages '
                'du système.';
      case ReminderState.unsupported:
        message = status.message ??
            'Les rappels ne sont pas disponibles sur ce système.';
      case ReminderState.error:
        message = status.message ??
            'Le rappel n\'a pas pu être programmé sur ce système.';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: problem
            ? scheme.errorContainer.withValues(alpha: 0.6)
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            message,
            style: const TextStyle(fontSize: 13),
          ),
          if (status.isBlocked && ReminderService.canOpenSettings) ...<Widget>[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => store.openNotificationSettings(),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Ouvrir les réglages'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Adresse et code à taper sur l'autre appareil.
class _SyncAddress extends StatelessWidget {
  const _SyncAddress({required this.sync});

  final SyncService sync;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Adresse à taper sur l\'autre appareil',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          if (sync.urls.isEmpty)
            const Text(
              'Aucune adresse réseau. Vérifie le Wi-Fi.',
              style: TextStyle(fontWeight: FontWeight.w600),
            )
          else
            for (String url in sync.urls)
              SelectableText(
                url,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
          const SizedBox(height: 10),
          Text(
            'Code',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          SelectableText(
            sync.code,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: 6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Le code sert de clé de chiffrement : il n\'est jamais envoyé sur '
            'le réseau. Sur l\'autre appareil : Réglages, Synchroniser deux '
            'appareils, Envoyer vers un autre appareil.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Adresse et code saisis pour envoyer les données.
class SyncTarget {
  const SyncTarget(this.address, this.code);

  final String address;
  final String code;
}

class _SendDialog extends StatefulWidget {
  const _SendDialog();

  @override
  State<_SendDialog> createState() => _SendDialogState();
}

class _SendDialogState extends State<_SendDialog> {
  final TextEditingController _address = TextEditingController();
  final TextEditingController _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (_address.text.trim().isEmpty) {
      setState(() => _error = 'Tape l\'adresse affichée sur l\'autre appareil.');
      return;
    }
    if (_code.text.trim().length < 4) {
      setState(() => _error = 'Tape le code affiché sur l\'autre appareil.');
      return;
    }
    Navigator.of(context)
        .pop(SyncTarget(_address.text.trim(), _code.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Envoyer vers un autre appareil'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Sur l\'autre appareil, ouvre Réglages, puis Synchroniser deux '
            'appareils, puis Recevoir sur cet appareil.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _address,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Adresse',
              hintText: '192.168.1.12:8737',
              prefixIcon: Icon(Icons.lan_outlined),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Code',
              hintText: '123456',
              prefixIcon: Icon(Icons.pin_outlined),
            ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Envoyer'),
        ),
      ],
    );
  }
}
