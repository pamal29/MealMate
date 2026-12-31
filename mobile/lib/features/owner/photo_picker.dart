import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

/// Lets the owner choose a JPG or PNG, or returns null if they back out.
/// Throws a [FormatException] with a message to show if it cannot be used.
Future<Uint8List?> pickPhoto([Future<XFile?> Function()? source]) async {
  final file =
      await (source?.call() ??
          // Made smaller, so it uploads and loads quickly on mobile data.
          ImagePicker().pickImage(
            source: ImageSource.gallery,
            maxWidth: 1200,
            maxHeight: 1200,
            imageQuality: 80,
          ));
  if (file == null) return null;
  if (await file.length() > 5 * 1024 * 1024) {
    throw const FormatException('Choose an image smaller than 5 MB.');
  }
  final bytes = await file.readAsBytes();
  if (!isJpg(bytes) && !_isPng(bytes)) {
    throw const FormatException('Choose a JPG or PNG image.');
  }
  // Decoding it proves that the file is a real image.
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 1200);
  final frame = await codec.getNextFrame();
  frame.image.dispose();
  codec.dispose();
  return bytes;
}

bool isJpg(Uint8List bytes) =>
    bytes.length > 2 && bytes[0] == 255 && bytes[1] == 216;

bool _isPng(Uint8List bytes) =>
    bytes.length > 8 &&
    bytes[0] == 137 &&
    bytes[1] == 80 &&
    bytes[2] == 78 &&
    bytes[3] == 71;

/// What to tell the owner when [pickPhoto] fails.
String photoError(Object error) => error is FormatException
    ? error.message
    : 'Could not open this image. Please choose another.';
