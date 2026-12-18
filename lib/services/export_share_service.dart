import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Kontrak berbagi file — memudahkan pengujian dengan fake.
abstract interface class ExportShareApi {
  Future<String> saveAndShare({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? subject,
  });
}

/// Menyimpan file ke disk sementara lalu membuka share sheet.
class ExportShareService implements ExportShareApi {
  @override
  Future<String> saveAndShare({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? subject,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: mimeType)],
      subject: subject,
    );
    return file.path;
  }
}
