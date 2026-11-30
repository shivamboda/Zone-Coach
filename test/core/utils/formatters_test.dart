import 'package:flutter_test/flutter_test.dart';
import 'package:stride_companion/core/utils/formatters.dart';

void main() {
  group('Fmt.km', () {
    test('formats metres as km with two decimals', () {
      expect(Fmt.km(0), '0.00');
      expect(Fmt.km(12403), '12.40');
      expect(Fmt.km(999), '1.00');
    });
  });

  group('Fmt.duration', () {
    test('minutes and seconds below one hour', () {
      expect(Fmt.duration(0), '0:00');
      expect(Fmt.duration(59 * 1000), '0:59');
      expect(Fmt.duration(10 * 60 * 1000), '10:00');
    });
    test('hours when needed', () {
      expect(Fmt.duration((3600 + 2 * 60 + 3) * 1000), '1:02:03');
    });
    test('truncates partial seconds', () {
      expect(Fmt.duration(1999), '0:01');
    });
  });

  group('Fmt.pace', () {
    test('formats seconds per km', () {
      expect(Fmt.pace(332), '5:32');
      expect(Fmt.pace(359.6), '6:00');
    });
    test('unknown or meaningless pace shows dashes', () {
      expect(Fmt.pace(null), '--:--');
      expect(Fmt.pace(0), '--:--');
      expect(Fmt.pace(double.nan), '--:--');
      expect(Fmt.pace(1801), '--:--');
    });
  });

  group('Fmt.paceFrom', () {
    test('computes s/km', () {
      expect(Fmt.paceFrom(metres: 5000, movingMs: 25 * 60 * 1000), 300);
    });
    test('null for tiny distances or zero time', () {
      expect(Fmt.paceFrom(metres: 5, movingMs: 1000), isNull);
      expect(Fmt.paceFrom(metres: 1000, movingMs: 0), isNull);
    });
  });

  test('shortDate', () {
    expect(Fmt.shortDate(DateTime(2026, 12, 1)), 'Tue 1 Dec');
  });
}
