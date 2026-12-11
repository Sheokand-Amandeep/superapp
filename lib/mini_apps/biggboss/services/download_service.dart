import 'package:flutter/services.dart';

class DownloadService {
  static const MethodChannel _platform =
      MethodChannel('app.bb20linkfinder/browser');

  /// Downloads the file directly via Android DownloadManager without opening a browser.
  static Future<bool> downloadFile({
    required String url,
    required String title,
    String? description,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !{'http', 'https'}.contains(uri.scheme)) {
      throw ArgumentError('Invalid download URL: $url');
    }

    try {
      final success = await _platform.invokeMethod<bool>('downloadWithManager', {
        'url': url,
        'title': title,
        'description': description ?? 'Downloading episode video',
      });
      return success == true;
    } on PlatformException catch (e) {
      throw StateError('Download failed: ${e.message}');
    }
  }
}
