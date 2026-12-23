import '../models/news_article_model.dart';

/// Realistic Bangladesh banking news dataset (6 articles linked directly to
/// mock circulars in `MockCircularsData`).
abstract final class MockNewsData {
  static final List<NewsArticleModel> articles = [
    NewsArticleModel(
      id: 'news_npl_rules_2026',
      category: NewsCategory.bankingRegulation,
      headline:
          'Banks Brace for Tighter Provisioning as BB Issues Master Loan Classification Rules',
      excerpt:
          'BRPD Circular No. 14 consolidates transitional relaxations and sets a 31 December deadline for quarterly provisioning certification.',
      source: 'Financial Brief BD',
      author: 'Tanvir Ahmed',
      publishedAt: DateTime(2026, 12, 23, 8, 45),
      publishTimeLabel: '2h ago',
      readTimeMinutes: 4,
      isFeatured: true,
      relatedCircularId: 'brpd_14_2026',
      keywords: ['NPL', 'Loan Classification', 'Provisioning', 'BRPD'],
      keyTakeaways: [
        'Supersedes BRPD 05 (2023) and transitional letter 12 (2025).',
        'Risk committees must verify cash-flow recovery before loan upgrades.',
        'Q4 capital planning should stress-test CRAR under stricter buckets.',
      ],
      bodyParagraphs: [
        'Commercial banks across Bangladesh are updating internal credit-risk models after Bangladesh Bank issued BRPD Circular No. 14, establishing a unified framework for loan classification and provisioning ahead of 2027.',
        'Treasury and risk officers say the master circular marks a decisive transition away from pandemic-era deferrals, bringing local overdue aging standards closer to international risk-based supervision norms.',
        'While well-capitalized Tier-1 banks had already provisioned conservatively during Q2 and Q3, smaller institutions with elevated legacy NPL ratios face tighter year-end earnings pressure and heightened collateral recovery targets.',
        'Credit administration teams should complete portfolio re-bucketing checks before the 31 December 2026 compliance certification window to ensure seamless board sign-off and accurate off-site reporting.',
      ],
    ),
    NewsArticleModel(
      id: 'news_fx_lc_2026',
      category: NewsCategory.forex,
      headline:
          'Remittance Momentum & Updated LC Margins Ease AD Branch Settlement Queues',
      excerpt:
          'Strong \$2.40B monthly inflows paired with revised FEID reporting help importers plan Q1 trade bills smoothly.',
      source: 'Dhaka Markets',
      author: 'Nusrat Jahan',
      publishedAt: DateTime(2026, 12, 21, 14, 15),
      publishTimeLabel: '5h ago',
      readTimeMinutes: 3,
      relatedCircularId: 'feid_22_2026',
      keywords: ['LC', 'FX', 'Remittance', 'FEID', 'BPM6'],
      keyTakeaways: [
        'Weekly Net Open Position reconciliation is now mandatory for AD desks.',
        'Capital machinery and energy LCs continue receiving clearing priority.',
      ],
      bodyParagraphs: [
        'Authorized Dealer branches report notably smoother dollar liquidity in December after formal remittance inflows held firmly above \$2.3B per month and BPM6 reserves crossed the \$20B mark.',
        'Bangladesh Bank’s latest FEID Circular Letter No. 22 pairs digital export-proceeds verification with updated cash LC margin brackets, enabling faster turnaround on essential raw-material shipments.',
        'Trade finance desks advise corporate clients to synchronize deferred export realization tracking early each week to avoid automated exception flags ahead of the 7 January portal cutoff.',
      ],
    ),
    NewsArticleModel(
      id: 'news_repo_yields_2026',
      category: NewsCategory.monetaryPolicy,
      headline:
          'Treasury Yields Firm Up as Banks Price In Sustained 10.00% Policy Rate',
      excerpt:
          '91-day T-Bill cut-off yields hit 11.65% while ALCO desks balance higher deposit costs against sovereign carry.',
      source: 'Banking Desk',
      author: 'Mahmudul Hasan',
      publishedAt: DateTime(2026, 12, 18, 10, 0),
      publishTimeLabel: '1d ago',
      readTimeMinutes: 3,
      relatedCircularId: 'brpd_09_2026',
      keywords: ['Repo', 'T-Bill', 'Monetary Policy', 'Interest Rate'],
      keyTakeaways: [
        'Borrowers need 15 days written notice before floating-rate resets.',
        'Call money hovered at 9.85%, slightly below the policy repo corridor.',
      ],
      bodyParagraphs: [
        'Primary dealer auctions closed with firmer short-term yields this week as treasury desks positioned portfolios for an extended period of tight monetary conditions around the 10.00% repo rate.',
        'Point-to-point inflation easing toward 9.92% has tempered expectations of an immediate follow-up hike, yet bankers remain cautious about term-deposit competition heading into year-end balance sheet closing.',
        'Under BRPD Circular No. 09, banks must maintain full transparency when resetting floating corporate loan rates, publishing updated reference spreads monthly and providing advance customer notices.',
      ],
    ),
    NewsArticleModel(
      id: 'news_crr_slr_2026',
      category: NewsCategory.monetaryPolicy,
      headline:
          'Off-Site Supervision Tightens Automated Checks for Bi-Weekly CRR & SLR Returns',
      excerpt:
          'DOS Circular No. 08 standardizes liquidity coverage disclosures with a firmer 5:00 PM BST filing cutoff.',
      source: 'Monetary Watch BD',
      author: 'Farhana Karim',
      publishedAt: DateTime(2026, 12, 16, 16, 30),
      publishTimeLabel: '2d ago',
      readTimeMinutes: 2,
      relatedCircularId: 'dos_08_2026',
      keywords: ['CRR', 'SLR', 'DOS', 'Liquidity'],
      keyTakeaways: [
        'Statutory ratios remain unchanged at 4.0% CRR and 13.0% SLR.',
        'Automated validation minimizes manual revision cycles for treasury ops.',
      ],
      bodyParagraphs: [
        'Bank treasury operations teams are mapping internal core-banking extracts to the refreshed templates introduced by DOS Circular No. 08 for bi-weekly reserve maintenance and LCR stress buckets.',
        'Although headline reserve requirements remain unchanged at a combined 17.0%, off-site supervisors emphasized stricter timestamp discipline for intraday liquidity disclosures.',
        'Institutions adopting automated XML validation early are expected to reduce end-of-day reconciliation delays ahead of the 15 January 2027 compliance close.',
      ],
    ),
    NewsArticleModel(
      id: 'news_banglaqr_2026',
      category: NewsCategory.payments,
      headline:
          'Weekend T+0 BanglaQR Settlement Aims to Accelerate Merchant Cashless Adoption',
      excerpt:
          'PSD Circular No. 11 introduces real-time weekend batch clearing and tighter MFS agent cash-out risk scoring.',
      source: 'FinTech Bangladesh',
      author: 'Rafiqul Islam',
      publishedAt: DateTime(2026, 12, 9, 11, 20),
      publishTimeLabel: '5d ago',
      readTimeMinutes: 3,
      relatedCircularId: 'psd_11_2026',
      keywords: ['BanglaQR', 'MFS', 'PSD', 'Payments'],
      keyTakeaways: [
        '99.5% uptime SLA mandated for interoperable switching endpoints.',
        'Weekend T+0 settlement eliminates multi-day merchant float friction.',
      ],
      bodyParagraphs: [
        'Retail acquirers and mobile financial service operators welcomed PSD Circular No. 11’s extension of same-day settlement to weekend BanglaQR transactions, removing a major hurdle for SME merchants.',
        'Alongside faster clearing, Bangladesh Bank raised operational resilience standards—requiring real-time two-factor scoring on high-value agent cash-outs and strict switching uptime reporting.',
        'Digital banking heads project measurable growth in QR retail volume during Q1 2027 once upgraded reconciliation APIs pass live sandbox certification.',
      ],
    ),
    NewsArticleModel(
      id: 'news_sme_green_2026',
      category: NewsCategory.creditSme,
      headline:
          'CMSME Green Refinance Window Opens With Simplified Onboarding for Women-Led Firms',
      excerpt:
          'SMESPD Circular No. 07 lifts concessional caps and reinforces the 15% women-entrepreneur portfolio target.',
      source: 'Enterprise & Banking',
      author: 'Sadia Rahman',
      publishedAt: DateTime(2026, 11, 24, 9, 10),
      publishTimeLabel: '2w ago',
      readTimeMinutes: 3,
      relatedCircularId: 'smespd_07_2026',
      keywords: ['SMESPD', 'CMSME', 'Green Finance', 'Refinance'],
      keyTakeaways: [
        'Single-page credit assessment form speeds micro-enterprise turnaround.',
        'Climate-resilient clusters receive elevated refinance ceilings.',
      ],
      bodyParagraphs: [
        'Small-business lending divisions have received fresh momentum from SMESPD Circular No. 07, expanding access to lower-cost Bangladesh Bank refinance funds for energy-efficient CMSME clusters.',
        'Branch managers noted that the newly authorized single-page credit assessment template significantly cuts documentation overhead for verified women-owned micro-enterprises.',
        'Lenders meeting the 15% women-entrepreneur allocation threshold can also leverage faster quarterly disbursement reimbursement through the central bank portal.',
      ],
    ),
  ];
}
