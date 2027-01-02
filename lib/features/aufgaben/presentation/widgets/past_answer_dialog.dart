import 'package:flutter/material.dart';
import 'package:momentum/core/date/calendar_days.dart';
import '../../data/task_entry_status.dart';

String formatAnswerStatus({
  required String? status,
  required bool yesNo,
  required bool? answer,
  required String? origin,
}) {
  if (status == TaskEntryStatus.noEntry) return 'Kein Eintrag';
  if (status == TaskEntryStatus.failure &&
      origin == TaskEntryResolutionOrigin.automatic) {
    return 'Automatischer Misserfolg';
  }
  if (yesNo && answer != null) return answer ? 'Ja' : 'Nein';
  return switch (status) {
    TaskEntryStatus.failure => 'Nicht erledigt',
    TaskEntryStatus.success => 'Erledigt',
    TaskEntryStatus.recorded => 'Erfasst',
    _ => 'Offen',
  };
}

String formatAnswerMeasurement(
  double? number,
  int? minutes,
  int offset,
  String unit,
) {
  if (minutes != null) {
    final time =
        '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
    return switch (offset) {
      -1 => '$time · Vortag',
      1 => '$time · Folgetag',
      _ => time,
    };
  }
  final formatted = number
      ?.toString()
      .replaceFirst(RegExp(r'\.0$'), '')
      .replaceFirst('.', ',');
  return '${formatted ?? 'Messwert'} $unit'.trim();
}

/// The target carries the exact occurrence and revision the user saw. A
/// shared entry also needs its own grant and permissions for the chosen day.
class AnswerDay<T> {
  const AnswerDay(
    this.target, {
    this.currentAnswer,
    this.askPerformedOn = false,
    this.performedOn,
  });

  final T target;
  final String? currentAnswer;
  final bool askPerformedOn;
  final DateTime? performedOn;
}

typedef _Selection<T> = ({T target, DateTime day, DateTime? performedOn});

Future<({T target, DateTime day, DateTime? performedOn})?> confirmPastAnswer<T>(
  BuildContext context, {
  required DateTime initialDay,
  required DateTime today,
  required String taskName,
  required String answerLabel,
  required AnswerDay<T> initial,
  required Future<AnswerDay<T>?> Function(DateTime day) loadDay,
}) {
  final start = calendarDay(initialDay);
  final now = calendarDay(today);
  assert(start.isBefore(now));
  final last = calendarAddDays(now, -1);
  var day = start;
  AnswerDay<T>? selected = initial;
  DateTime? performed =
      initial.performedOn ?? (initial.askPerformedOn ? day : null);
  var loading = false;
  String? error;

  return showDialog<_Selection<T>>(
    context: context,
    builder:
        (context) => StatefulBuilder(
          builder: (context, update) {
            final theme = Theme.of(context);
            final dates = MaterialLocalizations.of(context);

            Future<void> select(DateTime date) async {
              if (loading || (day == date && error == null)) return;
              update(() {
                day = date;
                selected = null;
                error = null;
                loading = true;
              });
              AnswerDay<T>? result;
              String? failure;
              try {
                result = date == start ? initial : await loadDay(date);
                if (result == null) {
                  failure =
                      'Für diesen Tag ist keine passende Eingabe verfügbar. Wähle einen anderen Tag.';
                }
              } catch (_) {
                failure =
                    'Dieser Tag konnte nicht geladen werden. Wähle den Tag erneut.';
              }
              if (!context.mounted) return;
              update(() {
                loading = false;
                selected = result;
                performed =
                    result?.performedOn ??
                    (result?.askPerformedOn == true ? date : null);
                error = failure;
              });
            }

            Future<void> pick({bool actual = false}) async {
              final date = await showDatePicker(
                context: context,
                initialDate: actual ? performed! : day,
                currentDate: now,
                firstDate: actual ? day : DateTime(1),
                lastDate: actual ? now : last,
                helpText:
                    actual
                        ? 'Tatsächlicher Durchführungstag'
                        : 'Antworttag auswählen',
              );
              if (date == null || !context.mounted) return;
              if (actual) {
                update(() => performed = date);
              } else {
                await select(date);
              }
            }

            final target = selected;
            final label =
                day == last
                    ? 'Gestern'
                    : day == calendarAddDays(last, -1)
                    ? 'Vorgestern'
                    : const [
                      'Montag',
                      'Dienstag',
                      'Mittwoch',
                      'Donnerstag',
                      'Freitag',
                      'Samstag',
                      'Sonntag',
                    ][day.weekday - 1];
            return AlertDialog(
              scrollable: true,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              title: const Text(
                'Für welchen Tag soll die Antwort gespeichert werden?',
              ),
              titleTextStyle: theme.textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
              content: SizedBox(
                width: 340,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '$taskName · $answerLabel',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Vorheriger Antworttag',
                          onPressed:
                              !loading && day.isAfter(DateTime(1))
                                  ? () => select(calendarAddDays(day, -1))
                                  : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Tooltip(
                            message: 'Antworttag ändern',
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: loading ? null : () => pick(),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(label, textAlign: TextAlign.center),
                                  const SizedBox(height: 2),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 5,
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 15,
                                      ),
                                      Text(dates.formatCompactDate(day)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Nächster Antworttag',
                          onPressed:
                              !loading && day.isBefore(last)
                                  ? () => select(calendarAddDays(day, 1))
                                  : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (loading)
                      const LinearProgressIndicator(
                        semanticsLabel: 'Antwort wird geladen',
                      )
                    else if (error != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      )
                    else ...[
                      if (target?.currentAnswer case final String previous)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            'Bisher · $previous',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      if (target?.askPerformedOn == true) ...[
                        const Divider(height: 24),
                        TextButton.icon(
                          onPressed: () => pick(actual: true),
                          icon: const Icon(
                            Icons.edit_calendar_outlined,
                            size: 19,
                          ),
                          label: Text(
                            'Durchgeführt am ${dates.formatCompactDate(performed!)}',
                          ),
                        ),
                      ] else if (performed != null && performed != day)
                        Text(
                          'Durchgeführt am ${dates.formatCompactDate(performed!)}',
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Abbrechen'),
                ),
                FilledButton(
                  onPressed:
                      target == null
                          ? null
                          : () => Navigator.pop<_Selection<T>>(context, (
                            target: target.target,
                            day: day,
                            performedOn: performed,
                          )),
                  child: const Text('Speichern'),
                ),
              ],
            );
          },
        ),
  );
}
