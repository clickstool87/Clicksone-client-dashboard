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
