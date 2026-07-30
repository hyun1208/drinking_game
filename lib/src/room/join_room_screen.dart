import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_providers.dart';
import '../profile/profile_providers.dart';
import '../widgets/app_page.dart';
import 'room_lobby_screen.dart';
import 'room_providers.dart';
import 'room_repository.dart';

class JoinRoomScreen extends ConsumerStatefulWidget {
  const JoinRoomScreen({this.initialCode, this.initialRoomName, super.key});

  final String? initialCode;
  final String? initialRoomName;

  @override
  ConsumerState<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends ConsumerState<JoinRoomScreen> {
  late final _codeController = TextEditingController(text: widget.initialCode ?? '');
  final _passwordController = TextEditingController();
  bool _isJoining = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _codeController.text.trim();
    final password = _passwordController.text.trim();
    final uid = ref.read(authStateChangesProvider).value?.uid;
    final nickname = ref.read(currentUserProfileProvider).value?.nickname;
    if (uid == null || nickname == null) return;

    setState(() {
      _isJoining = true;
      _errorMessage = null;
    });
    try {
      await ref.read(roomRepositoryProvider).joinRoom(
            code: code,
            uid: uid,
            nickname: nickname,
            password: password.isEmpty ? null : password,
          );
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: roomLobbyRouteName),
            builder: (_) => RoomLobbyScreen(code: code),
          ),
        );
      }
    } on RoomNotFoundException catch (e) {
      debugPrint('JoinRoomScreen joinRoom error: $e');
      setState(() => _errorMessage = e.toString());
    } on RoomNotJoinableException catch (e) {
      debugPrint('JoinRoomScreen joinRoom error: $e');
      setState(() => _errorMessage = e.toString());
    } on RoomPasswordIncorrectException catch (e) {
      debugPrint('JoinRoomScreen joinRoom error: $e');
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) {
        setState(() => _isJoining = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch (rather than only read-on-demand) so these StreamProviders are
    // subscribed as soon as this screen is built. Without this, the first
    // `ref.read` inside `_join()` would race the underlying auth/profile
    // streams: on the very first subscription the value is still
    // `AsyncLoading` (null) until a microtask/frame lets it resolve, causing
    // the join action to bail out with no uid/nickname available.
    ref.watch(authStateChangesProvider);
    ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('방 참가')),
      body: AppPage(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SectionLabel('JOIN TABLE'),
            const SizedBox(height: 12),
            if (widget.initialRoomName != null) ...[
              Text(
                '선택한 방: ${widget.initialRoomName}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '방 코드'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: '비밀번호 (해당하는 경우)'),
            ),
            const SizedBox(height: 16),
            if (_isJoining)
              const CircularProgressIndicator()
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _join,
                  child: const Text('참가하기'),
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
