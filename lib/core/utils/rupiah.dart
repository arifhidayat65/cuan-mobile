/// Parse a US dollar amount entered as a plain number string.
/// Accepts: "12", "12.50", "1,250.00", "1250"
/// Returns the value in cents as an integer, or null if invalid.
/// [allowZero] permits explicit zero entry.
int? parseRupiah(String raw, {bool allowZero = false}) {
  final input = raw.trim().replaceAll(',', '');
  // Allow optional decimal portion with up to 2 digits.
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input)) return null;
  final value = (double.tryParse(input) ?? -1);
  if (value < 0 || value > 9007199254740.991 || (!allowZero && value == 0)) {
    return null;
  }
  // Return whole cents.
  return (value * 100).round();
}

/// Parse a dollar string and return the dollar amount as a double.
/// Returns null if the input is not a valid amount.
double? parseDollars(String raw, {bool allowZero = false}) {
  final cents = parseRupiah(raw, allowZero: allowZero);
  if (cents == null) return null;
  return cents / 100;
}
