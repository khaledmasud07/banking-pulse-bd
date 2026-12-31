import 'package:material_ui/material_ui.dart';

/// Output language across Monetary & Fiscal policy directives and citizen insights.
enum PolicyLanguage {
  bangla(code: 'bn', label: 'বাংলা'),
  english(code: 'en', label: 'English');

  const PolicyLanguage({required this.code, required this.label});

  final String code;
  final String label;
}

/// Dual-audience intelligence payload shown when tapping a policy card/metric.
@immutable
class PolicyDualInsight {
  const PolicyDualInsight({
    required this.titleBn,
    required this.titleEn,
    required this.valueDisplay,
    required this.badgeLabel,
    required this.citizenBn,
    required this.citizenEn,
    required this.expertBn,
    required this.expertEn,
    this.technicalNote = '',
    this.details = const [],
  });

  final String titleBn;
  final String titleEn;
  final String valueDisplay;
  final String badgeLabel;
  final String citizenBn;
  final String citizenEn;
  final String expertBn;
  final String expertEn;
  final String technicalNote;
  final List<String> details;
}

@immutable
class MonetaryTargetMetric {
  const MonetaryTargetMetric({
    required this.key,
    required this.titleEn,
    required this.titleBn,
    required this.actual,
    required this.target,
    required this.maxScale,
    required this.status,
    required this.citizenBn,
    required this.citizenEn,
    required this.expertBn,
    required this.expertEn,
    required this.technicalVariance,
  });

  final String key;
  final String titleEn;
  final String titleBn;
  final double actual;
  final double target;
  final double maxScale;
  final String status; // 'on_track' | 'above_target' | 'tightening'
  final String citizenBn;
  final String citizenEn;
  final String expertBn;
  final String expertEn;
  final String technicalVariance;

  String statusLabel(PolicyLanguage lang) {
    final isBn = lang == PolicyLanguage.bangla;
    return switch (status) {
      'above_target' => isBn ? 'লক্ষ্যের উপরে' : 'Above Target',
      'tightening' => isBn ? 'সংকোচনমূলক' : 'Tightening',
      _ => isBn ? 'সঠিক পথে' : 'On Track',
    };
  }

  PolicyDualInsight toDualInsight() => PolicyDualInsight(
        titleBn: titleBn,
        titleEn: titleEn,
        valueDisplay: '${actual.toStringAsFixed(2)}% (Target ${target.toStringAsFixed(2)}%)',
        badgeLabel: statusLabel(PolicyLanguage.english),
        citizenBn: citizenBn,
        citizenEn: citizenEn,
        expertBn: expertBn,
        expertEn: expertEn,
        technicalNote: technicalVariance,
      );

  factory MonetaryTargetMetric.fromJson(Map<String, dynamic> json) {
    return MonetaryTargetMetric(
      key: json['key'] as String? ?? '',
      titleEn: json['titleEn'] as String? ?? '',
      titleBn: json['titleBn'] as String? ?? '',
      actual: (json['actual'] as num?)?.toDouble() ?? 0,
      target: (json['target'] as num?)?.toDouble() ?? 0,
      maxScale: (json['maxScale'] as num?)?.toDouble() ?? 15,
      status: json['status'] as String? ?? 'on_track',
      citizenBn: json['citizenBn'] as String? ?? '',
      citizenEn: json['citizenEn'] as String? ?? '',
      expertBn: json['expertBn'] as String? ?? '',
      expertEn: json['expertEn'] as String? ?? '',
      technicalVariance: json['technicalVariance'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'key': key,
        'titleEn': titleEn,
        'titleBn': titleBn,
        'actual': actual,
        'target': target,
        'maxScale': maxScale,
        'status': status,
        'citizenBn': citizenBn,
        'citizenEn': citizenEn,
        'expertBn': expertBn,
        'expertEn': expertEn,
        'technicalVariance': technicalVariance,
      };
}

@immutable
class MonetaryDirectiveItem {
  const MonetaryDirectiveItem({
    required this.categoryKey,
    required this.titleEn,
    required this.titleBn,
    required this.summaryBn,
    required this.summaryEn,
    required this.bulletsBn,
    required this.bulletsEn,
  });

  final String categoryKey;
  final String titleEn;
  final String titleBn;
  final String summaryBn;
  final String summaryEn;
  final List<String> bulletsBn;
  final List<String> bulletsEn;

  factory MonetaryDirectiveItem.fromJson(Map<String, dynamic> json) {
    return MonetaryDirectiveItem(
      categoryKey: json['categoryKey'] as String? ?? 'fx',
      titleEn: json['titleEn'] as String? ?? '',
      titleBn: json['titleBn'] as String? ?? '',
      summaryBn: json['summaryBn'] as String? ?? '',
      summaryEn: json['summaryEn'] as String? ?? '',
      bulletsBn: (json['bulletsBn'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
      bulletsEn: (json['bulletsEn'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
        'categoryKey': categoryKey,
        'titleEn': titleEn,
        'titleBn': titleBn,
        'summaryBn': summaryBn,
        'summaryEn': summaryEn,
        'bulletsBn': bulletsBn,
        'bulletsEn': bulletsEn,
      };
}

@immutable
class MonetaryPolicyStatement {
  const MonetaryPolicyStatement({
    required this.cycleKey,
    required this.label,
    required this.periodMonths,
    required this.publishedDate,
    required this.repoRate,
    required this.sdfRate,
    required this.slfRate,
    required this.crrRate,
    required this.slrRate,
    required this.bankRate,
    required this.callMoneyRate,
    required this.targets,
    required this.directives,
    this.pdfUrl,
  });

  final String cycleKey;
  final String label;
  final String periodMonths;
  final String publishedDate;
  final String? pdfUrl;
  final double repoRate;
  final double sdfRate;
  final double slfRate;
  final double crrRate;
  final double slrRate;
  final double bankRate;
  final double callMoneyRate;
  final List<MonetaryTargetMetric> targets;
  final List<MonetaryDirectiveItem> directives;

  int get corridorSpreadBps => ((slfRate - sdfRate) * 100).round();

  factory MonetaryPolicyStatement.fromJson(Map<String, dynamic> json) {
    final rawTargets =
        json['targets_json'] ?? json['targets'] ?? const <dynamic>[];
    final rawDirectives =
        json['directives_json'] ?? json['directives'] ?? const <dynamic>[];

    return MonetaryPolicyStatement(
      cycleKey: json['cycle_key'] as String? ?? json['cycleKey'] as String? ?? '',
      label: json['label'] as String? ?? '',
      periodMonths: json['period_months'] as String? ??
          json['periodMonths'] as String? ??
          '',
      publishedDate: json['published_date'] as String? ??
          json['publishedDate'] as String? ??
          '',
      pdfUrl: json['pdf_url'] as String? ?? json['pdfUrl'] as String?,
      repoRate: ((json['repo_rate'] ?? json['repoRate']) as num?)?.toDouble() ??
          10.0,
      sdfRate:
          ((json['sdf_rate'] ?? json['sdfRate']) as num?)?.toDouble() ?? 8.5,
      slfRate:
          ((json['slf_rate'] ?? json['slfRate']) as num?)?.toDouble() ?? 11.5,
      crrRate:
          ((json['crr_rate'] ?? json['crrRate']) as num?)?.toDouble() ?? 4.0,
      slrRate:
          ((json['slr_rate'] ?? json['slrRate']) as num?)?.toDouble() ?? 13.0,
      bankRate:
          ((json['bank_rate'] ?? json['bankRate']) as num?)?.toDouble() ?? 4.0,
      callMoneyRate: ((json['call_money_rate'] ?? json['callMoneyRate']) as num?)
              ?.toDouble() ??
          9.85,
      targets: (rawTargets as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MonetaryTargetMetric.fromJson)
          .toList(growable: false),
      directives: (rawDirectives as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MonetaryDirectiveItem.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
        'cycle_key': cycleKey,
        'label': label,
        'period_months': periodMonths,
        'published_date': publishedDate,
        'pdf_url': pdfUrl,
        'repo_rate': repoRate,
        'sdf_rate': sdfRate,
        'slf_rate': slfRate,
        'crr_rate': crrRate,
        'slr_rate': slrRate,
        'bank_rate': bankRate,
        'call_money_rate': callMoneyRate,
        'targets_json': targets.map((e) => e.toJson()).toList(growable: false),
        'directives_json':
            directives.map((e) => e.toJson()).toList(growable: false),
      };
}

@immutable
class FiscalHighlightItem {
  const FiscalHighlightItem({
    required this.key,
    required this.titleEn,
    required this.titleBn,
    required this.headlineValue,
    required this.badgeLabel,
    required this.citizenBn,
    required this.citizenEn,
    required this.expertBn,
    required this.expertEn,
    required this.slabs,
  });

  final String key;
  final String titleEn;
  final String titleBn;
  final String headlineValue;
  final String badgeLabel;
  final String citizenBn;
  final String citizenEn;
  final String expertBn;
  final String expertEn;
  final List<String> slabs;

  PolicyDualInsight toDualInsight() => PolicyDualInsight(
        titleBn: titleBn,
        titleEn: titleEn,
        valueDisplay: headlineValue,
        badgeLabel: badgeLabel,
        citizenBn: citizenBn,
        citizenEn: citizenEn,
        expertBn: expertBn,
        expertEn: expertEn,
        technicalNote: slabs.isNotEmpty ? slabs.first : '',
        details: slabs,
      );

  factory FiscalHighlightItem.fromJson(Map<String, dynamic> json) {
    return FiscalHighlightItem(
      key: json['key'] as String? ?? '',
      titleEn: json['titleEn'] as String? ?? '',
      titleBn: json['titleBn'] as String? ?? '',
      headlineValue: json['headlineValue'] as String? ?? '',
      badgeLabel: json['badgeLabel'] as String? ?? '',
      citizenBn: json['citizenBn'] as String? ?? '',
      citizenEn: json['citizenEn'] as String? ?? '',
      expertBn: json['expertBn'] as String? ?? '',
      expertEn: json['expertEn'] as String? ?? '',
      slabs: (json['slabs'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
        'key': key,
        'titleEn': titleEn,
        'titleBn': titleBn,
        'headlineValue': headlineValue,
        'badgeLabel': badgeLabel,
        'citizenBn': citizenBn,
        'citizenEn': citizenEn,
        'expertBn': expertBn,
        'expertEn': expertEn,
        'slabs': slabs,
      };
}

@immutable
class FiscalPolicyBudget {
  const FiscalPolicyBudget({
    required this.fyKey,
    required this.label,
    required this.periodMonths,
    required this.totalBudgetCrore,
    required this.revenueTargetCrore,
    required this.nbrRevenueCrore,
    required this.nonTaxRevenueCrore,
    required this.deficitCrore,
    required this.deficitGdpPct,
    required this.bankBorrowingCrore,
    required this.nonBankBorrowingCrore,
    required this.foreignBorrowingCrore,
    required this.highlights,
    this.pdfUrl,
  });

  final String fyKey;
  final String label;
  final String periodMonths;
  final String? pdfUrl;
  final double totalBudgetCrore;
  final double revenueTargetCrore;
  final double nbrRevenueCrore;
  final double nonTaxRevenueCrore;
  final double deficitCrore;
  final double deficitGdpPct;
  final double bankBorrowingCrore;
  final double nonBankBorrowingCrore;
  final double foreignBorrowingCrore;
  final List<FiscalHighlightItem> highlights;

  double get totalFinancingCrore =>
      bankBorrowingCrore + nonBankBorrowingCrore + foreignBorrowingCrore;

  factory FiscalPolicyBudget.fromJson(Map<String, dynamic> json) {
    final rawHighlights =
        json['highlights_json'] ?? json['highlights'] ?? const <dynamic>[];
    return FiscalPolicyBudget(
      fyKey: json['fy_key'] as String? ?? json['fyKey'] as String? ?? '',
      label: json['label'] as String? ?? '',
      periodMonths: json['period_months'] as String? ??
          json['periodMonths'] as String? ??
          '',
      pdfUrl: json['pdf_url'] as String? ?? json['pdfUrl'] as String?,
      totalBudgetCrore: ((json['total_budget_crore'] ??
                  json['totalBudgetCrore']) as num?)
              ?.toDouble() ??
          790000,
      revenueTargetCrore: ((json['revenue_target_crore'] ??
                  json['revenueTargetCrore']) as num?)
              ?.toDouble() ??
          540000,
      nbrRevenueCrore:
          ((json['nbr_revenue_crore'] ?? json['nbrRevenueCrore']) as num?)
                  ?.toDouble() ??
              495000,
      nonTaxRevenueCrore: ((json['non_tax_revenue_crore'] ??
                  json['nonTaxRevenueCrore']) as num?)
              ?.toDouble() ??
          45000,
      deficitCrore:
          ((json['deficit_crore'] ?? json['deficitCrore']) as num?)
                  ?.toDouble() ??
              250000,
      deficitGdpPct:
          ((json['deficit_gdp_pct'] ?? json['deficitGdpPct']) as num?)
                  ?.toDouble() ??
              4.10,
      bankBorrowingCrore: ((json['bank_borrowing_crore'] ??
                  json['bankBorrowingCrore']) as num?)
              ?.toDouble() ??
          125000,
      nonBankBorrowingCrore: ((json['non_bank_borrowing_crore'] ??
                  json['nonBankBorrowingCrore']) as num?)
              ?.toDouble() ??
          30000,
      foreignBorrowingCrore: ((json['foreign_borrowing_crore'] ??
                  json['foreignBorrowingCrore']) as num?)
              ?.toDouble() ??
          95000,
      highlights: (rawHighlights as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(FiscalHighlightItem.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => {
        'fy_key': fyKey,
        'label': label,
        'period_months': periodMonths,
        'pdf_url': pdfUrl,
        'total_budget_crore': totalBudgetCrore,
        'revenue_target_crore': revenueTargetCrore,
        'nbr_revenue_crore': nbrRevenueCrore,
        'non_tax_revenue_crore': nonTaxRevenueCrore,
        'deficit_crore': deficitCrore,
        'deficit_gdp_pct': deficitGdpPct,
        'bank_borrowing_crore': bankBorrowingCrore,
        'non_bank_borrowing_crore': nonBankBorrowingCrore,
        'foreign_borrowing_crore': foreignBorrowingCrore,
        'highlights_json':
            highlights.map((e) => e.toJson()).toList(growable: false),
      };
}
