import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Picks one photo; returns its bytes or null when cancelled. Tests inject a
/// fake instead of the platform picker.
typedef AvatarPicker = Future<Uint8List?> Function(ImageSource source);

Future<Uint8List?> _pickWithPlugin(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 256,
    maxHeight: 256,
    imageQuality: 80,
  );
  return file?.readAsBytes();
}

/// Asks for the gallery or the camera, then picks a small square-ish photo.
/// Returns null when cancelled; throws [PlatformException] when picking fails.
Future<Uint8List?> askForAvatarPhoto(
  BuildContext context, {
  AvatarPicker? pick,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('เลือกจากคลังรูป'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('ถ่ายรูป'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  return (pick ?? _pickWithPlugin)(source);
}
