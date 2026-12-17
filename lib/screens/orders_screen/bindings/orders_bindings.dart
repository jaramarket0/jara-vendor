import 'package:get/get.dart';
import 'package:jara_vendor/screens/orders_screen/controller/orders_controller.dart';

class OrdersBindings extends Bindings {
  @override
  void dependencies() {
    OrdersController.to; // the shared, permanent instance
    // Uncomment the above line and replace with actual controller when implemented
  }
}
