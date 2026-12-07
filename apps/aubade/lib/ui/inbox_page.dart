import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../app_services.dart';
import '../state/app_state.dart';
import 'compose_page.dart';
import 'login_page.dart';
import 'reader_page.dart';
import 'unsubscribe_flow.dart';

String snoozeLabel(SnoozePreset p) => switch (p) {
      SnoozePreset.laterToday => 'Plus tard (3 h)',
      SnoozePreset.tonight => 'Ce soir',
      SnoozePreset.tomorrowMorning => 'Demain matin',
      SnoozePreset.thisWeekend => 'Ce week-end',
      SnoozePreset.nextWeek => 'Semaine prochaine',
    };

class InboxPage extends StatefulWidget {
  const InboxPage({super.key});
  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  AppState get app => AppServices.state;
  List<MailSummary> _all = [];
  bool _loading = true;
  Object? _error;
  bool _searching = false;
  final _q = TextEditingController();
  MailThread? _selected; // utilisé en mise en page large (tablette / Mac)

  @override
  void initState() {
    super.initState();
    app.addListener(_onApp);
    _load();
  }

  @override
  void dispose() {
    app.removeListener(_onApp);
    _q.dispose();
    super.dispose();
  }

  void _onApp() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final m = await AppServices.mail.fetchInbox();
      app.learn(m);
      if (!mounted) return;
      setState(() {
        _all = m;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  List<MailThread> get _threads {
    var msgs = app.decorate(_all);
    if (_q.text.trim().isNotEmpty) {
      msgs = searchMessages(msgs, SearchQuery.parse(_q.text))
          .map((h) => h.message)
          .toList();
    }
    return groupThreads(msgs);
  }

  Future<void> _onMenu(MailThread t, String v) async {
    final ids = t.messages.map((m) => m.id).toList();
    if (v == 'pin') {
      app.setPinned(ids, !t.pinned);
    } else if (v == 'read') {
      for (final m in t.messages.where((m) => !m.isRead)) {
        await AppServices.mail.markRead(m.id);
      }
      await _load();
    } else if (v.startsWith('snooze:')) {
      final p = SnoozePreset.values.byName(v.substring(7));
      app.snooze(ids, p);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Reporté : ${snoozeLabel(p)}')));
    } else if (v == 'unsub') {
      final m = t.messages.firstWhere((m) => m.listUnsubscribe != null);
      await unsubscribeFlow(context, m);
    }
  }

  Future<void> _cleanGray() async {
    final gray = grayMail(_all).where((m) => !m.isRead).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nettoyer les newsletters'),
        content: Text(gray.isEmpty
            ? 'Aucune newsletter non lue.'
            : '${gray.length} message(s) avec lien de désabonnement seront marqués comme lus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          if (gray.isNotEmpty)
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Nettoyer')),
        ],
      ),
    );
    if (ok != true) return;
    for (final m in gray) {
      await AppServices.mail.markRead(m.id);
    }
    await _load();
  }

  void _showSnoozed() {
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => ListView(
        children: [
          const ListTile(title: Text('Messages reportés')),
          if (app.snoozed.isEmpty) const ListTile(title: Text('Aucun message reporté.')),
          for (final e in app.snoozed.entries)
            ListTile(
              title: Text(_all.where((m) => m.id == e.key).map((m) => m.subject).firstOrNull ?? e.key),
              subtitle: Text('Revient le ${e.value.day}/${e.value.month} à ${e.value.hour} h'),
              trailing: TextButton(
                  onPressed: () {
                    app.unsnooze(e.key);
                    Navigator.pop(c);
                  },
                  child: const Text('Rétablir')),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _q,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                    hintText: 'Rechercher (from:, has:attachment, is:unread…)',
                    border: InputBorder.none),
              )
            : const Text('Boîte de réception'),
        actions: [
          IconButton(
              tooltip: 'Rechercher',
              onPressed: () => setState(() {
                    _searching = !_searching;
                    if (!_searching) _q.clear();
                  }),
              icon: Icon(_searching ? Icons.close : Icons.search)),
          IconButton(onPressed: _load, tooltip: 'Actualiser', icon: const Icon(Icons.refresh)),
          PopupMenuButton<String>(
            key: const Key('main-menu'),
            onSelected: (v) async {
              if (v == 'clean') await _cleanGray();
              if (v == 'snoozed') _showSnoozed();
              if (v == 'logout') {
                await AppServices.mail.signOut();
                if (!context.mounted) return;
                Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const LoginPage()));
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'clean', child: Text('Nettoyer les newsletters')),
              PopupMenuItem(
                  value: 'snoozed', child: Text('Reportés (${app.snoozed.length})')),
              const PopupMenuItem(value: 'logout', child: Text('Se déconnecter')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ComposePage())),
        icon: const Icon(Icons.edit),
        label: const Text('Écrire'),
      ),
      body: _body(wide),
    );
  }

  Widget _body(bool wide) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text('Erreur : $_error'));
    final threads = _threads;
    if (threads.isEmpty) {
      return Center(
          child: Text(_q.text.isEmpty ? 'Boîte vide. Inbox zéro !' : 'Aucun résultat.'));
    }
    final list = ListView.separated(
      itemCount: threads.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (c, i) => _ThreadTile(
        thread: threads[i],
        onTap: () {
          if (wide) {
            setState(() => _selected = threads[i]);
          } else {
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => ReaderPage(thread: threads[i])));
          }
        },
        onMenu: (v) => _onMenu(threads[i], v),
      ),
    );
    if (!wide) return list;
    return Row(children: [
      SizedBox(width: 380, child: list),
      const VerticalDivider(width: 1),
      Expanded(
          child: _selected == null
              ? const Center(child: Text('Sélectionnez un message'))
              : ReaderPage(thread: _selected!, embedded: true)),
    ]);
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({required this.thread, required this.onTap, required this.onMenu});
  final MailThread thread;
  final VoidCallback onTap;
  final void Function(String) onMenu;

  @override
  Widget build(BuildContext context) {
    final m = thread.latest;
    final unread = thread.unread > 0;
    final who = (m.from.name?.isNotEmpty ?? false) ? m.from.name! : m.from.email;
    final hasUnsub = thread.messages.any((x) => x.listUnsubscribe != null);
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(child: Text(who.characters.first.toUpperCase())),
      title: Text(who,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w400)),
      subtitle: Text('${m.subject}\n${m.preview}', maxLines: 2, overflow: TextOverflow.ellipsis),
      isThreeLine: true,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (thread.pinned) const Icon(Icons.push_pin, size: 16),
        if (thread.messages.length > 1) Text('${thread.messages.length}'),
        PopupMenuButton<String>(
          onSelected: onMenu,
          itemBuilder: (_) => [
            PopupMenuItem(value: 'pin', child: Text(thread.pinned ? 'Désépingler' : 'Épingler')),
            const PopupMenuItem(value: 'read', child: Text('Marquer comme lu')),
            const PopupMenuDivider(),
            for (final p in SnoozePreset.values)
              PopupMenuItem(value: 'snooze:${p.name}', child: Text('Reporter : ${snoozeLabel(p)}')),
            if (hasUnsub) const PopupMenuItem(value: 'unsub', child: Text('Se désabonner')),
          ],
        ),
      ]),
    );
  }
}
