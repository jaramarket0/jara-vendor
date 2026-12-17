import 'package:jara_vendor/screens/orders_screen/models/vendor_order_item.dart';
import 'dart:convert';

import 'package:get/get.dart';

OrderModel orderModelFromJson(String x)=> OrderModel.fromJson(jsonDecode(x));


class OrderModel {
  bool? status;
  String? message;
  List<Data>? data;

  OrderModel({this.status, this.message, this.data});

  OrderModel.fromJson(Map<String, dynamic> json) {
    status = json['status'];
    message = json['message'];
    if (json['data'] != null && json['data']['data'] != null) {
  data = <Data>[];
  json['data']['data'].forEach((v) {
    data!.add(Data.fromJson(v));
  });
}
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['status'] = this.status;
    data['message'] = this.message;
    if (this.data != null) {
      data['data'] = this.data!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Data implements VendorOrderItem {
  int? itemId;
  String? customer;
  String? orderReference;
  String? ingredientName;
  String? productName;
  String? orderDate;
  String? name;
  String? price;
  String? amount;
  String? orderRemarks;
  String? orderAudio;
  String? unit;
  String? marketName;
  @override
  DateTime? vendorAt;
  @override
  DateTime? deliveryDeadline;
  int? quantity;
  String? imageUrl;
  String? status;
  RxBool isAccepted;
  RxBool isRejected;
  RxBool isCompleted;
  RxBool isStarted;
  dynamic vendor;

  String get displayCustomer => customer ?? 'Customer';
  String get displayName => ingredientName ?? name ?? 'N/A';
  String get displayOrderId => orderReference ?? itemId?.toString() ?? 'N/A';

  Data({
    this.itemId,
    this.customer,
    this.orderReference,
    this.ingredientName,
    this.productName,
    this.orderDate,
    this.name,
    this.price,
    this.amount,
    this.orderRemarks,
    this.orderAudio,
    this.unit,
    this.quantity,
    this.imageUrl,
    this.status,
    this.vendor,
  })  : isAccepted = RxBool(false),
        isRejected = RxBool(false),
        isCompleted = RxBool(false),
        isStarted = RxBool(false);

  Data.fromJson(Map<String, dynamic> json)
      : isAccepted = RxBool(false),
        isRejected = RxBool(false),
        isCompleted = RxBool(false),
        isStarted = RxBool(false) {
    itemId = json['id'] ?? json['item_id'] ?? json['ingredient_id'];
    customer = json['customer_name'] ?? json['customer'];
    orderReference = json['order_reference'] ?? json['order_no'];
    ingredientName = json['ingredient_name'];
    productName = json['product_name'];
    orderDate = json['created_at'] ?? json['order_date'];
    name = json['name'];
    price = json['price'];
    amount = json['amount'];
    orderRemarks = json['order_remarks'];
    orderAudio = json['order_audio'];
    unit = json['unit'];
    marketName = json['market_name'];
    vendorAt = parseServerTime(json['vendor_at']);
    deliveryDeadline = parseServerTime(json['delivery_deadline']);
    quantity = json['quantity'];
    imageUrl = json['image_url'];
    status = json['status'];
    vendor = json['vendor'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = itemId;
    data['customer_name'] = customer;
    data['order_reference'] = orderReference;
    data['ingredient_name'] = ingredientName;
    data['product_name'] = productName;
    data['order_date'] = orderDate;
    data['name'] = name;
    data['price'] = price;
    data['amount'] = amount;
    data['order_remarks'] = orderRemarks;
    data['order_audio'] = orderAudio;
    data['unit'] = unit;
    data['market_name'] = marketName;
    data['vendor_at'] = vendorAt?.toIso8601String();
    data['delivery_deadline'] = deliveryDeadline?.toIso8601String();
    data['quantity'] = quantity;
    data['image_url'] = imageUrl;
    data['status'] = status;
    data['vendor'] = vendor;
    return data;
  }
}



class Vendor {
  int? id;
  String? name;
  String? email;
  String? phoneNumber;

  Vendor({this.id, this.name, this.email, this.phoneNumber});

  Vendor.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    name = json['name'];
    email = json['email'];
    phoneNumber = json['phone_number'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['id'] = this.id;
    data['name'] = this.name;
    data['email'] = this.email;
    data['phone_number'] = this.phoneNumber;
    return data;
  }
}
