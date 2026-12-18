import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/client_controller.dart';
import '../game/game_config.dart';
import '../game/game_controller.dart';
import '../game/match_state.dart';
import '../net/discovery.dart';
import 'game_view.dart';
import 'theme.dart';

/// The guest's screen: find the host's room on the wifi, type its code, play.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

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
      setState(() => _error = 'Type the address shown on phone 1.');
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
      name: 'Player 2',
    );
    if (!mounted) return;
    setState(() {
      _connecting = false;
      if (!ok) {
        _error = client.errorMessage ?? 'Could not reach that room.';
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
    final bool failed = client.link == LinkState.failed;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _leave,
        ),
        title: const Text(
          'IN THE ROOM',
          style: TextStyle(fontSize: 13, letterSpacing: 3, color: AppColors.textDim),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                failed ? Icons.link_off : Icons.wifi_tethering,
                size: 40,
                color: failed ? AppColors.danger : AppColors.good,
              ),
              const SizedBox(height: 16),
              Text(
                failed ? 'Connection lost' : 'Connected to phone 1',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                client.errorMessage ?? client.statusLine ?? 'Waiting for the host to start the round.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.textDim),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: _leave,
                child: const Text('LEAVE'),
              ),
            ],
          ),
        ),
      ),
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
          'JOIN A ROOM',
          style: TextStyle(fontSize: 13, letterSpacing: 3, color: AppColors.textDim),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: <Widget>[
            const Text(
              'ROOM CODE',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 2.4,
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
                  'ROOMS ON THIS WIFI',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 2.4,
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
                'Looking for phone 1. Keep both phones on the same wifi, and keep this screen open.',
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
                'Type the address instead',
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
                  child: const Text('CONNECT'),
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
