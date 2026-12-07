import 'models.dart';
import 'phishing.dart';

class AttachmentRef {
  const AttachmentRef(this.messageId, this.name, this.date, this.from);
  final String messageId;
  final String name;
  final DateTime date;
  final MailAddress from;

  String get extension {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }
}

const _dangerous = {
  'exe', 'scr', 'bat', 'cmd', 'com', 'pif', 'js', 'jse', 'vbs', 'vbe', 'wsf',
  'ps1', 'msi', 'jar', 'lnk', 'hta', 'dmg', 'pkg', 'apk', 'iso', 'img',
  'docm', 'xlsm', 'pptm', 'reg', 'sh'
};
const _decoys = {'pdf', 'doc', 'docx', 'xls', 'xlsx', 'jpg', 'jpeg', 'png', 'txt', 'zip'};

/// Avertit sur les pièces jointes à risque (rançongiciels, double extension…).
RiskFinding? checkAttachment(String name) {
  final parts = name.toLowerCase().split('.');
  if (parts.length < 2) return null;
  final ext = parts.last;
  if (parts.length >= 3 && _decoys.contains(parts[parts.length - 2]) && _dangerous.contains(ext)) {
    return RiskFinding(RiskLevel.high, 'double-extension',
        '« $name » se fait passer pour un document mais est exécutable (.$ext).');
  }
  if (_dangerous.contains(ext)) {
    return RiskFinding(RiskLevel.high, 'dangerous-attachment',
        'Les fichiers .$ext peuvent exécuter du code. N\'ouvrez-les que si vous les attendiez.');
  }
  if (ext == 'zip' || ext == 'rar' || ext == '7z') {
    return const RiskFinding(RiskLevel.low, 'archive',
        "Archive : vérifiez l'expéditeur avant de l'ouvrir.");
  }
  return null;
}

/// Navigateur de pièces jointes : liste à plat, filtrable, du plus récent au plus ancien.
List<AttachmentRef> browseAttachments(List<MailSummary> messages,
    {String? extension, String? query}) {
  final out = <AttachmentRef>[];
  for (final m in messages) {
    for (final n in m.attachmentNames) {
      out.add(AttachmentRef(m.id, n, m.date, m.from));
    }
  }
  final q = query?.toLowerCase();
  final ext = extension?.toLowerCase().replaceAll('.', '');
  return out
      .where((a) =>
          (ext == null || a.extension == ext) &&
          (q == null || a.name.toLowerCase().contains(q) || a.from.email.toLowerCase().contains(q)))
      .toList()
    ..sort((a, b) => b.date.compareTo(a.date));
}
