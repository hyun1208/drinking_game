import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'choseong_providers.dart';
import 'default_choseong_words.dart';
import 'game_rules_actions.dart';
import 'mission_checklist.dart';

class ChoseongSettingsScreen extends ConsumerStatefulWidget {
  const ChoseongSettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<ChoseongSettingsScreen> createState() => _ChoseongSettingsScreenState();
}

class _ChoseongSettingsScreenState extends ConsumerState<ChoseongSettingsScreen> {
  int _totalRounds = 1;
  int _guessTimeLimitSec = 20;
  bool _isStarting = false;
  String? _errorMessage;
  final _customWordController = TextEditingController();
  final Set<String> _selectedWords = {};
  bool _selectionInitialized = false;

  @override
  void dispose() {
    _customWordController.dispose();
    super.dispose();
  }

  void _ensureSelectionInitialized(List<String>? customWords) {
    if (_selectionInitialized || customWords == null) return;
    _selectedWords
      ..addAll(defaultChoseongWords)
      ..addAll(customWords);
    _selectionInitialized = true;
  }

  Future<void> _addCustomWord() async {
    final text = _customWordController.text.trim();
    if (text.isEmpty) return;
    await ref.read(roomRepositoryProvider).addCustomWord(code: widget.code, word: text);
    setState(() {
      _selectedWords.add(text);
      _customWordController.clear();
    });
  }

  Future<void> _removeCustomWord(String text) async {
    await ref.read(roomRepositoryProvider).removeCustomWord(code: widget.code, word: text);
    setState(() {
      _selectedWords.remove(text);
    });
  }

  Future<void> _start() async {
    if (_selectedWords.isEmpty) {
      setState(() => _errorMessage = '단어를 하나 이상 선택해주세요.');
      return;
    }
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(choseongRepositoryProvider).startGame(
            code: widget.code,
            totalRounds: _totalRounds,
            guessTimeLimitSec: _guessTimeLimitSec,
            wordPool: _selectedWords.toList(),
          );
      if (mounted) Navigator.of(context).popUntil(ModalRoute.withName(roomLobbyRouteName));
    } catch (e) {
      debugPrint('ChoseongSettingsScreen startGame error: $e');
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(roomProvider(widget.code)).value;
    _ensureSelectionInitialized(room?.customWords);
    final customWords = room?.customWords ?? const <String>[];
    final allWords = [...customWords, ...defaultChoseongWords];

    return Scaffold(
      appBar: AppBar(
        title: const Text('훈민정음 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'choseong',
          title: '훈민정음',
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
                    value: _guessTimeLimitSec.toDouble(),
                    min: 10,
                    max: 30,
                    divisions: 20,
                    label: '$_guessTimeLimitSec',
                    onChanged: (value) => setState(() => _guessTimeLimitSec = value.round()),
                  ),
                ),
                Text('$_guessTimeLimitSec'),
              ],
            ),
            Expanded(
              child: MissionChecklist(
                allMissions: allWords,
                customMissions: customWords,
                selectedMissions: _selectedWords,
                onToggle: (word, checked) => setState(() {
                  if (checked) {
                    _selectedWords.add(word);
                  } else {
                    _selectedWords.remove(word);
                  }
                }),
                onSelectAll: () => setState(() => _selectedWords.addAll(allWords)),
                onDeselectAll: () => setState(() => _selectedWords.clear()),
                onRemoveCustomMission: _removeCustomWord,
                customMissionController: _customWordController,
                onAddCustomMission: _addCustomWord,
                title: '단어 선택',
                hintText: '새 단어',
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
