/// Modèles de réponse : variables {{nom}} remplacées ; inconnues laissées telles quelles.
class MailTemplate {
  const MailTemplate(this.name, this.subject, this.body);
  final String name;
  final String subject;
  final String body;

  String renderBody(Map<String, String> vars) => _render(body, vars);
  String renderSubject(Map<String, String> vars) => _render(subject, vars);

  static String _render(String s, Map<String, String> vars) =>
      s.replaceAllMapped(RegExp(r'\{\{\s*(\w+)\s*\}\}'),
          (m) => vars[m.group(1)] ?? m.group(0)!);
}
