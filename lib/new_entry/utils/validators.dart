/// A weight in grams: a plain number above zero.
String? validateWeight(String? value) {
  if (value == null || value.trim().isEmpty) return 'Required';

  final weight = double.tryParse(value);
  if (weight == null || !weight.isFinite) return 'Enter a number, like 12.5';
  if (weight <= 0) return 'Must be more than 0';
  return null;
}
