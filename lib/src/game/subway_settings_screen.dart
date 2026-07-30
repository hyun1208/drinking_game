import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../room/room_lobby_screen.dart';
import '../room/room_providers.dart';
import 'default_subway_stations.dart';
import 'game_rules_actions.dart';
import 'subway_providers.dart';

class SubwaySettingsScreen extends ConsumerStatefulWidget {
  const SubwaySettingsScreen({required this.code, super.key});

  final String code;

  @override
  ConsumerState<SubwaySettingsScreen> createState() => _SubwaySettingsScreenState();
}

class _SubwaySettingsScreenState extends ConsumerState<SubwaySettingsScreen> {
  late String _lineName;
  bool _isStarting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _lineName = defaultSubwayStations.keys.first;
  }

  Future<void> _start() async {
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });
    try {
      final participants = await ref.read(roomParticipantsProvider(widget.code).future);
      if (participants.isEmpty) {
        setState(() => _errorMessage = '참가자가 없습니다.');
        return;
      }
      await ref.read(subwayRepositoryProvider).startGame(
            code: widget.code,
            lineName: _lineName,
            participantUids: participants.map((p) => p.uid).toList(),
          );
      if (mounted) {
        Navigator.of(context).popUntil(ModalRoute.withName(roomLobbyRouteName));
      }
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('지하철 게임 설정'),
        actions: gameRulesAppBarActions(
          context: context,
          gameId: 'subway',
          title: '지하철 게임',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              children: [
                const Text('노선'),
                const Spacer(),
                DropdownButton<String>(
                  value: _lineName,
                  items: [
                    for (final line in defaultSubwayStations.keys)
                      DropdownMenuItem(value: line, child: Text(line)),
                  ],
                  onChanged: (v) => setState(() => _lineName = v ?? _lineName),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '유효 역 ${defaultSubwayStations[_lineName]?.length ?? 0}개 '
                '(목록에 있는 역만 인정)',
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isStarting ? null : _start,
                child: Text(_isStarting ? '시작 중…' : '시작'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
