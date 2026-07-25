import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  Future<void> _start() async {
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
