import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:anymex/utils/logger.dart';

class SubtitleTranslator {
  static final Map<String, String> _cache = {};
  static const int _maxAttempts = 4;

  /// Shown as one-tap "(AI Translated)" choices in the player's subtitle panel.
  static const List<String> quickLanguages = ['si', 'ta'];

  /// Joins a sentence that was wrapped over several lines, so it is translated
  /// as one sentence. Dialogue lines ("- Hi" / "- Hello") stay separate.
  static String unwrapLines(String text) {
    final buffer = StringBuffer();
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (buffer.isNotEmpty) {
        final isDialogue = line.startsWith('-') ||
            line.startsWith('–') ||
            line.startsWith('—');
        buffer.write(isDialogue ? '\n' : ' ');
      }
      buffer.write(line);
    }
    return buffer.toString();
  }

  /// Sends [text] to the translation endpoint. Retries when rate limited or
  /// when the connection fails, and returns null when it still does not work.
  static Future<String?> request(String text, String targetLang) async {
    final url = Uri.parse(
        'https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=$targetLang&dt=t&q=${Uri.encodeComponent(text)}');

    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(Duration(seconds: 1 << (attempt - 1)));
      }
      try {
        final response =
            await http.get(url).timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data is! List || data.isEmpty || data[0] is! List) return null;
          final result = StringBuffer();
          for (final part in data[0] as List) {
            if (part is List && part.isNotEmpty && part[0] is String) {
              result.write(part[0]);
            }
          }
          final translated = result.toString();
          return translated.trim().isEmpty ? null : translated;
        }
        Logger.e('[SubtitleTranslator] API returned ${response.statusCode}');
        final canRetry =
            response.statusCode == 429 || response.statusCode >= 500;
        if (!canRetry) return null;
      } catch (e) {
        Logger.e('[SubtitleTranslator] Translation error: $e');
      }
    }
    return null;
  }

  /// Translates one subtitle line, or returns null when it cannot.
  static Future<String?> translate(String text, String targetLang) async {
    if (text.isEmpty || targetLang.isEmpty || targetLang == 'none') return null;

    final cacheKey = '$targetLang:$text';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    final translated = await request(unwrapLines(text), targetLang);
    if (translated != null) _cache[cacheKey] = translated;
    return translated;
  }

  static const Map<String, String> languages = {
    'am': 'Amharic',
    'ar': 'Arabic',
    'as': 'Assamese',
    'bn': 'Bengali',
    'brx': 'Bodo',
    'my': 'Burmese',
    'zh-CN': 'Chinese (Simplified)',
    'zh-TW': 'Chinese (Traditional)',
    'hr': 'Croatian',
    'cs': 'Czech',
    'da': 'Danish',
    'doi': 'Dogri',
    'nl': 'Dutch',
    'en': 'English',
    'en-US': 'English (US)',
    'fi': 'Finnish',
    'tl': 'Filipino',
    'fr': 'French',
    'de': 'German',
    'el': 'Greek',
    'gu': 'Gujarati',
    'ha': 'Hausa',
    'he': 'Hebrew',
    'hi': 'Hindi',
    'hu': 'Hungarian',
    'ig': 'Igbo',
    'id': 'Indonesian',
    'it': 'Italian',
    'ja': 'Japanese',
    'kn': 'Kannada',
    'ks': 'Kashmiri',
    'kk': 'Kazakh',
    'km': 'Khmer',
    'kok': 'Konkani',
    'ko': 'Korean',
    'lo': 'Lao',
    'es-419': 'Latin American Spanish',
    'lv': 'Latvian',
    'lt': 'Lithuanian',
    'mk': 'Macedonian',
    'ma': 'Maithili',
    'ms': 'Malay',
    'ml': 'Malayalam',
    'mni-Mtei': 'Meitei (Manipuri)',
    'mr': 'Marathi',
    'ne': 'Nepali',
    'no': 'Norwegian',
    'or': 'Odia',
    'fa': 'Persian',
    'pl': 'Polish',
    'pt': 'Portuguese',
    'pt-BR': 'Portuguese (Brazil)',
    'pa': 'Punjabi',
    'qu': 'Quechua',
    'ro': 'Romanian',
    'ru': 'Russian',
    'sa': 'Sanskrit',
    'sat': 'Santali',
    'gd': 'Scottish Gaelic',
    'sr': 'Serbian',
    'si': 'Sinhala',
    'sk': 'Slovak',
    'sl': 'Slovenian',
    'es': 'Spanish',
    'sw': 'Swahili',
    'sv': 'Swedish',
    'ta': 'Tamil',
    'te': 'Telugu',
    'th': 'Thai',
    'tr': 'Turkish',
    'uk': 'Ukrainian',
    'ur': 'Urdu',
    'uz': 'Uzbek',
    'vi': 'Vietnamese',
    'cy': 'Welsh',
    'yo': 'Yoruba',
    'zu': 'Zulu',
  };
}
