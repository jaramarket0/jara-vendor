import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

/// A server timestamp as local time, or null.
DateTime? parseServerTime(dynamic raw) =>
    raw is String ? DateTime.tryParse(raw)?.toLocal() : null;

/// When delivery is due: the server's deadline, or -- from a backend that
/// doesn't send one -- acceptance plus the standard 20-minute window. The
/// job screen's timer uses the same rule, so the two never disagree.
DateTime? deliveryDueAt(VendorOrderItem item) =>
    item.deliveryDeadline ?? item.vendorAt?.add(const Duration(minutes: 20));

/// "17 Dec, 6:05 PM" -- a time on an order card.
String formatOrderTime(DateTime t) => DateFormat('d MMM, h:mm a').format(t);

/// "Today, 6:05 PM" / "Yesterday, 9:10 AM" / "Tue, 15 Dec 2026, 6:05 PM".
String formatOrderDayTime(DateTime t, {DateTime? now}) =>
    '${orderDayLabel(t, now: now)}, ${DateFormat('h:mm a').format(t)}';

/// Day heading for grouped lists: Today, Yesterday, or "Mon, 15 Dec 2026".
String orderDayLabel(DateTime t, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final day = DateUtils.dateOnly(t);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat('EEE, d MMM yyyy').format(t);
}

/// Where the vendor takes an order: our store at the item's market.
String dropOffLabel(String? marketName) =>
    (marketName == null || marketName.trim().isEmpty)
        ? 'Jara Market Store'
        : 'Jara Market Store, ${marketName.trim()}';

/// What the job screen needs from an order line, whichever list it came
/// from.
///
/// A vendor's work exists in two shapes: `Data` for an offer that is still
/// available, and `AcceptedData` for one they have already taken. The job
/// screen used to hard-cast to `Data`, so an accepted order could not be
/// opened at all -- a vendor who left the screen, or whose app closed, had
/// no route back to the job they were in the middle of. It simply sat in
/// the list as "processing" with nothing to tap.
///
/// Typing the screen against this instead lets either shape open it, and
/// the compiler enforces that both keep providing what it reads.
abstract interface class VendorOrderItem {
  String get displayCustomer;
  String get displayName;
  String get displayOrderId;

  int? get itemId;
  String? get imageUrl;
  String? get price;
  String? get unit;

  /// When the customer placed the order (server timestamp string).
  String? get orderDate;

  /// The market the item was offered at; null for e.g. an admin assignment.
  String? get marketName;

  /// When this vendor accepted, and when delivery is due. Together they let
  /// the job screen resume its timer where it really is, after the vendor
  /// leaves the screen or the app is killed. Settable because accepting
  /// fills them in from the response.
  abstract DateTime? vendorAt;
  abstract DateTime? deliveryDeadline;

  /// The buyer's note and voice note for the whole order.
  String? get orderRemarks;
  String? get orderAudio;

  /// Where this line is in the vendor's own workflow. Observable because
  /// the job screen flips them as the vendor works, without a refetch.
  RxBool get isAccepted;
  RxBool get isRejected;
  RxBool get isCompleted;
  RxBool get isStarted;
}
