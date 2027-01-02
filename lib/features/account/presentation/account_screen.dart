import 'package:momentum/core/firebase/spark_store.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/firebase/account_import.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/core/privacy/privacy_link.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    required this.firebase,
    required this.onConnected,
    this.sync,
    super.key,
  });

  final MomentumFirebase firebase;
  final Future<void> Function() onConnected;
  final AccountSync? sync;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  FirebaseAuth? _auth;
  bool _busy = false;
  bool _pendingImport = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _run((_) async {});
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(FirebaseAuth) action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final clients = await widget.firebase.ready();
      if (!mounted) return;
      _auth = clients.auth;
      await widget.onConnected();
      if (widget.sync case final sync?) {
        _pendingImport = await AccountImport(sync).hasPending();
      }
      if (mounted) await action(clients.auth);
    } on FirebaseAuthException catch (error) {
      _message = switch (error.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'E-Mail-Adresse oder Passwort stimmt nicht.',
        'weak-password' => 'Wähle ein Passwort mit mindestens sechs Zeichen.',
        'email-already-in-use' =>
          'Für diese E-Mail-Adresse gibt es bereits ein Konto.',
        'invalid-email' => 'Prüfe die E-Mail-Adresse.',
        'too-many-requests' =>
          'Zu viele Versuche. Bitte versuche es später erneut.',
        _ =>
          'Der Kontodienst ist gerade nicht erreichbar. Bitte versuche es erneut.',
      };
    } on SparkException catch (error) {
      _message = switch (error.code) {
        'aborted' =>
          'Der Kontobestand hat sich verändert. Öffne eine neue Vorschau.',
        'failed-precondition' =>
          'Die Voraussetzungen für diesen Vorgang sind nicht mehr erfüllt.',
        _ => 'Der Kontovorgang wurde unterbrochen. Bitte versuche es erneut.',
      };
    } catch (_) {
      _message =
          'Der Kontodienst ist gerade nicht erreichbar. Bitte versuche es erneut.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn({required bool register}) async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final email = _email.text.trim();
    final password = _password.text;
    await _run((auth) async {
      if (register) {
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await credential.user!.sendEmailVerification();
        _message = 'Bestätigungslink angefordert.';
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: password);
      }
      if (mounted) _password.clear();
    });
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _message = 'Gib deine E-Mail-Adresse ein.');
      return;
    }
    await _run((auth) async {
      try {
        await auth.sendPasswordResetEmail(email: email);
      } on FirebaseAuthException catch (error) {
        if (error.code != 'user-not-found') rethrow;
      }
      _message =
          'Falls ein Konto zu dieser Adresse gehört, erhält es einen Link.';
    });
  }

  Future<void> _signOut() async {
    final sync = widget.sync;
    final pending = await sync?.refreshPending() ?? 0;
    if (!mounted) return;
    final confirmed = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Vom Konto abmelden?'),
            content: Text(
              'Der Kontobestand bleibt in seinem eigenen Bereich auf diesem Gerät. '
              'Danach öffnet Momentum den lokalen Bestand.'
              '${pending > 0 ? '\n\nAusstehende Änderungen: $pending' : ''}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, 'keep'),
                child: Text(
                  pending > 0 ? 'Hier behalten und abmelden' : 'Abmelden',
                ),
              ),
              if (pending > 0 && sync?.paused == false)
                TextButton(
                  onPressed: () => Navigator.pop(context, 'sync'),
                  child: const Text('Abgleichen und abmelden'),
                ),
            ],
          ),
    );
    if (confirmed == null || !mounted) return;
    await _run((auth) async {
      if (confirmed == 'sync' && !await sync!.syncNow()) {
        _message = 'Der Abgleich ist noch offen. Du bist weiterhin angemeldet.';
        return;
      }
      await auth.signOut();
    });
  }

  Future<void> _importLocal(AccountSync sync) => _run((_) async {
    final service = AccountImport(sync);
    final preview = await service.preview();
    if (!mounted) return;
    if (preview.tasks + preview.projects + preview.bundles == 0) {
      _message =
          'Im lokalen Bereich sind keine Aufgaben, Habits, Projekte oder Bündel vorhanden.';
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Lokalen Bestand ins Konto übernehmen?'),
            content: SingleChildScrollView(
              child: Text(
                '${preview.tasks} Aufgaben und Habits · ${preview.entries} Einträge\n'
                '${preview.projects} Projekte · ${preview.bundles} Bündel\n\n'
                'Momentum legt zuerst eine Sicherung an. Der lokale Bestand bleibt '
                'verfügbar. Vorhandene Kontoobjekte behalten ihre Identität. '
                'Gleichnamige Inhalte können daher getrennt im Konto erscheinen.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Getrennt lassen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Zusammenführen'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await service.start(preview);
      _message = 'Übernahme bestätigt. Momentum gleicht den Bestand ab.';
    } finally {
      _pendingImport = await service.hasPending();
    }
  });

  Future<void> _continueImport(
    AccountSync sync, {
    required bool cancel,
  }) => _run((_) async {
    final service = AccountImport(sync);
    if (cancel) {
      await service.cancel();
      _message =
          'Die Vorbereitung wurde beendet. Die lokale Sicherung bleibt erhalten.';
    } else {
      await service.resume();
      _message = 'Übernahme bestätigt. Momentum gleicht den Bestand ab.';
    }
    _pendingImport = await service.hasPending();
  });

  Future<void> _deleteAccount(AccountSync sync) => _run((auth) async {
    final user = auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || user.uid != sync.uid) return;
    final clients = await widget.firebase.ready();
    final preview = await clients.call('accountLifecycle', {
      'action': 'preview',
      'account': sync.uid,
    }, timeout: const Duration(seconds: 60));
    if (!mounted) return;
    final confirmation = await showDialog<String>(
      context: context,
      builder: (context) => _DeleteAccountDialog(preview: preview),
    );
    if (confirmation == null || !mounted) return;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: confirmation),
    );
    await sync.setPaused(true);
    await sync.waitForIdle();
    final result = await clients.call('accountLifecycle', {
      'action': 'delete',
      'account': sync.uid,
      'confirmed': true,
    }, timeout: const Duration(seconds: 60));
    if (result['deleted'] != true) {
      throw StateError('Deletion incomplete.');
    }
    sync.markDeleted();
    if (auth.currentUser?.uid == sync.uid) await auth.signOut();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Konto & Synchronisierung')),
    body:
        _auth == null
            ? _layout([
              if (!_busy)
                FilledButton(
                  onPressed: () => _run((_) async {}),
                  child: const Text('Erneut verbinden'),
                ),
            ])
            : StreamBuilder<User?>(
              stream: _auth!.userChanges(),
              initialData: _auth!.currentUser,
              builder: (context, snapshot) {
                final user = snapshot.data;
                return user == null
                    ? _layout([_credentials()])
                    : _layout([
                      Text(user.email ?? 'Momentum-Konto'),
                      if (user.emailVerified) ...[
                        if (widget.sync case final sync?)
                          ListenableBuilder(
                            listenable: sync,
                            builder:
                                (context, _) => Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      sync.message ??
                                          (sync.paused
                                              ? 'Abgleich pausiert'
                                              : sync.sending
                                              ? 'Abgleich läuft'
                                              : sync.initialComplete
                                              ? 'Kontobestand bereit'
                                              : 'Kontobestand wird geladen'),
                                    ),
                                    if (sync.pending > 0)
                                      Text(
                                        'Ausstehende Änderungen: ${sync.pending}',
                                      ),
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text('Abgleich pausieren'),
                                      value: sync.paused,
                                      onChanged: _busy ? null : sync.setPaused,
                                    ),
                                    OutlinedButton(
                                      onPressed:
                                          _busy || sync.paused || sync.sending
                                              ? null
                                              : sync.request,
                                      child: const Text('Jetzt abgleichen'),
                                    ),
                                    if (_pendingImport) ...[
                                      OutlinedButton(
                                        onPressed:
                                            _busy || sync.paused
                                                ? null
                                                : () => _continueImport(
                                                  sync,
                                                  cancel: false,
                                                ),
                                        child: const Text(
                                          'Übernahme fortsetzen',
                                        ),
                                      ),
                                      TextButton(
                                        onPressed:
                                            _busy || sync.paused
                                                ? null
                                                : () => _continueImport(
                                                  sync,
                                                  cancel: true,
                                                ),
                                        child: const Text(
                                          'Vorbereitung beenden',
                                        ),
                                      ),
                                    ] else if (sync.initialComplete)
                                      OutlinedButton(
                                        onPressed:
                                            _busy || sync.paused
                                                ? null
                                                : () => _importLocal(sync),
                                        child: const Text(
                                          'Lokalen Bestand übernehmen',
                                        ),
                                      ),
                                  ],
                                ),
                          ),
                      ] else ...[
                        const Text(
                          'Bestätige deine E-Mail-Adresse, um den Kontobestand zu öffnen.',
                        ),
                        OutlinedButton(
                          onPressed:
                              _busy
                                  ? null
                                  : () => _run((auth) async {
                                    await auth.currentUser?.reload();
                                    await auth.currentUser?.getIdToken(true);
                                    if (auth.currentUser?.emailVerified ==
                                        false) {
                                      _message =
                                          'Die E-Mail-Adresse ist noch nicht bestätigt.';
                                    }
                                  }),
                          child: const Text('Bestätigung prüfen'),
                        ),
                        TextButton(
                          onPressed:
                              _busy
                                  ? null
                                  : () => _run((auth) async {
                                    await auth.currentUser
                                        ?.sendEmailVerification();
                                    _message = 'Bestätigungslink angefordert.';
                                  }),
                          child: const Text(
                            'Bestätigungslink erneut anfordern',
                          ),
                        ),
                      ],
                      OutlinedButton(
                        onPressed: _busy ? null : _signOut,
                        child: const Text('Abmelden'),
                      ),
                      if (user.emailVerified && widget.sync != null)
                        TextButton(
                          onPressed:
                              _busy ? null : () => _deleteAccount(widget.sync!),
                          child: const Text('Konto löschen'),
                        )
                      else
                        const PrivacyLink(deletion: true),
                    ]);
              },
            ),
  );

  Widget _layout(List<Widget> children) => ListView(
    padding: MomentumSpacing.formInsets(context),
    children: [
      ...children,
      if (_busy) const LinearProgressIndicator(),
      if (_message case final message?)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Semantics(liveRegion: true, child: Text(message)),
        ),
      const PrivacyLink(),
    ],
  );

  Widget _credentials() => Form(
    key: _form,
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Du kannst Momentum lokal nutzen. Die Anmeldung öffnet einen '
            'eigenen Kontobestand. Deine lokalen Daten bleiben erhalten.',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'E-Mail-Adresse'),
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            validator:
                (value) =>
                    value?.contains('@') == true
                        ? null
                        : 'Gib deine E-Mail-Adresse ein.',
          ),
          TextFormField(
            controller: _password,
            decoration: const InputDecoration(labelText: 'Passwort'),
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            validator:
                (value) =>
                    value?.isNotEmpty == true ? null : 'Gib dein Passwort ein.',
            onFieldSubmitted: _busy ? null : (_) => _signIn(register: false),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : () => _signIn(register: false),
            child: const Text('Anmelden'),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => _signIn(register: true),
            child: const Text('Konto erstellen'),
          ),
          TextButton(
            onPressed: _busy ? null : _resetPassword,
            child: const Text('Passwort zurücksetzen'),
          ),
        ],
      ),
    ),
  );
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.preview});

  final Map<String, dynamic> preview;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Konto endgültig löschen?'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${widget.preview['projects']} eigene Projekte · '
          '${widget.preview['outgoing']} erteilte und '
          '${widget.preview['incoming']} erhaltene Freigaben\n\n'
          'Dein Kontobestand und dein Profilbild werden gelöscht. '
          'Beiträge in Projekten anderer Personen bleiben erhalten. '
          'Dein getrennter lokaler Bestand bleibt verfügbar.\n\n'
          'Über „Import & Export“ kannst du vorher deine eigenen Daten sichern.',
        ),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Passwort zur Bestätigung',
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed:
            _password.text.isEmpty
                ? null
                : () => Navigator.pop(context, _password.text),
        child: const Text('Endgültig löschen'),
      ),
    ],
  );
}
