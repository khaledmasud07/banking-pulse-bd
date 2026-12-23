import 'package:material_ui/material_ui.dart';

/// Metadata for a circular PDF cached locally for offline viewing.
@immutable
class OfflineCircularModel {
  const OfflineCircularModel({
    required this.circularId,
    required this.localFilePath,
    required this.fileSizeBytes,
    required this.cachedAt,
  });

  final String circularId;
  final String localFilePath;
  final int fileSizeBytes;
  final DateTime cachedAt;

  String get formattedSize => formatBytes(fileSizeBytes);

  Map<String, dynamic> toJson() => {
        'circularId': circularId,
        'localFilePath': localFilePath,
        'fileSizeBytes': fileSizeBytes,
        'cachedAt': cachedAt.toIso8601String(),
      };

  factory OfflineCircularModel.fromJson(Map<String, dynamic> json) {
    return OfflineCircularModel(
      circularId: json['circularId'] as String,
      localFilePath: json['localFilePath'] as String,
      fileSizeBytes: json['fileSizeBytes'] as int,
      cachedAt: DateTime.tryParse(json['cachedAt'] as String? ?? '') ??
          DateTime.now(),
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
