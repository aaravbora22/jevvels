/// 1234567.5 as "1,234,567.50".
String formatNumber(num value, {int decimals = 2}) {
  final parts = value.abs().toStringAsFixed(decimals).split('.');
  final whole = parts.first
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  final sign = value < 0 ? '-' : '';
  return [sign + whole, ...parts.skip(1)].join('.');
}

/// An amount in US dollars, the only currency the app uses for now.
String formatUsd(num value) =>
    '${value < 0 ? '-' : ''}\$${formatNumber(value.abs())}';

/// A price per gram. Copper costs about a cent, so that needs more digits.
String formatUsdPerGram(num value) =>
    value.abs() < 1 ? '\$${value.toStringAsFixed(4)}' : formatUsd(value);

/// How pure a metal is: "22K", or "925" out of 1000. Null when it wasn't
/// filled in.
String? formatFineness({num? karat, num? purity}) => karat != null
    ? '${karat.toInt()}K'
    : purity?.toInt().toString();

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// A saved time as "30 Dec 2026", in this phone's time zone. Null when there
/// is none.
String? formatDate(String? saved) {
  final date = DateTime.tryParse(saved ?? '')?.toLocal();
  return date == null
      ? null
      : '${date.day} ${_months[date.month - 1]} ${date.year}';
}
