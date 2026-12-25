import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';

/// Bangladesh Bank departments supported across Circulars and Search filters.
enum BbDepartment {
  brpd(
    code: 'BRPD',
    fullName: 'Banking Regulation & Policy Dept.',
    lightColor: Color(0xFF007AFF),
    darkColor: Color(0xFF0A84FF),
  ),
  feid(
    code: 'FEID',
    fullName: 'Foreign Exchange Investment Dept.',
    lightColor: AppColors.bbEmerald,
    darkColor: AppColors.bbEmeraldDark,
  ),
  dos(
    code: 'DOS',
    fullName: 'Department of Off-site Supervision',
    lightColor: Color(0xFF5856D6),
    darkColor: Color(0xFF7D7AFF),
  ),
  dfim(
    code: 'DFIM',
    fullName: 'Dept. of Financial Institutions & Markets',
    lightColor: Color(0xFFD97706),
    darkColor: Color(0xFFFF9F0A),
  ),
  psd(
    code: 'PSD',
    fullName: 'Payment Systems Department',
    lightColor: Color(0xFF00838F),
    darkColor: Color(0xFF64D2FF),
  ),
  smespd(
    code: 'SMESPD',
    fullName: 'SME & Special Programmes Dept.',
    lightColor: Color(0xFFC2185B),
    darkColor: Color(0xFFFF6482),
  ),
  acd(
    code: 'ACD',
    fullName: 'Agricultural Credit Department',
    lightColor: Color(0xFF2E7D32),
    darkColor: Color(0xFF32D74B),
  );

  const BbDepartment({
    required this.code,
    required this.fullName,
    required this.lightColor,
    required this.darkColor,
  });

  final String code;
  final String fullName;
  final Color lightColor;
  final Color darkColor;

  Color colorFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkColor : lightColor;
}

/// Lifecycle/amendment tag displayed on circular cards and timeline nodes.
enum CircularStatus {
  active(label: 'Active'),
  amended(label: 'Amended'),
  supersedesPrevious(label: 'Supersedes Previous'),
  superseded(label: 'Superseded');

  const CircularStatus({required this.label});

  final String label;
}

/// A node inside a circular's Policy History & Amendments vertical timeline.
@immutable
class AmendmentNode {
  const AmendmentNode({
    required this.circularId,
    required this.stageLabel,
    required this.circularNumber,
    required this.year,
    required this.note,
    this.isCurrent = false,
  });

  final String circularId;
  final String stageLabel;
  final String circularNumber;
  final int year;
  final String note;
  final bool isCurrent;
}

/// Strongly typed Bangladesh Bank circular domain model.
@immutable
class CircularModel {
  const CircularModel({
    required this.id,
    required this.circularNumber,
    required this.department,
    required this.title,
    required this.summary,
    required this.keyHighlights,
    required this.issueDate,
    required this.effectiveDate,
    required this.status,
    required this.keywords,
    this.pageCount,
    this.complianceDeadline,
    this.amendmentChainId,
    this.amendments = const [],
    this.pdfUrl,
    this.isMaster = false,
    this.masterCategory,
  });

  final String id;
  final String circularNumber;
  final BbDepartment department;
  final String title;
  final String summary;
  final List<String> keyHighlights;
  final DateTime issueDate;
  final DateTime effectiveDate;
  final DateTime? complianceDeadline;
  final CircularStatus status;
  final List<String> keywords;
  final int? pageCount;
  final String? amendmentChainId;
  final List<AmendmentNode> amendments;
  final String? pdfUrl;
  final bool isMaster;
  final String? masterCategory;

  bool get hasDeadline => complianceDeadline != null;

  bool get isAmendedTag =>
      status == CircularStatus.amended ||
      status == CircularStatus.supersedesPrevious;

  /// Returns the latest newer circular node in [amendments] that replaces or
  /// amends this circular, when this circular is `superseded` or `amended`.
  AmendmentNode? get replacingCircular {
    if (status != CircularStatus.superseded &&
        status != CircularStatus.amended) {
      return null;
    }
    final idx = amendments.indexWhere((n) => n.circularId == id);
    if (idx != -1 && idx < amendments.length - 1) {
      return amendments.last;
    }
    for (final node in amendments.reversed) {
      if (node.circularId != id && node.year >= issueDate.year) {
        return node;
      }
    }
    return null;
  }

  String get formattedIssueDate => formatShortDate(issueDate);
  String get formattedEffectiveDate => formatShortDate(effectiveDate);
  String? get formattedDeadline =>
      complianceDeadline != null ? formatShortDate(complianceDeadline!) : null;
}

/// Formats dates cleanly as `22 Dec 2026`.
String formatShortDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final day = date.day.toString().padLeft(2, '0');
  return '$day ${months[date.month - 1]} ${date.year}';
}
