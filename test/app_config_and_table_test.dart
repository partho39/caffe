import 'package:coffeeshop/core/config/app_config.dart';
import 'package:coffeeshop/models/table_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig URL resolution', () {
    test('defaults to Cloudflare Pages URL and never Firebase Hosting', () {
      final url = AppConfig.resolveWebBaseUrl();
      expect(url, 'https://coffeeshop-2aa.pages.dev');
      expect(AppConfig.isFirebaseHostingHost(Uri.parse(url).host), isFalse);
    });

    test('normalizes custom Cloudflare domains cleanly', () {
      expect(
        AppConfig.normalizeBaseUrl('menu.mycafe.com/'),
        'https://menu.mycafe.com',
      );
      expect(
        AppConfig.normalizeBaseUrl('https://order.mycafe.com/some/path'),
        'https://order.mycafe.com',
      );
      expect(
        AppConfig.normalizeBaseUrl('http://192.168.1.50:8080/'),
        'http://192.168.1.50:8080',
      );
      expect(AppConfig.normalizeBaseUrl('   '), isNull);
    });

    test('detects legacy Firebase Hosting domains', () {
      expect(AppConfig.isFirebaseHostingHost('coffeshop-b6ace.web.app'), isTrue);
      expect(
        AppConfig.isFirebaseHostingHost('coffeshop-b6ace.firebaseapp.com'),
        isTrue,
      );
      expect(AppConfig.isFirebaseHostingHost('coffeeshop-2aa.pages.dev'), isFalse);
    });

    test('builds table and loyalty card QR URLs correctly', () {
      expect(
        AppConfig.buildTableOrderUrl('tbl_123'),
        'https://coffeeshop-2aa.pages.dev/#/order/tbl_123',
      );
      expect(
        AppConfig.buildTableOrderUrl(
          'tbl_123',
          customBaseUrl: 'https://cafe.example.com/',
        ),
        'https://cafe.example.com/#/order/tbl_123',
      );
      expect(
        AppConfig.buildLoyaltyCardOrderUrl('LC-000042'),
        'https://coffeeshop-2aa.pages.dev/#/order?card=LC-000042',
      );
    });
  });

  group('TableModel.fromMap', () {
    test('falls back to docId when map id is missing or empty', () {
      final table = TableModel.fromMap({
        'id': '',
        'shopId': 'shop_1',
        'tableNumber': 5,
        'name': 'VIP 5',
        'status': 'occupied',
      }, docId: 'doc_abc');

      expect(table.id, 'doc_abc');
      expect(table.shopId, 'shop_1');
      expect(table.tableNumber, 5);
      expect(table.name, 'VIP 5');
      expect(table.status, 'occupied');
    });

    test('provides safe defaults for missing fields', () {
      final table = TableModel.fromMap({
        'tableNumber': '3',
      }, docId: 'doc_3');

      expect(table.id, 'doc_3');
      expect(table.shopId, 'default_shop');
      expect(table.tableNumber, 3);
      expect(table.name, 'Table 3');
      expect(table.status, 'available');
    });
  });
}
