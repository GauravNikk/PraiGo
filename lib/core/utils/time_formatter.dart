import 'package:intl/intl.dart';

class TimeFormatter {
  TimeFormatter._();

  static final _clock = DateFormat('h:mm a');
  static final _dayDate = DateFormat('EEE, MMM d');

  static String relativeBadge(DateTime startTime, DateTime now) {
    final mins = startTime.difference(now).inMinutes;
    if (mins <= 0) return 'Live now';
    if (mins < 60) return 'in ${mins}m';

    final hrs = mins ~/ 60;
    final rem = mins % 60;
    return rem == 0 ? 'in ${hrs}h' : 'in ${hrs}h ${rem}m';
  }

  static String exactLabel(DateTime startTime, DateTime now) {
    final start = startTime.toLocal();
    final current = now.toLocal();
    final startDay = DateTime(start.year, start.month, start.day);
    final today = DateTime(current.year, current.month, current.day);
    final days = startDay.difference(today).inDays;

    final time = _clock.format(start);
    if (days == 0) return 'Today, $time';
    if (days == 1) return 'Tomorrow, $time';
    return '${_dayDate.format(start)}, $time';
  }

  static String shortTime(DateTime startTime) =>
      _clock.format(startTime.toLocal());
}
