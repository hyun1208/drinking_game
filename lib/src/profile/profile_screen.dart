import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../theme/app_theme_id.dart';
import 'profile_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('프로필')),
      body: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('프로필을 찾을 수 없습니다.'));
          }
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('닉네임: ${profile.nickname}'),
                TextButton(
                  onPressed: () => _editNickname(context, ref, profile.uid, profile.nickname),
                  child: const Text('닉네임 변경'),
                ),
                const SizedBox(height: 16),
                const Text('테마'),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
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
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      await ref.read(authRepositoryProvider).signOut();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    child: const Text('로그아웃'),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('오류: $error')),
      ),
    );
  }
}
