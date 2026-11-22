import 'package:flutter_test/flutter_test.dart';
import 'package:kh_costs/main.dart';

void main() {
  test('מספרים', () {
    expect(fmtN(6843), '6,843');
    expect(fmtMoney(245817.4), '₪245,817');
    expect(parseNum('₪1,250.5'), 1250.5);
    expect(parseNum(''), null);
    expect(parseNum('abc')!.isNaN, true);
  });
}
