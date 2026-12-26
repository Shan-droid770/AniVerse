import 'dart:convert';
import 'dart:io';

import 'package:anymex/utils/logger.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/io_client.dart';

/// Reads the JSON file that announces new versions of the app and of the
/// extension plugin. The release workflow creates it, see DEVELOPMENT.md.
class UpdateFeed {
  UpdateFeed._();

  static String get url => dotenv.env['UPDATE_URL']?.trim() ?? '';

  /// The app accepts any TLS certificate by default (see main.dart). Updates
  /// must not: anyone on the same network could swap in their own file.
  static HttpClient secureClient() => HttpOverrides.runWithHttpOverrides(
      () => HttpClient(), _VerifyCertificates());

  /// Returns null when no address is set or the file cannot be read.
  static Future<Map<String, dynamic>?> fetch() async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.isScheme('https')) {
      Logger.i('Skipped the update check: UPDATE_URL is not an https address');
      return null;
    }

    final client = IOClient(secureClient());
    try {
      final response = await client.get(uri, headers: const {
        'Cache-Control': 'no-cache',
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        Logger.e('Update check failed: HTTP ${response.statusCode}');
        return null;
      }
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      return body is Map<String, dynamic> ? body : null;
    } catch (e) {
      Logger.e('Update check failed: $e');
      return null;
    } finally {
      client.close();
    }
  }
}

class _VerifyCertificates extends HttpOverrides {}
