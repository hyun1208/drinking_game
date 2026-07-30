import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import '../profile/profile_screen.dart';
import '../room/create_room_screen.dart';
import '../room/join_room_screen.dart';
import '../room/room_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profileAsync = ref.watch(currentUserProfileProvider);
    final nickname = profileAsync.value?.nickname ?? '';
    final waitingRoomsAsync = ref.watch(waitingRoomsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('오늘 술래'),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle_rounded, size: 28),
            tooltip: '프로필',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: AppPage(
        child: ListView(
          children: [
            const SectionLabel('TONIGHT'),
            const SizedBox(height: 6),
            Text(
              nickname.isEmpty ? '어서 오세요' : '$nickname님, 오늘 한잔?',
              style: theme.textTheme.headlineMedium?.copyWith(color: kStampRed),
            ),
            const SizedBox(height: 6),
            Text(
              '방을 만들거나 코드로 참가하세요.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CreateRoomScreen()),
                );
              },
              child: const Text('방 만들기'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const JoinRoomScreen()),
                );
              },
              child: const Text('참가하기'),
            ),
            const SizedBox(height: 36),
            const SectionLabel('테이블 위의 방'),
            const SizedBox(height: 8),
            waitingRoomsAsync.when(
              data: (rooms) {
                if (rooms.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      '현재 만들어진 방이 없습니다.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final room in rooms) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(room.roomName),
                        subtitle: Text('코드: ${room.code}'),
                        trailing: room.hasPassword
                            ? Icon(
                                Icons.lock_outline,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                              )
                            : null,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => JoinRoomScreen(
                                initialCode: room.code,
                                initialRoomName: room.roomName,
                              ),
                            ),
                          );
                        },
                      ),
                      Divider(height: 1, color: theme.dividerColor),
                    ],
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stack) {
                debugPrint('HomeScreen waitingRooms error: $error');
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text('오류: $error', textAlign: TextAlign.center),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
