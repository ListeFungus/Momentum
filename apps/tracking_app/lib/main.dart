import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:workout_tracking/workout_tracking.dart';
import 'local_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(TrackingApp(open: LocalStore.open));
}

ThemeData workoutTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xff5634ad),
    brightness: brightness,
  ).copyWith(
    primary: dark ? const Color(0xffc7b5ff) : const Color(0xff5430ad),
    onPrimary: dark ? const Color(0xff2e1768) : Colors.white,
    surface: dark ? const Color(0xff17171e) : const Color(0xfff8f8fc),
    surfaceContainerLowest: dark ? const Color(0xff21212b) : Colors.white,
    primaryContainer: dark ? const Color(0xff37295c) : const Color(0xffeae4ff),
    onPrimaryContainer:
        dark ? const Color(0xffe9e1ff) : const Color(0xff32176a),
  );
  final base = ThemeData(
    colorScheme: colors,
    useMaterial3: true,
    fontFamily: 'Roboto',
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.75,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.35,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: colors.surfaceContainerLowest,
      indicatorColor: colors.primaryContainer,
    ),
  );
}

class TrackingApp extends StatefulWidget {
  const TrackingApp({super.key, required this.open});
  final Future<WorkoutStore> Function() open;
  @override
  State<TrackingApp> createState() => _TrackingAppState();
}

class _TrackingAppState extends State<TrackingApp> {
  late Future<Diary> source = widget.open().then(Diary.new);
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Workout-Tracking',
    debugShowCheckedModeBanner: false,
    locale: const Locale('de', 'DE'),
    supportedLocales: const [Locale('de', 'DE')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: workoutTheme(Brightness.light),
    darkTheme: workoutTheme(Brightness.dark),
    builder:
        (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value:
              Theme.of(context).brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
          child: child!,
        ),
    home: Scaffold(
      body: SafeArea(
        child: FutureBuilder<Diary>(
          future: source,
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              return WorkoutTrackingView(diary: snapshot.requireData);
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Trainingsdaten konnten nicht geöffnet werden. Prüfe Speicherplatz und App-Version. Die Daten bleiben erhalten.',
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed:
                            () => setState(
                              () => source = widget.open().then(Diary.new),
                            ),
                        child: const Text('Erneut versuchen'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(),
            );
          },
        ),
      ),
    ),
  );
}
