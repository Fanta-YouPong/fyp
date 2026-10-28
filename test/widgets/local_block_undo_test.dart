import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fyp/core/moderation/blocked_users_store.dart';
import 'package:fyp/core/widgets/local_block_action.dart';

void main() {
  testWidgets('local block applies immediately and Undo restores it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = BlockedUsersStore();
    await store.carica();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  setLocalBlockWithUndo(context, store, 'u', blocked: true),
              child: const Text('Blocca'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Blocca'));
    expect(store.bloccato('u'), isTrue);
    await tester.pumpAndSettle();
    final snack = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snack.duration, const Duration(seconds: 8));
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();
    expect(store.bloccato('u'), isFalse);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
}
