import 'package:material_ui/material_ui.dart';

/// Metadata for a circular PDF cached locally for offline viewing.
@immutable
class OfflineCircularModel {
  const OfflineCircularModel({
    required this.circularId,
    required this.localFilePath,
    required this.fileSizeBytes,
    required this.cachedAt,
    this.actualPageCount,
  });

  final String circularId;
  final String localFilePath;
  final int fileSizeBytes;
  final DateTime cachedAt;
  final int? actualPageCount;

  String get formattedSize => formatBytes(fileSizeBytes);

  OfflineCircularModel copyWith({
    int? actualPageCount,
  }) {
    return OfflineCircularModel(
      circularId: circularId,
      localFilePath: localFilePath,
      fileSizeBytes: fileSizeBytes,
      cachedAt: cachedAt,
      actualPageCount: actualPageCount ?? this.actualPageCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'circularId': circularId,
        'localFilePath': localFilePath,
        'fileSizeBytes': fileSizeBytes,
        'cachedAt': cachedAt.toIso8601String(),
        if (actualPageCount != null) 'actualPageCount': actualPageCount,
      };

  factory OfflineCircularModel.fromJson(Map<String, dynamic> json) {
    final pages = json['actualPageCount'];
    return OfflineCircularModel(
      circularId: json['circularId'] as String,
      localFilePath: json['localFilePath'] as String,
      fileSizeBytes: json['fileSizeBytes'] as int,
      cachedAt: DateTime.tryParse(json['cachedAt'] as String? ?? '') ??
          DateTime.now(),
      actualPageCount: pages is int && pages > 0 ? pages : null,
    );
  }
}

/// Human-readable file size formatter (e.g. `5.6 KB`, `1.2 MB`).
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 KB';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(1)} MB';
}
