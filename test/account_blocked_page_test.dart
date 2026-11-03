import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/account_status/account_status_notifier.dart';
import 'package:fyp/core/models/user_model.dart';
import 'package:fyp/core/services/auth_service.dart';
import 'package:fyp/features/account_blocked/blocked_account_page.dart';

void main() {
  testWidgets('mostra la scadenza locale completa con data e ora', (
    tester,
  ) async {
    final fineLocale = DateTime(2026, 11, 3, 9, 5);
    final fineUtc = DateTime.utc(2026, 11, 3, 9, 5);

    await tester.pumpWidget(_pagina(fineLocale));
    expect(find.text('Fino al 03/11/2026 09:05.'), findsOneWidget);

    await tester.pumpWidget(_pagina(fineUtc));
    final visualizzata = fineUtc.toLocal();
    final attesa =
        'Fino al ${visualizzata.day.toString().padLeft(2, '0')}/'
        '${visualizzata.month.toString().padLeft(2, '0')}/'
        '${visualizzata.year} '
        '${visualizzata.hour.toString().padLeft(2, '0')}:'
        '${visualizzata.minute.toString().padLeft(2, '0')}.';
    expect(find.text(attesa), findsOneWidget);
  });
}

Widget _pagina(DateTime fineAt) {
  return MaterialApp(
    home: AuthServiceScope(
      service: _AuthFinta(),
      child: AccountStatusScope(
        notifier: _AccountStatusFinto(fineAt),
        child: const BlockedAccountPage(),
      ),
    ),
  );
}

class _AccountStatusFinto extends ChangeNotifier
    implements AccountStatusNotifier {
  _AccountStatusFinto(this.fineAt);

  @override
  final DateTime fineAt;

  @override
  String get stato => 'sospeso';

  @override
  String? get motivo => null;

  @override
  bool get bloccato => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AuthFinta implements AuthService {
  @override
  Future<void> signOut() async {}

  @override
  User? get currentUser => null;

  @override
  Stream<UserModel?> getUserProfile() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
