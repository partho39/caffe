import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<Uint8List> processImagePlatform(Uint8List bytes, {int quality = 80}) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'image/jpeg'));
  final url = web.URL.createObjectURL(blob);

  final completer = Completer<Uint8List>();
  final img = web.HTMLImageElement();

  img.src = url;
  img.onLoad.listen((event) async {
    try {
      int width = img.naturalWidth;
      int height = img.naturalHeight;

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

      final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement;
      canvas.width = targetWidth;
      canvas.height = targetHeight;

      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
      ctx.drawImage(img, 0, 0, targetWidth.toDouble(), targetHeight.toDouble());

      web.URL.revokeObjectURL(url);

      canvas.toBlob((web.Blob? blob) {
        if (blob == null) {
          completer.completeError('Failed to convert image to blob');
          return;
        }
        final reader = web.FileReader();
        reader.readAsArrayBuffer(blob);
        reader.onLoadEnd.listen((e) {
          final result = (reader.result as JSArrayBuffer).toDart;
          completer.complete(Uint8List.view(result));
        });
      }.toJS, 'image/webp', (quality / 100.0).toJS);
    } catch (e) {
      web.URL.revokeObjectURL(url);
      completer.completeError(e);
    }
  });

  img.onError.listen((event) {
    web.URL.revokeObjectURL(url);
    completer.completeError('Failed to load image for processing');
  });

  return completer.future;
}
