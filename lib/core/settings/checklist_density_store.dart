import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<File> _file() async => File(
  '${(await getApplicationSupportDirectory()).path}/checklist_density.txt',
);

Future<bool> loadVeryCompact() async {
  try {
    return (await (await _file()).readAsString()).trim() == 'very_compact';
  } on FileSystemException {
    return false;
  }
}

Future<void> saveVeryCompact(bool enabled) async {
  final file = await _file();
  await file.parent.create(recursive: true);
  await file.writeAsString(enabled ? 'very_compact' : 'standard', flush: true);
}

Future<bool> loadDarkTheme() async {
  try {
    final file = File('${(await getApplicationSupportDirectory()).path}/theme_mode.txt');
    return (await file.readAsString()).trim() == 'dark';
  } on FileSystemException {
    return false;
  }
}

Future<void> saveDarkTheme(bool enabled) async {
  final file = File('${(await getApplicationSupportDirectory()).path}/theme_mode.txt');
  await file.parent.create(recursive: true);
  await file.writeAsString(enabled ? 'dark' : 'light', flush: true);
}
