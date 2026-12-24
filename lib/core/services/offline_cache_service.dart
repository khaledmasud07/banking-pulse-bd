import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/circulars/models/circular_model.dart';
import '../../features/pdf_viewer/data/pdf_asset_resolver.dart';
import '../../features/saved/models/offline_circular_model.dart';

/// Downloads and persists circular PDFs locally for offline viewing and
/// tracks cached file metadata (`localFilePath`, `fileSizeBytes`, `cachedAt`)
/// in `SharedPreferences`.
class OfflineCacheService {
  OfflineCacheService({http.Client? client})
      : _client = client ?? http.Client();

  static const String _indexKey = 'offline_pdf_cache_index_v1';
  static const String _folderName = 'offline_pdfs';

  final http.Client _client;

  Future<Directory> _cacheDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/$_folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Reads all cached metadata entries from `SharedPreferences`, pruning any
  /// entry whose underlying file is no longer present on disk.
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
        if (await File(model.localFilePath).exists()) {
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

  Future<void> _writeIndex(Map<String, OfflineCircularModel> items) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      for (final e in items.entries) e.key: e.value.toJson(),
    };
    await prefs.setString(_indexKey, jsonEncode(payload));
  }

  /// Downloads [circular]'s PDF from [remoteUrl] if provided, otherwise caches
  /// its bundled PDF asset into the app documents directory so offline mode
  /// works identically out of the box.
  Future<OfflineCircularModel?> cacheCircular(
    CircularModel circular, {
    String? remoteUrl,
  }) async {
    try {
      Uint8List bytes;
      final effectiveUrl = (remoteUrl ?? circular.pdfUrl)?.trim();
      if (effectiveUrl != null && effectiveUrl.startsWith('http')) {
        try {
          final response = await _client
              .get(Uri.parse(effectiveUrl))
              .timeout(const Duration(seconds: 20));
          if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
            bytes = response.bodyBytes;
          } else {
            final assetPath = PdfAssetResolver.resolve(circular);
            final data = await rootBundle.load(assetPath);
            bytes = data.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            );
          }
        } catch (_) {
          final assetPath = PdfAssetResolver.resolve(circular);
          final data = await rootBundle.load(assetPath);
          bytes = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        }
      } else {
        final assetPath = PdfAssetResolver.resolve(circular);
        final data = await rootBundle.load(assetPath);
        bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
      }

      final dir = await _cacheDir();
      final file = File('${dir.path}/${circular.id}.pdf');
      await file.writeAsBytes(bytes, flush: true);

      final entry = OfflineCircularModel(
        circularId: circular.id,
        localFilePath: file.path,
        fileSizeBytes: bytes.length,
        cachedAt: DateTime.now(),
      );

      final current = Map<String, OfflineCircularModel>.from(
        await readAllCached(),
      );
      current[circular.id] = entry;
      await _writeIndex(current);
      return entry;
    } catch (_) {
      return null;
    }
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
  }
}
