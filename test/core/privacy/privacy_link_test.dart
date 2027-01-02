import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/privacy/privacy_link.dart';

void main() {
  const page = 'https://momentum-dev-79fbc.web.app/datenschutz';

  testWidgets('Menü und Kontoseite öffnen die öffentliche Erklärung', (
    tester,
  ) async {
    final opened = <String>[];
    Future<bool> open(Uri uri) async {
      opened.add(uri.toString());
      return true;
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              PrivacyLink(inMenu: true, opener: open),
              PrivacyLink(opener: open),
              PrivacyLink(deletion: true, opener: open),
            ],
          ),
        ),
      ),
    );
    final privacy = find.text('Datenschutzerklärung');
    expect(privacy, findsNWidgets(2));
    expect(opened, isEmpty);
    await tester.tap(privacy.first);
    await tester.tap(privacy.last);
    await tester.tap(find.text('Kontolöschung beantragen'));
    await tester.pumpAndSettle();
    expect(opened, [page, page, '$page#konto-loeschen']);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('Ohne Browser bleibt der Link zur Löschanfrage kopierbar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrivacyLink(deletion: true, opener: (_) async => false),
        ),
      ),
    );
    await tester.tap(find.text('Kontolöschung beantragen'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      '$page#konto-loeschen',
    );
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
