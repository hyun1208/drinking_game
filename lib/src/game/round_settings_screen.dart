import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'default_missions.dart';
import 'game_providers.dart';
import 'game_rules_actions.dart';
import 'mission_checklist.dart';

class RoundSettingsScreen extends ConsumerStatefulWidget {
  const RoundSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<RoundSettingsScreen> createState() => _RoundSettingsScreenState();
}

class _RoundSettingsScreenState extends ConsumerState<RoundSettingsScreen> {
  int _totalRounds = 1;
  int _pickTimeLimitSec = 20;
  bool _allowDuplicateMissions = true;
  bool _isStarting = false;
  String? _errorMessage;
  final _customMissionController = TextEditingController();
  final Set<String> _selectedMissions = {};
  bool _selectionInitialized = false;

  @override
  void dispose() {
    _customMissionController.dispose();
    super.dispose();
  }

  void _ensureSelectionInitialized(List<String>? customMissions) {
    // Don't latch until the room stream has actually delivered its first
    // snapshot -- seeding from an empty placeholder here would permanently
    // leave real custom missions unchecked once they arrive.
    if (_selectionInitialized || customMissions == null) return;
    _selectedMissions
      ..addAll(defaultMissions)
      ..addAll(customMissions);
    _selectionInitialized = true;
  }

  Future<void> _addCustomMission() async {
    final text = _customMissionController.text.trim();
    if (text.isEmpty) return;
    await ref.read(roomRepositoryProvider).addCustomMission(code: widget.code, missionText: text);
    setState(() {
      _selectedMissions.add(text);
      _customMissionController.clear();
    });
  }

  Future<void> _removeCustomMission(String text) async {
    await ref
        .read(roomRepositoryProvider)
        .removeCustomMission(code: widget.code, missionText: text);
    setState(() {
      _selectedMissions.remove(text);
    });
  }

  Future<void> _start() async {
    if (_selectedMissions.isEmpty) {
      setState(() => _errorMessage = '미션을 하나 이상 선택해주세요.');
      return;
    }
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(gameRepositoryProvider).startGame(
            code: widget.code,
            totalRounds: _totalRounds,
            pickTimeLimitSec: _pickTimeLimitSec,
            allowDuplicateMissions: _allowDuplicateMissions,
            missionPool: _selectedMissions.toList(),
          );
      if (mounted) Navigator.of(context).popUntil(ModalRoute.withName(roomLobbyRouteName));
    } catch (e) {
      debugPrint('RoundSettingsScreen startGame error: $e');
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomProvider(widget.code)).value;
    _ensureSelectionInitialized(room?.customMissions);
    final customMissions = room?.customMissions ?? const <String>[];
    final allMissions = [...customMissions, ...defaultMissions];

    return Scaffold(
      appBar: AppBar(
        title: const Text('게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'cardDraw',
          title: '카드 뽑기',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('라운드 수'),
                const Spacer(),
                IconButton(
                  onPressed: _totalRounds > 1 ? () => setState(() => _totalRounds--) : null,
                  icon: const Icon(Icons.remove),
                ),
                Text('$_totalRounds'),
                IconButton(
                  onPressed: () => setState(() => _totalRounds++),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            Row(
              children: [
                const Text('제한시간(초)'),
                Expanded(
                  child: Slider(
                    value: _pickTimeLimitSec.toDouble(),
                    min: 10,
                    max: 30,
                    divisions: 20,
                    label: '$_pickTimeLimitSec',
                    onChanged: (value) => setState(() => _pickTimeLimitSec = value.round()),
                  ),
                ),
                Text('$_pickTimeLimitSec'),
              ],
            ),
            SwitchListTile(
              title: const Text('미션 중복 허용'),
              value: _allowDuplicateMissions,
              onChanged: (value) => setState(() => _allowDuplicateMissions = value),
            ),
            Expanded(
              child: MissionChecklist(
                allMissions: allMissions,
                customMissions: customMissions,
                selectedMissions: _selectedMissions,
                onToggle: (mission, checked) => setState(() {
                  if (checked) {
                    _selectedMissions.add(mission);
                  } else {
                    _selectedMissions.remove(mission);
                  }
                }),
                onSelectAll: () => setState(() => _selectedMissions.addAll(allMissions)),
                onDeselectAll: () => setState(() => _selectedMissions.clear()),
                onRemoveCustomMission: _removeCustomMission,
                customMissionController: _customMissionController,
                onAddCustomMission: _addCustomMission,
              ),
            ),
            const SizedBox(height: 24),
            if (_isStarting)
              const CircularProgressIndicator()
            else
              ElevatedButton(onPressed: _start, child: const Text('시작')),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
