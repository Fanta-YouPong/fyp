import 'package:flutter/material.dart';

class UserIdentityTile extends StatelessWidget {
  const UserIdentityTile({
    required this.name,
    required this.subtitle,
    this.trailing,
    super.key,
  });

  final String name;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(child: Text(name.characters.first)),
    title: Text(name),
    subtitle: Text(subtitle),
    trailing: trailing,
  );
}
