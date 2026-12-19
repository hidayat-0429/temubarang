import 'dart:io';

import 'package:flutter/material.dart';

class Environment {
  static String get supabaseUrl => _getString('SUPABASE_URL', 'https://wbvdxxkxjamhnjfmmhiw.supabase.co');
  static String get supabaseKey => _getString('SUPABASE_KEY', 'sb_publishable_5_lw5tLRXPYCC72ZBYutGQ_jp4h0P6g');
  
  static Color get primaryGreen => Color(_getInt('PRIMARY_GREEN', 0xFF789681));
  static Color get darkGreen => Color(_getInt('DARK_GREEN', 0xFF293B30));
  static Color get backgroundColor => Color(_getInt('BACKGROUND_COLOR', 0xFFF7F5EF));
  static Color get secondaryColor => Color(_getInt('SECONDARY_COLOR', 0xFFD3A878));
  
  static int get maxPhotos => _getInt('MAX_PHOTOS', 5);
  static int get maxPhotoSize => _getInt('MAX_PHOTO_SIZE', 2048);
}

String _getString(String key, String defaultValue) {
  final env = Platform.environment;
  return env.containsKey(key) ? env[key]! : defaultValue;
}

int _getInt(String key, int defaultValue) {
  final env = Platform.environment;
  if (env.containsKey(key)) {
    try {
      return int.parse(env[key]!);
    } catch (e) {
      return defaultValue;
    }
  }
  return defaultValue;
}
