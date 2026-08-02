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

class AssistantOrderPaymentService {
  AssistantOrderPaymentService({ApiService? api}) : _api = api ?? ApiService() {
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onRazorpaySuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onRazorpayError);
    _cashfree.setCallback(_onCashfreeSuccess, _onCashfreeError);
  }

  final ApiService _api;
  final Razorpay _razorpay = Razorpay();
  final CFPaymentGatewayService _cashfree = CFPaymentGatewayService();
  Completer<bool>? _completion;
  int? _orderId;
  String? _cashfreeOrderId;

  Future<bool> pay({required int orderId, required String provider}) async {
    _orderId = orderId;
    _completion = Completer<bool>();
    try {
      final response = await _api.post(ApiConstants.createPayment, data: {
        'order_id': orderId,
        'payment_method': provider,
      });
      if (response['success'] != true) {
        throw StateError(response['message']?.toString() ?? 'Payment could not start.');
      }
      final data = Map<String, dynamic>.from(response['data'] ?? const {});
      final resolved = data['payment_method']?.toString() ?? provider;
      if (resolved == 'razorpay') {
        _razorpay.open({
          'key': data['key'],
          'amount': data['amount'],
          'currency': data['currency'] ?? 'INR',
          'name': AppConfig.appName,
          'description': 'AI assisted order payment',
          'order_id': data['order_id'],
        });
      } else if (resolved == 'stripe') {
        await _payStripe(orderId, data);
      } else if (resolved == 'cashfree') {
        _payCashfree(data);
      } else {
        throw StateError('Unsupported payment gateway: $resolved');
      }
    } catch (_) {
      _complete(false);
      rethrow;
    }
    return _completion!.future;
  }

  Future<void> _payStripe(int orderId, Map<String, dynamic> data) async {
    final secret = data['client_secret']?.toString();
    if (secret == null || secret.isEmpty) throw StateError('Stripe payment session is missing.');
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
    final paymentIntentId = secret.split('_secret_').first;
    final response = await _api.post(ApiConstants.verifyPayment, data: {
      'order_id': orderId,
      'payment_method': 'stripe',
      'payment_id': paymentIntentId,
      'stripe_payment_intent_id': paymentIntentId,
    });
    _complete(response['success'] == true);
  }

  void _payCashfree(Map<String, dynamic> data) {
    final gatewayOrderId = data['order_id']?.toString();
    final sessionId = data['payment_session_id']?.toString();
    if (gatewayOrderId == null || sessionId == null) {
      throw StateError('Cashfree payment session is missing.');
    }
    _cashfreeOrderId = gatewayOrderId;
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

  Future<void> _onRazorpaySuccess(PaymentSuccessResponse result) async {
    final response = await _api.post(ApiConstants.verifyPayment, data: {
      'order_id': _orderId,
      'payment_method': 'razorpay',
      'payment_id': result.paymentId,
      'razorpay_order_id': result.orderId,
      'razorpay_signature': result.signature,
    });
    _complete(response['success'] == true);
  }

  void _onRazorpayError(PaymentFailureResponse _) => _complete(false);

  Future<void> _onCashfreeSuccess(String orderId) async {
    final response = await _api.post(ApiConstants.verifyPayment, data: {
      'order_id': _orderId,
      'payment_method': 'cashfree',
      'payment_id': _cashfreeOrderId ?? orderId,
    });
    _complete(response['success'] == true);
  }

  void _onCashfreeError(CFErrorResponse _, String __) => _complete(false);

  void _complete(bool value) {
    if (!(_completion?.isCompleted ?? true)) _completion!.complete(value);
  }

  void dispose() {
    _razorpay.clear();
  }
}
