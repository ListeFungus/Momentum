import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/theme/hex_color.dart';
import 'package:momentum/features/projekte/presentation/widgets/project_card.dart';
import 'package:momentum/features/projekte/presentation/widgets/project_color_picker.dart';

void main() {
  testWidgets('Projektkarten halten Textkontrast für jede auswählbare Farbe', (
    tester,
  ) async {
    for (final hex in projectColorOptions) {
      final project = Project(
        id: hex,
        isCategory: false,
        isPrivate: false,
        name: 'Kontrasttest',
        description: 'Beschreibung',
        colorHex: hex,
        sortOrder: 0,
        revision: 1,
        updatedAt: DateTime(2026),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProjectCard(
              project: project,
              onOpen: () {},
              onEdit: () {},
              onDelete: () {},
            ),
          ),
        ),
      );

      final background = colorFromHex(hex);
      for (final label in ['Kontrasttest', 'Beschreibung', 'Projekt öffnen']) {
        final foreground = tester.widget<Text>(find.text(label)).style!.color!;
        final lighter =
            foreground.computeLuminance() > background.computeLuminance()
                ? foreground.computeLuminance()
                : background.computeLuminance();
        final darker =
            foreground.computeLuminance() < background.computeLuminance()
                ? foreground.computeLuminance()
                : background.computeLuminance();
        expect(
          (lighter + 0.05) / (darker + 0.05),
          greaterThanOrEqualTo(4.5),
          reason: '$label auf $hex',
        );
      }
    }
  });
}
