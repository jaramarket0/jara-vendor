// The app theme makes ElevatedButtons infinitely wide by default
// (minimumSize: Size(double.infinity, 56)). A button without a width limit
// on an order card crashed the whole Active tab, so render it with that theme.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:jara_vendor/screens/orders_screen/controller/orders_controller.dart';
import 'package:jara_vendor/screens/orders_screen/models/accepted_order.dart';
import 'package:jara_vendor/screens/orders_screen/orders_screen.dart';

void main() {
  testWidgets('Active tab renders an order under the app button theme', (tester) async {
    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString().split('\n').first);
    final c = OrdersController.to;
    await tester.binding.setSurfaceSize(const Size(400, 900));
    await tester.pumpWidget(GetMaterialApp(
      theme: ThemeData(
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 56)),
        ),
      ),
      home: const OrdersScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    c.acceptedData.value = [AcceptedData.fromJson({
      "id": 853, "status": "processing", "quantity": 1, "price": "1000.00",
      "unit": "cup", "amount": "1000.00", "ingredient_name": "Crab",
      "order_reference": "ORD-5N0TD3ZE3YR8", "customer_name": "Daniel Ekwere",
      "vendor_at": "2026-12-17T18:05:40.831785+01:00",
      "delivery_deadline": "2026-12-17T18:25:40.831785+01:00",
      "market_name": "Akpan Andem Market"})];
    c.isloadingAccpted.value = false;
    await tester.tap(find.text('Active'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    FlutterError.onError = old;
    expect(find.text('Continue'), findsOneWidget);
    // The live countdown badge (this deadline has passed, so "Time up").
    expect(find.text('Time up'), findsOneWidget);
    expect(errors, isEmpty);
    // Unmount so the badge's one-second ticker is cancelled.
    await tester.pumpWidget(const SizedBox());
  });
}
