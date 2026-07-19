import 'package:carepilot/app/shell.dart';
import 'package:carepilot/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('German and English language variants resolve to supported locales', () {
    expect(lookupAppLocalizations(const Locale('de', 'AT')).today, 'Heute');
    expect(lookupAppLocalizations(const Locale('en', 'GB')).today, 'Today');
  });

  testWidgets('the shell localizes every navigation destination', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedShell(const Locale('en'), index: 2));

    expect(_appBarTitle(tester), 'Nutrition');
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(_destinationLabels(tester), [
      'Today',
      'Capture',
      'Nutrition',
      'Medication',
      'Activity',
      'Trends',
    ]);

    await tester.pumpWidget(_localizedShell(const Locale('de'), index: 2));

    expect(_appBarTitle(tester), 'Ernährung');
    expect(_destinationLabels(tester), [
      'Heute',
      'Erfassen',
      'Ernährung',
      'Medikation',
      'Aktivität',
      'Trends',
    ]);
  });

  testWidgets('the shell safely bounds an invalid navigation index', (
    tester,
  ) async {
    await tester.pumpWidget(_localizedShell(const Locale('en'), index: 99));

    expect(_appBarTitle(tester), 'Trends');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      5,
    );
  });
}

Widget _localizedShell(Locale locale, {required int index}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: AppShell(index: index, child: const SizedBox.shrink()),
  );
}

String _appBarTitle(WidgetTester tester) {
  final appBar = tester.widget<AppBar>(find.byType(AppBar));
  return (appBar.title! as Text).data!;
}

List<String> _destinationLabels(WidgetTester tester) {
  return tester
      .widgetList<NavigationDestination>(find.byType(NavigationDestination))
      .map((destination) => destination.label)
      .toList();
}
