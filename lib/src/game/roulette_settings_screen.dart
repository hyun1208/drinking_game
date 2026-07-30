import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'default_missions.dart';
import 'game_rules_actions.dart';
import 'mission_checklist.dart';
import 'roulette_providers.dart';
import 'roulette_round.dart';

class RouletteSettingsScreen extends ConsumerStatefulWidget {
  const RouletteSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<RouletteSettingsScreen> createState() => _RouletteSettingsScreenState();
}

class _RouletteSettingsScreenState extends ConsumerState<RouletteSettingsScreen> {
  int _totalRounds = 1;
  RouletteMode _mode = RouletteMode.personOnly;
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
    if (_mode == RouletteMode.personAndMission && _selectedMissions.isEmpty) {
      setState(() => _errorMessage = '미션을 하나 이상 선택해주세요.');
      return;
    }
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(rouletteRepositoryProvider).startGame(
            code: widget.code,
            totalRounds: _totalRounds,
            mode: _mode,
            missionPool: _selectedMissions.toList(),
          );
      if (mounted) Navigator.of(context).popUntil(ModalRoute.withName(roomLobbyRouteName));
    } catch (e) {
      debugPrint('RouletteSettingsScreen startGame error: $e');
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
        title: const Text('룰렛 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'roulette',
          title: '룰렛',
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
            RadioListTile<RouletteMode>(
              title: const Text('사람 뽑기'),
              value: RouletteMode.personOnly,
              groupValue: _mode,
              onChanged: (value) => setState(() => _mode = value!),
            ),
            RadioListTile<RouletteMode>(
              title: const Text('사람+미션 뽑기'),
              value: RouletteMode.personAndMission,
              groupValue: _mode,
              onChanged: (value) => setState(() => _mode = value!),
            ),
            if (_mode == RouletteMode.personAndMission)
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
