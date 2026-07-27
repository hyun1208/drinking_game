import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../profile/profile_providers.dart';
import '../profile/profile_screen.dart';
import '../room/create_room_screen.dart';
import '../room/join_room_screen.dart';
import '../room/room_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text('환영합니다, $nickname님'),
                const SizedBox(height: 24),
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
              ],
            ),
          ),
          const Divider(height: 1),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('참가 가능한 방'),
            ),
          ),
          Expanded(
            child: waitingRoomsAsync.when(
              data: (rooms) {
                if (rooms.isEmpty) {
                  return const Center(child: Text('현재 만들어진 방이 없습니다.'));
                }
                return ListView(
                  children: [
                    for (final room in rooms)
                      ListTile(
                        title: Text(room.roomName),
                        subtitle: Text('코드: ${room.code}'),
                        trailing: room.hasPassword ? const Icon(Icons.lock_outline) : null,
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
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) {
                debugPrint('HomeScreen waitingRooms error: $error');
                return Center(child: Text('오류: $error'));
              },
            ),
          ),
        ],
      ),
    );
  }
}
