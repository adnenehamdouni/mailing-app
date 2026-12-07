import 'models.dart';

enum RuleField { fromEmail, fromDomain, subject, hasAttachments, unsubscribe }

enum RuleOp { contains, equals, isTrue }

enum RuleAction { markRead, pin, archive, trash, label }

class RuleCondition {
  const RuleCondition(this.field, this.op, [this.value = '']);
  final RuleField field;
  final RuleOp op;
  final String value;

  bool matches(MailSummary m) {
    final v = value.toLowerCase();
    switch (field) {
      case RuleField.fromEmail:
        return _str(m.from.email, v);
      case RuleField.fromDomain:
        return _str(m.from.domain, v);
      case RuleField.subject:
        return _str(m.subject, v);
      case RuleField.hasAttachments:
        return m.hasAttachments;
      case RuleField.unsubscribe:
        return m.listUnsubscribe != null;
    }
  }

  bool _str(String s, String v) {
    final l = s.toLowerCase();
    return op == RuleOp.equals ? l == v : l.contains(v);
  }
}

class Rule {
  const Rule({
    required this.name,
    required this.conditions,
    required this.actions,
    this.matchAll = true,
    this.label,
  });
  final String name;
  final List<RuleCondition> conditions;
  final List<RuleAction> actions;
  final bool matchAll;
  final String? label;

  bool appliesTo(MailSummary m) => conditions.isEmpty
      ? false
      : matchAll
          ? conditions.every((c) => c.matches(m))
          : conditions.any((c) => c.matches(m));
}

class RuleResult {
  RuleResult(this.message, this.actions, this.labels);
  final MailSummary message;
  final Set<RuleAction> actions;
  final Set<String> labels;
}

List<RuleResult> applyRules(List<Rule> rules, List<MailSummary> messages) {
  final out = <RuleResult>[];
  for (final m in messages) {
    final actions = <RuleAction>{};
    final labels = <String>{};
    for (final r in rules) {
      if (r.appliesTo(m)) {
        actions.addAll(r.actions);
        if (r.label != null) labels.add(r.label!);
      }
    }
    if (actions.isNotEmpty) out.add(RuleResult(m, actions, labels));
  }
  return out;
}

/// « Gray mail » : courriels de type newsletter/promo avec lien de désabonnement.
List<MailSummary> grayMail(List<MailSummary> messages) =>
    messages.where((m) => m.listUnsubscribe != null && !m.isPinned).toList();
