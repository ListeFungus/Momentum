import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/settings/options_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  Future<void> startOptions(
    WidgetTester tester,
    String version,
    String buildNumber,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'Momentum',
      packageName: 'de.upgear.momentum',
      version: version,
      buildNumber: buildNumber,
      buildSignature: '',
    );
    await tester.pumpWidget(
      MaterialApp(theme: ThemeData.dark(), home: const OptionsScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('#57 Neustart nach Update zeigt die neue Buildnummer', (
    tester,
  ) async {
    await startOptions(tester, '1.0.0', '12');
    final tile = find.widgetWithText(ListTile, 'App-Version');
    expect(
      find.descendant(of: tile, matching: find.text('1.0.0 (12)')),
      findsOneWidget,
    );

    // Beim Neustart ist auch der Zustand der bisherigen Optionen verworfen.
    await tester.pumpWidget(const SizedBox.shrink());
    await startOptions(tester, '1.0.0', '13');

    expect(find.text('1.0.0 (12)'), findsNothing);
    expect(
      find.descendant(of: tile, matching: find.text('1.0.0 (13)')),
      findsOneWidget,
    );
  });

  for (final (version, buildNumber, expected) in [
    ('2.3.4', '37', '2.3.4 (37)'),
    ('1.0.0', '', '1.0.0'),
    ('', '14', 'Build 14'),
    ('', '', 'Nicht verfügbar'),
  ]) {
    testWidgets('Optionen zeigen die installierte App-Version $expected', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await startOptions(tester, version, buildNumber);

      final tile = find.widgetWithText(ListTile, 'App-Version');
      expect(
        find.descendant(of: tile, matching: find.text(expected)),
        findsOneWidget,
      );
      expect(tester.widget<ListTile>(tile).onTap, isNull);
    });
  }
}
