import 'package:flutter/foundation.dart';

/// Centralized application URL configuration.
///
/// Ensures all generated QR links (tables and loyalty cards) point to the
/// Cloudflare-hosted web app (or a shop's custom Cloudflare domain) rather than
/// legacy Firebase Hosting URLs.
class AppConfig {
  /// Default Cloudflare Pages hosting URL for customer QR ordering.
  static const String defaultWebBaseUrl = 'https://coffeeshop-2aa.pages.dev';

  /// Returns true if [host] belongs to legacy Firebase Hosting domains.
  static bool isFirebaseHostingHost(String host) {
    final lower = host.trim().toLowerCase();
    return lower.endsWith('.web.app') || lower.endsWith('.firebaseapp.com');
  }

  /// Returns true if [host] is a local loopback/development host.
  static bool isLocalHost(String host) {
    final lower = host.trim().toLowerCase();
    return lower == 'localhost' ||
        lower == '127.0.0.1' ||
        lower == '0.0.0.0' ||
        lower == '::1';
  }

  /// Normalizes a user-entered base URL to `scheme://host[:port]`.
  /// Returns `null` if [raw] is empty or not a valid http/https URL.
  static String? normalizeBaseUrl(String? raw) {
    if (raw == null) return null;
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.trim().isEmpty) {
      return null;
    }

    final hasExplicitPort = uri.hasPort &&
        !((uri.scheme == 'https' && uri.port == 443) ||
            (uri.scheme == 'http' && uri.port == 80));
    final portSuffix = hasExplicitPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portSuffix';
  }

  /// Resolves the active web base URL for QR links.
  ///
  /// Priority:
  /// 1. Valid [customBaseUrl] configured by the shop (excluding empty/invalid).
  /// 2. Live Cloudflare/custom web origin when running on web (`kIsWeb`),
  ///    provided it is not localhost or a legacy Firebase Hosting domain.
  /// 3. [defaultWebBaseUrl] (`https://coffeeshop-2aa.pages.dev`).
  static String resolveWebBaseUrl({String? customBaseUrl}) {
    final normalizedCustom = normalizeBaseUrl(customBaseUrl);
    if (normalizedCustom != null) {
      return normalizedCustom;
    }

    if (kIsWeb) {
      try {
        final base = Uri.base;
        if ((base.scheme == 'http' || base.scheme == 'https') &&
            base.host.isNotEmpty &&
            !isLocalHost(base.host) &&
            !isFirebaseHostingHost(base.host)) {
          return base.origin;
        }
      } catch (_) {}
    }

    return defaultWebBaseUrl;
  }

  /// Builds the customer ordering URL for a specific table.
  static String buildTableOrderUrl(String tableId, {String? customBaseUrl}) {
    final base = resolveWebBaseUrl(customBaseUrl: customBaseUrl);
    return '$base/#/order/${Uri.encodeComponent(tableId)}';
  }

  /// Builds the customer ordering URL for a VIP loyalty card.
  static String buildLoyaltyCardOrderUrl(
    String cardCode, {
    String? customBaseUrl,
  }) {
    final base = resolveWebBaseUrl(customBaseUrl: customBaseUrl);
    return '$base/#/order?card=${Uri.encodeQueryComponent(cardCode)}';
  }
}
