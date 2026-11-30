import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PhotoStorageService {
  // Сохраняет фото. Возвращает "путь" (строку), который можно сохранить в профиль.
  // Для веба это будет ключ "pref:avatar_base64", для телефона — реальный путь к файлу.
  static Future<String> savePhoto(XFile? pickedFile) async {
    if (pickedFile == null) return '';

    // 1. Если это ВЕБ
    if (kIsWeb) {
      final bytes = await pickedFile.readAsBytes();
      final base64String = base64Encode(bytes);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('avatar_base64', base64String);

      return 'pref:avatar_base64'; // Возвращаем специальный маркер
    }

    // 2. Если это МОБИЛЬНОЕ устройство
    final directory = await getApplicationDocumentsDirectory();
    final fileName = 'avatar_\${DateTime.now().millisecondsSinceEpoch}.jpg';
    final filePath = '${directory.path}/$fileName';

    final file = File(filePath);
    await file.writeAsBytes(await pickedFile.readAsBytes());

    return filePath;
  }

  // Получает байты картинки для отображения.
  // Принимает тот самый "путь", который вернул savePhoto.
  static Future<List<int>?> getPhotoBytes(String path) async {
    if (path.startsWith('pref:')) {
      final key = path.replaceFirst('pref:', '');
      final prefs = await SharedPreferences.getInstance();
      final base64String = prefs.getString(key);
      if (base64String != null) {
        return base64Decode(base64String);
      }
      return null;
    }

    // Для мобильного просто читаем файл
    try {
      final file = File(path);
      if (await file.exists()) {
        return await file.readAsBytes();
      }
    } catch (e) {
      print('Ошибка чтения файла: \$e');
    }
    return null;
  }
}
