import 'dart:convert';

import 'package:get/get.dart';
import 'package:jara_vendor/data/apiClient/apiClient.dart';
import 'package:jara_vendor/screens/orders_screen/models/accepted_order.dart';
import 'package:jara_vendor/screens/orders_screen/models/models.dart';
import 'dart:developer' as myLog;
import 'package:jara_vendor/utils/app_feedback.dart';

class OrdersController extends GetxController {
  /// The one shared instance. The Orders tabs, the Home "job in progress"
  /// list and the job screen must all read and refresh the SAME lists: with
  /// separate copies (a global Get.put, a route lazyPut, and GetX deleting
  /// whichever was tied to a closed route) a job accepted in one place never
  /// showed up in another. Permanent, so GetX never disposes it.
  static OrdersController get to => Get.isRegistered<OrdersController>()
      ? Get.find<OrdersController>()
      : Get.put(OrdersController(), permanent: true);

  ApiClient apiClient = ApiClient(Duration(seconds: 60 * 5));

  OrderModel orderModel = OrderModel();
  AcceptedOrderModel acceptedOrderModel = AcceptedOrderModel();
  RxList<Data> availableData = <Data>[].obs;

  RxList<AcceptedData> acceptedData = <AcceptedData>[].obs;

  /// Work the vendor is in the middle of, split out from work that is
  /// finished.
  ///
  /// These used to share one list behind a tab labelled "History", so a
  /// vendor's LIVE job sat among completed ones with nothing marking it
  /// out -- and since the card had no action, a job they had walked away
  /// from was effectively lost. Active work deserves its own tab.
  ///
  /// Only work still being fulfilled. Once delivered, an item moves to
  /// Completed (its chip still says "Delivered" until QA completes it).
  List<AcceptedData> get activeOrders => acceptedData
      .where((o) => !isFinished(o.status))
      .toList();

  List<AcceptedData> get completedOrders => acceptedData
      .where((o) => isFinished(o.status))
      .toList();

  /// Is this line finished AS FAR AS THIS VENDOR IS CONCERNED?
  ///
  /// These are OrderItem statuses, not order statuses -- /vendor/orders/
  /// accepted serializes OrderItem rows, so the order-level 'received'
  /// never reaches here. It is listed anyway so that if the payload ever
  /// widens, a completed order cannot land in Active.
  ///
  /// The two that matter are easy to miss:
  ///   unavailable      -- the vendor already said they cannot source it.
  ///   delivery_timeout -- the vendor missed the delivery window and the
  ///                       item was PULLED BACK and re-offered to other
  ///                       vendors (see reopen_after_delivery_timeout).
  /// Neither is still this vendor's work, so neither may appear in Active
  /// with a Continue button inviting them back into a job that has moved
  /// on without them.
  static bool isFinished(String? status) {
    const done = {
      'completed',
      'delivered',
      'cancelled',
      'rejected',
      'unavailable',
      'delivery_timeout',
      'received',
    };
    return done.contains((status ?? '').toLowerCase().trim());
  }

  RxBool isLoadingOrders = false.obs;
  RxBool isloadingAccpted = false.obs;

  fetchOrderByCondition() {
    if (availableData.isNotEmpty) return;
    fetchOrders();
  }

  fetchAcceptedOrderByCondition() {
    if (acceptedData.isNotEmpty) return;
    fetchAcceptedOrders();
  }

  Future<void> fetchOrders() async {
    isLoadingOrders.value = true;
    try {
      var response = await apiClient.fetchorders();

      if (response.statusCode == 201 || response.statusCode == 200) {
        isLoadingOrders.value = false;
        myLog.log('Response: ${response.body}');
        myLog.log('Status Code: ${response.statusCode}');
        orderModel = orderModelFromJson(response.body);
        availableData.value = orderModel.data ?? [];
      } else {
        isLoadingOrders.value = false;
        AppFeedback.showApiError(response);
        myLog.log(jsonDecode(response.body));
      }
    } catch (e) {
      isLoadingOrders.value = false;
      AppFeedback.showError(e);
      myLog.log(e.toString());
    } finally {
      isLoadingOrders.value = false;
    }
  }

  Future<void> fetchAcceptedOrders() async {
    isloadingAccpted.value = true;
    try {
      var response = await apiClient.fetchAcceptedOrders();

      if (response.statusCode == 201 || response.statusCode == 200) {
        isloadingAccpted.value = false;
        acceptedOrderModel = acceptedOrderModelFromJson(response.body);
        acceptedData.value = acceptedOrderModel.data ?? [];
      } else {
        isloadingAccpted.value = false;
        AppFeedback.showApiError(response);
        myLog.log(jsonDecode(response.body));
      }
    } catch (e) {
      myLog.log(e.toString());
      isloadingAccpted.value = false;
      AppFeedback.showError(e);
      myLog.log(e.toString());
    } finally {
      isloadingAccpted.value = false;
    }
  }
}
