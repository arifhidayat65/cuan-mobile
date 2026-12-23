import 'package:intl/intl.dart';

/// US Dollar formatter — target market is the United States.
final _usd = NumberFormat.currency(
  locale: 'en_US',
  symbol: '\$',
  decimalDigits: 2,
);

/// "\$23.50" — standard USD with cents.
String idr(num value) => _usd.format(value);

/// Compact USD: "\$1.5M", "\$23K", "\$500"
String idrCompact(num value) {
  if (value >= 1_000_000_000) {
    return '\$${(value / 1_000_000_000).toStringAsFixed(1)}B';
  }
  if (value >= 1_000_000) {
    return '\$${(value / 1_000_000).toStringAsFixed(1)}M';
  }
  if (value >= 1_000) {
    return '\$${(value / 1_000).toStringAsFixed(0)}K';
  }
  return '\$${value.toStringAsFixed(2)}';
}

String monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

String monthLabel(DateTime d) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${months[d.month - 1]} ${d.year}';
}
