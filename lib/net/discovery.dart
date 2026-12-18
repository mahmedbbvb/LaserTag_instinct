import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../game/game_config.dart';

class DiscoveredRoom {
  final String name;
  final String address;
  final int port;
  final DateTime lastSeen;

  const DiscoveredRoom({
    required this.name,
    required this.address,
    required this.port,
    required this.lastSeen,
  });

  String get key => '$address:$port';
}

/// Listens for the host's UDP beacon so the guest does not have to type an IP.
class RoomScanner {
  RawDatagramSocket? _socket;
  Timer? _pruneTimer;
  final Map<String, DiscoveredRoom> _rooms = <String, DiscoveredRoom>{};
  final StreamController<List<DiscoveredRoom>> _controller =
      StreamController<List<DiscoveredRoom>>.broadcast();

  Stream<List<DiscoveredRoom>> get rooms => _controller.stream;
  List<DiscoveredRoom> get snapshot {
    final List<DiscoveredRoom> list = _rooms.values.toList();
    list.sort((DiscoveredRoom a, DiscoveredRoom b) => a.name.compareTo(b.name));
    return list;
  }

  String? lastError;

  Future<void> start() async {
    if (_socket != null) return;
    try {
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        GameConfig.discoveryPort,
        reuseAddress: true,
        reusePort: true,
      );
    } on SocketException {
      try {
        _socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          GameConfig.discoveryPort,
          reuseAddress: true,
        );
      } on SocketException catch (e) {
        lastError = 'Could not listen for rooms: $e';
        return;
      }
    }
    _socket!.listen(_onEvent);
    _pruneTimer = Timer.periodic(const Duration(seconds: 1), (_) => _prune());
  }

  void _onEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    final Datagram? datagram = _socket?.receive();
    if (datagram == null) return;
    Map<String, dynamic>? payload;
    try {
      final Object? decoded = jsonDecode(utf8.decode(datagram.data));
      if (decoded is Map<String, dynamic>) payload = decoded;
    } catch (_) {
      return;
    }
    if (payload == null) return;
    if (payload['app'] != 'lasertag') return;
    if ((payload['v'] as num?)?.toInt() != GameConfig.protocolVersion) return;
    final int? port = (payload['port'] as num?)?.toInt();
    if (port == null) return;
    final String name = (payload['name'] as String?) ?? 'LaserTag room';
    final DiscoveredRoom room = DiscoveredRoom(
      name: name,
      address: datagram.address.address,
      port: port,
      lastSeen: DateTime.now(),
    );
    _rooms[room.key] = room;
    if (!_controller.isClosed) _controller.add(snapshot);
  }

  void _prune() {
    final DateTime cutoff = DateTime.now().subtract(GameConfig.roomTimeout);
    final int before = _rooms.length;
    _rooms.removeWhere((_, DiscoveredRoom room) => room.lastSeen.isBefore(cutoff));
    if (_rooms.length != before && !_controller.isClosed) {
      _controller.add(snapshot);
    }
  }

  Future<void> stop() async {
    _pruneTimer?.cancel();
    _pruneTimer = null;
    _socket?.close();
    _socket = null;
    _rooms.clear();
    await _controller.close();
  }
}

/// Every IPv4 address this phone has on the wifi, for the host screen.
Future<List<String>> localIPv4Addresses() async {
  final List<String> result = <String>[];
  try {
    final List<NetworkInterface> interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    for (final NetworkInterface interface in interfaces) {
      for (final InternetAddress address in interface.addresses) {
        if (address.type == InternetAddressType.IPv4) {
          result.add(address.address);
        }
      }
    }
  } catch (_) {
    // No interfaces readable: the screen shows a fallback message.
  }
  result.sort();
  return result;
}
