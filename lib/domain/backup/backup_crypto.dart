import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class BackupCryptoException implements Exception {
  const BackupCryptoException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// AES-256-GCM with a key derived from the user's passphrase (PBKDF2-HMAC-SHA256).
///
/// The envelope is self-describing JSON so the iteration count can be raised
/// later without breaking old backups. The header is bound to the ciphertext
/// as associated data, so tampering with it makes decryption fail.
class BackupCrypto {
  const BackupCrypto({this.iterations = defaultIterations});

  static const defaultIterations = 200000;
  static const format = 'smart-savings-backup-enc';
  static const version = 1;

  final int iterations;

  /// Cryptographically secure random bytes.
  static Uint8List randomBytes(int n) {
    final r = Random.secure();
    return Uint8List.fromList([for (var i = 0; i < n; i++) r.nextInt(256)]);
  }

  static bool looksEncrypted(Uint8List bytes) {
    try {
      final j = jsonDecode(utf8.decode(bytes));
      return j is Map && j['format'] == format;
    } catch (_) {
      return false;
    }
  }

  Future<SecretKey> _derive(String passphrase, List<int> salt, int iter) =>
      Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iter,
        bits: 256,
      ).deriveKeyFromPassword(password: passphrase, nonce: salt);

  static List<int> _aad(Map<String, Object?> header) =>
      utf8.encode(jsonEncode(header));

  Future<Uint8List> encrypt(Uint8List plain, String passphrase) async {
    if (passphrase.length < 8) {
      throw const BackupCryptoException(
        'Use a passphrase of at least 8 characters.',
      );
    }
    final algo = AesGcm.with256bits();
    final salt = randomBytes(16);
    final nonce = algo.newNonce();
    final key = await _derive(passphrase, salt, iterations);
    final header = <String, Object?>{
      'format': format,
      'v': version,
      'kdf': 'pbkdf2-sha256',
      'iter': iterations,
      'salt': base64Encode(salt),
      'cipher': 'aes-256-gcm',
      'nonce': base64Encode(nonce),
    };
    final box = await algo.encrypt(
      plain,
      secretKey: key,
      nonce: nonce,
      aad: _aad(header),
    );
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          ...header,
          'ct': base64Encode(box.concatenation(nonce: false)),
        }),
      ),
    );
  }

  Future<Uint8List> decrypt(Uint8List envelope, String passphrase) async {
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(envelope)) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupCryptoException('This is not a valid backup file.');
    }
    if (j['format'] != format) {
      throw const BackupCryptoException('This is not an encrypted backup.');
    }
    if (j['v'] != version || j['kdf'] != 'pbkdf2-sha256') {
      throw const BackupCryptoException(
        'This backup was made by a newer version of the app.',
      );
    }
    try {
      final header = <String, Object?>{
        for (final k in [
          'format',
          'v',
          'kdf',
          'iter',
          'salt',
          'cipher',
          'nonce',
        ])
          k: j[k],
      };
      final iter = j['iter'] as int;
      if (iter < 1000 || iter > 5000000) {
        throw const BackupCryptoException('This backup file is damaged.');
      }
      final nonce = base64Decode(j['nonce'] as String);
      final key = await _derive(
        passphrase,
        base64Decode(j['salt'] as String),
        iter,
      );
      final box = SecretBox.fromConcatenation(
        base64Decode(j['ct'] as String),
        nonceLength: 0,
        macLength: 16,
      );
      final clear = await AesGcm.with256bits().decrypt(
        SecretBox(box.cipherText, nonce: nonce, mac: box.mac),
        secretKey: key,
        aad: _aad(header),
      );
      return Uint8List.fromList(clear);
    } on BackupCryptoException {
      rethrow;
    } on SecretBoxAuthenticationError {
      throw const BackupCryptoException(
        'Wrong passphrase, or the file was changed.',
      );
    } catch (_) {
      throw const BackupCryptoException('This backup file is damaged.');
    }
  }

  /// Encrypts with a raw 256-bit key (used for phone-to-phone transfer where a
  /// fresh random key travels in the QR code instead of a passphrase).
  static Future<Uint8List> encryptWithKey(
    Uint8List plain,
    List<int> key,
  ) async {
    final algo = AesGcm.with256bits();
    final box = await algo.encrypt(plain, secretKey: SecretKey(key));
    return Uint8List.fromList(box.concatenation());
  }

  static Future<Uint8List> decryptWithKey(Uint8List data, List<int> key) async {
    try {
      final algo = AesGcm.with256bits();
      final box = SecretBox.fromConcatenation(
        data,
        nonceLength: 12,
        macLength: 16,
      );
      return Uint8List.fromList(
        await algo.decrypt(box, secretKey: SecretKey(key)),
      );
    } catch (_) {
      throw const BackupCryptoException(
        'The transferred data could not be verified.',
      );
    }
  }
}
