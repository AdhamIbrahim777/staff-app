/// Employee-loan monthly deduction: amount / months, rounded UP to the next 0.01
/// so the loan is always fully repaid.
/// Returns null when the inputs are not valid (months must be a whole number 1..120).
String? loanMonthly(String amount, String months) {
  final a = double.tryParse(amount.trim());
  final m = int.tryParse(months.trim());
  if (a == null || a <= 0 || m == null || m < 1 || m > 120) return null;
  final cents = (a * 100 / m - 1e-9).ceil();
  final v = cents / 100;
  if (v == v.roundToDouble()) return v.toStringAsFixed(0);
  return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}
