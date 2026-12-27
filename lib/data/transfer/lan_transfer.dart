import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/backup/backup_crypto.dart';
import '../../domain/transfer/pairing.dart';

/// Sender side: serves ONE encrypted backup to ONE receiver on the local
/// network, then shuts down. The server is plain HTTP on purpose: the payload
/// is AES-256-GCM encrypted with a key that only travels in the QR code.
class LanTransferServer {
  LanTransferServer._(this._server, this.pairing, this._payload);

  final HttpServer _server;
  final Uint8List _payload;
  final TransferPairing pairing;
  final _done = Completer<bool>();
  Timer? _timeout;
  int _bad = 0;

  /// Completes true once the data was delivered, false if closed first.
  Future<bool> get done => _done.future;

  /// [host] overrides the detected LAN address (used by tests).
  static Future<LanTransferServer> start(
    Uint8List backup, {
    String? host,
    Duration lifetime = const Duration(minutes: 5),
  }) async {
    final address = host ?? await _lanAddress();
    if (address == null) {
      throw const PairingException(
        'No local network found. Connect to Wi-Fi and try again.',
      );
    }
    final key = BackupCrypto.randomBytes(32);
    final token = BackupCrypto.randomBytes(16)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final server = await HttpServer.bind(address, 0);
    final pairing = TransferPairing(
      host: address,
      port: server.port,
      token: token,
      key: key,
    );
    final s = LanTransferServer._(
      server,
      pairing,
      await BackupCrypto.encryptWithKey(backup, key),
    );
    s._listen();
    s._timeout = Timer(lifetime, () => s.close());
    return s;
  }

  static Future<String?> _lanAddress() async {
    final ifaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    for (final i in ifaces) {
      for (final a in i.addresses) {
        if (TransferPairing.isPrivateHost(a.address)) return a.address;
      }
    }
    return null;
  }

  void _listen() {
    _server.listen((req) async {
      final ok =
          req.method == 'GET' &&
          req.uri.path == '/backup' &&
          req.uri.queryParameters['t'] == pairing.token;
      if (!ok) {
        req.response.statusCode = HttpStatus.forbidden;
        await req.response.close();
        if (++_bad >= 5) await close();
        return;
      }
      req.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.binary
        ..contentLength = _payload.length
        ..add(_payload);
      await req.response.close();
      if (!_done.isCompleted) _done.complete(true);
      await close();
    });
  }

  Future<void> close() async {
    _timeout?.cancel();
    if (!_done.isCompleted) _done.complete(false);
    await _server.close(force: true);
  }
}

/// Receiver side: fetch, verify and decrypt. Returns the plain backup bytes.
class LanTransferClient {
  const LanTransferClient();

  Future<Uint8List> fetch(
    TransferPairing p, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client
          .getUrl(
            Uri(
              scheme: 'http',
              host: p.host,
              port: p.port,
              path: '/backup',
              queryParameters: {'t': p.token},
            ),
          )
          .timeout(timeout);
      final res = await req.close().timeout(timeout);
      if (res.statusCode != HttpStatus.ok) {
        throw const PairingException(
          'The other phone refused the transfer. Start it again there.',
        );
      }
      final builder = BytesBuilder();
      await for (final chunk in res.timeout(timeout)) {
        builder.add(chunk);
      }
      return await BackupCrypto.decryptWithKey(builder.takeBytes(), p.key);
    } on SocketException {
      throw const PairingException(
        'Could not reach the other phone. Check both are on the same Wi-Fi.',
      );
    } on TimeoutException {
      throw const PairingException('The other phone did not answer in time.');
    } finally {
      client.close(force: true);
    }
  }
}
