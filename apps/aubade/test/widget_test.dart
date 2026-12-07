import 'package:aubade/app_services.dart';
import 'package:aubade/data/backend.dart';
import 'package:aubade/data/kv.dart';
import 'package:aubade/state/app_state.dart';
import 'package:aubade/theme.dart';
import 'package:aubade/ui/compose_page.dart';
import 'package:aubade/ui/inbox_page.dart';
import 'package:aubade_core/aubade_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeBackend implements MailBackend {
  final read = <String>[];
  final unsubscribed = <String>[];
  final sent = <String>[];
  @override
  MailAccount? get account => null;
  @override
  Future<bool> restore() async => true;
  @override
  Future<void> saveAccount(MailAccount a, String password) async {}
  @override
  Future<void> signOut() async {}
  @override
  Future<List<MailSummary>> fetchInbox({int count = 40}) async => [
        MailSummary(id: '1', from: const MailAddress('lea@x.fr', name: 'Léa Martin'), subject: 'Projet', date: DateTime(2026, 12, 7, 9), messageId: '<1>', preview: 'Bonjour'),
        MailSummary(id: '2', from: const MailAddress('lea@x.fr', name: 'Léa Martin'), subject: 'Re: Projet', date: DateTime(2026, 12, 7, 10), messageId: '<2>', inReplyTo: '<1>', preview: 'Merci'),
        MailSummary(id: '3', from: const MailAddress('news@promo.fr', name: 'Newsletter Tech'), subject: 'Les outils de la semaine', date: DateTime(2026, 12, 6), listUnsubscribe: '<https://promo.fr/u?id=1>', listUnsubscribePost: 'List-Unsubscribe=One-Click', preview: 'dix outils'),
        MailSummary(id: '4', from: const MailAddress('compta@y.fr', name: 'Compta'), subject: 'Facture', date: DateTime(2026, 12, 5), hasAttachments: true, attachmentNames: const ['facture.pdf.exe'], preview: 'ci-joint'),
      ];
  @override
  (String, String?) body(String id) => ('Contenu du message $id', null);
  @override
  Future<void> markRead(String id) async => read.add(id);
  @override
  Future<void> send({required List<String> to, List<String> cc = const [], List<String> bcc = const [], required String subject, required String text}) async =>
      sent.add('${to.join(",")}|$subject');
  @override
  Future<void> unsubscribeOneClick(String url) async => unsubscribed.add(url);
}

late FakeBackend fake;

Widget app(Widget home) => MaterialApp(theme: aubadeTheme(Brightness.light), home: home);

void setUpApp() {
  fake = FakeBackend();
  AppServices.mail = fake;
  AppServices.state = AppState(
    kv: MemoryKv(),
    backend: fake,
    autoTick: false,
    clock: () => DateTime(2026, 12, 7, 12),
  );
}

Future<void> openMenu(WidgetTester t, String subject) async {
  final tile = find.ancestor(of: find.textContaining(subject), matching: find.byType(ListTile)).first;
  await t.tap(find.descendant(of: tile, matching: find.byType(PopupMenuButton<String>)));
  await t.pumpAndSettle();
}

void main() {
  setUp(setUpApp);

  testWidgets('le thème Aubade se construit en clair et en sombre', (t) async {
    for (final b in Brightness.values) {
      await t.pumpWidget(MaterialApp(theme: aubadeTheme(b), home: const Scaffold()));
      expect(find.byType(Scaffold), findsOneWidget);
    }
  });

  testWidgets('la boîte regroupe les conversations', (t) async {
    await t.pumpWidget(app(const InboxPage()));
    await t.pumpAndSettle();
    expect(find.text('Léa Martin'), findsOneWidget); // 2 messages = 1 fil
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Newsletter Tech'), findsOneWidget);
  });

  testWidgets('la recherche filtre les fils', (t) async {
    await t.pumpWidget(app(const InboxPage()));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Rechercher'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'has:attachment');
    await t.pumpAndSettle();
    expect(find.text('Compta'), findsOneWidget);
    expect(find.text('Newsletter Tech'), findsNothing);
  });

  testWidgets('épingler un fil le conserve dans l\'état', (t) async {
    await t.pumpWidget(app(const InboxPage()));
    await t.pumpAndSettle();
    await openMenu(t, 'Facture');
    await t.tap(find.text('Épingler'));
    await t.pumpAndSettle();
    expect(AppServices.state.isPinned('4'), isTrue);
    expect(find.byIcon(Icons.push_pin), findsOneWidget);
  });

  testWidgets('reporter un fil le masque', (t) async {
    await t.pumpWidget(app(const InboxPage()));
    await t.pumpAndSettle();
    await openMenu(t, 'Facture');
    await t.tap(find.text('Reporter : Demain matin'));
    await t.pumpAndSettle();
    expect(find.text('Compta'), findsNothing);
    expect(AppServices.state.isSnoozed('4'), isTrue);
  });

  testWidgets('désabonnement en un clic', (t) async {
    await t.pumpWidget(app(const InboxPage()));
    await t.pumpAndSettle();
    await openMenu(t, 'Les outils');
    await t.tap(find.text('Se désabonner'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Se désabonner'));
    await t.pumpAndSettle();
    expect(fake.unsubscribed, ['https://promo.fr/u?id=1']);
  });

  testWidgets('la lecture avertit sur une pièce jointe dangereuse', (t) async {
    await t.pumpWidget(app(const InboxPage()));
    await t.pumpAndSettle();
    await t.tap(find.text('Compta'));
    await t.pumpAndSettle();
    expect(find.textContaining('se fait passer pour un document'), findsOneWidget);
    expect(fake.read, contains('4'));
  });

  testWidgets('anti-erreur : adresse proche d\'un destinataire habituel', (t) async {
    final s = AppServices.state;
    s.contacts.learnSent('jean.dupont@x.fr', DateTime(2026, 12, 1));
    s.contacts.learnSent('jean.dupont@x.fr', DateTime(2026, 12, 2));
    await t.pumpWidget(app(const ComposePage()));
    await t.enterText(find.byKey(const Key('to-field')), 'jean.dupond@x.fr');
    await t.tap(find.byKey(const Key('send-button')));
    await t.pumpAndSettle();
    expect(find.textContaining('jean.dupont@x.fr'), findsWidgets);
    expect(find.text('Corriger'), findsOneWidget);
    expect(s.queuedCount, 0);
  });

  testWidgets('envoi différé : file, annulation possible, puis envoi', (t) async {
    final s = AppServices.state;
    await t.pumpWidget(app(const ComposePage()));
    await t.enterText(find.byKey(const Key('to-field')), 'a@b.fr');
    await t.tap(find.byKey(const Key('send-button')));
    await t.pumpAndSettle();
    expect(s.queuedCount, 1);
    final id = s.outbox.all.first.id;
    expect(s.cancelSend(id), isTrue);
    expect(s.queuedCount, 0);
  });

  test('envoi programmé : part seulement à l\'heure', () async {
    final s = AppServices.state;
    s.queueSend(to: ['a@b.fr'], subject: 's', body: 'b', at: DateTime(2026, 12, 7, 18));
    await s.tick();
    expect(fake.sent, isEmpty);
    final s2 = AppState(kv: MemoryKv(), backend: fake, autoTick: false, clock: () => DateTime(2026, 12, 7, 18, 1));
    s2.queueSend(to: ['a@b.fr'], subject: 's', body: 'b', at: DateTime(2026, 12, 7, 18));
    await s2.tick();
    expect(fake.sent, ['a@b.fr|s']);
  });

  test('épingles et reports survivent à un redémarrage', () async {
    final kv = MemoryKv();
    final a = AppState(kv: kv, backend: fake, autoTick: false, clock: () => DateTime(2026, 12, 7, 12));
    a.setPinned(['1'], true);
    a.snooze(['3'], SnoozePreset.nextWeek);
    await Future<void>.delayed(Duration.zero);
    final b = AppState(kv: kv, backend: fake, autoTick: false, clock: () => DateTime(2026, 12, 7, 12));
    await b.load();
    expect(b.isPinned('1'), isTrue);
    expect(b.isSnoozed('3'), isTrue);
  });
}
