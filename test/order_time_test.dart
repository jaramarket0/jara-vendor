import 'package:flutter_test/flutter_test.dart';
import 'package:jara_vendor/screens/orders_screen/models/vendor_order_item.dart';

void main() {
  final now = DateTime(2026, 12, 17, 9, 30);

  test('day headings for grouped order lists', () {
    expect(orderDayLabel(DateTime(2026, 12, 17, 0, 1), now: now), 'Today');
    expect(orderDayLabel(DateTime(2026, 12, 16, 23, 59), now: now), 'Yesterday');
    expect(orderDayLabel(DateTime(2026, 12, 15, 12), now: now), 'Tue, 15 Dec 2026');
  });

  test('card time and server timestamps', () {
    expect(formatOrderTime(DateTime(2026, 12, 17, 18, 5)), '17 Dec, 6:05 PM');
    final t = parseServerTime('2026-12-17T18:05:40.831785+01:00')!;
    expect(t.toUtc(), DateTime.utc(2026, 12, 17, 17, 5, 40, 831, 785));
    expect(parseServerTime(null), isNull);
  });

  test('day and time on the order details screen', () {
    expect(formatOrderDayTime(DateTime(2026, 12, 17, 18, 5), now: now), 'Today, 6:05 PM');
    expect(formatOrderDayTime(DateTime(2026, 12, 15, 9, 0), now: now),
        'Tue, 15 Dec 2026, 9:00 AM');
  });
}
