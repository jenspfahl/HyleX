import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

String formatToIsoDate(DateTime dateTime) {

  final DateFormat dateFormatter = DateFormat('d-MM-yyyy');
  return dateFormatter.format(dateTime);
}

String formatToDateTime(DateTime dateTime, String languageCode) {

  final DateFormat dateFormatter = DateFormat.yMd(languageCode);
  final DateFormat timeFormatter = DateFormat('H:mm', languageCode);
  return dateFormatter.format(dateTime) + " " + timeFormatter.format(dateTime);
}

String formatToTime(DateTime dateTime, String languageCode) {
  final DateFormat formatter = DateFormat('H:mm', languageCode);
  return formatter.format(dateTime);
}

String format(DateTime dateTime, AppLocalizations l10n, String languageCode, {bool showTodayOrYesterdayString = false}) {
  if (showTodayOrYesterdayString && isToday(dateTime)) {
    return "${l10n.today} ${formatToTime(dateTime, languageCode)}";
  }
  else if (showTodayOrYesterdayString && isYesterday(dateTime)) {
    return "${l10n.yesterday} ${formatToTime(dateTime, languageCode)}";
  }
  return formatToDateTime(dateTime, languageCode);
}

bool isToday(DateTime? dateTime) {
  if (dateTime == null) return false;
  return truncToDate(dateTime) == truncToDate(DateTime.now());
}

bool isYesterday(DateTime? dateTime) {
  if (dateTime == null) return false;
  return truncToDate(dateTime) == truncToDate(DateTime.now().subtract(Duration(days: 1)));
}

DateTime truncToDate(DateTime dateTime) {
  return DateTime(dateTime.year, dateTime.month, dateTime.day);
}
