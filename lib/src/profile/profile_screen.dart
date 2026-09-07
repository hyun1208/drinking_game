import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../theme/app_theme_id.dart';
import 'profile_providers.dart';

enum _AnonLogoutChoice { cancel, linkGoogle, signOut }

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _linking = false;
  String? _linkError;

  Future<void> _editNickname(
    BuildContext context,
    WidgetRef ref,
    String uid,
    String currentNickname,
  ) async {
    final controller = TextEditingController(text: currentNickname);
    final newNickname = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('닉네임 변경'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('저장'),
          ),
        ],
      ),
    );

    if (newNickname != null && newNickname.isNotEmpty && newNickname != currentNickname) {
      await ref.read(profileRepositoryProvider).updateNickname(uid: uid, nickname: newNickname);
    }
  }

  Future<void> _linkGoogle() async {
    setState(() {
      _linking = true;
      _linkError = null;
    });
    try {
      final uidBefore = ref.read(authRepositoryProvider).currentUser?.uid;
      await ref.read(authRepositoryProvider).linkWithGoogle();
      final uidAfter = ref.read(authRepositoryProvider).currentUser?.uid;
      if (uidBefore != null && uidAfter != null && uidBefore != uidAfter) {
        throw StateError('계정 연결 후 uid가 바뀌었습니다.');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google 계정이 연결되었습니다. 기록이 유지됩니다.')),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'credential-already-in-use') {
        await _handleCredentialAlreadyInUse();
      } else {
        setState(() {
          _linkError = '연결에 실패했습니다: ${e.message ?? e.code}';
        });
      }
    } catch (e) {
      setState(() {
        _linkError = '연결에 실패했습니다: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _linking = false);
      }
    }
  }

  Future<void> _handleCredentialAlreadyInUse() async {
    if (!mounted) return;
    final switchAccount = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('이미 연결된 Google 계정'),
        content: const Text(
          '이미 이 앱에 연결된 Google 계정입니다. '
          '지금 익명 기록을 버리고 그 계정으로 로그인할까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('그 계정으로 로그인'),
          ),
        ],
      ),
    );
    if (switchAccount != true || !mounted) return;

    await ref.read(authRepositoryProvider).signOut();
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _linkError = 'Google 로그인에 실패했습니다: $e';
        });
      }
    }
  }

  Future<void> _signOut({required bool isAnonymous}) async {
    if (isAnonymous) {
      final choice = await showDialog<_AnonLogoutChoice>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('로그아웃'),
          content: const Text(
            '로그아웃하면 이 익명 계정과 닉네임·기록이 사라지고 되돌릴 수 없습니다. '
            'Google 계정으로 저장하시겠어요?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(_AnonLogoutChoice.cancel),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_AnonLogoutChoice.linkGoogle),
              child: const Text('Google로 저장하기'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_AnonLogoutChoice.signOut),
              child: const Text('로그아웃'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (choice == null || choice == _AnonLogoutChoice.cancel) return;
      if (choice == _AnonLogoutChoice.linkGoogle) {
        await _linkGoogle();
        return;
      }
    }

    await ref.read(authRepositoryProvider).signOut();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final user = ref.watch(authStateChangesProvider).value;
    final isAnonymous = user?.isAnonymous ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('프로필')),
      body: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('프로필을 찾을 수 없습니다.'));
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  Text('닉네임: ${profile.nickname}', textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () => _editNickname(context, ref, profile.uid, profile.nickname),
                    child: const Text('닉네임 변경'),
                  ),
                  if (isAnonymous) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: _linking
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton(
                              onPressed: _linkGoogle,
                              child: const Text('Google 계정으로 저장하기'),
                            ),
                    ),
                    if (kIsWeb) ...[
                      const SizedBox(height: 8),
                      Text(
                        '카카오톡·인앱 브라우저에서는 Google 연결이 막힐 수 있어요. '
                        '문제가 있으면 Chrome에서 열어 주세요.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (_linkError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _linkError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ],
                  ],
                  const SizedBox(height: 16),
                  const Text('테마', textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('네온 파티'),
                        selected: profile.themeId == AppThemeId.neonParty,
                        onSelected: (_) => ref.read(profileRepositoryProvider).updateTheme(
                              uid: profile.uid,
                              themeId: AppThemeId.neonParty,
                              isDarkMode: profile.isDarkMode,
                            ),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('미니멀 클린'),
                        selected: profile.themeId == AppThemeId.minimalClean,
                        onSelected: (_) => ref.read(profileRepositoryProvider).updateTheme(
                              uid: profile.uid,
                              themeId: AppThemeId.minimalClean,
                              isDarkMode: profile.isDarkMode,
                            ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    title: const Text('다크 모드'),
                    value: profile.isDarkMode,
                    onChanged: (value) => ref.read(profileRepositoryProvider).updateTheme(
                          uid: profile.uid,
                          themeId: profile.themeId,
                          isDarkMode: value,
                        ),
                  ),
                  const SizedBox(height: 16),
                  if (isAnonymous) ...[
                    Text(
                      '익명 계정은 로그아웃하면 복구할 수 없고, 기기 간에 공유되지 않습니다.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _signOut(isAnonymous: isAnonymous),
                      child: const Text('로그아웃'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('오류: $error')),
      ),
    );
  }
}
