import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/app_check/app_check_config.dart';

void main() {
  group('appCheckPlanFor', () {
    test('debug ⇒ provider di debug', () {
      final p = appCheckPlanFor(isDebug: true, webSiteKey: '');
      expect(p.useDebug, isTrue);
      expect(p.webKeyMancante, isFalse);
    });

    test('release senza chiave web ⇒ webKeyMancante', () {
      final p = appCheckPlanFor(isDebug: false, webSiteKey: '');
      expect(p.useDebug, isFalse);
      expect(p.webKeyMancante, isTrue);
    });

    test('release con chiave ⇒ provider reali, chiave presente', () {
      final p = appCheckPlanFor(isDebug: false, webSiteKey: 'site-key');
      expect(p.useDebug, isFalse);
      expect(p.webKeyMancante, isFalse);
    });
  });
}
