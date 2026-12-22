import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ImageService {
  static final _picker = ImagePicker();

  /// Picks an image (camera or gallery) and saves a copy inside the app folder.
  /// Returns the saved file path, or null if the user cancelled.
  static Future<String?> pickAndSave(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1600,
    );
    if (picked == null) return null;

    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'bill_images'));
    if (!await dir.exists()) await dir.create(recursive: true);

    final name = '${DateTime.now().millisecondsSinceEpoch}${p.extension(picked.path)}';
    final saved = await File(picked.path).copy(p.join(dir.path, name));
    return saved.path;
  }
}