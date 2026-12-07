import 'dart:async';
import 'dart:convert';

import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/foundation.dart';

import '../data/backend.dart';
import '../data/kv.dart';

/// État de l'application : épingles, reports, contacts, file d'envoi.
/// Épingles et reports sont conservés entre deux lancements.
class AppState extends ChangeNotifier {
  AppState({
    required this.kv,
    required this.backend,
    this.autoTick = true,
    DateTime Function()? clock,
  }) : now = clock ?? DateTime.now;

  final KeyValueStore kv;
  final MailBackend backend;
  final bool autoTick;
  final DateTime Function() now;

  final Set<String> pinned = {};
  final Map<String, DateTime> snoozed = {};
  final ContactBook contacts = ContactBook();
  final Outbox outbox = Outbox();
  AutoCopyPolicy autoCopy = const AutoCopyPolicy();
  String? lastError;

  final Set<String> _learned = {};
  Timer? _ticker;
  bool _busy = false;
  int _seq = 0;

  Future<void> load() async {
    final p = await kv.read('pinned');
    if (p != null) pinned.addAll((jsonDecode(p) as List).cast<String>());
    final s = await kv.read('snoozed');
    if (s != null) {
      (jsonDecode(s) as Map<String, dynamic>)
          .forEach((k, v) => snoozed[k] = DateTime.parse(v as String));
    }
  }

  Future<void> _save() async {
    await kv.write('pinned', jsonEncode(pinned.toList()));
    await kv.write(
        'snoozed', jsonEncode(snoozed.map((k, v) => MapEntry(k, v.toIso8601String()))));
  }

  // --- Épingles
  bool isPinned(String id) => pinned.contains(id);

  void setPinned(Iterable<String> ids, bool value) {
    value ? pinned.addAll(ids) : pinned.removeAll(ids);
    notifyListeners();
    _save();
  }

  // --- Reports
  bool isSnoozed(String id) => snoozed[id]?.isAfter(now()) ?? false;

  void snooze(Iterable<String> ids, SnoozePreset p) {
    final until = snoozeUntil(p, now());
    for (final id in ids) {
      snoozed[id] = until;
    }
    notifyListeners();
    _save();
  }

  void unsnooze(String id) {
    snoozed.remove(id);
    notifyListeners();
    _save();
  }

  /// Retire les messages reportés et applique les épingles.
  List<MailSummary> decorate(List<MailSummary> msgs) => msgs
      .where((m) => !isSnoozed(m.id))
      .map((m) => pinned.contains(m.id) ? m.copyWith(isPinned: true) : m)
      .toList();

  // --- Contacts
  void learn(List<MailSummary> msgs) {
    for (final m in msgs) {
      if (_learned.add(m.id)) contacts.learnReceived(m);
    }
  }

  // --- Envoi (différé avec annulation, ou programmé)
  String queueSend({
    required List<String> to,
    List<String> cc = const [],
    List<String> bcc = const [],
    required String subject,
    required String body,
    DateTime? at,
  }) {
    final id = 'o${_seq++}';
    outbox.enqueue(OutboxItem(
      id: id,
      to: to,
      cc: cc,
      bcc: bcc,
      subject: subject,
      body: body,
      sendAt: at ?? now().add(defaultUndoSendDelay),
    ));
    _ensureTicker();
    notifyListeners();
    return id;
  }

  bool cancelSend(String id) {
    final ok = outbox.cancel(id, now());
    notifyListeners();
    return ok;
  }

  int get queuedCount =>
      outbox.all.where((i) => i.state == OutboxState.queued).length;

  Future<void> tick() async {
    if (_busy) return;
    _busy = true;
    try {
      for (final i in outbox.due(now())) {
        try {
          await backend.send(
              to: i.to, cc: i.cc, bcc: i.bcc, subject: i.subject, text: i.body);
          outbox.markSent(i.id);
          for (final r in i.to) {
            contacts.learnSent(r, now());
          }
        } catch (e) {
          outbox.markFailed(i.id);
          lastError = "Échec de l'envoi : $e";
        }
      }
    } finally {
      _busy = false;
    }
    if (queuedCount == 0) {
      _ticker?.cancel();
      _ticker = null;
    }
    notifyListeners();
  }

  void _ensureTicker() {
    if (!autoTick || _ticker != null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
