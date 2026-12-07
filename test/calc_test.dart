import 'package:flutter_test/flutter_test.dart';
import 'package:staff/core/calc.dart';

void main() {
  group('loanMonthly', () {
    test('rounds up to the next 0.01 so the loan is fully repaid', () {
      expect(loanMonthly('1000', '3'), equals('333.34'));
      expect(loanMonthly('100', '3'), equals('33.34'));
    });
    test('exact division has no decimals', () {
      expect(loanMonthly('1000', '4'), equals('250'));
    });
    test('trailing zero is trimmed', () {
      expect(loanMonthly('100.4', '2'), equals('50.2'));
    });
    test('invalid input gives null', () {
      expect(loanMonthly('', '3'), isNull);
      expect(loanMonthly('0', '3'), isNull);
      expect(loanMonthly('100', '0'), isNull);
      expect(loanMonthly('100', '121'), isNull);
      expect(loanMonthly('100', '2.5'), isNull);
    });
  });
}
