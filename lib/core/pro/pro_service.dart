import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/cuan_api.dart';

/// Local cache key for entitlement state.
const _kProKey = 'cuan.pro.entitlement';

/// PayPal subscription plan ID — set this to the plan ID you create in
/// PayPal Developer Dashboard → Subscriptions → Plans.
/// Format: P-XXXXXXXXXXXXXXXXXXXXXXXX
const kPayPalPlanId = 'P-REPLACE_WITH_YOUR_PLAN_ID';

/// Price shown on the paywall — keep in sync with PayPal plan.
const kProPriceUsd = '\$4.99 / month';

/// Manages the "Cuan Pro" entitlement.
///
/// The purchase flow works like this:
///   1. App calls [createSubscriptionUrl] → backend creates a PayPal
///      subscription and returns the approval URL.
///   2. App opens the URL via url_launcher (browser or PayPal app).
///   3. PayPal redirects back to the return URL registered in the backend.
///   4. App calls [verifySubscription] with the subscription ID returned
///      in the redirect to confirm entitlement with the backend.
///
/// The backend is responsible for all PayPal API calls; the Flutter app
/// never touches PayPal credentials directly.
class ProService {
  ProService._();
  static final ProService instance = ProService._();

  final ValueNotifier<bool> isPro = ValueNotifier(false);
  final ValueNotifier<bool> loading = ValueNotifier(false);

  bool _initialized = false;

  /// Call once from [main] after [WidgetsFlutterBinding.ensureInitialized].
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final prefs = await SharedPreferences.getInstance();
    isPro.value = prefs.getBool(_kProKey) ?? false;
    // Silently verify server-side entitlement on startup.
    await _syncEntitlement();
  }

  /// Ask the backend to create a PayPal subscription and return the
  /// PayPal approval URL for the user to open.
  Future<String> createSubscriptionUrl() async {
    final res = await api.dio.post('/api/pro/create-subscription', data: {
      'planId': kPayPalPlanId,
      'returnUrl': 'https://cuan-core.akudong85.workers.dev/api/pro/return',
      'cancelUrl': 'https://cuan-core.akudong85.workers.dev/api/pro/cancel',
    });
    final url = res.data['data']['approvalUrl'] as String?;
    if (url == null || url.isEmpty) {
      throw Exception('Could not create PayPal checkout session.');
    }
    return url;
  }

  /// After the user approves on PayPal and the browser returns, call this
  /// with the subscription ID from the redirect query parameter
  /// (`subscription_id`) to verify and activate Pro locally.
  Future<void> verifySubscription(String subscriptionId) async {
    loading.value = true;
    try {
      final res = await api.dio.post('/api/pro/verify-subscription', data: {
        'subscriptionId': subscriptionId,
      });
      final active = res.data['data']['active'] == true;
      await _setEntitlement(active);
    } finally {
      loading.value = false;
    }
  }

  /// Silently re-check entitlement with the server (called on app start
  /// and when returning from the PayPal browser).
  Future<void> _syncEntitlement() async {
    try {
      final res = await api.dio.get('/api/pro/status');
      final active = res.data['data']['active'] == true;
      await _setEntitlement(active);
    } catch (_) {
      // Keep last-known state when offline.
    }
  }

  Future<void> _setEntitlement(bool active) async {
    isPro.value = active;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kProKey, active);
  }

  /// Re-sync after returning from the PayPal browser flow.
  Future<void> onReturnFromPayPal(String? subscriptionId) async {
    if (subscriptionId != null && subscriptionId.isNotEmpty) {
      await verifySubscription(subscriptionId);
    } else {
      await _syncEntitlement();
    }
  }

  void dispose() {
    isPro.dispose();
    loading.dispose();
  }
}
