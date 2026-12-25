import '../models/circular_model.dart';

/// Realistic Bangladesh Bank mock circulars dataset (12 entries with linked
/// amendment chains across all 7 departments).
abstract final class MockCircularsData {
  static final List<CircularModel> circulars = [
    // Chain 1: Loan Classification & Provisioning (BRPD 05/2023 -> 12/2025 -> 14/2026)
    CircularModel(
      id: 'brpd_14_2026',
      circularNumber: 'BRPD Circular No. 14',
      department: BbDepartment.brpd,
      title:
          'Revised Master Guidelines on Loan Classification and Provisioning Standards',
      summary:
          'Aligns overdue bucketing rules with international risk-based supervision standards and sets quarterly provisioning verification requirements for scheduled banks effective Q1 2027.',
      keyHighlights: [
        'Sub-standard, Doubtful, and Bad/Loss aging buckets tightened for term loans.',
        'Quarterly board-reviewed provisioning adequacy certificate mandatory.',
        'Rescheduled loans require demonstrable cash-flow recovery before upgrade.',
      ],
      issueDate: DateTime(2026, 12, 22),
      effectiveDate: DateTime(2027, 1, 1),
      complianceDeadline: DateTime(2026, 12, 31),
      status: CircularStatus.supersedesPrevious,
      keywords: [
        'NPL',
        'Loan Classification',
        'Provisioning',
        'BRPD',
        'Credit Risk',
        'CL-1',
      ],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/brpd/nov272024brpd15e.pdf',
      isMaster: true,
      masterCategory: 'Loan Classification & Provisioning',
      amendmentChainId: 'loan_classification',
      amendments: const [
        AmendmentNode(
          circularId: 'brpd_05_2023',
          stageLabel: 'Original',
          circularNumber: 'BRPD Circular No. 05 (2023)',
          year: 2023,
          note: 'Baseline post-pandemic classification & deferral policy.',
        ),
        AmendmentNode(
          circularId: 'brpd_12_2025',
          stageLabel: 'Amended',
          circularNumber: 'BRPD Circular Letter No. 12 (2025)',
          year: 2025,
          note: 'Phased transition to 90-day past-due recognition norms.',
        ),
        AmendmentNode(
          circularId: 'brpd_14_2026',
          stageLabel: 'Current',
          circularNumber: 'BRPD Circular No. 14 (2026)',
          year: 2026,
          note: 'Full master guideline superseding earlier transitional relaxations.',
          isCurrent: true,
        ),
      ],
    ),
    CircularModel(
      id: 'feid_22_2026',
      circularNumber: 'FEID Circular Letter No. 22',
      department: BbDepartment.feid,
      title:
          'Updated LC Margin Requirements and Export Proceeds Realization Reporting',
      summary:
          'Streamlines Authorized Dealer reporting for deferred export proceeds and updates indicative cash LC margin guidance for essential vs. non-essential import categories.',
      keyHighlights: [
        'Digital declaration of overdue export bills via FEID online portal.',
        'Capital machinery and energy imports retain prioritized settlement queues.',
        'Weekly Net Open Position reconciliation required from AD treasury desks.',
      ],
      issueDate: DateTime(2026, 12, 19),
      effectiveDate: DateTime(2026, 12, 20),
      complianceDeadline: DateTime(2027, 1, 7),
      status: CircularStatus.amended,
      keywords: [
        'LC',
        'FX',
        'Export Proceeds',
        'FEID',
        'Remittance',
        'Authorized Dealer',
      ],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/fepd/jul222026fepd-122e.pdf',
      amendmentChainId: 'fx_reporting',
      amendments: const [
        AmendmentNode(
          circularId: 'feid_09_2024',
          stageLabel: 'Original',
          circularNumber: 'FEID Circular No. 09 (2024)',
          year: 2024,
          note: 'Introduced standardized AD branch export proceeds tracking.',
        ),
        AmendmentNode(
          circularId: 'feid_22_2026',
          stageLabel: 'Current',
          circularNumber: 'FEID Circular Letter No. 22 (2026)',
          year: 2026,
          note: 'Updated LC margin brackets and weekly NOP verification.',
          isCurrent: true,
        ),
      ],
    ),
    CircularModel(
      id: 'dos_08_2026',
      circularNumber: 'DOS Circular No. 08',
      department: BbDepartment.dos,
      title:
          'Bi-Weekly CRR & SLR Compliance Submission and Liquidity Coverage Templates',
      summary:
          'Consolidates off-site supervision return templates for CRR/SLR maintenance, LCR stress buckets, and NSFR quarterly monitoring across conventional and Islamic banks.',
      keyHighlights: [
        'Maintains 4.0% daily average CRR (3.5% minimum floor) and 13.0% SLR.',
        'Adds automated validation checks for intraday liquidity disclosures.',
        'Revised submission cutoff moved to 5:00 PM BST on reporting days.',
      ],
      issueDate: DateTime(2026, 12, 15),
      effectiveDate: DateTime(2027, 1, 1),
      complianceDeadline: DateTime(2027, 1, 15),
      status: CircularStatus.active,
      keywords: ['CRR', 'SLR', 'LCR', 'NSFR', 'Liquidity', 'DOS'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/dos/apr022020dosl08.pdf',
      isMaster: true,
      masterCategory: 'CRR & SLR Maintenance Framework',
    ),
    CircularModel(
      id: 'psd_11_2026',
      circularNumber: 'PSD Circular No. 11',
      department: BbDepartment.psd,
      title:
          'Interoperable BanglaQR Settlement Windows and Daily MFS Transaction Limits',
      summary:
          'Enhances real-time settlement finality across IDTP/BanglaQR participants and recalibrates merchant MDR slabs alongside tiered daily MFS transfer caps.',
      keyHighlights: [
        'T+0 settlement cycle expanded to weekend merchant batches.',
        'Two-factor risk scoring required for high-value agent cash-out flows.',
        'Mandatory uptime SLA of 99.5% for interoperable switching endpoints.',
      ],
      issueDate: DateTime(2026, 12, 6),
      effectiveDate: DateTime(2027, 1, 15),
      complianceDeadline: DateTime(2027, 1, 20),
      status: CircularStatus.amended,
      keywords: ['PSD', 'MFS', 'BanglaQR', 'Payments', 'IDTP', 'Fintech'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/psd/nov202025psd13_glossary.pdf',
      amendmentChainId: 'digital_payments',
      amendments: const [
        AmendmentNode(
          circularId: 'psd_03_2024',
          stageLabel: 'Original',
          circularNumber: 'PSD Circular No. 03 (2024)',
          year: 2024,
          note: 'Initial interoperable BanglaQR pricing and clearing rulebook.',
        ),
        AmendmentNode(
          circularId: 'psd_11_2026',
          stageLabel: 'Current',
          circularNumber: 'PSD Circular No. 11 (2026)',
          year: 2026,
          note: 'Weekend T+0 clearing and revised MFS daily limit caps.',
          isCurrent: true,
        ),
      ],
    ),
    CircularModel(
      id: 'dfim_05_2026',
      circularNumber: 'DFIM Circular No. 05',
      department: BbDepartment.dfim,
      title:
          'Corporate Governance & Independent Director Disclosures for Finance Companies',
      summary:
          'Sets refreshed fit-and-proper criteria, board risk committee charter templates, and conflict-of-interest reporting obligations for licensed finance companies.',
      keyHighlights: [
        'Minimum 25% independent representation on audit and risk committees.',
        'Annual related-party exposure attestation signed by Managing Director.',
        'Quarterly disclosure summary published on institutional websites.',
      ],
      issueDate: DateTime(2026, 11, 28),
      effectiveDate: DateTime(2026, 12, 1),
      complianceDeadline: DateTime(2027, 1, 31),
      status: CircularStatus.active,
      keywords: ['DFIM', 'NBFI', 'Governance', 'Risk Committee', 'Board'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/fid/dec042024dfiml37.pdf',
    ),
    CircularModel(
      id: 'smespd_07_2026',
      circularNumber: 'SMESPD Circular No. 07',
      department: BbDepartment.smespd,
      title:
          'Refinance Scheme Expansion for Women Entrepreneurs and CMSME Green Clusters',
      summary:
          'Raises ceiling allocations under the Bangladesh Bank CMSME refinance window with streamlined collateral-free onboarding for verified women-led enterprises.',
      keyHighlights: [
        'Concessional refinance cap lifted for climate-resilient manufacturing.',
        'Single-page simplified credit assessment form for micro-enterprises.',
        'Banks must dedicate at least 15% of SME portfolios to women-led firms.',
      ],
      issueDate: DateTime(2026, 11, 18),
      effectiveDate: DateTime(2026, 12, 1),
      status: CircularStatus.active,
      keywords: ['SMESPD', 'CMSME', 'Refinance', 'Green Finance', 'Women'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/smespd/jul092025smespd02.pdf',
    ),
    CircularModel(
      id: 'acd_04_2026',
      circularNumber: 'ACD Circular No. 04',
      department: BbDepartment.acd,
      title:
          'FY26–27 Agricultural & Rural Credit Disbursement Targets and Cold-Storage Lines',
      summary:
          'Announces updated bank-wise agricultural lending allocations prioritizing Boro cultivation inputs, livestock insurance linkages, and rural cold-storage infrastructure.',
      keyHighlights: [
        'Mandatory branch-level target tracking for rural and semi-urban outlets.',
        'Dedicated working capital allocation for perishable produce storage.',
        'Monthly progress uploaded via Bangladesh Bank e-return dashboard.',
      ],
      issueDate: DateTime(2026, 11, 4),
      effectiveDate: DateTime(2026, 11, 10),
      complianceDeadline: DateTime(2027, 2, 15),
      status: CircularStatus.active,
      keywords: ['ACD', 'Agriculture', 'Rural Credit', 'Cold Storage'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/acd/aug162026acd-103.pdf',
    ),
    // Older linked circulars so timeline navigation always lands on a real detail view
    CircularModel(
      id: 'brpd_12_2025',
      circularNumber: 'BRPD Circular Letter No. 12',
      department: BbDepartment.brpd,
      title:
          'Transitional Past-Due Recognition Framework for Term and Working Capital Loans',
      summary:
          'Introduced phased 90-day overdue recognition benchmarks preparing scheduled banks for the 2026 consolidated master guideline on loan classification.',
      keyHighlights: [
        'Phased migration schedule for corporate and commercial portfolios.',
        'Interim provisioning guidance for restructured manufacturing loans.',
        'Now superseded by BRPD Circular No. 14 (2026).',
      ],
      issueDate: DateTime(2025, 8, 14),
      effectiveDate: DateTime(2025, 9, 1),
      status: CircularStatus.superseded,
      keywords: ['NPL', 'Loan Classification', 'BRPD', 'Transitional'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/brpd/dec212025brpdl29e.pdf',
      amendmentChainId: 'loan_classification',
      amendments: const [
        AmendmentNode(
          circularId: 'brpd_05_2023',
          stageLabel: 'Original',
          circularNumber: 'BRPD Circular No. 05 (2023)',
          year: 2023,
          note: 'Baseline post-pandemic classification & deferral policy.',
        ),
        AmendmentNode(
          circularId: 'brpd_12_2025',
          stageLabel: 'Current',
          circularNumber: 'BRPD Circular Letter No. 12 (2025)',
          year: 2025,
          note: 'Phased transition to 90-day past-due recognition norms.',
          isCurrent: true,
        ),
        AmendmentNode(
          circularId: 'brpd_14_2026',
          stageLabel: 'Superseded By',
          circularNumber: 'BRPD Circular No. 14 (2026)',
          year: 2026,
          note: 'Full master guideline superseding earlier transitional relaxations.',
        ),
      ],
    ),
    CircularModel(
      id: 'brpd_05_2023',
      circularNumber: 'BRPD Circular No. 05',
      department: BbDepartment.brpd,
      title:
          'Baseline Loan Classification, Deferral Review & General Provisioning Rules',
      summary:
          'Established post-pandemic baseline rules governing special mention accounts, general provisioning percentages, and periodic loan review documentation.',
      keyHighlights: [
        'Consolidated 2020–2022 temporary repayment deferral circulars.',
        'Set standard 1% general provision for unclassified corporate exposures.',
        'Later amended by BRPD Circular Letter No. 12 (2025).',
      ],
      issueDate: DateTime(2023, 5, 22),
      effectiveDate: DateTime(2023, 6, 1),
      status: CircularStatus.superseded,
      keywords: ['NPL', 'Loan Classification', 'Provisioning', 'BRPD'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/brpd/jun202023brpd11.pdf',
      amendmentChainId: 'loan_classification',
      amendments: const [
        AmendmentNode(
          circularId: 'brpd_05_2023',
          stageLabel: 'Original',
          circularNumber: 'BRPD Circular No. 05 (2023)',
          year: 2023,
          note: 'Baseline post-pandemic classification & deferral policy.',
          isCurrent: true,
        ),
        AmendmentNode(
          circularId: 'brpd_12_2025',
          stageLabel: 'Amended',
          circularNumber: 'BRPD Circular Letter No. 12 (2025)',
          year: 2025,
          note: 'Phased transition to 90-day past-due recognition norms.',
        ),
        AmendmentNode(
          circularId: 'brpd_14_2026',
          stageLabel: 'Superseded By',
          circularNumber: 'BRPD Circular No. 14 (2026)',
          year: 2026,
          note: 'Full master guideline superseding earlier transitional relaxations.',
        ),
      ],
    ),
    CircularModel(
      id: 'feid_09_2024',
      circularNumber: 'FEID Circular No. 09',
      department: BbDepartment.feid,
      title:
          'Authorized Dealer Branch Standards for Export Proceeds & FX Settlement',
      summary:
          'Defined standardized monthly reconciliation logs and SWIFT settlement verification steps for AD branches handling RMG and IT export proceeds.',
      keyHighlights: [
        'Introduced uniform exporter realization tracking identifiers.',
        'Clarified bank obligations on overdue export bill follow-ups.',
        'Updated in December 2026 by FEID Circular Letter No. 22.',
      ],
      issueDate: DateTime(2024, 6, 11),
      effectiveDate: DateTime(2024, 7, 1),
      status: CircularStatus.superseded,
      keywords: ['FEID', 'FX', 'Export Proceeds', 'LC'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/fepd-2/dec152026fepd-214e.pdf',
      amendmentChainId: 'fx_reporting',
      amendments: const [
        AmendmentNode(
          circularId: 'feid_09_2024',
          stageLabel: 'Original',
          circularNumber: 'FEID Circular No. 09 (2024)',
          year: 2024,
          note: 'Introduced standardized AD branch export proceeds tracking.',
          isCurrent: true,
        ),
        AmendmentNode(
          circularId: 'feid_22_2026',
          stageLabel: 'Amended By',
          circularNumber: 'FEID Circular Letter No. 22 (2026)',
          year: 2026,
          note: 'Updated LC margin brackets and weekly NOP verification.',
        ),
      ],
    ),
    CircularModel(
      id: 'psd_03_2024',
      circularNumber: 'PSD Circular No. 03',
      department: BbDepartment.psd,
      title: 'BanglaQR Interoperable Merchant Acquiring & Settlement Rulebook',
      summary:
          'Launched unified QR acceptance rules across commercial banks and MFS providers to encourage cashless retail payments nationwide.',
      keyHighlights: [
        'Single QR specification across all licensed acquirers.',
        'Initial weekday T+1 settlement timetable and dispute workflow.',
        'Expanded in December 2026 via PSD Circular No. 11.',
      ],
      issueDate: DateTime(2024, 3, 19),
      effectiveDate: DateTime(2024, 4, 15),
      status: CircularStatus.superseded,
      keywords: ['PSD', 'BanglaQR', 'MFS', 'Payments'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/brpd/apr032024brpd07.pdf',
      amendmentChainId: 'digital_payments',
      amendments: const [
        AmendmentNode(
          circularId: 'psd_03_2024',
          stageLabel: 'Original',
          circularNumber: 'PSD Circular No. 03 (2024)',
          year: 2024,
          note: 'Initial interoperable BanglaQR pricing and clearing rulebook.',
          isCurrent: true,
        ),
        AmendmentNode(
          circularId: 'psd_11_2026',
          stageLabel: 'Amended By',
          circularNumber: 'PSD Circular No. 11 (2026)',
          year: 2026,
          note: 'Weekend T+0 clearing and revised MFS daily limit caps.',
        ),
      ],
    ),
    CircularModel(
      id: 'brpd_09_2026',
      circularNumber: 'BRPD Circular No. 09',
      department: BbDepartment.brpd,
      title:
          'Repo Rate Alignment and Commercial Lending Reference Spread Transparency',
      summary:
          'Provides disclosure guidance on floating lending rate resets, treasury bill pass-through timing, and customer notification norms during monetary tightening.',
      keyHighlights: [
        'Borrowers must receive 15 days notice prior to floating-rate repricing.',
        'Reference rate components must be published monthly on bank websites.',
        'Applies to all new and renewed corporate term facilities.',
      ],
      issueDate: DateTime(2026, 10, 29),
      effectiveDate: DateTime(2026, 11, 1),
      status: CircularStatus.active,
      keywords: ['Repo', 'Monetary Policy', 'Interest Rate', 'BRPD', 'ALCO'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/brpd-2/dec202026brpd-2l20e.pdf',
    ),
    // Core Master Circulars & Guidelines
    CircularModel(
      id: 'feid_gfet_master',
      circularNumber: 'GFET Compendium (Vol. 1 & 2)',
      department: BbDepartment.feid,
      title:
          'Guidelines for Foreign Exchange Transactions (GFET) — Master Compendium',
      summary:
          'Primary Bangladesh Bank master rulebook governing Authorized Dealer operations, LCs, export proceeds repatriation, NITA accounts, and outward remittances.',
      keyHighlights: [
        'Consolidated FX regulations for AD branches and international trade desks.',
        'Covers import LC settlement, inward/outward remittance, and travel entitlements.',
        'Read together with subsequent FEID circulars for latest threshold updates.',
      ],
      issueDate: DateTime(2026, 7, 1),
      effectiveDate: DateTime(2026, 7, 1),
      status: CircularStatus.active,
      keywords: ['GFET', 'Master Circular', 'FX', 'LC', 'Remittance', 'AD'],
      pdfUrl: 'https://www.bb.org.bd/aboutus/regulationguideline/foreignexchange/gudforextransvol2_05032018.pdf',
      isMaster: true,
      masterCategory: 'Guidelines for Foreign Exchange (GFET)',
    ),
    CircularModel(
      id: 'brpd_single_borrower_master',
      circularNumber: 'BRPD Master Circular No. 01',
      department: BbDepartment.brpd,
      title:
          'Single Borrower Exposure Limit & Large Loan Concentration Framework',
      summary:
          'Defines funded and non-funded exposure ceilings (15% funded / 25% total capital) per individual or group borrower alongside large-loan portfolio caps.',
      keyHighlights: [
        'Funded exposure capped at 15% and aggregate exposure at 25% of eligible capital.',
        'Mandatory Bangladesh Bank NOC prior to exceeding prudential exceptions.',
        'Quarterly large-loan concentration reporting by Credit Risk Management.',
      ],
      issueDate: DateTime(2026, 5, 18),
      effectiveDate: DateTime(2026, 6, 1),
      status: CircularStatus.active,
      keywords: ['Single Borrower', 'Exposure Limit', 'Master Circular', 'BRPD', 'Credit'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/brpd/jan162022brpd01e.pdf',
      isMaster: true,
      masterCategory: 'Single Borrower Exposure Limit',
    ),
    CircularModel(
      id: 'brpd_risk_mgmt_master',
      circularNumber: 'BRPD Risk Management Master',
      department: BbDepartment.brpd,
      title:
          'Bank Company Act Governance & Core Risk Management Guidelines (IC&C, Credit, ALM)',
      summary:
          'Core supervisory framework aligning Bank Company Act board governance, Risk Management Committee oversight, and six core banking risk areas.',
      keyHighlights: [
        'Covers Credit, ALM, FX, Internal Control & Compliance, Money Laundering, and IT Risk.',
        'Defines Chief Risk Officer (CRO) independence and Board Risk Committee charter.',
        'Semi-annual Comprehensive Risk Management Report (CRMR) submission.',
      ],
      issueDate: DateTime(2026, 4, 10),
      effectiveDate: DateTime(2026, 4, 15),
      status: CircularStatus.active,
      keywords: ['Bank Company Act', 'Risk Management', 'Master Circular', 'Governance', 'BRPD'],
      pdfUrl: 'https://www.bb.org.bd/aboutus/regulationguideline/bankriskmngment2018.pdf',
      isMaster: true,
      masterCategory: 'Bank Company Act & Risk Management',
    ),
    CircularModel(
      id: 'dos_bfiu_mlpa_master',
      circularNumber: 'BFIU Master Circular No. 26',
      department: BbDepartment.dos,
      title:
          'BFIU / MLPA & Anti-Terrorism Compliance Master Guidelines for Banks & MFS',
      summary:
          'Consolidated Money Laundering Prevention Act (MLPA) & BFIU master instructions covering e-KYC, PEP screening, TBML checks, and goAML STR/CTR filing.',
      keyHighlights: [
        'Mandatory Trade-Based Money Laundering (TBML) price verification on LCs.',
        'Tiered e-KYC onboarding rules and Beneficial Ownership verification.',
        'Immediate goAML STR submission upon detecting suspicious patterns.',
      ],
      issueDate: DateTime(2026, 3, 22),
      effectiveDate: DateTime(2026, 4, 1),
      status: CircularStatus.active,
      keywords: ['BFIU', 'MLPA', 'AML', 'KYC', 'Master Circular', 'Compliance'],
      pdfUrl: 'https://www.bb.org.bd/mediaroom/circulars/aml/jun162020bfiu26.pdf',
      isMaster: true,
      masterCategory: 'BFIU / MLPA Compliance Master',
    ),
  ];

  static CircularModel? findById(String id) {
    for (final c in circulars) {
      if (c.id == id) return c;
    }
    return null;
  }
}
