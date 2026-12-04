import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static final DateFormat _time = DateFormat('hh:mm a');
  static final DateFormat _date = DateFormat('dd MMM yyyy');
  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _clock = DateFormat('HH:mm:ss');

  static String time(DateTime? d) => d == null ? '--' : _time.format(d);

  static String date(DateTime d) => _date.format(d);

  static String dateTime(DateTime? d) => d == null ? '--' : _dateTime.format(d);

  static String clock(DateTime d) => _clock.format(d);

  static String number(num? value, {int decimals = 0}) {
    if (value == null) return '--';
    return value.toStringAsFixed(decimals);
  }

  static String relative(DateTime? d) {
    if (d == null) return 'Never';
    final Duration diff = DateTime.now().difference(d);
    if (diff.isNegative) return 'Just now';
    if (diff.inSeconds < 10) return 'Just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  static String elapsed(Duration? d) {
    if (d == null) return '--';
    if (d.inSeconds < 60) return '${d.inSeconds}s';
    if (d.inMinutes < 60) return '${d.inMinutes}m';
    final int hours = d.inHours;
    final int minutes = d.inMinutes % 60;
    return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}m';
  }
}
