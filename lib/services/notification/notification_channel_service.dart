import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/subscription_config.dart';
import '../../features/admin/models/admin_models.dart';
import '../billing/billing_service.dart';

class NotificationChannelService extends ChangeNotifier {
  static final NotificationChannelService _instance =
      NotificationChannelService._internal();
  factory NotificationChannelService() => _instance;
  NotificationChannelService._internal();

  static const MethodChannel _androidChannel =
      MethodChannel('com.pkcoffee.shop/notifications');

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final BillingService _billingService = BillingService();

  final StreamController<AdminNotificationModel> _incomingPushController =
      StreamController<AdminNotificationModel>.broadcast();

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notifSub;

  List<AdminNotificationModel> _allActiveNotifications = [];
  Set<String> _seenTokens = {};
  Set<String> _readTokens = {};
  String? _activeUid;
  bool _initialized = false;
  bool _prefsLoaded = false;

  Stream<AdminNotificationModel> get onIncomingPush =>
      _incomingPushController.stream;

  List<AdminNotificationModel> get notifications {
    final user = _auth.currentUser;
    if (user == null ||
        SubscriptionConfig.isSuperAdminEmail(user.email) ||
        _billingService.isSuperAdmin) {
      return const [];
    }
    final isPro = _billingService.isProActive;
    return _allActiveNotifications
        .where((n) => n.matchesUser(isProActive: isPro))
        .toList();
  }

  List<AdminNotificationModel> get unreadNotifications => notifications
      .where((n) => !_readTokens.contains(n.deliveryToken))
      .toList();

  int get unreadCount => unreadNotifications.length;

  AdminNotificationModel? get latestUnreadBannerNotification {
    final unread = unreadNotifications;
    if (unread.isEmpty) return null;
    return unread.first;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    _billingService.addListener(_onBillingChanged);
    await _requestAndroidPermissionIfNeeded();

    _authSub = _auth.authStateChanges().listen((user) {
      _handleAuthChange(user);
    });

    await _handleAuthChange(_auth.currentUser);
  }

  void _onBillingChanged() {
    notifyListeners();
  }

  Future<void> _requestAndroidPermissionIfNeeded() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _androidChannel.invokeMethod<bool>('requestPermission');
    } catch (e) {
      debugPrint('Notification permission request skipped: $e');
    }
  }

  Future<void> _handleAuthChange(User? user) async {
    await _notifSub?.cancel();
    _notifSub = null;
    _allActiveNotifications = [];
    _seenTokens = {};
    _readTokens = {};
    _prefsLoaded = false;
    _activeUid = user?.uid;

    if (user == null || SubscriptionConfig.isSuperAdminEmail(user.email)) {
      notifyListeners();
      return;
    }

    await _loadPrefsForUser(user.uid);
    _listenToNotifications();
  }

  Future<void> _loadPrefsForUser(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    _seenTokens =
        (prefs.getStringList('seen_admin_notif_tokens_$uid') ?? const [])
            .toSet();
    _readTokens =
        (prefs.getStringList('read_admin_notif_tokens_$uid') ?? const [])
            .toSet();
    _prefsLoaded = true;
  }

  Future<void> _savePrefs() async {
    final uid = _activeUid;
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'seen_admin_notif_tokens_$uid',
      _seenTokens.toList(),
    );
    await prefs.setStringList(
      'read_admin_notif_tokens_$uid',
      _readTokens.toList(),
    );
  }

  void _listenToNotifications() {
    _notifSub = _firestore
        .collection('admin_notifications')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .listen((snap) async {
      final list = snap.docs
          .map(AdminNotificationModel.fromDoc)
          .toList()
        ..sort((a, b) {
          final aTime = a.pushedAt ?? a.createdAt ?? DateTime(2000);
          final bTime = b.pushedAt ?? b.createdAt ?? DateTime(2000);
          return bTime.compareTo(aTime);
        });

      _allActiveNotifications = list;

      if (_prefsLoaded) {
        final matching = notifications;
        final newlyArrived = <AdminNotificationModel>[];
        for (final item in matching) {
          final token = item.deliveryToken;
          if (!_seenTokens.contains(token)) {
            _seenTokens.add(token);
            newlyArrived.add(item);
          }
        }
        if (newlyArrived.isNotEmpty) {
          await _savePrefs();
          final newest = newlyArrived.first;
          _incomingPushController.add(newest);
          await showSystemPushNotification(newest);
        }
      }

      notifyListeners();
    }, onError: (e) {
      debugPrint('Error listening to admin_notifications: $e');
    });
  }

  Future<void> showSystemPushNotification(AdminNotificationModel notif) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final bodyText = notif.promoCode != null
          ? '${notif.message} (প্রোমো কোড: ${notif.promoCode})'
          : notif.message;
      await _androidChannel.invokeMethod<bool>('showNotification', {
        'id': notif.deliveryToken.hashCode & 0x7fffffff,
        'title': notif.title,
        'body': bodyText,
      });
    } catch (e) {
      debugPrint('System push notification failed: $e');
    }
  }

  Future<void> markAsRead(AdminNotificationModel notif) async {
    final token = notif.deliveryToken;
    if (_readTokens.add(token)) {
      await _savePrefs();
      notifyListeners();
    }
  }

  Future<void> markAllAsRead() async {
    bool changed = false;
    for (final notif in notifications) {
      if (_readTokens.add(notif.deliveryToken)) {
        changed = true;
      }
    }
    if (changed) {
      await _savePrefs();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _notifSub?.cancel();
    _billingService.removeListener(_onBillingChanged);
    _incomingPushController.close();
    super.dispose();
  }
}
