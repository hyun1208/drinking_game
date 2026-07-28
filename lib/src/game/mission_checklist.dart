import 'package:flutter/material.dart';

class MissionChecklist extends StatelessWidget {
  const MissionChecklist({
    required this.allMissions,
    required this.customMissions,
    required this.selectedMissions,
    required this.onToggle,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onRemoveCustomMission,
    required this.customMissionController,
    required this.onAddCustomMission,
    this.title = '미션 선택',
    this.hintText = '새 미션 문구',
    super.key,
  });

  final List<String> allMissions;
  final List<String> customMissions;
  final Set<String> selectedMissions;
  final void Function(String mission, bool checked) onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;
  final void Function(String mission) onRemoveCustomMission;
  final TextEditingController customMissionController;
  final VoidCallback onAddCustomMission;
  final String title;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text(title),
            const Spacer(),
            TextButton(onPressed: onSelectAll, child: const Text('전체 선택')),
            TextButton(onPressed: onDeselectAll, child: const Text('전체 취소')),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            // A plain (non-lazily-virtualized) Column is used instead of a
            // ListView so every mission tile is always built, regardless of
            // scroll position -- widget finders can locate any of them.
            child: Column(
              children: [
                for (final mission in allMissions)
                  CheckboxListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    value: selectedMissions.contains(mission),
                    onChanged: (checked) => onToggle(mission, checked ?? false),
                    title: Text(mission),
                    secondary: customMissions.contains(mission)
                        ? IconButton(
                            icon: const Icon(Icons.close),
                            tooltip: '삭제',
                            onPressed: () => onRemoveCustomMission(mission),
                          )
                        : null,
                  ),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: customMissionController,
                decoration: InputDecoration(labelText: hintText),
              ),
            ),
            TextButton(onPressed: onAddCustomMission, child: const Text('추가')),
          ],
        ),
      ],
    );
  }
}
