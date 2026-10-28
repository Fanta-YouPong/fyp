import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/core/widgets/app_filter_chip.dart';
import 'package:fyp/core/widgets/profile_avatar_button.dart';

void main() {
  testWidgets('avatar ink and filter chip have 48dp actual touch regions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const ProfileAvatarButton(uidOverride: ''),
              AppFilterChip(label: 'M', selected: false, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    final avatar = tester.getSize(
      find.byKey(const ValueKey('profile-avatar-button')),
    );
    expect(avatar.width, greaterThanOrEqualTo(48));
    expect(avatar.height, greaterThanOrEqualTo(48));
    final chip = tester.getSize(
      find.descendant(
        of: find.byType(AppFilterChip),
        matching: find.byType(InkWell),
      ),
    );
    expect(chip.width, greaterThanOrEqualTo(48));
    expect(chip.height, greaterThanOrEqualTo(48));
  });
}
