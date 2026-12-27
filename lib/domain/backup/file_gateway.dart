import 'dart:typed_data';

class PickedFile {
  const PickedFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

/// Where backups go in and out: the user's own files. Implemented with the
/// platform's save/open dialogs; faked in tests.
abstract interface class FileGateway {
  /// Returns true if the user saved the file, false if they cancelled.
  Future<bool> save(String fileName, Uint8List bytes);
  Future<PickedFile?> pick();
}
