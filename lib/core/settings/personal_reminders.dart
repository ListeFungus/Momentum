import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class PersonalReminders {
  static const _channel = MethodChannel('momentum/reminders');

  static bool get available => !kIsWeb && Platform.isAndroid;

  static String _scope(String? uid) =>
      uid == null ? 'local' : sha256.convert(utf8.encode(uid)).toString();

  static Future<T?> _backgroundCall<T>(
    String method,
    Map<String, Object> arguments,
  ) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      debugPrint('Momentum reminders: ${error.code}');
      return null;
    }
  }

  static Future<void> activate(String? uid) async {
    if (!available) return;
    await _backgroundCall<void>('activate', {'scope': _scope(uid)});
  }

  static Future<void> forget(String uid) async {
    if (!available) return;
    await _backgroundCall<void>('forget', {'scope': _scope(uid)});
  }

  static Future<List<String>> scheduled(String? uid) async {
    if (!available) return const [];
    final entries = await _backgroundCall<List<Object?>>('scheduled', {
      'scope': _scope(uid),
    });
    return entries?.cast<String>() ?? const [];
  }

  static Future<void> cancel(String? uid, Iterable<String> entries) async {
    if (!available || entries.isEmpty) return;
    await _backgroundCall<void>('cancel', {
      'scope': _scope(uid),
      'entries': entries.toList(),
    });
  }

  static Future<void> edit(
    BuildContext context, {
    required String? uid,
    required String entry,
    required DateTime day,
  }) async {
    if (!available) return;
    final old = (await scheduled(uid)).contains(entry);
    if (!context.mounted) return;
    if (old) {
      final remove = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Persönliche Erinnerung'),
              content: const Text(
                'Für dieses Vorkommen gibt es bereits eine Erinnerung auf diesem Gerät.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Entfernen'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Uhrzeit ändern'),
                ),
              ],
            ),
      );
      if (remove == null) return;
      if (remove) {
        await cancel(uid, [entry]);
        return;
      }
    }
    if (!context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        DateTime.now().add(const Duration(minutes: 30)),
      ),
    );
    if (time == null || !context.mounted) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final planned = day.isBefore(today) ? today : day;
    final at = DateTime(
      planned.year,
      planned.month,
      planned.day,
      time.hour,
      time.minute,
    );
    if (!at.isAfter(now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wähle eine Uhrzeit in der Zukunft.')),
      );
      return;
    }
    try {
      final scheduled = await _channel.invokeMethod<bool>('schedule', {
        'scope': _scope(uid),
        'entry': entry,
        'whenAt': at.millisecondsSinceEpoch,
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              scheduled == true
                  ? 'Persönliche Erinnerung gespeichert.'
                  : 'Benachrichtigungen sind nicht erlaubt.',
            ),
          ),
        );
      }
    } on PlatformException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Die Erinnerung konnte nicht gespeichert werden.'),
          ),
        );
      }
    }
  }
}
