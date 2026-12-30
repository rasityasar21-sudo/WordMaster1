// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.direction = TextDirection.ltr,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Card(
        elevation: 0,
        color: selected ? scheme.primaryContainer : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: ListTile(
          onTap: onTap,
          title: Text(
            title,
            textDirection: direction,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: subtitle == title ? null : Text(subtitle),
          trailing: selected
              ? Icon(Icons.check_circle, color: scheme.primary)
              : const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}
