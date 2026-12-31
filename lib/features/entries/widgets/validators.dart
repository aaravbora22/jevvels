/// Reads a weight as typed. A comma is a decimal point: some phones' number
/// keypads have no dot. Null when it isn't a plain number.
double? parseWeight(String? text) => _parse((text ?? '').replaceAll(',', '.'));

/// Reads an amount as typed, also with grouping like 1,50,000 or 150,000.
/// Any other comma is a decimal point.
double? parseAmount(String? text) {
  final value = (text ?? '').trim();
  final grouped = RegExp(r'^\d{1,3}(,\d{2,3})*,\d{3}(\.\d*)?$');
  return _parse(value.replaceAll(',', grouped.hasMatch(value) ? '' : '.'));
}

double? _parse(String text) {
  final value = double.tryParse(text.trim());
  return value != null && value.isFinite ? value : null;
}

/// A saved number as it would be typed: 12 rather than 12.0.
String numberText(double? value) => value == null
    ? ''
    : value.toString().replaceFirst(RegExp(r'\.0$'), '');

String? validateRequired(String? value) =>
    value == null || value.trim().isEmpty ? 'Required' : null;

/// A weight in grams: a number above zero.
String? validateWeight(String? value) {
  if (validateRequired(value) case final problem?) return problem;
  final weight = parseWeight(value);
  if (weight == null) return 'Enter a number, like 12.5';
  if (weight <= 0) return 'Must be more than 0';
  return null;
}

/// A price: empty, or a number that isn't negative.
String? validateOptionalAmount(String? value) {
  if (validateRequired(value) != null) return null;
  final amount = parseAmount(value);
  if (amount == null) return 'Enter a number, like 4500';
  if (amount < 0) return 'Can\'t be negative';
  return null;
}
