/// Formats a [DateTime] time into 12-hour format with AM/PM (e.g. `2:05 PM`).
String formatTime12h(DateTime dt) {
  final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '$hour12:$minute $period';
}

/// Formats a [DateTime] into `DD-MM-YYYY h:mm AM/PM`.
String formatDateTime12h(DateTime dt) {
  final day = dt.day.toString().padLeft(2, '0');
  final month = dt.month.toString().padLeft(2, '0');
  return '$day-$month-${dt.year} ${formatTime12h(dt)}';
}
