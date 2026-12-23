import 'package:flutter_test/flutter_test.dart';
import 'package:cuan_mobile/core/utils/format.dart';

void main() {
  group('idr', () {
    test('formats with thousand separators', () {
      expect(idr(17105000), 'IDR 17,105,000');
    });

    test('handles zero and negative', () {
      expect(idr(0), 'IDR 0');
      expect(idr(-2500), '-IDR 2,500');
    });

    test('short form abbreviates', () {
      expect(idrCompact(2500000), 'IDR 2.5M');
      expect(idrCompact(1500000000), 'IDR 1.5B');
      expect(idrCompact(500000), 'IDR 500K');
      expect(idrCompact(999), 'IDR 999');
    });
  });

  group('monthLabel', () {
    test('formats English month names', () {
      expect(monthLabel(DateTime(2026, 1, 5)), 'January 2026');
      expect(monthLabel(DateTime(2026, 10, 14)), 'October 2026');
      expect(monthLabel(DateTime(2026, 12, 25)), 'December 2026');
    });
  });

  group('monthKey', () {
    test('pads month with zero', () {
      expect(monthKey(DateTime(2026, 3, 1)), '2026-03');
      expect(monthKey(DateTime(2026, 11, 30)), '2026-11');
    });
  });
}
