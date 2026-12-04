class Validators {
  Validators._();

  static String? name(String? value) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter a name';
    if (v.length < 2) return 'Name is too short';
    return null;
  }

  static String? phone(String? value) {
    final String v = value?.trim() ?? '';
    if (v.isEmpty) return 'Please enter a phone number';
    final String cleaned = v.replaceAll(RegExp(r'[\s\-()]'), '');
    if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(cleaned)) {
      return 'Enter a valid phone number (7-15 digits)';
    }
    return null;
  }

  static String? age(String? value) {
    final int? v = int.tryParse(value?.trim() ?? '');
    if (v == null) return 'Enter a valid age';
    if (v < 1 || v > 120) return 'Age must be between 1 and 120';
    return null;
  }

  static String? required(String? value, [String label = 'This field']) {
    if (value == null || value.trim().isEmpty) return '$label is required';
    return null;
  }
}
