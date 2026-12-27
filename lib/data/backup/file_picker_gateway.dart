import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../domain/backup/file_gateway.dart';

class FilePickerGateway implements FileGateway {
  const FilePickerGateway();

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      dialogTitle: 'Save your backup',
    );
    return uri != null;
  }

  @override
  Future<PickedFile?> pick() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Choose a backup file',
    );
    if (files.isEmpty) return null;
    final f = files.first;
    return PickedFile(f.name, await f.readAsBytes());
  }
}
