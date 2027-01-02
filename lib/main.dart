import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/account_import.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart';
import 'package:momentum/core/settings/card_display_repository.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/core/settings/personal_reminders.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';
import 'package:momentum/core/settings/theme_preference.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/account/presentation/account_screen.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/hauptseiten/hauptseite.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MomentumApp());
}

class MomentumApp extends StatefulWidget {
  const MomentumApp({super.key});

  @override
  State<MomentumApp> createState() => _MomentumAppState();
}

class _MomentumAppState extends State<MomentumApp> {
  final _firebase = MomentumFirebase.instance;
  StreamSubscription<User?>? _authChanges;
  String? _accountUid;

  @override
  void initState() {
    super.initState();
    if (_firebase.enabled) unawaited(_watchAccount());
  }

  Future<void> _watchAccount() async {
    try {
      final clients = await _firebase.ready();
      if (!mounted || _authChanges != null) return;
      _authChanges = clients.auth.userChanges().listen((user) {
        final uid = user?.emailVerified == true ? user!.uid : null;
        if (mounted && uid != _accountUid) {
          final imageCache = PaintingBinding.instance.imageCache;
          imageCache.clear();
          imageCache.clearLiveImages();
          setState(() => _accountUid = uid);
        }
      });
    } catch (_) {
      // The local workspace remains available. The account screen can retry.
    }
  }

  @override
  void dispose() {
    unawaited(_authChanges?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MomentumWorkspace(
    key: ValueKey(_accountUid),
    accountUid: _accountUid,
    firebase: _firebase,
    onConnected: _watchAccount,
  );
}

class _MomentumWorkspace extends StatefulWidget {
  const _MomentumWorkspace({
    required this.accountUid,
    required this.firebase,
    required this.onConnected,
    super.key,
  });

  final String? accountUid;
  final MomentumFirebase firebase;
  final Future<void> Function() onConnected;

  @override
  State<_MomentumWorkspace> createState() => _MomentumWorkspaceState();
}

class _MomentumWorkspaceState extends State<_MomentumWorkspace>
    with WidgetsBindingObserver {
  late final AppDatabase _database;
  late final AufgabenRepository _aufgabenRepository;
  late final ProjectRepository _projectRepository;
  Timer? _taskInstanceSchedulerTimer;
  bool _isTaskInstanceSchedulerRunning = false;
  Future<void>? _schedulerFuture;
  bool _restoring = false;
  int _session = 0;
  late final BackupService _backupService;
  late final CardDisplayRepository _cardDisplayRepository;
  AccountSync? _sync;
  StreamSubscription<Object?>? _reminderUpdates;
  Future<void>? _reminderSweep;
  bool _reminderPending = false;
  bool _accountReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(ThemePreference.instance.load());
    final uid = widget.accountUid;
    _database = uid == null ? AppDatabase() : AppDatabase.forAccount(uid);
    _backupService = BackupService(_database);
    _cardDisplayRepository = CardDisplayRepository(_database);
    _aufgabenRepository = AufgabenRepository(_database);
    _projectRepository = ProjectRepository(_database);
    if (PersonalReminders.available) {
      _reminderUpdates = _database
          .customSelect(
            'SELECT 1',
            readsFrom: {_database.taskEntries, _database.featureRecords},
          )
          .watch()
          .skip(1)
          .listen((_) => _checkReminders());
      unawaited(_activateReminders());
    }
    if (uid != null) {
      final sync = AccountSync(
        uid: uid,
        database: _database,
        firebase: widget.firebase,
      );
      _sync = sync;
      sync.addListener(_syncChanged);
      unawaited(sync.start());
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(_runTaskInstanceScheduler());
    _scheduleNextTaskInstanceSchedulerRun();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _taskInstanceSchedulerTimer?.cancel();
    unawaited(_closeDatabase());
    super.dispose();
  }

  Future<void> _closeDatabase() async {
    await _reminderUpdates?.cancel();
    await _reminderSweep;
    if (_sync case final sync?) {
      sync.removeListener(_syncChanged);
      await sync.stop();
      sync.dispose();
    }
    await _schedulerFuture;
    await _database.close();
    final sync = _sync;
    if (sync != null && sync.deleted) {
      await PersonalReminders.forget(sync.uid);
      await AppDatabase.eraseClosedAccount(sync.uid);
    }
  }

  Future<void> _activateReminders() async {
    await PersonalReminders.activate(widget.accountUid);
    if (mounted) _checkReminders();
  }

  void _checkReminders() {
    if (_reminderSweep != null) {
      _reminderPending = true;
      return;
    }
    _reminderSweep = _removeCompletedReminders().whenComplete(() {
      _reminderSweep = null;
      if (_reminderPending && mounted) {
        _reminderPending = false;
        _checkReminders();
      }
    });
  }

  Future<void> _removeCompletedReminders() async {
    final ids = await PersonalReminders.scheduled(widget.accountUid);
    if (ids.isEmpty || !mounted) return;
    final entries =
        await (_database.select(_database.taskEntries)
              ..where((entry) => entry.id.isIn(ids)))
            .get();
    final timeOff = await TimeOffIndex.load(_database);
    await PersonalReminders.cancel(
      widget.accountUid,
      entries
          .where((entry) => entry.status != 'pending' ||
              timeOff.excludes(entry.taskId, entry.scheduledDate))
          .map((entry) => entry.id),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_resume());
      _scheduleNextTaskInstanceSchedulerRun();
    }
  }

  Future<void> _resume() async {
    if (_restoring) return;
    try {
      await _database.refreshCalendarDays();
    } catch (error, stackTrace) {
      // Avoid creating new occurrences against a partially understood day.
      debugPrint('Calendar refresh failed: $error\n$stackTrace');
      return;
    }
    if (!mounted) return;
    _sync?.request();
    await _runTaskInstanceScheduler();
  }

  Future<void> _runTaskInstanceScheduler() {
    if ((widget.accountUid != null && !_accountReady) ||
        _restoring ||
        _isTaskInstanceSchedulerRunning) {
      return Future.value();
    }
    return _schedulerFuture = _performTaskInstanceScheduler();
  }

  void _syncChanged() {
    if (!mounted) return;
    final wasReady = _accountReady;
    setState(() => _accountReady = _sync!.initialComplete);
    if (!wasReady && _accountReady) unawaited(_runTaskInstanceScheduler());
  }

  Widget _accountScreen(BuildContext context) => AccountScreen(
    firebase: widget.firebase,
    onConnected: widget.onConnected,
    sync: _sync,
  );

  Future<void> _performTaskInstanceScheduler() async {
    _isTaskInstanceSchedulerRunning = true;

    try {
      await _projectRepository.purgeExpiredProjects();
      await _aufgabenRepository.ensureTaskInstancesUpToDate();
    } catch (error, stackTrace) {
      debugPrint('TaskInstanceScheduler failed: $error\n$stackTrace');
    } finally {
      _isTaskInstanceSchedulerRunning = false;
    }
  }

  Future<void> _restoreBackup(PreparedBackup backup) async {
    if (_sync case final sync?) {
      await AccountImport(sync).startFromBackup(backup);
      return;
    }
    _restoring = true;
    try {
      await _schedulerFuture;
      await _backupService.restore(backup);
      if (mounted) setState(() => _session++);
    } finally {
      _restoring = false;
    }
  }

  void _scheduleNextTaskInstanceSchedulerRun() {
    _taskInstanceSchedulerTimer?.cancel();

    final now = DateTime.now();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    final delayUntilNextDay = nextDay.difference(now);

    _taskInstanceSchedulerTimer = Timer(delayUntilNextDay, () {
      unawaited(_runTaskInstanceScheduler());
      _scheduleNextTaskInstanceSchedulerRun();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemePreference.instance,
      builder:
          (context, dark, _) => MaterialApp(
            key: ValueKey(_session),
            debugShowCheckedModeBanner: false,
            title: 'Momentum',
            navigatorObservers: [cardDisplayRouteObserver],
            builder:
                (context, child) => CardDisplayHost(
                  key: ValueKey(_session),
                  repository: _cardDisplayRepository,
                  child:
                      _sync == null
                          ? child!
                          : SharingScope(sync: _sync!, child: child!),
                ),
            locale: const Locale('de'),
            supportedLocales: const [Locale('de')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: MomentumTheme.light(),
            darkTheme: MomentumTheme.dark(),
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            home:
                _sync != null && !_accountReady
                    ? _AccountLoadingScreen(
                      sync: _sync!,
                      accountScreen: _accountScreen,
                    )
                    : Hauptseite(
                      backupService: _backupService,
                      onRestore: _restoreBackup,
                      aufgabenRepository: _aufgabenRepository,
                      projectRepository: _projectRepository,
                      accountScreen:
                          widget.firebase.enabled ? _accountScreen : null,
                      accountUid: widget.accountUid,
                    ),
          ),
    );
  }
}

class _AccountLoadingScreen extends StatelessWidget {
  const _AccountLoadingScreen({
    required this.sync,
    required this.accountScreen,
  });

  final AccountSync sync;
  final WidgetBuilder accountScreen;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kontobestand öffnen')),
    body: ListView(
      padding: MomentumSpacing.formInsets(context),
      children: [
        Text(
          sync.message ??
              'Momentum lädt zuerst den vollständigen Kontobestand.',
        ),
        const SizedBox(height: 12),
        if (sync.sending)
          const LinearProgressIndicator()
        else
          FilledButton(
            onPressed: sync.paused ? null : sync.request,
            child: const Text('Erneut abgleichen'),
          ),
        OutlinedButton(
          onPressed:
              () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: accountScreen)),
          child: const Text('Konto & Synchronisierung'),
        ),
      ],
    ),
  );
}
