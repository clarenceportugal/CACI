import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class LanDuelService {
  static const int broadcastPort = 45932;
  static const int tcpPort = 45933;
  static const String discoveryMessage = 'CACI_DISCOVERY';
  static const String responseMessage = 'CACI_RESPONSE';

  RawDatagramSocket? _udpSocket;
  ServerSocket? _serverSocket;
  Socket? _clientSocket;
  StreamSubscription? _udpSub;
  StreamSubscription? _tcpServerSub;
  StreamSubscription? _clientSub;

  final StreamController<String> _statusController = StreamController.broadcast();
  final StreamController<Map<String, dynamic>> _messageController = StreamController.broadcast();

  Stream<String> get statusStream => _statusController.stream;
  Stream<Map<String, dynamic>> get messages => _messageController.stream;

  Future<void> startHosting() async {
    await stop();
    if (!_statusController.isClosed) {
      _statusController.add('Starting host...');
    }
    
    // Check if running on web platform
    if (kIsWeb) {
      if (!_statusController.isClosed) {
        _statusController.add('LAN features not supported on web. Use mobile app for local multiplayer.');
      }
      return;
    }
    
    _serverSocket = await ServerSocket.bind(InternetAddress.anyIPv4, tcpPort);
    if (!_statusController.isClosed) {
      _statusController.add('TCP server on ${_serverSocket!.address.address}:$tcpPort');
    }
    _tcpServerSub = _serverSocket!.listen((client) {
      _clientSocket = client;
      if (!_statusController.isClosed) {
        _statusController.add('Client connected: ${client.remoteAddress.address}');
      }
      _clientSub = client.listen((data) {
        try {
          final jsonMsg = json.decode(utf8.decode(data)) as Map<String, dynamic>;
          if (!_messageController.isClosed) {
            _messageController.add(jsonMsg);
          }
        } catch (_) {}
      }, onDone: () {
        if (!_statusController.isClosed) {
          _statusController.add('Client disconnected');
        }
      });
    });

    _udpSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, broadcastPort, reuseAddress: true, reusePort: true);
    _udpSocket!.broadcastEnabled = true;
    _udpSub = _udpSocket!.listen((event) {
      if (event == RawSocketEvent.read) {
        final dg = _udpSocket!.receive();
        if (dg == null) return;
        final msg = utf8.decode(dg.data);
        if (msg == discoveryMessage) {
          final resp = json.encode({
            'type': responseMessage,
            'host': _serverSocket!.address.address,
            'port': tcpPort,
          });
          _udpSocket!.send(utf8.encode(resp), dg.address, broadcastPort);
        }
      }
    });
    if (!_statusController.isClosed) {
      _statusController.add('Hosting discovery on UDP $broadcastPort');
    }
  }

  Future<void> discoverAndJoin({Duration timeout = const Duration(seconds: 4)}) async {
    await stop();
    if (!_statusController.isClosed) {
      _statusController.add('Scanning for host...');
    }
    
    // Check if running on web platform
    if (kIsWeb) {
      if (!_statusController.isClosed) {
        _statusController.add('LAN features not supported on web. Use mobile app for local multiplayer.');
      }
      return;
    }
    
    _udpSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    _udpSocket!.broadcastEnabled = true;
    final completer = Completer<InternetAddress>();

    _udpSub = _udpSocket!.listen((event) {
      if (event == RawSocketEvent.read) {
        final dg = _udpSocket!.receive();
        if (dg == null) return;
        try {
          final map = json.decode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (map['type'] == responseMessage) {
            if (!completer.isCompleted) {
              completer.complete(dg.address);
            }
          }
        } catch (_) {}
      }
    });

    // Broadcast discovery to the local subnet broadcast address
    final msg = utf8.encode(discoveryMessage);
    _udpSocket!.send(msg, InternetAddress('255.255.255.255'), broadcastPort);

    final hostAddress = await completer.future.timeout(timeout, onTimeout: () => InternetAddress.anyIPv4);
    if (hostAddress == InternetAddress.anyIPv4) {
      if (!_statusController.isClosed) {
        _statusController.add('No host found');
      }
      return;
    }
    if (!_statusController.isClosed) {
      _statusController.add('Found host at ${hostAddress.address}, connecting...');
    }
    _clientSocket = await Socket.connect(hostAddress, tcpPort, timeout: const Duration(seconds: 3));
    if (!_statusController.isClosed) {
      _statusController.add('Connected to host');
    }
    _clientSub = _clientSocket!.listen((data) {
      try {
        final jsonMsg = json.decode(utf8.decode(data)) as Map<String, dynamic>;
        if (!_messageController.isClosed) {
          _messageController.add(jsonMsg);
        }
      } catch (_) {}
    }, onDone: () {
      if (!_statusController.isClosed) {
        _statusController.add('Disconnected from host');
      }
    });
  }

  void send(Map<String, dynamic> message) {
    final payload = utf8.encode(json.encode(message));
    _clientSocket?.add(payload);
  }

  Future<void> stop() async {
    await _udpSub?.cancel();
    await _tcpServerSub?.cancel();
    await _clientSub?.cancel();
    _udpSocket?.close();
    await _serverSocket?.close();
    await _clientSocket?.close();
    _udpSocket = null;
    _serverSocket = null;
    _clientSocket = null;
    if (!_statusController.isClosed) {
      _statusController.add('Idle');
    }
  }

  void dispose() {
    stop();
    _statusController.close();
    _messageController.close();
  }
}


