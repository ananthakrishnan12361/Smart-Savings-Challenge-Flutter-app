import 'dart:convert';

import 'package:equatable/equatable.dart';

class PairingException implements Exception {
  const PairingException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What the QR code carries: where to connect and the one-time secrets. It
/// never contains any savings data; the data itself travels encrypted over
/// the local network and can only be opened with [key].
class TransferPairing extends Equatable {
  const TransferPairing({
    required this.host,
    required this.port,
    required this.token,
    required this.key,
  });

  final String host;
  final int port;

  /// One-time token the receiver must present.
  final String token;

  /// Fresh random 256-bit key, used once.
  final List<int> key;

  static const scheme = 'smartsavings';

  String encode() => Uri(
    scheme: scheme,
    host: 'pair',
    queryParameters: {
      'v': '1',
      'h': host,
      'p': '$port',
      't': token,
      'k': base64Url.encode(key),
    },
  ).toString();

  factory TransferPairing.decode(String text) {
    final Uri u;
    try {
      u = Uri.parse(text.trim());
    } catch (_) {
      throw const PairingException('This is not a transfer code.');
    }
    if (u.scheme != scheme ||
        u.host != 'pair' ||
        u.queryParameters['v'] != '1') {
      throw const PairingException(
        'This is not a transfer code from this app.',
      );
    }
    final q = u.queryParameters;
    final host = q['h'], token = q['t'], k = q['k'];
    final port = int.tryParse(q['p'] ?? '');
    if (host == null || token == null || k == null || port == null) {
      throw const PairingException('The transfer code is incomplete.');
    }
    final List<int> key;
    try {
      key = base64Url.decode(base64Url.normalize(k));
    } catch (_) {
      throw const PairingException('The transfer code is damaged.');
    }
    if (key.length != 32 || port < 1 || port > 65535 || token.isEmpty) {
      throw const PairingException('The transfer code is damaged.');
    }
    if (!isPrivateHost(host)) {
      throw const PairingException(
        'Transfers only work between devices on the same local network.',
      );
    }
    return TransferPairing(host: host, port: port, token: token, key: key);
  }

  /// Only private LAN / loopback addresses are accepted, so a malicious code
  /// can never make the app contact an arbitrary server on the internet.
  static bool isPrivateHost(String host) {
    if (host == 'localhost') return true;
    final p = host.split('.');
    if (p.length != 4) return false;
    final n = p.map(int.tryParse).toList();
    if (n.any((v) => v == null || v < 0 || v > 255)) return false;
    final a = n[0]!, b = n[1]!;
    return a == 10 ||
        a == 127 ||
        (a == 192 && b == 168) ||
        (a == 172 && b >= 16 && b <= 31);
  }

  @override
  List<Object?> get props => [host, port, token, key];
}
