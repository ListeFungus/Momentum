import 'package:flutter/material.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/features/account/presentation/share_content_screen.dart';

class SharingScope extends InheritedWidget {
  const SharingScope({required this.sync, required super.child, super.key});

  final AccountSync sync;

  static SharingScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SharingScope>();

  Future<Map<String, dynamic>> call(
    String action, [
    Map<String, Object?> data = const {},
  ]) => _call('sharing', action, data);

  Future<Map<String, dynamic>> transfer(
    String action, [
    Map<String, Object?> data = const {},
  ]) => _call('transfers', action, data);

  Future<Map<String, dynamic>> people(
    String action, [
    Map<String, Object?> data = const {},
  ]) => _call('profilesAndConnections', action, data);

  Future<Map<String, dynamic>> _call(
    String method,
    String action,
    Map<String, Object?> data,
  ) async {
    final clients = await sync.firebase.ready();
    if (clients.auth.currentUser?.uid != sync.uid) {
      throw StateError('Account changed.');
    }
    return clients.call(method, {
      'account': sync.uid,
      'action': action,
      ...data,
    }, timeout: const Duration(seconds: 15));
  }

  static Future<void> share(
    BuildContext context, {
    required String kind,
    required String id,
    required String title,
    bool isCategory = false,
    String? summary,
    String? sources,
  }) async {
    final scope = maybeOf(context);
    if (scope == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder:
            (context) => ShareContentScreen(
              scope: scope,
              target: ShareTarget(
                kind: kind,
                id: id,
                title: title,
                isCategory: isCategory,
                summary: summary,
                sources: sources,
              ),
            ),
      ),
    );
  }

  @override
  bool updateShouldNotify(SharingScope oldWidget) => oldWidget.sync != sync;
}
