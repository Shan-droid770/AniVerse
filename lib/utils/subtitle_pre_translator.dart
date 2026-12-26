import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:anymex/utils/logger.dart';
import 'package:anymex/utils/subtitle_translator.dart';
import 'package:http/http.dart' as http;

class SubtitlePreTranslator {
  static final Map<String, String> _translationCache = {};

  static String _cachedTargetLang = '';
  static String _currentUrl = '';
  static int _jobId = 0;

  static bool isPreTranslating = false;
  static int totalEntries = 0;
  static int translatedEntries = 0;

  static final _cueNumberRx = RegExp(r'^\d+$');
  static final _timingRx =
      RegExp(r'^(?:\d+:)?\d{1,2}:\d{2}[.,]\d{1,3}\s*-->');
  static final _drawingRx = RegExp(r'\{[^}]*\\p[1-9]');
  static final _htmlRx = RegExp(r'<[^>]*>');
  static final _assRx = RegExp(r'\{[^}]*\}');
  static final _newlineRx = RegExp(r'\\[nN]');
  static const _batchSeparator = '\n@@@@@\n';
  static final _batchSeparatorRx = RegExp(r'\s*@+\s*');

  static void clearCache() {
    _jobId++;
    _translationCache.clear();
    _cachedTargetLang = '';
    _currentUrl = '';
    isPreTranslating = false;
    totalEntries = 0;
    translatedEntries = 0;
  }

  static String _normalizeKey(String text) {
    return text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(_htmlRx, '')
        .replaceAll(_assRx, '')
        .replaceAll(_newlineRx, '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n')
        .trim();
  }

  static String? lookup(String originalText) {
    final key = _normalizeKey(originalText);
    final whole = _translationCache[key];
    if (whole != null) return whole;

    // Two subtitles shown at the same time arrive as one text.
    final lines = key.split('\n');
    if (lines.length < 2) return null;
    final translated = <String>[];
    for (final line in lines) {
      final hit = _translationCache[line];
      if (hit == null) return null;
      translated.add(hit);
    }
    return translated.join('\n');
  }

  static void manualAdd(String original, String translated) {
    final normalized = _normalizeKey(original);
    if (normalized.isNotEmpty) {
      _translationCache[normalized] = translated;
    }
  }

  /// Translates a whole subtitle file into the cache.
  ///
  /// [headers] are sent when the file is on a server. [startFraction] (0 to 1)
  /// is how far into the video the viewer is; that part is translated first.
  static Future<bool> preTranslateFromUrl(
    String url,
    String targetLang, {
    Map<String, String>? headers,
    double startFraction = 0,
  }) async {
    final trimmedUrl = url.trim();
    if (trimmedUrl.isEmpty || targetLang.isEmpty || targetLang == 'none') {
      return false;
    }

    if (isPreTranslating &&
        _currentUrl == trimmedUrl &&
        _cachedTargetLang == targetLang) {
      Logger.i('[PreTranslator] Already translating this URL, resuming...');
      return true;
    }

    final myJobId = ++_jobId;

    if (_cachedTargetLang != targetLang || _currentUrl != trimmedUrl) {
      _translationCache.clear();
      totalEntries = 0;
      translatedEntries = 0;
    }

    _currentUrl = trimmedUrl;
    _cachedTargetLang = targetLang;
    isPreTranslating = true;

    try {
      Logger.i('[PreTranslator] Starting load from: $trimmedUrl');
      final content = await _loadSubtitleContent(trimmedUrl, headers);
      if (myJobId != _jobId) return false;
      if (content == null || content.isEmpty) {
        isPreTranslating = false;
        return false;
      }

      final parsed = _parseSubtitleFile(content);
      // Begin a little before the current position.
      final start = ((startFraction.clamp(0.0, 1.0) - 0.03) * parsed.length)
          .floor()
          .clamp(0, parsed.length);
      final entries = [...parsed.skip(start), ...parsed.take(start)];
      if (entries.isEmpty) {
        if (myJobId == _jobId) isPreTranslating = false;
        return false;
      }

      totalEntries = entries.length;
      translatedEntries = 0;

      const batchSize = 30;
      var failedBatches = 0;
      for (var i = 0; i < entries.length; i += batchSize) {
        if (myJobId != _jobId || !isPreTranslating) return false;

        final batch = entries.skip(i).take(batchSize).toList();
        try {
          await _translateBatch(batch, targetLang, myJobId);
        } catch (e) {
          Logger.e('[PreTranslator] Batch translation failed: $e');
        }
        if (myJobId != _jobId) return false;
        // Offline or blocked: stop instead of retrying the whole file.
        failedBatches =
            batch.any(_translationCache.containsKey) ? 0 : failedBatches + 1;
        if (failedBatches >= 2) {
          isPreTranslating = false;
          return false;
        }
        translatedEntries = (i + batch.length).clamp(0, entries.length);
      }

      isPreTranslating = false;
      translatedEntries = entries.where(_translationCache.containsKey).length;
      Logger.i(
          '[PreTranslator] Finished: $translatedEntries of $totalEntries entries translated');
      return translatedEntries * 2 >= totalEntries;
    } catch (e) {
      Logger.e('[PreTranslator] Error: $e');
      if (myJobId == _jobId) isPreTranslating = false;
      return false;
    }
  }

  static String _decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      // Same fallback as the player, so the texts match.
      return latin1.decode(bytes);
    }
  }

  static Future<http.Response> _download(
      Uri uri, Map<String, String>? headers) async {
    const skipped = {'host', 'range', 'content-length', 'accept-encoding'};
    final extra = {
      for (final entry in (headers ?? const <String, String>{}).entries)
        if (!skipped.contains(entry.key.toLowerCase())) entry.key: entry.value,
    };
    if (extra.isNotEmpty) {
      try {
        final response = await http
            .get(uri, headers: extra)
            .timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) return response;
      } catch (e) {
        Logger.e('[PreTranslator] Download with video headers failed: $e');
      }
    }
    return http.get(uri).timeout(const Duration(seconds: 15));
  }

  static Future<String?> _loadSubtitleContent(
      String source, Map<String, String>? headers) async {
    if (source.startsWith('file://')) {
      final file = File.fromUri(Uri.parse(source));
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        return _decode(bytes);
      }
      return null;
    }

    if (!source.startsWith('http://') && !source.startsWith('https://')) {
      final file = File(source);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        return _decode(bytes);
      }
    }

    final response = await _download(Uri.parse(source), headers);
    if (response.statusCode != 200) {
      Logger.e(
          '[PreTranslator] Failed to download subtitle: ${response.statusCode}');
      return null;
    }
    return _decode(response.bodyBytes);
  }

  /// The format comes from the content: many extension links have no file
  /// extension.
  static List<String> _parseSubtitleFile(String content) {
    final text = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final isAss = text.contains('[Script Info]') ||
        RegExp(r'^Dialogue:', multiLine: true).hasMatch(text);

    return (isAss ? _parseAss(text) : _parseTimedText(text))
        .map(_normalizeKey)
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }

  /// Reads SRT and VTT: the text of a cue is what follows its timing line.
  static List<String> _parseTimedText(String text) {
    final entries = <String>[];
    final cue = <String>[];
    var inCue = false;

    void flush() {
      if (cue.isNotEmpty) entries.add(cue.join('\n'));
      cue.clear();
    }

    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (_timingRx.hasMatch(trimmed)) {
        // No blank line before this cue: the last line was its number.
        if (cue.isNotEmpty && _cueNumberRx.hasMatch(cue.last)) {
          cue.removeLast();
        }
        flush();
        inCue = true;
      } else if (trimmed.isEmpty) {
        flush();
        inCue = false;
      } else if (inCue) {
        cue.add(trimmed
            .replaceAll('&nbsp;', ' ')
            .replaceAll('&lt;', '<')
            .replaceAll('&gt;', '>')
            .replaceAll('&amp;', '&'));
      }
    }
    flush();
    return entries;
  }

  static List<String> _parseAss(String text) {
    final entries = <(String, String)>[];

    for (final line in text.split('\n')) {
      if (!line.startsWith('Dialogue:')) continue;
      final parts = line.split(',');
      if (parts.length < 10) continue;
      final dialogue = parts.sublist(9).join(',');
      // Shapes drawn with \p have no words.
      if (_drawingRx.hasMatch(dialogue)) continue;
      entries.add((parts[1].trim(), dialogue));
    }

    // ASS files are not always in time order.
    entries.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final entry in entries) entry.$2];
  }

  static Future<void> _translateBatch(
    List<String> entries,
    String targetLang,
    int jobId,
  ) async {
    final uncached =
        entries.where((e) => !_translationCache.containsKey(e)).toList();
    if (uncached.isEmpty) return;

    final chunks = <List<String>>[];
    var currentChunk = <String>[];
    var currentLen = 0;

    for (final entry in uncached) {
      if (currentChunk.length >= 15 ||
          (currentChunk.isNotEmpty && currentLen + entry.length > 1500)) {
        chunks.add(currentChunk);
        currentChunk = <String>[];
        currentLen = 0;
      }
      currentChunk.add(entry);
      currentLen += entry.length + _batchSeparator.length;
    }
    if (currentChunk.isNotEmpty) {
      chunks.add(currentChunk);
    }

    const concurrency = 3;
    for (var i = 0; i < chunks.length; i += concurrency) {
      if (jobId != _jobId) return;
      final slice = chunks.skip(i).take(concurrency).toList();
      await Future.wait(slice.map((chunk) async {
        if (jobId != _jobId) return;
        if (chunk.length == 1) {
          await _translateSingleAndCache(chunk.first, targetLang, jobId);
          return;
        }
        try {
          final joined = chunk
              .map(SubtitleTranslator.unwrapLines)
              .join(_batchSeparator);
          final translated =
              await SubtitleTranslator.request(joined, targetLang);
          if (jobId != _jobId) return;
          // Already retried; single requests would be refused as well.
          if (translated == null) return;
          if (translated.isNotEmpty) {
            final parts = translated.split(_batchSeparatorRx);
            if (parts.length == chunk.length) {
              for (var j = 0; j < chunk.length; j++) {
                final part = parts[j].trim();
                if (part.isNotEmpty) {
                  _translationCache[chunk[j]] = part;
                }
              }
              return;
            }
          }
          // One at a time: many parallel requests get rate limited.
          for (final entry in chunk) {
            if (jobId != _jobId) return;
            await _translateSingleAndCache(entry, targetLang, jobId);
          }
        } catch (e) {
          Logger.e('[PreTranslator] Chunk translation failed: $e');
        }
      }));
    }
  }

  static Future<void> _translateSingleAndCache(
      String entry, String targetLang, int jobId) async {
    if (_translationCache.containsKey(entry)) return;
    final translated = await SubtitleTranslator.request(
        SubtitleTranslator.unwrapLines(entry), targetLang);
    // A newer job may use another language.
    if (translated != null && jobId == _jobId) {
      _translationCache[entry] = translated.trim();
    }
  }
}
