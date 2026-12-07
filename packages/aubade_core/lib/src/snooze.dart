/// Reports (snooze) et envoi différé. Les dates sont calculées en heure locale.
enum SnoozePreset { laterToday, tonight, tomorrowMorning, thisWeekend, nextWeek }

DateTime snoozeUntil(SnoozePreset p, DateTime now) {
  DateTime at(DateTime d, int h) => DateTime(d.year, d.month, d.day, h);
  switch (p) {
    case SnoozePreset.laterToday:
      return now.add(const Duration(hours: 3));
    case SnoozePreset.tonight:
      final t = at(now, 20);
      return t.isAfter(now) ? t : at(now.add(const Duration(days: 1)), 20);
    case SnoozePreset.tomorrowMorning:
      return at(now.add(const Duration(days: 1)), 8);
    case SnoozePreset.thisWeekend:
      var d = now;
      do {
        d = d.add(const Duration(days: 1));
      } while (d.weekday != DateTime.saturday);
      return at(d, 9);
    case SnoozePreset.nextWeek:
      var d = now;
      do {
        d = d.add(const Duration(days: 1));
      } while (d.weekday != DateTime.monday);
      return at(d, 8);
  }
}

class SnoozeEntry {
  const SnoozeEntry(this.messageId, this.until);
  final String messageId;
  final DateTime until;
}

List<SnoozeEntry> dueSnoozes(List<SnoozeEntry> all, DateTime now) =>
    all.where((e) => !e.until.isAfter(now)).toList();

/// Pour « Annuler l'envoi » : délai pendant lequel un message reste en file.
const defaultUndoSendDelay = Duration(seconds: 5);

bool isReadyToSend(DateTime queuedAt, DateTime now,
        {Duration delay = defaultUndoSendDelay}) =>
    !now.isBefore(queuedAt.add(delay));
