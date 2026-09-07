import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import 'auth_providers.dart';

/// Optional Google-only sign-in surface (also reachable from [NicknameEntryScreen]).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _isSigningIn = false;
  String? _errorMessage;

  Future<void> _handleSignIn() async {
    setState(() {
      _isSigningIn = true;
      _errorMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } catch (e) {
      setState(() {
        _errorMessage = '로그인에 실패했습니다: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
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
                      'Google 계정으로 계속',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: kInk.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: _isSigningIn
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton(
                              onPressed: _handleSignIn,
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
