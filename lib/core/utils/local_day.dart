abstract final class LocalDay {
  static String format(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  static DateTime startOfDay(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime nextDay(DateTime value) {
    final start = startOfDay(value);
    return DateTime(start.year, start.month, start.day + 1);
  }
}
