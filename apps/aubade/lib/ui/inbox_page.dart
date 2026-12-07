import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';

import '../data/mail_service.dart';
import 'compose_page.dart';
import 'login_page.dart';
import 'reader_page.dart';

class InboxPage extends StatefulWidget {
  const InboxPage({super.key});
  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  late Future<List<MailThread>> _future = _load();
  final Set<String> _pinned = {};
  MailThread? _selected; // utilisé en mise en page large (tablette / Mac)

  Future<List<MailThread>> _load() async {
    final msgs = await MailService.instance.fetchInbox();
    return groupThreads(msgs
        .map((m) => _pinned.contains(m.id) ? m.copyWith(isPinned: true) : m)
        .toList());
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return Scaffold(
      appBar: AppBar(title: const Text('Boîte de réception'), actions: [
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        IconButton(
            tooltip: 'Se déconnecter',
            onPressed: () async {
              await MailService.instance.signOut();
              if (!context.mounted) return;
              Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const LoginPage()));
            },
            icon: const Icon(Icons.logout)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ComposePage())),
        icon: const Icon(Icons.edit),
        label: const Text('Écrire'),
      ),
      body: FutureBuilder<List<MailThread>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) return Center(child: Text('Erreur : ${s.error}'));
          final threads = s.data!;
          if (threads.isEmpty) return const Center(child: Text('Boîte vide. Inbox zéro !'));
          final list = ListView.separated(
            itemCount: threads.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (c, i) => _ThreadTile(
              thread: threads[i],
              onTap: () {
                if (wide) {
                  setState(() => _selected = threads[i]);
                } else {
                  Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ReaderPage(thread: threads[i])));
                }
              },
              onPin: () => setState(() {
                final id = threads[i].latest.id;
                _pinned.contains(id) ? _pinned.remove(id) : _pinned.add(id);
                _future = _load();
              }),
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
        },
      ),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({required this.thread, required this.onTap, required this.onPin});
  final MailThread thread;
  final VoidCallback onTap, onPin;

  @override
  Widget build(BuildContext context) {
    final m = thread.latest;
    final unread = thread.unread > 0;
    final who = (m.from.name?.isNotEmpty ?? false) ? m.from.name! : m.from.email;
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(child: Text(who.characters.first.toUpperCase())),
      title: Text(who,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w400)),
      subtitle: Text('${m.subject}\n${m.preview}', maxLines: 2, overflow: TextOverflow.ellipsis),
      isThreeLine: true,
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (thread.messages.length > 1) Text('${thread.messages.length}'),
        IconButton(
            iconSize: 18,
            onPressed: onPin,
            icon: Icon(thread.pinned ? Icons.push_pin : Icons.push_pin_outlined)),
      ]),
    );
  }
}
