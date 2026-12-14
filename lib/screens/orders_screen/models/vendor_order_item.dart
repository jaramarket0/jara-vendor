import 'package:get/get.dart';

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
