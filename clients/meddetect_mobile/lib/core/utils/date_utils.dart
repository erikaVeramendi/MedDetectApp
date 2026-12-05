import 'package:intl/intl.dart';

/// Formateadores de fecha estándar para el contexto clínico
class ClinicalDateUtils {
  ClinicalDateUtils._();

  static final DateFormat _shortDate = DateFormat('dd/MM/yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy HH:mm');
  static final DateFormat _isoFormat = DateFormat('yyyy-MM-dd');

  static String formatShortDate(DateTime? date) {
    if (date == null) return '-';
    return _shortDate.format(date);
  }

  static String formatDateTime(DateTime? date) {
    if (date == null) return '-';
    return _dateTimeFormat.format(date);
  }

  static String toIsoDate(DateTime date) {
    return _isoFormat.format(date);
  }

  static int calculateAge(DateTime birthDate) {
    final now = DateTime.now();
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age;
  }
}
