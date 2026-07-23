import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../auth/login_screen.dart';
import '../home/home_screen.dart';
import '../profile/profile_providers.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateChangesProvider);

    return authState.when(
      data: (user) {
        if (user == null) {
          return const LoginScreen();
        }
        return _EnsureProfile(
          uid: user.uid,
          googleDisplayName: user.displayName ?? '익명',
          photoUrl: user.photoURL,
        );
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => Scaffold(body: Center(child: Text('오류: $error'))),
    );
  }
}

class _EnsureProfile extends ConsumerStatefulWidget {
  const _EnsureProfile({
    required this.uid,
    required this.googleDisplayName,
    this.photoUrl,
  });

  final String uid;
  final String googleDisplayName;
  final String? photoUrl;

  @override
  ConsumerState<_EnsureProfile> createState() => _EnsureProfileState();
}

class _EnsureProfileState extends ConsumerState<_EnsureProfile> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    _createProfile();
  }

  Future<void> _createProfile() async {
    if (mounted) {
      setState(() => _error = null);
    }
    try {
      await ref.read(profileRepositoryProvider).createProfileIfNotExists(
            uid: widget.uid,
            googleDisplayName: widget.googleDisplayName,
            photoUrl: widget.photoUrl,
          );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('프로필 생성 실패: $_error'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _createProfile,
                child: const Text('다시 시도'),
              ),
            ],
          ),
        ),
      );
    }
    return const HomeScreen();
  }
}
