/// Modèles de base, indépendants de toute bibliothèque réseau.
class MailAddress {
  const MailAddress(this.email, {this.name});
  final String email;
  final String? name;

  String get domain {
    final i = email.lastIndexOf('@');
    return i < 0 ? '' : email.substring(i + 1).toLowerCase();
  }

  @override
  String toString() => name == null || name!.isEmpty ? email : '$name <$email>';
}

class MailSummary {
  const MailSummary({
    required this.id,
    required this.from,
    required this.subject,
    required this.date,
    this.preview = '',
    this.isRead = false,
    this.isPinned = false,
    this.hasAttachments = false,
    this.messageId,
    this.inReplyTo,
    this.references = const [],
    this.listUnsubscribe,
    this.listUnsubscribePost,
    this.accountId = '',
    this.attachmentNames = const [],
  });

  final String id;
  final MailAddress from;
  final String subject;
  final DateTime date;
  final String preview;
  final bool isRead;
  final bool isPinned;
  final bool hasAttachments;
  final String? messageId;
  final String? inReplyTo;
  final List<String> references;
  final String? listUnsubscribe;
  final String? listUnsubscribePost;
  final String accountId;
  final List<String> attachmentNames;

  MailSummary copyWith({bool? isRead, bool? isPinned}) => MailSummary(
        id: id,
        from: from,
        subject: subject,
        date: date,
        preview: preview,
        isRead: isRead ?? this.isRead,
        isPinned: isPinned ?? this.isPinned,
        hasAttachments: hasAttachments,
        messageId: messageId,
        inReplyTo: inReplyTo,
        references: references,
        listUnsubscribe: listUnsubscribe,
        listUnsubscribePost: listUnsubscribePost,
        accountId: accountId,
        attachmentNames: attachmentNames,
      );
}

/// Fournisseur de messagerie (configuration IMAP/SMTP).
class MailAccount {
  const MailAccount({
    required this.email,
    required this.imapHost,
    this.imapPort = 993,
    required this.smtpHost,
    this.smtpPort = 465,
    this.displayName = '',
  });
  final String email;
  final String displayName;
  final String imapHost;
  final int imapPort;
  final String smtpHost;
  final int smtpPort;

  /// Réglages connus pour les principaux fournisseurs. Retourne null si inconnu.
  static MailAccount? guess(String email, {String displayName = ''}) {
    final d = email.contains('@') ? email.split('@').last.toLowerCase() : '';
    const table = {
      'gmail.com': ['imap.gmail.com', 'smtp.gmail.com'],
      'googlemail.com': ['imap.gmail.com', 'smtp.gmail.com'],
      'outlook.com': ['outlook.office365.com', 'smtp-mail.outlook.com'],
      'hotmail.com': ['outlook.office365.com', 'smtp-mail.outlook.com'],
      'icloud.com': ['imap.mail.me.com', 'smtp.mail.me.com'],
      'yahoo.com': ['imap.mail.yahoo.com', 'smtp.mail.yahoo.com'],
      'free.fr': ['imap.free.fr', 'smtp.free.fr'],
      'orange.fr': ['imap.orange.fr', 'smtp.orange.fr'],
      'laposte.net': ['imap.laposte.net', 'smtp.laposte.net'],
    };
    final v = table[d];
    if (v == null) return null;
    return MailAccount(
        email: email, displayName: displayName, imapHost: v[0], smtpHost: v[1]);
  }
}
