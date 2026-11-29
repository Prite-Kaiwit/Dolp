import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// Avatars are either a web URL or, for photos picked in the app, a small
/// `data:image/...;base64,` URI stored in the profile record.
ImageProvider avatarImage(String url) {
  final bytes = avatarBytes(url);
  if (bytes != null) return MemoryImage(bytes);
  return NetworkImage(url);
}

Uint8List? avatarBytes(String url) {
  if (!url.startsWith('data:image')) return null;
  final comma = url.indexOf(',');
  if (comma == -1) return null;
  try {
    return base64Decode(url.substring(comma + 1));
  } on FormatException {
    return null;
  }
}

String avatarDataUri(Uint8List bytes, {String mimeType = 'image/jpeg'}) =>
    'data:$mimeType;base64,${base64Encode(bytes)}';
