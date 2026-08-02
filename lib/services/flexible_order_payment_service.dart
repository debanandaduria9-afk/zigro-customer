import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_cashfree_pg_sdk/api/cferrorresponse/cferrorresponse.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../config/api_constants.dart';
import '../config/app_config.dart';
import 'api_service.dart';

class FlexibleOrderPaymentService {
  FlexibleOrderPaymentService({ApiService? api}) : _api = api ?? ApiService() {
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onRazorpaySuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onRazorpayError);
    _cashfree.setCallback(_onCashfreeSuccess, _onCashfreeError);
  }

  final ApiService _api;
  final Razorpay _razorpay = Razorpay();
  final CFPaymentGatewayService _cashfree = CFPaymentGatewayService();
  Completer<bool>? _completion;

  Future<bool> pay({required int orderId, required String gateway}) async {
    _completion = Completer<bool>();
    final response = await _api.post(
      ApiConstants.orderPay(orderId),
      data: {'gateway': gateway},
    );
    if (response['success'] != true) {
      throw StateError(response['message']?.toString() ?? 'Payment could not start.');
    }

    final data = Map<String, dynamic>.from(response['data'] ?? const {});
    final resolved = data['gateway']?.toString().toLowerCase() ?? gateway;
    if (resolved == 'razorpay') {
      _razorpay.open({
        'key': data['key'],
        'amount': data['amount'],
        'currency': data['currency'] ?? 'INR',
        'name': AppConfig.appName,
        'description': 'Order payment',
        'order_id': data['order_id'],
      });
    } else if (resolved == 'stripe') {
      await _payStripe(data);
    } else if (resolved == 'cashfree') {
      _payCashfree(data);
    } else {
      throw StateError('Unsupported payment gateway: $resolved');
    }

    return _completion!.future;
  }

  Future<Map<String, dynamic>?> paymentStatus(int orderId) async {
    final response = await _api.get(ApiConstants.orderPaymentStatus(orderId));
    if (response['success'] == true && response['data'] is Map) {
      return Map<String, dynamic>.from(response['data']);
    }
    return null;
  }

  Future<void> _payStripe(Map<String, dynamic> data) async {
    final secret = data['client_secret']?.toString();
    if (secret == null || secret.isEmpty) {
      throw StateError('Stripe payment session is missing.');
    }
    final key = data['publishable_key']?.toString();
    if (key != null && key.isNotEmpty) {
      Stripe.publishableKey = key;
      await Stripe.instance.applySettings();
    }
    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        paymentIntentClientSecret: secret,
        merchantDisplayName: AppConfig.appName,
        style: ThemeMode.system,
        googlePay: const PaymentSheetGooglePay(merchantCountryCode: 'IN'),
      ),
    );
    await Stripe.instance.presentPaymentSheet();
    _complete(true);
  }

  void _payCashfree(Map<String, dynamic> data) {
    final gatewayOrderId = data['order_id']?.toString();
    final sessionId = data['payment_session_id']?.toString();
    if (gatewayOrderId == null || sessionId == null) {
      throw StateError('Cashfree payment session is missing.');
    }
    final environment = data['environment']?.toString() == 'sandbox'
        ? CFEnvironment.SANDBOX
        : CFEnvironment.PRODUCTION;
    final session = CFSessionBuilder()
        .setEnvironment(environment)
        .setOrderId(gatewayOrderId)
        .setPaymentSessionId(sessionId)
        .build();
    _cashfree.doPayment(CFWebCheckoutPaymentBuilder().setSession(session).build());
  }

  void _onRazorpaySuccess(PaymentSuccessResponse _) => _complete(true);

  void _onRazorpayError(PaymentFailureResponse _) => _complete(false);

  void _onCashfreeSuccess(String _) => _complete(true);

  void _onCashfreeError(CFErrorResponse _, String __) => _complete(false);

  void _complete(bool value) {
    if (!(_completion?.isCompleted ?? true)) _completion!.complete(value);
  }

  void dispose() {
    _razorpay.clear();
  }
}
