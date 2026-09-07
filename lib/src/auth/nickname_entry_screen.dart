import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import 'auth_providers.dart';

/// First-run entry: nickname + anonymous start, with optional Google sign-in.
class NicknameEntryScreen extends ConsumerStatefulWidget {
  const NicknameEntryScreen({super.key});

  @override
  ConsumerState<NicknameEntryScreen> createState() => _NicknameEntryScreenState();
}

class _NicknameEntryScreenState extends ConsumerState<NicknameEntryScreen> {
  final _nicknameController = TextEditingController();
  bool _busy = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _startAnonymously() async {
    final nickname = _nicknameController.text.trim();
    if (nickname.isEmpty) {
      setState(() => _errorMessage = '닉네임을 입력해 주세요.');
      return;
    }
    if (nickname.length > 20) {
      setState(() => _errorMessage = '닉네임은 20자 이내로 입력해 주세요.');
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      ref.read(pendingNicknameProvider.notifier).setNickname(nickname);
      await ref.read(authRepositoryProvider).signInAnonymously();
    } catch (e) {
      ref.read(pendingNicknameProvider.notifier).setNickname(null);
      setState(() {
        _errorMessage = '시작에 실패했습니다: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _continueWithGoogle() async {
    setState(() {
      _busy = true;
      _errorMessage = null;
    });
    try {
      final nickname = _nicknameController.text.trim();
      if (nickname.isNotEmpty) {
        ref.read(pendingNicknameProvider.notifier).setNickname(nickname);
      }
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      ref.read(pendingNicknameProvider.notifier).setNickname(null);
      setState(() {
        _errorMessage = 'Google 로그인에 실패했습니다: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: kPaper,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: kPaper,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kInk.withValues(alpha: 0.28), width: 2),
                  boxShadow: const [
                    BoxShadow(color: kStampShadow, offset: Offset(5, 5), blurRadius: 0),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'SHUFFLE & PLAY',
                      style: theme.textTheme.labelLarge?.copyWith(color: kRuleTeal),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '오늘 술래',
                      style: theme.textTheme.displaySmall?.copyWith(color: kStampRed),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '닉네임만 입력하면 바로 시작할 수 있어요',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: kInk.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 28),
                    TextField(
                      controller: _nicknameController,
                      enabled: !_busy,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _startAnonymously(),
                      decoration: const InputDecoration(
                        labelText: '닉네임',
                        hintText: '술자리에서 불릴 이름',
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: _busy
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton(
                              onPressed: _startAnonymously,
                              child: const Text('시작하기'),
                            ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton(
                        onPressed: _busy ? null : _continueWithGoogle,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _GoogleMark(),
                            SizedBox(width: 12),
                            Text('Google로 계속'),
                          ],
                        ),
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: kStampRed),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFF1F1F1),
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: Color(0xFF4285F4),
          height: 1,
        ),
      ),
    );
  }
}
