import '../../circulars/models/circular_model.dart';

/// Maps circulars to bundled lightweight offline sample PDF assets.
abstract final class PdfAssetResolver {
  static const String brpdSample = 'assets/pdfs/brpd_circular_14_2026.pdf';
  static const String feidSample = 'assets/pdfs/feid_circular_22_2026.pdf';

  static String resolve(CircularModel circular) {
    return switch (circular.department) {
      BbDepartment.feid => feidSample,
      _ => brpdSample,
    };
  }
}
