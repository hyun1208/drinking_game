import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../auth/nickname_entry_screen.dart';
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
          return const NicknameEntryScreen();
        }
        final pendingNickname = ref.read(pendingNicknameProvider);
        final nickname = (pendingNickname != null && pendingNickname.isNotEmpty)
            ? pendingNickname
            : (user.displayName?.trim().isNotEmpty == true
                ? user.displayName!.trim()
                : '익명');
        return _EnsureProfile(
          uid: user.uid,
          nickname: nickname,
          googleDisplayName: user.isAnonymous ? null : (user.displayName ?? nickname),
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
    required this.nickname,
    this.googleDisplayName,
    this.photoUrl,
  });

  final String uid;
  final String nickname;
  final String? googleDisplayName;
  final String? photoUrl;

  @override
  ConsumerState<_EnsureProfile> createState() => _EnsureProfileState();
}

class _EnsureProfileState extends ConsumerState<_EnsureProfile> {
  Object? _error;
  var _ready = false;

  @override
  void initState() {
    super.initState();
    _createProfile();
  }

  Future<void> _createProfile() async {
    if (mounted) {
      setState(() {
        _error = null;
        _ready = false;
      });
    }
    try {
      await ref.read(profileRepositoryProvider).createProfileIfNotExists(
            uid: widget.uid,
            nickname: widget.nickname,
            googleDisplayName: widget.googleDisplayName,
            photoUrl: widget.photoUrl,
          );
      ref.read(pendingNicknameProvider.notifier).setNickname(null);
      if (mounted) {
        setState(() => _ready = true);
      }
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
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return const HomeScreen();
  }
}
