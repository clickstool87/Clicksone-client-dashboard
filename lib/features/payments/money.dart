/// A malformed price must not be rounded into a different offer.
int wholeUnits(Object? value) =>
    value is num &&
        value.isFinite &&
        value > 0 &&
        value <= 9007199254740991 &&
        value == value.truncate()
    ? value.toInt()
    : 0;

/// Offers and orders use integer whole units. Never infer an exchange rate.
String formatMoney(int amount, String currency) {
  final digits = amount.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return switch (currency.trim().toUpperCase()) {
    'USD' => '\$$digits',
    'PKR' => 'Rs. $digits',
    '' => '$digits (currency unknown)',
    final code => '$code $digits',
  };
}
