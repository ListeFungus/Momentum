import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_description_text.dart';

void main() {
  test(
    'description links keep balanced parentheses and exclude punctuation',
    () {
      const text =
          'Siehe (https://example.org/a(b)?x=1#anker).\n'
          'www.example.org/test, http://example.org';
      final links = descriptionLinks(text);
      expect(links.map((link) => text.substring(link.start, link.end)), [
        'https://example.org/a(b)?x=1#anker',
        'www.example.org/test',
        'http://example.org',
      ]);
      expect(links[1].uri.toString(), 'https://www.example.org/test');
    },
  );

  test('description links ignore foreign schemes and email addresses', () {
    final links = descriptionLinks(
      'javascript:example.org file:https://example.org '
      'ftp://www.example.org a@www.example.org https://',
    );
    expect(links, isEmpty);
  });

  test('unmatched closing brackets are outside the link', () {
    const text = '[https://example.org/a[1]])';
    final link = descriptionLinks(text).single;
    expect(text.substring(link.start, link.end), 'https://example.org/a[1]');
  });

  testWidgets('a link opens once and a failed opener keeps the text visible', (
    tester,
  ) async {
    final opened = <Uri>[];
    var cardTaps = 0;
    const description = '  Grüße https://example.org/a(b)?x=1#anker.\n';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InkWell(
            onTap: () => cardTaps++,
            child: TaskDescriptionText(
              description,
              opener: (uri) async {
                opened.add(uri);
                return false;
              },
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(
      tester.getTopLeft(find.byType(SelectableText)) + const Offset(120, 12),
    );
    await tester.pumpAndSettle();
    expect(opened, hasLength(1));
    expect(cardTaps, 0);
    expect(opened.single.toString(), 'https://example.org/a(b)?x=1#anker');
    expect(find.text('Link konnte nicht geöffnet werden'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
  });
}
