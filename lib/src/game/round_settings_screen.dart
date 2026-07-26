import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_providers.dart';
import 'default_missions.dart';
import 'game_providers.dart';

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
      if (mounted) Navigator.of(context).pop();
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
      appBar: AppBar(title: const Text('게임 설정')),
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
            Row(
              children: [
                const Text('미션 선택'),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => _selectedMissions.addAll(allMissions)),
                  child: const Text('전체 선택'),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedMissions.clear()),
                  child: const Text('전체 취소'),
                ),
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
                        value: _selectedMissions.contains(mission),
                        onChanged: (checked) => setState(() {
                          if (checked ?? false) {
                            _selectedMissions.add(mission);
                          } else {
                            _selectedMissions.remove(mission);
                          }
                        }),
                        title: Text(mission),
                        secondary: customMissions.contains(mission)
                            ? IconButton(
                                icon: const Icon(Icons.close),
                                tooltip: '삭제',
                                onPressed: () => _removeCustomMission(mission),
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
                    controller: _customMissionController,
                    decoration: const InputDecoration(labelText: '새 미션 문구'),
                  ),
                ),
                TextButton(
                  onPressed: _addCustomMission,
                  child: const Text('추가'),
                ),
              ],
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
