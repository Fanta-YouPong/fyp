import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/features/auth/login_page.dart';

class _AuthRecorder implements AuthService {
  (String, String)? accesso;

  @override
  Future<UserCredential> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    accesso = (email, password);
    throw FirebaseAuthException(code: 'invalid-credential');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('il login conserva gli spazi della password', (tester) async {
    final auth = _AuthRecorder();
    await tester.pumpWidget(
      MaterialApp(
        home: AuthServiceScope(service: auth, child: const LoginPage()),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      '  utente@example.test  ',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      ' Segreta123 ',
    );
    await tester.ensureVisible(find.text('Accedi'));
    await tester.tap(find.text('Accedi'));
    await tester.pumpAndSettle();

    expect(auth.accesso, ('utente@example.test', ' Segreta123 '));
  });
}
