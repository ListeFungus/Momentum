import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

typedef DescriptionLinkOpener = Future<bool> Function(Uri uri);

class TaskDescriptionText extends StatefulWidget {
  const TaskDescriptionText(this.text, {this.style, this.opener, super.key});

  final String text;
  final TextStyle? style;
  final DescriptionLinkOpener? opener;

  @override
  State<TaskDescriptionText> createState() => _TaskDescriptionTextState();
}

class _TaskDescriptionTextState extends State<TaskDescriptionText> {
  final List<TapGestureRecognizer> _recognizers = [];
  late List<DescriptionLink> _links;

  @override
  void initState() {
    super.initState();
    _updateLinks();
  }

  void _updateLinks() {
    _links = descriptionLinks(widget.text);
    for (final link in _links) {
      _recognizers.add(TapGestureRecognizer()..onTap = () => _open(link.uri));
    }
  }

  @override
  void didUpdateWidget(covariant TaskDescriptionText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      for (final recognizer in _recognizers) {
        recognizer.dispose();
      }
      _recognizers.clear();
      _updateLinks();
    }
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  Future<void> _open(Uri uri) async {
    try {
      final opened =
          await (widget.opener?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
      if (opened) return;
    } catch (_) {
      // Keep the text selectable when no handler is installed.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Link konnte nicht geöffnet werden')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.trim().isEmpty) return const SizedBox.shrink();
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (var index = 0; index < _links.length; index++) {
      final link = _links[index];
      if (link.start > cursor) {
        spans.add(TextSpan(text: widget.text.substring(cursor, link.start)));
      }
      spans.add(
        TextSpan(
          text: widget.text.substring(link.start, link.end),
          style: const TextStyle(decoration: TextDecoration.underline),
          recognizer: _recognizers[index],
        ),
      );
      cursor = link.end;
    }
    if (cursor < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(cursor)));
    }
    return SelectableText.rich(TextSpan(children: spans, style: widget.style));
  }
}

class DescriptionLink {
  const DescriptionLink(this.start, this.end, this.uri);
  final int start;
  final int end;
  final Uri uri;
}

List<DescriptionLink> descriptionLinks(String text) {
  final result = <DescriptionLink>[];
  final pattern = RegExp(r'(?<![\w@:/])(?:https?://|www\.)[^\s<>]+');
  for (final match in pattern.allMatches(text)) {
    var end = match.end;
    while (end > match.start) {
      final last = text[end - 1];
      final candidate = text.substring(match.start, end);
      final opener = switch (last) {
        ')' => '(',
        ']' => '[',
        '}' => '{',
        _ => null,
      };
      if ('.!,;:'.contains(last) ||
          (opener != null &&
              candidate.split(last).length > candidate.split(opener).length)) {
        end--;
      } else {
        break;
      }
    }
    final visible = text.substring(match.start, end);
    final uri = Uri.tryParse(
      visible.startsWith('www.') ? 'https://$visible' : visible,
    );
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !uri.host.contains('.') ||
        uri.host.startsWith('.') ||
        uri.host.endsWith('.')) {
      continue;
    }
    result.add(DescriptionLink(match.start, end, uri));
  }
  return result;
}
