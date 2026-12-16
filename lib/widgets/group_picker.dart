import 'package:flutter/material.dart';

import '../models/dart_group.dart';

const phoneOnly = 'This phone only';

/// Picks one of [groups], or null for games that stay on this phone.
class GroupPicker extends StatelessWidget {
  final String label;
  final List<DartGroup> groups;
  final String? selected;
  final ValueChanged<String?> onChanged;

  const GroupPicker({
    super.key,
    required this.label,
    required this.groups,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: selected,
          isExpanded: true,
          isDense: true,
          items: [
            for (final group in groups)
              DropdownMenuItem(
                value: group.code,
                child: Text(group.name, overflow: TextOverflow.ellipsis),
              ),
            const DropdownMenuItem(value: null, child: Text(phoneOnly)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}
