import 'models.dart';
import 'threading.dart';

/// Boîte unifiée : fusionne les messages de plusieurs comptes en marquant l'origine,
/// puis regroupe en fils **par compte** (un fil ne traverse jamais deux comptes).
List<MailThread> unifiedInbox(Map<String, List<MailSummary>> byAccount) {
  final threads = <MailThread>[];
  byAccount.forEach((account, msgs) {
    final tagged = msgs
        .map((m) => MailSummary(
              id: '$account/${m.id}',
              from: m.from,
              subject: m.subject,
              date: m.date,
              preview: m.preview,
              isRead: m.isRead,
              isPinned: m.isPinned,
              hasAttachments: m.hasAttachments,
              messageId: m.messageId,
              inReplyTo: m.inReplyTo,
              references: m.references,
              listUnsubscribe: m.listUnsubscribe,
              listUnsubscribePost: m.listUnsubscribePost,
              accountId: account,
              attachmentNames: m.attachmentNames,
            ))
        .toList();
    threads.addAll(groupThreads(tagged));
  });
  threads.sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    return b.latest.date.compareTo(a.latest.date);
  });
  return threads;
}
