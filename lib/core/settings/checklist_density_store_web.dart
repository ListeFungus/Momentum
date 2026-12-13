// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

Future<bool> loadVeryCompact() async =>
    html.window.localStorage['momentum.checklistDensity'] == 'very_compact';

Future<void> saveVeryCompact(bool enabled) async {
  html.window.localStorage['momentum.checklistDensity'] =
      enabled ? 'very_compact' : 'standard';
}

Future<bool> loadDarkTheme() async =>
    html.window.localStorage['momentum.themeMode'] == 'dark';

Future<void> saveDarkTheme(bool enabled) async {
  html.window.localStorage['momentum.themeMode'] = enabled ? 'dark' : 'light';
}
