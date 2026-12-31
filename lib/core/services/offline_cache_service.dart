import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/circulars/models/circular_model.dart';
import '../../features/pdf_viewer/data/pdf_asset_resolver.dart';
import '../../features/saved/models/offline_circular_model.dart';

/// Downloads and persists circular PDFs locally in `cached_pdfs/{circularId}.pdf`
/// with browser headers + redirect following, plus verified PDF page count cache.
class OfflineCacheService {
  OfflineCacheService({http.Client? client})
      : _client = client ?? http.Client();

  static const String _indexKey = 'offline_pdf_cache_index_v2';
  static const String _pageCountsKey = 'pdf_verified_page_counts_v1';
  static const String _folderName = 'cached_pdfs';

  static const Map<String, String> browserHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
    'Accept': 'application/pdf,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9,bn;q=0.8',
  };

  /// Returns clean browser headers with appropriate `Referer` so BB/MoF WAFs
  /// allow direct PDF streaming without triggering F5 ASM rejections.
  static Map<String, String> headersForUrl(String url) {
    final lower = url.toLowerCase();
    final referer = (lower.contains('mof.gov.bd') || lower.contains('oraclecloud'))
        ? 'https://mof.gov.bd/'
        : 'https://www.bb.org.bd/';
    return {
      ...browserHeaders,
      'Referer': referer,
    };
  }

  /// Percent-encodes spaces and unsafe characters in BB PDF URLs without
  /// double-encoding existing `%XX` sequences.
  static String sanitizePdfUrl(String rawUrl) {
    final trimmed = rawUrl.trim().replaceAll('\\', '/');
    if (trimmed.isEmpty) return '';
    try {
      return Uri.encodeFull(Uri.decodeFull(trimmed));
    } catch (_) {
      return Uri.encodeFull(trimmed);
    }
  }

  final http.Client _client;
  String? lastErrorMessage;

  Future<Directory> _cacheDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$_folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Verifies a cached file exists, is non-zero, and starts with `%PDF`.
  Future<File?> getVerifiedLocalFile(String localFilePath) async {
    if (localFilePath.isEmpty) return null;
    final file = File(localFilePath);
    if (!await file.exists()) return null;
    final length = await file.length();
    if (length <= 0) return null;
    try {
      final header = await file.openRead(0, 4).fold<List<int>>(
        <int>[],
        (prev, chunk) => prev..addAll(chunk),
      );
      if (!_looksLikePdf(header)) return null;
    } catch (_) {
      return null;
    }
    return file;
  }

  /// Reads all cached metadata entries from `SharedPreferences`, pruning any
  /// entry whose underlying file is missing, zero-byte, or invalid.
  Future<Map<String, OfflineCircularModel>> readAllCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_indexKey);
      if (raw == null || raw.isEmpty) return const {};

      final map = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, OfflineCircularModel>{};
      var pruned = false;

      for (final entry in map.entries) {
        final model = OfflineCircularModel.fromJson(
          entry.value as Map<String, dynamic>,
        );
        final verified = await getVerifiedLocalFile(model.localFilePath);
        if (verified != null) {
          result[entry.key] = model;
        } else {
          pruned = true;
        }
      }

      if (pruned) {
        await _writeIndex(result);
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  Future<Map<String, int>> readVerifiedPageCounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pageCountsKey);
      if (raw == null || raw.isEmpty) return const {};
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in map.entries)
          if (e.value is int && (e.value as int) > 0) e.key: e.value as int,
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveVerifiedPageCount(String circularId, int pageCount) async {
    if (pageCount <= 0) return;
    try {
      final current = Map<String, int>.from(await readVerifiedPageCounts());
      if (current[circularId] == pageCount) return;
      current[circularId] = pageCount;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_pageCountsKey, jsonEncode(current));

      final cached = Map<String, OfflineCircularModel>.from(await readAllCached());
      final existing = cached[circularId];
      if (existing != null) {
        cached[circularId] = existing.copyWith(actualPageCount: pageCount);
        await _writeIndex(cached);
      }
    } catch (_) {
      // Best-effort persistence.
    }
  }

  Future<void> _writeIndex(Map<String, OfflineCircularModel> items) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      for (final e in items.entries) e.key: e.value.toJson(),
    };
    await prefs.setString(_indexKey, jsonEncode(payload));
  }

  bool _looksLikePdf(List<int> bytes) {
    if (bytes.length < 4) return false;
    return bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
  }

  static bool isConnectionOrWafFailure(String? errorDetail) {
    final lower = (errorDetail ?? '').toLowerCase();
    return lower.contains('connection reset') ||
        lower.contains('handshake') ||
        lower.contains('clientexception') ||
        lower.contains('rejected') ||
        lower.contains('403') ||
        lower.contains('406') ||
        lower.contains('http 200 (text/html');
  }

  /// Downloads via `dart:io.HttpClient` with HTTP/1.1 non-persistent
  /// connections and mobile Chrome headers when `package:http` hits TLS/WAF resets.
  Future<Uint8List?> _downloadWithHttpClientFallback(
    String rawUrl, {
    void Function(double progress)? onProgress,
  }) async {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25)
      ..idleTimeout = const Duration(seconds: 15)
      ..autoUncompress = true;

    try {
      var currentUri = Uri.parse(rawUrl);
      for (int hop = 0; hop < 5; hop++) {
        final req = await httpClient.getUrl(currentUri);
        req.followRedirects = false;
        req.persistentConnection = false;
        headersForUrl(currentUri.toString()).forEach((k, v) {
          req.headers.set(k, v);
        });
        req.headers.set(HttpHeaders.connectionHeader, 'close');

        final resp = await req.close().timeout(const Duration(seconds: 40));
        if (resp.isRedirect && resp.headers.value(HttpHeaders.locationHeader) != null) {
          final nextLoc = resp.headers.value(HttpHeaders.locationHeader)!;
          currentUri = currentUri.resolve(nextLoc);
          await resp.drain<void>();
          continue;
        }

        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final total = resp.contentLength;
          final builder = BytesBuilder(copy: false);
          int received = 0;
          await for (final chunk
              in resp.timeout(const Duration(seconds: 40))) {
            builder.add(chunk);
            received += chunk.length;
            if (total > 0 && onProgress != null) {
              onProgress((received / total).clamp(0.05, 1.0));
            }
          }
          final result = builder.takeBytes();
          if (result.isNotEmpty && _looksLikePdf(result)) {
            return result;
          }
          final ct = resp.headers.contentType?.mimeType ?? 'unknown';
          lastErrorMessage = 'HTTP ${resp.statusCode} ($ct returned instead of PDF)';
          return null;
        }

        lastErrorMessage = 'HTTP ${resp.statusCode} ${resp.reasonPhrase}'.trim();
        await resp.drain<void>();
        return null;
      }
      lastErrorMessage = 'Too many redirects';
      return null;
    } on HandshakeException catch (exc) {
      lastErrorMessage = 'TLS HandshakeException: ${exc.message}';
      return null;
    } on SocketException catch (exc) {
      lastErrorMessage = 'SocketException: ${exc.message}';
      return null;
    } catch (exc) {
      lastErrorMessage = exc.toString();
      return null;
    } finally {
      httpClient.close(force: true);
    }
  }

  /// Downloads [circular]'s PDF from [remoteUrl] with 45s timeout, redirect
  /// following, browser headers, and `HttpClient` HTTP/1.1 reset recovery.
  /// Never substitutes a mock asset when [circular.isMaster] is true or when a
  /// remote official URL is configured.
  Future<OfflineCircularModel?> cacheCircular(
    CircularModel circular, {
    String? remoteUrl,
    void Function(double progress)? onProgress,
  }) async {
    lastErrorMessage = null;
    try {
      Uint8List? bytes;
      final rawUrl = (remoteUrl ?? circular.pdfUrl)?.trim();
      final effectiveUrl =
          rawUrl != null && rawUrl.isNotEmpty ? sanitizePdfUrl(rawUrl) : null;

      if (effectiveUrl != null && effectiveUrl.startsWith('http')) {
        try {
          final request = http.Request('GET', Uri.parse(effectiveUrl))
            ..headers.addAll(headersForUrl(effectiveUrl))
            ..followRedirects = true
            ..maxRedirects = 5;
          final streamed = await _client
              .send(request)
              .timeout(const Duration(seconds: 45));

          if (streamed.statusCode >= 200 && streamed.statusCode < 300) {
            final total = streamed.contentLength ?? 0;
            final chunks = <int>[];
            await for (final chunk
                in streamed.stream.timeout(const Duration(seconds: 45))) {
              chunks.addAll(chunk);
              if (total > 0 && onProgress != null) {
                onProgress((chunks.length / total).clamp(0.0, 1.0));
              }
            }
            if (chunks.isNotEmpty && _looksLikePdf(chunks)) {
              bytes = Uint8List.fromList(chunks);
            } else {
              final ct = streamed.headers['content-type'] ?? 'unknown';
              lastErrorMessage =
                  'HTTP ${streamed.statusCode} ($ct returned instead of PDF)';
            }
          } else {
            lastErrorMessage =
                'HTTP ${streamed.statusCode} ${streamed.reasonPhrase ?? ''}'.trim();
          }
        } on TimeoutException {
          lastErrorMessage = 'Timed out after 45s while contacting server';
        } catch (exc) {
          lastErrorMessage = exc.toString();
        }

        // Layer 2: Automatic retry using standalone HttpClient (non-persistent
        // connection + HTTP/1.1 close) when Connection reset / TLS / WAF hit.
        if (bytes == null &&
            (isConnectionOrWafFailure(lastErrorMessage) ||
                effectiveUrl.contains('bb.org.bd'))) {
          bytes = await _downloadWithHttpClientFallback(
            effectiveUrl,
            onProgress: onProgress,
          );
        }
      } else if (!circular.isMaster) {
        bytes = await _loadBundledBytes(circular);
      } else {
        lastErrorMessage = 'Official PDF URL is missing for this Master Circular';
      }

      if (bytes == null || bytes.isEmpty) return null;
      onProgress?.call(1.0);

      final dir = await _cacheDir();
      final file = File('${dir.path}/${circular.id}.pdf');
      await file.writeAsBytes(bytes, flush: true);

      final verified = await getVerifiedLocalFile(file.path);
      if (verified == null) {
        lastErrorMessage = 'Downloaded file failed PDF verification';
        return null;
      }

      final pageCounts = await readVerifiedPageCounts();
      final entry = OfflineCircularModel(
        circularId: circular.id,
        localFilePath: verified.path,
        fileSizeBytes: bytes.length,
        cachedAt: DateTime.now(),
        actualPageCount: pageCounts[circular.id],
      );

      final current = Map<String, OfflineCircularModel>.from(
        await readAllCached(),
      );
      current[circular.id] = entry;
      await _writeIndex(current);
      return entry;
    } catch (exc) {
      lastErrorMessage ??= exc.toString();
      return null;
    }
  }

  Future<Uint8List> _loadBundledBytes(CircularModel circular) async {
    final assetPath = PdfAssetResolver.resolve(circular);
    final data = await rootBundle.load(assetPath);
    return data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
  }

  /// Deletes a single cached PDF and updates the persisted metadata index.
  Future<void> removeCached(String circularId) async {
    final current = Map<String, OfflineCircularModel>.from(
      await readAllCached(),
    );
    final removed = current.remove(circularId);
    if (removed != null) {
      final file = File(removed.localFilePath);
      if (await file.exists()) {
        await file.delete();
      }
      await _writeIndex(current);
    }
  }

  /// Clears every cached offline PDF and resets metadata storage.
  Future<void> clearAllCache() async {
    try {
      final dir = await _cacheDir();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {
      // Ignore missing directory cleanup errors.
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_indexKey);
    await prefs.remove(_pageCountsKey);
  }
}
