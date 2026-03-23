class StringUtils {
  static String capitalize(String s) {
    if (s.isEmpty) return s;
    if (s.length == 1) return s.toUpperCase();
    return s[0].toUpperCase() + s.substring(1);
  }

  static String formatLabel(String s) {
    if (s.isEmpty) return s;
    final formatted = s.replaceAll('_', ' ');
    return capitalize(formatted);
  }
}

extension StringCapitalize on String {
  String capitalize() => StringUtils.capitalize(this);
  String formatLabel() => StringUtils.formatLabel(this);
}
