import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

Future<Uint8List> processImagePlatform(Uint8List bytes, {int quality = 80}) async {
  final original = img.decodeImage(bytes);
  if (original == null) {
    throw Exception('Failed to decode image');
  }

  int width = original.width;
  int height = original.height;
  int targetWidth = width;
  int targetHeight = height;

  if (width > 800 || height > 800) {
    if (width > height) {
      targetWidth = 800;
      targetHeight = (height * 800 ~/ width);
    } else {
      targetHeight = 800;
      targetWidth = (width * 800 ~/ height);
    }
  }

  Uint8List inputForCompress = bytes;
  if (targetWidth != width || targetHeight != height) {
    final resized = img.copyResize(original, width: targetWidth, height: targetHeight);
    inputForCompress = Uint8List.fromList(img.encodeJpg(resized, quality: 90));
  }

  final result = await FlutterImageCompress.compressWithList(
    inputForCompress,
    minWidth: targetWidth,
    minHeight: targetHeight,
    quality: quality,
    format: CompressFormat.webp,
  );

  return result;
}
