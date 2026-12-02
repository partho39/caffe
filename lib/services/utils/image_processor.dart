import 'dart:typed_data';
import '../image_upload_service.dart';
import 'image_processor_stub.dart'
    if (dart.library.io) 'image_processor_mobile.dart'
    if (dart.library.js_interop) 'image_processor_web.dart';

Future<Uint8List> processImage(Uint8List bytes, {int quality = 80}) async {
  return await processImagePlatform(bytes, quality: quality);
}

Future<Uint8List> processAndOptimizeImage(Uint8List inputBytes) async {
  Uint8List webpBytes = await processImage(inputBytes, quality: 80);
  if (webpBytes.lengthInBytes > 1024 * 1024) {
    webpBytes = await processImage(inputBytes, quality: 60);
    if (webpBytes.lengthInBytes > 1024 * 1024) {
      throw TooLargeException('ছবি অনেক বড় (১ এমবির বেশি)');
    }
  }
  return webpBytes;
}
