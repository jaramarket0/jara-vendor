import 'package:flutter_test/flutter_test.dart';
import 'package:jara_vendor/screens/orders_screen/controller/orders_controller.dart';
import 'package:jara_vendor/screens/orders_screen/widgets/status_chip.dart';

/// Which of a vendor's lines are still theirs to work on.
///
/// Getting this wrong in either direction is bad: a live job filed under
/// Completed is unreachable (the bug that started this), and a finished
/// one filed under Active offers a "Continue" button into work that has
/// already moved on.
void main() {
  group('still the vendor\'s work -> Active', () {
    for (final status in ['pending', 'offered', 'processing', 'accepted',
                          'shopping']) {
      test(status, () {
        expect(OrdersController.isFinished(status), isFalse);
      });
    }
  });

  group('no longer the vendor\'s work -> Completed', () {
    for (final status in ['delivered', 'completed', 'cancelled', 'rejected',
                          'received']) {
      test(status, () {
        expect(OrdersController.isFinished(status), isTrue);
      });
    }

    test('unavailable -- the vendor already said they cannot source it', () {
      expect(OrdersController.isFinished('unavailable'), isTrue);
    });

    test('delivery_timeout -- pulled back and re-offered to other vendors',
        () {
      expect(OrdersController.isFinished('delivery_timeout'), isTrue,
          reason: 'this item is no longer theirs; Continue would reopen a '
              'job that has moved on');
    });
  });

  group('robustness', () {
    test('case and padding are ignored', () {
      expect(OrdersController.isFinished('  DELIVERED '), isTrue);
    });

    test('null is treated as unfinished, not finished', () {
      // Safer to show an extra card in Active than to hide a live job.
      expect(OrdersController.isFinished(null), isFalse);
    });

    test('an unknown status stays in Active', () {
      expect(OrdersController.isFinished('some_new_state'), isFalse);
    });
  });

  group('status colours distinguish the states', () {
    test('pending, processing and completed are three different colours', () {
      final pending = StatusChip.styleFor('pending').colour;
      final processing = StatusChip.styleFor('processing').colour;
      final completed = StatusChip.styleFor('completed').colour;
      expect({pending, processing, completed}.length, 3,
          reason: 'these rendered identically before');
    });

    test('a failure is not shown in the success colour', () {
      expect(StatusChip.styleFor('rejected').colour,
          isNot(StatusChip.styleFor('completed').colour));
      expect(StatusChip.styleFor('cancelled').colour,
          isNot(StatusChip.styleFor('delivered').colour));
    });

    test('an unknown status is shown verbatim, not as done', () {
      final s = StatusChip.styleFor('weird_state');
      expect(s.label, 'weird_state');
      expect(s.colour, isNot(StatusChip.styleFor('completed').colour));
    });
  });
}
