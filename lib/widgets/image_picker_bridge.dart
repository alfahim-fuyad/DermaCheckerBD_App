/// Shared image picking (camera + gallery) used by the scan flow,
/// reliability check, multi-image compare, photo guide and tracker.
library;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/config/app_config.dart';

class ImagePickerBridge {
  final ImagePicker _picker = ImagePicker();

  Future<String?> pickFromGallery(BuildContext context) =>
      _pick(context, ImageSource.gallery);

  Future<String?> pickWithCamera(BuildContext context) =>
      _pick(context, ImageSource.camera);

  Future<String?> _pick(BuildContext context, ImageSource source) async {
    try {
      final x = await _picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 2200,
      );
      if (x == null) return null;
      final size = await x.length();
      if (size > AppConfig.maxUploadBytes) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'That image is larger than the 10 MB limit. Please choose a smaller file.'),
            ),
          );
        }
        return null;
      }
      return x.path;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Could not pick the image. Please try again.'),
          ),
        );
      }
      return null;
    }
  }

  /// Picks 2–`max` images (multi-image comparison).
  Future<List<String>> pickMultiple(
      BuildContext context, {int max = 6}) async {
    try {
      final files = await _picker.pickMultiImage(imageQuality: 92);
      final paths = <String>[];
      for (final f in files) {
        final size = await f.length();
        if (size > AppConfig.maxUploadBytes) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    '${f.name} is larger than 10 MB and was skipped.'),
              ),
            );
          }
          continue;
        }
        paths.add(f.path);
        if (paths.length >= max) break;
      }
      return paths;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Could not pick the images. Please try again.'),
          ),
        );
      }
      return [];
    }
  }
}
