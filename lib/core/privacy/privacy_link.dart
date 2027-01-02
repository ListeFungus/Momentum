import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Open the public policy without sending account or device identifiers.
class PrivacyLink extends StatelessWidget {
  const PrivacyLink({
    this.inMenu = false,
    this.deletion = false,
    this.opener,
    super.key,
  });

  final bool inMenu;
  final bool deletion;
  final Future<bool> Function(Uri)? opener;

  static const _policy = 'https://momentum-dev-79fbc.web.app/datenschutz';

  Future<void> _open(BuildContext context) async {
    final uri = Uri.parse(deletion ? '$_policy#konto-loeschen' : _policy);
    try {
      final opened =
          await (opener?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
      if (opened) return;
    } catch (_) {
      // Devices without a browser can still copy the public address.
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Link konnte nicht geöffnet werden'),
            content: SelectableText(uri.toString()),
            scrollable: true,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Schließen'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = Text(
      deletion ? 'Kontolöschung beantragen' : 'Datenschutzerklärung',
    );
    if (inMenu) {
      return ListTile(
        leading: const Icon(Icons.privacy_tip_outlined),
        title: label,
        trailing: const Icon(Icons.open_in_new, size: 18),
        onTap: () => _open(context),
      );
    }
    return TextButton.icon(
      onPressed: () => _open(context),
      icon: const Icon(Icons.open_in_new, size: 17),
      label: label,
    );
  }
}
