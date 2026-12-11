import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:repas_courses/main.dart';
import 'package:repas_courses/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppStore> pumpApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final AppStore store = AppStore();
  await store.load();
  await tester.pumpWidget(RepasApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('choisir un plat remplit la liste de courses', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final AppStore store = await pumpApp(tester);
    expect(store.data.dishes.length, 60);

    expect(find.text('Choisir un plat'), findsWidgets);
    await tester.tap(find.text('Choisir un plat').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Pain perdu');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Pain perdu'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pain perdu'), findsOneWidget);
    expect(store.data.plan.length, 1);

    await tester.tap(find.text('Courses').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('articles sur'), findsOneWidget);
    expect(find.text('Pain de mie'), findsOneWidget);
    expect(find.text('Pain'), findsWidgets);
    expect(find.text('Crémerie'), findsWidgets);

    final AppStore reloaded = AppStore();
    await reloaded.load();
    expect(reloaded.data.plan.length, 1);
    expect(reloaded.data.dishes.length, 60);
  });

  testWidgets('ajouter un plat passe par le formulaire', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final AppStore store = await pumpApp(tester);
    await tester.tap(find.text('Plats').last);
    await tester.pumpAndSettle();
    expect(find.text('60 plats'), findsOneWidget);

    await tester.tap(find.text('Nouveau plat'));
    await tester.pumpAndSettle();
    expect(find.text('Nouveau plat'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nom du plat'),
      'Gâteau au yaourt',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Ingrédient'),
      'Yaourt',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(store.data.dishes.length, 61);
    expect(find.text('Gâteau au yaourt'), findsOneWidget);
  });

  testWidgets('les réglages changent les portions et le thème', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final AppStore store = await pumpApp(tester);
    await tester.tap(find.text('Réglages').first);
    await tester.pumpAndSettle();

    expect(find.text('Portions de la maison'), findsOneWidget);
    await tester.tap(find.byTooltip('Plus'));
    await tester.pumpAndSettle();
    expect(store.data.settings.servings, 5);

    await tester.scrollUntilVisible(
      find.text('Synchroniser deux appareils'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Recevoir sur cet appareil'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Mode sombre'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Mode sombre'));
    await tester.pumpAndSettle();
    expect(store.data.settings.darkMode, isFalse);
    expect(find.textContaining('ne se synchronise pas toute seule'),
        findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Afficher un QR code'),
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Afficher un QR code'));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.textContaining('Scanne ce QR code'), findsOneWidget);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
  });
}
