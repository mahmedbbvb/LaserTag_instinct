import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/client_controller.dart';
import '../game/game_config.dart';
import '../game/game_controller.dart';
import '../game/match_state.dart';
import '../net/discovery.dart';
import 'game_view.dart';
import 'lobby_view.dart';
import 'strings.dart';
import 'theme.dart';

/// The guest's screen: find the host's room on the wifi, type its code, play.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key, this.playerName = 'Player 2'});

  /// This player's name, typed on the home screen and remembered there.
  final String playerName;

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final TextEditingController _codeField = TextEditingController();
  final TextEditingController _addressField = TextEditingController();

  RoomScanner? _scanner;
  StreamSubscription<List<DiscoveredRoom>>? _roomSubscription;
  ClientController? _client;

  List<DiscoveredRoom> _rooms = <DiscoveredRoom>[];
  bool _scanning = false;
  bool _connecting = false;
  String? _error;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    _scanner?.stop();
    _codeField.dispose();
    _addressField.dispose();
    _client?.shutdown();
    _client?.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    final RoomScanner scanner = RoomScanner();
    _scanner = scanner;
    await scanner.start();
    _roomSubscription = scanner.rooms.listen((List<DiscoveredRoom> rooms) {
      if (!mounted) return;
      setState(() => _rooms = rooms);
    });
    if (!mounted) return;
    setState(() {
      _scanning = true;
      _scanError = scanner.lastError;
      _rooms = scanner.snapshot;
    });
  }

  String? _validateCode() {
    final String code = _codeField.text.trim();
    if (code.length != 4) return 'Type the 4-digit room code from phone 1.';
    return null;
  }

  Future<void> _connectTo(DiscoveredRoom room) async {
    final String? codeError = _validateCode();
    if (codeError != null) {
      setState(() => _error = codeError);
      return;
    }
    await _connect(room.address, room.port);
  }

  Future<void> _connectManually() async {
    final String? codeError = _validateCode();
    if (codeError != null) {
      setState(() => _error = codeError);
      return;
    }
    final String raw = _addressField.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = Ar.enterAddress);
      return;
    }
    String address = raw;
    int port = GameConfig.defaultPort;
    final int colon = raw.lastIndexOf(':');
    if (colon > 0) {
      address = raw.substring(0, colon);
      port = int.tryParse(raw.substring(colon + 1)) ?? GameConfig.defaultPort;
    }
    await _connect(address, port);
  }

  Future<void> _connect(String address, int port) async {
    setState(() {
      _connecting = true;
      _error = null;
    });
    final ClientController client = ClientController();
    _client = client;
    final bool ok = await client.connect(
      address: address,
      port: port,
      code: _codeField.text.trim(),
      name: widget.playerName,
    );
    if (!mounted) return;
    setState(() {
      _connecting = false;
      if (!ok) {
        _error = client.errorMessage ?? Ar.couldNotReach;
        _client = null;
      }
    });
    if (!ok) {
      await client.shutdown();
      client.dispose();
      return;
    }
    _roomSubscription?.cancel();
    _scanner?.stop();
    _scanner = null;
  }

  Future<void> _leave() async {
    final ClientController? client = _client;
    _client = null;
    await client?.shutdown();
    client?.dispose();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ClientController? client = _client;
    if (client != null) {
      return ListenableBuilder(
        listenable: client,
        builder: (BuildContext context, Widget? _) {
          final MatchState? state = client.state;
          if (state != null && state.phase != GamePhase.lobby) {
            return GameView(controller: client, onExit: _leave);
          }
          return _waitingRoom(client);
        },
      );
    }
    return _setup();
  }

  Widget _waitingRoom(ClientController client) {
    final MatchState? state = client.state;
    if (state == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                client.statusLine ?? Ar.waitingForPlayers,
                style: const TextStyle(fontSize: 13, color: AppColors.textDim),
              ),
            ],
          ),
        ),
      );
    }
    return LobbyView(
      controller: client,
      isHost: false,
      roomCode: _codeField.text.trim(),
      onLeave: _leave,
      scanNote: client.link == LinkState.failed
          ? (client.errorMessage ?? Ar.linkLost)
          : null,
    );
  }

  Widget _setup() {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          Ar.joinTitle,
          textDirection: TextDirection.rtl,
          style: TextStyle(fontSize: 13, color: AppColors.textDim),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: <Widget>[
            const Text(
              Ar.roomCode,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textDim,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _codeField,
              keyboardType: TextInputType.number,
              maxLength: 4,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                letterSpacing: 10,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                counterText: '',
                hintText: '0000',
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                const Text(
                  Ar.roomsOnWifi,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textDim,
                  ),
                ),
                const SizedBox(width: 8),
                if (_scanning && _rooms.isEmpty)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 1.6),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_scanError != null)
              Text(
                _scanError!,
                style: const TextStyle(fontSize: 12, color: AppColors.warn),
              )
            else if (_rooms.isEmpty)
              const Text(
                Ar.lookingForRooms,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 12, color: AppColors.textDim),
              )
            else
              ..._rooms.map(
                (DiscoveredRoom room) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.smartphone, color: AppColors.accentAlt),
                    title: Text(room.name),
                    subtitle: Text(
                      '${room.address}:${room.port}',
                      style: kMono,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _connecting ? null : () => _connectTo(room),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                Ar.typeAddress,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 12, color: AppColors.textDim),
              ),
              children: <Widget>[
                TextField(
                  controller: _addressField,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    hintText: '192.168.1.5:47800',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: _connecting ? null : _connectManually,
                  child: const Text(Ar.connect),
                ),
                const SizedBox(height: 8),
              ],
            ),
            if (_connecting) ...<Widget>[
              const SizedBox(height: 12),
              const Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
