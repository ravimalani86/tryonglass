import 'package:flutter/material.dart';
import '../models/group_tryon.dart';
import 'theme.dart';

/// Only shown when there is a real choice. Numbers correspond to the
/// ephemeral markers on the camera/photo, not recognized identities.
class PersonSelector extends StatelessWidget {
  final List<GroupFace> faces;
  final int? selectedId;
  final ValueChanged<int?> onSelect;
  final bool enabled;
  const PersonSelector(
      {super.key,
      required this.faces,
      required this.selectedId,
      required this.onSelect,
      this.enabled = true});

  @override
  Widget build(BuildContext context) {
    if (faces.isEmpty || (faces.length < 2 && selectedId == null))
      return const SizedBox.shrink();
    return SizedBox(
        height: 43,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Padding(
                padding: const EdgeInsets.only(right: 7),
                child: ChoiceChip(
                    label: Text('All • ${faces.length}'),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    selectedColor: blue.withValues(alpha: .15),
                    selected: selectedId == null,
                    onSelected: enabled ? (_) => onSelect(null) : null)),
            for (final face in faces)
              Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      selectedColor: blue.withValues(alpha: .15),
                      label: Text('Person ${face.number}'),
                      selected: selectedId == face.id,
                      onSelected: enabled ? (_) => onSelect(face.id) : null))
          ]),
        ));
  }
}
