import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../profile/profile_providers.dart';
import '../widgets/app_page.dart';
import 'room_lobby_screen.dart';
import 'room_providers.dart';

class CreateRoomScreen extends ConsumerStatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  ConsumerState<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends ConsumerState<CreateRoomScreen> {
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isCreating = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final roomName = _nameController.text.trim();
    if (roomName.isEmpty) {
      setState(() => _errorMessage = '방 이름을 입력해주세요.');
      return;
    }
    final uid = ref.read(authStateChangesProvider).value?.uid;
    final nickname = ref.read(currentUserProfileProvider).value?.nickname;
    if (uid == null || nickname == null) return;

    final password = _passwordController.text.trim();

    setState(() {
      _isCreating = true;
      _errorMessage = null;
    });
    try {
      final code = await ref.read(roomRepositoryProvider).createRoom(
            hostUid: uid,
            hostNickname: nickname,
            roomName: roomName,
            password: password.isEmpty ? null : password,
          );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            settings: const RouteSettings(name: roomLobbyRouteName),
            builder: (_) => RoomLobbyScreen(code: code),
          ),
        );
      }
    } catch (e) {
      debugPrint('CreateRoomScreen createRoom error: $e');
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch (rather than only read-on-demand) so these StreamProviders are
    // subscribed as soon as this screen is built. Without this, the first
    // `ref.read` inside `_create()` would race the underlying auth/profile
    // streams: on the very first subscription the value is still
    // `AsyncLoading` (null) until a microtask/frame lets it resolve, causing
    // the create action to bail out with no uid/nickname available.
    ref.watch(authStateChangesProvider);
    ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('방 만들기')),
      body: AppPage(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SectionLabel('NEW TABLE'),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: '방 이름'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: '비밀번호 (선택)'),
            ),
            const SizedBox(height: 16),
            if (_isCreating)
              const CircularProgressIndicator()
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _create,
                  child: const Text('만들기'),
                ),
              ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
    );
  }
}
