import 'dart:convert';
import 'dart:developer' as myLog;
import 'package:circular_countdown_timer/circular_countdown_timer.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:jara_vendor/screens/orders_screen/models/vendor_order_item.dart';
import 'package:jara_vendor/data/apiClient/apiClient.dart';
import 'package:jara_vendor/screens/orders_screen/controller/orders_controller.dart';
import 'package:jara_vendor/screens/orders_screen/models/models.dart';
import 'package:overlay_kit/overlay_kit.dart';
import 'package:jara_vendor/utils/app_feedback.dart';

class JobCompletedController extends GetxController {
  // RxBool isStarted = false.obs;
  // RxBool isAccepted = false.obs;
  // RxBool isRejected = false.obs;
  // final RxBool isCompleted = false.obs;
  OrdersController get controller => OrdersController.to;
  ApiClient apiClient = ApiClient(const Duration(seconds: 60 * 5));
  final CountDownController countDownController = CountDownController();
  // The delivery window (the timer's full length) and how much of it has
  // already gone. This controller is shared by every job opened, so both are
  // set afresh each time the screen opens -- see prepareTimer.
  static const int defaultWindowSeconds = 20 * 60;
  RxInt remainingSeconds = defaultWindowSeconds.obs;
  RxInt elapsedSeconds = 0.obs;

  /// Set the timer up for [item]: from the server's own deadline when the job
  /// was already accepted, so leaving the screen or killing the app doesn't
  /// reset the vendor's clock. Returns whether it should run now.
  bool prepareTimer(VendorOrderItem item) {
    final start = item.vendorAt;
    final end = item.deliveryDeadline;
    // The window is deadline minus acceptance. A backend that doesn't send
    // the deadline still sends vendor_at, so fall back to the standard
    // window rather than showing a fresh, idle timer.
    final window = start == null
        ? 0
        : end != null
            ? end.difference(start).inSeconds
            : defaultWindowSeconds;
    if (window <= 0) {
      remainingSeconds.value = defaultWindowSeconds;
      elapsedSeconds.value = 0;
      return false;
    }
    remainingSeconds.value = window;
    elapsedSeconds.value =
        DateTime.now().difference(start!).inSeconds.clamp(0, window);
    return true;
  }

  Future<void> acceptOrder(
      String itemId, int vendorId, VendorOrderItem myData) async {
    OverlayLoadingProgress.start(circularProgressColor: Colors.amber);

    try {
      var response = await apiClient.acceptedOrders(itemId, vendorId);
      if (response.statusCode == 200 || response.statusCode == 201) {
        OverlayLoadingProgress.stop();
        myData.isAccepted.value = true;
        //isAccepted.value = true;
        // Take the window from the server so a later resume matches it.
        try {
          final item = jsonDecode(response.body)['data'];
          if (item is Map) {
            myData.vendorAt = parseServerTime(item['vendor_at']);
            myData.deliveryDeadline = parseServerTime(item['delivery_deadline']);
          }
        } catch (_) {}
        prepareTimer(myData);
        // The timer widget is rebuilt for the new window; start it after.
        WidgetsBinding.instance
            .addPostFrameCallback((_) => countDownController.start());
        controller.fetchOrders();
        controller.fetchAcceptedOrders();
        AppFeedback.showApiError(response);
      } else {
        OverlayLoadingProgress.stop();
        AppFeedback.showApiError(response);
      }
    } catch (e) {
      OverlayLoadingProgress.stop();
      myLog.log(e.toString());
    } finally {
      OverlayLoadingProgress.stop();
    }
  }

  Future<void> rejectOrder(
      String itemId, int vendorId, VendorOrderItem myData) async {
    OverlayLoadingProgress.start(circularProgressColor: Colors.amber);

    try {
      var response = await apiClient.rejectedOrders(itemId, vendorId);
      if (response.statusCode == 200 || response.statusCode == 201) {
        OverlayLoadingProgress.stop();
        myData.isRejected.value = true;
        //isRejected.value = true;
        //countDownController.start();
        controller.fetchOrders();
        controller.fetchAcceptedOrders();
        AppFeedback.showApiError(response);
      } else {
        OverlayLoadingProgress.stop();
        AppFeedback.showApiError(response);
      }
    } catch (e) {
      OverlayLoadingProgress.stop();
      myLog.log(e.toString());
    } finally {
      OverlayLoadingProgress.stop();
    }
  }

  Future<bool> deliverOrder(String itemId) async {
    OverlayLoadingProgress.start(circularProgressColor: Colors.amber);

    try {
      var response = await apiClient.deliverOrder(itemId);
      if (response.statusCode == 200 || response.statusCode == 201) {
        OverlayLoadingProgress.stop();
        controller.fetchAcceptedOrders();
        AppFeedback.showApiError(response);
        return true;
      } else {
        OverlayLoadingProgress.stop();
        AppFeedback.showApiError(response);
        return false;
      }
    } catch (e) {
      OverlayLoadingProgress.stop();
      myLog.log(e.toString());
      AppFeedback.showError(e);
      return false;
    } finally {
      OverlayLoadingProgress.stop();
    }
  }
}
