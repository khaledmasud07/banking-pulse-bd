import '../models/policy_models.dart';

/// Instant offline-first fallback datasets mirroring Supabase's seeded
/// `monetary_policy_statements` and `fiscal_policy_budgets` tables.
abstract final class MockPolicyData {
  static const List<MonetaryPolicyStatement> monetaryStatements = [
    MonetaryPolicyStatement(
      cycleKey: 'h1_fy27',
      label: 'H1 FY27',
      periodMonths: 'Jul–Dec 2026',
      publishedDate: '27 Jul 2026',
      pdfUrl:
          'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/policy_pdfs/mps_latest.pdf',
      repoRate: 10.00,
      sdfRate: 8.50,
      slfRate: 11.50,
      crrRate: 4.00,
      slrRate: 13.00,
      bankRate: 4.00,
      callMoneyRate: 9.85,
      targets: [
        MonetaryTargetMetric(
          key: 'cpi_inflation',
          titleEn: 'CPI Inflation (P2P)',
          titleBn: 'মূল্যস্ফীতি (CPI)',
          actual: 9.92,
          target: 6.50,
          maxScale: 13.0,
          status: 'above_target',
          citizenBn:
              'নিত্যপণ্যের দাম কিছুটা কমলেও এখনও ৬.৫% লক্ষ্যমাত্রার উপরে রয়েছে; বাজারদর নিয়ন্ত্রণে উচ্চ সুদহার বজায় রাখা হয়েছে।',
          citizenEn:
              'Everyday essentials are easing slightly but remain above the 6.5% target, keeping borrowing rates firm.',
          expertBn:
              'সংকোচনমূলক রেপো ও চাহিদা নিয়ন্ত্রণের ফলে খাদ্য মূল্যস্ফীতি নরম হয়েছে, তবে সরবরাহ চেইন ঝুঁকি রয়ে গেছে।',
          expertEn:
              'Contractionary 10.00% policy rate dampens demand-pull inflation; spread above target (+342 bps) limits near-term easing.',
          technicalVariance: '-0.45% MoM · +3.42% vs target',
        ),
        MonetaryTargetMetric(
          key: 'private_credit',
          titleEn: 'Private Sector Credit Growth',
          titleBn: 'বেসরকারি খাতে ঋণ প্রবৃদ্ধি',
          actual: 9.80,
          target: 10.00,
          maxScale: 15.0,
          status: 'on_track',
          citizenBn:
              'ব্যবসা ও ব্যক্তিগত ঋণের প্রবাহ নিয়ন্ত্রিত থাকায় নতুন ঋণের সুদ কিছুটা চড়া থাকতে পারে।',
          citizenEn:
              'Business and retail loan approvals remain selective with firm interest costs.',
          expertBn:
              'বেসরকারি ঋণ ১০.০০% সীমার নিচে (৯.৮০%) থাকায় অভ্যন্তরীণ চাহিদা-জনিত চাপ নিয়ন্ত্রিত হচ্ছে।',
          expertEn:
              'Running 20 bps below the 10.00% MPS ceiling, containing aggregate demand while crowding-in CMSME working capital.',
          technicalVariance: '-0.20% vs MPS ceiling',
        ),
        MonetaryTargetMetric(
          key: 'public_credit',
          titleEn: 'Public Sector Credit Growth',
          titleBn: 'সরকারি খাতে ঋণ প্রবৃদ্ধি',
          actual: 14.20,
          target: 16.50,
          maxScale: 22.0,
          status: 'on_track',
          citizenBn:
              'ব্যাংক থেকে সরকারের ঋণ গ্রহণ সীমিত থাকায় সাধারণ মানুষের আমানতে নিরাপত্তা ও তারল্য বজায় আছে।',
          citizenEn:
              'Disciplined government bank borrowing keeps more liquidity available for productive loans.',
          expertBn:
              'সরকারি ঋণ প্রবৃদ্ধি ১৬.৫% লক্ষ্যমাত্রার নিচে থাকায় বেসরকারি খাতে ক্রাউডিং-আউট ঝুঁকি কমেছে।',
          expertEn:
              'Lower public borrowing vs 16.50% projection eases G-Sec auction pressure and reduces crowding-out.',
          technicalVariance: '-2.30% below target',
        ),
        MonetaryTargetMetric(
          key: 'm2_growth',
          titleEn: 'Broad Money (M2) Growth',
          titleBn: 'ব্যাপক মুদ্রা (M2) প্রবৃদ্ধি',
          actual: 8.40,
          target: 9.50,
          maxScale: 14.0,
          status: 'tightening',
          citizenBn:
              'বাজারে অতিরিক্ত টাকা ছড়ানো বন্ধ থাকায় টাকার মান স্থিতিশীল রাখতে সাহায্য করছে।',
          citizenEn:
              'Controlled money supply supports taka purchasing power stability.',
          expertBn:
              'নিট বৈদেশিক সম্পদ (NFA) পুনরুদ্ধার ও রিজার্ভ মান বৃদ্ধিতে M2 প্রবৃদ্ধি নিয়ন্ত্রিত গতিতে রয়েছে।',
          expertEn:
              'Strict reserve money anchoring keeps M2 110 bps below ceiling despite rising remittance-led NFA.',
          technicalVariance: '-1.10% vs MPS ceiling',
        ),
        MonetaryTargetMetric(
          key: 'domestic_credit',
          titleEn: 'Domestic Credit Growth',
          titleBn: 'মোট অভ্যন্তরীণ ঋণ প্রবৃদ্ধি',
          actual: 10.90,
          target: 11.80,
          maxScale: 16.0,
          status: 'on_track',
          citizenBn: 'অর্থনীতিতে সামগ্রিক ঋণপ্রবাহ ভারসাম্যপূর্ণ রয়েছে।',
          citizenEn:
              'Overall credit expansion stays balanced across public and private borrowers.',
          expertBn:
              'অভ্যন্তরীণ ঋণ প্রবৃদ্ধি ১১.৮% লক্ষ্যমাত্রার নিচে অবস্থান করায় মূল্যস্ফীতি প্রশমনে সহায়ক হচ্ছে।',
          expertEn:
              'Balanced 10.90% pace reflects controlled fiscal monetization and selective credit underwriting.',
          technicalVariance: '-0.90% vs projection',
        ),
        MonetaryTargetMetric(
          key: 'gdp_growth',
          titleEn: 'Real GDP Growth',
          titleBn: 'প্রকৃত জিডিপি প্রবৃদ্ধি',
          actual: 5.20,
          target: 5.80,
          maxScale: 9.0,
          status: 'tightening',
          citizenBn:
              'নতুন কর্মসংস্থান ও ব্যবসার গতি কিছুটা ধীর হলেও অর্থনীতি ধীরে ঘুরে দাঁড়াচ্ছে।',
          citizenEn:
              'Economic activity and job creation are gradually stabilizing amid tight monetary policy.',
          expertBn:
              'মূল্যস্ফীতি নিয়ন্ত্রণের বিনিময়ে স্বল্পমেয়াদে উৎপাদন প্রবৃদ্ধি কিছুটা পরিমিত (৫.২০%) রাখা হয়েছে।',
          expertEn:
              'Near-term output sacrifice reflects deliberate disinflation focus; H2 recovery hinges on export/agri rebound.',
          technicalVariance: '-0.60% vs FY27 projection',
        ),
      ],
      directives: [
        MonetaryDirectiveItem(
          categoryKey: 'fx',
          titleEn: 'Exchange Rate & FX',
          titleBn: 'বৈদেশিক মুদ্রা ও বিনিময় হার',
          summaryBn:
              'ক্রলিং পেগ ও বাজারভিত্তিক বিনিময় হার বজায় রেখে রিজার্ভ শক্তিশালী করা।',
          summaryEn:
              'Market-based crawling peg corridor supporting interbank FX liquidity and BPM6 reserve accumulation.',
          bulletsBn: [
            'ইন্টারব্যাংক ডলারের দর বাজার চাহিদা ও সরবরাহের ভিত্তিতে পরিচালিত হবে।',
            'বৈধ চ্যানেলে রেমিট্যান্স প্রবাহ বাড়াতে ব্যাংকগুলোকে তাৎক্ষণিক সেটেলমেন্টের নির্দেশনা।',
          ],
          bulletsEn: [
            'Interbank USD/BDT clearing anchored cleanly within market corridor.',
            'AD banks instructed to clear remittance and export bills with zero artificial holding.',
          ],
        ),
        MonetaryDirectiveItem(
          categoryKey: 'liquidity',
          titleEn: 'Liquidity & Money Market',
          titleBn: 'তারল্য ও মুদ্রা বাজার',
          summaryBn:
              'নীতি সুদহার ১০.০০% রেখে কল মানি ও ট্রেজারি বাজারের তারল্য নিয়ন্ত্রণ।',
          summaryEn:
              'Anchor overnight Call Money inside the +/-150 bps SDF–SLF corridor around the 10.00% policy rate.',
          bulletsBn: [
            'তারল্য ঘাটতি মোকাবেলায় সাপ্তাহিক রেপো ও জরুরি তারল্য সহায়তা অব্যাহত।',
            'ইসলামী ব্যাংকগুলোর জন্য শরিআহভিত্তিক তারল্য ইন্সট্রুমেন্ট (BGIIB/Sukuk) সক্রিয় রাখা।',
          ],
          bulletsEn: [
            'Standing Lending Facility (SLF) at 11.50% caps overnight spikes.',
            'Shariah-compliant liquidity window active for Islamic commercial banks.',
          ],
        ),
        MonetaryDirectiveItem(
          categoryKey: 'governance',
          titleEn: 'Banking Governance & NPL',
          titleBn: 'ব্যাংকিং সুশাসন ও খেলাপি ঋণ',
          summaryBn: 'আন্তর্জাতিক মানে ঋণ শ্রেণিকরণ ও কঠোর প্রভিশনিং বাস্তবায়ন।',
          summaryEn:
              'Strict BRPD loan classification alignment, early-warning monitoring, and board accountability.',
          bulletsBn: [
            'বকেয়া ঋণের মেয়াদোত্তীর্ণ গণনায় আন্তর্জাতিক মানদণ্ড কার্যকর।',
            'ইচ্ছাকৃত খেলাপি শনাক্ত ও আদায়ে বিশেষ টাস্কফোর্স সক্রিয়।',
          ],
          bulletsEn: [
            'Overdue aging buckets tightened under BRPD Master Circular.',
            'Mandatory quarterly board adequacy sign-off on NPL provisioning.',
          ],
        ),
        MonetaryDirectiveItem(
          categoryKey: 'cmsme',
          titleEn: 'CMSME, Agri & Green Finance',
          titleBn: 'সিএমএসএমই, কৃষি ও সবুজ অর্থায়ন',
          summaryBn:
              'ক্ষুদ্র উদ্যোক্তা ও কৃষি উৎপাদনে কম সুদের পুনঃঅর্থায়ন তহবিল অব্যাহত।',
          summaryEn:
              'Protected refinance windows for cottage, micro, SME, agriculture, and green transition borrowers.',
          bulletsBn: [
            'নারী উদ্যোক্তা ও ক্ষুদ্র ব্যবসায় পুনঃঅর্থায়ন কোটা অগ্রাধিকার পাবে।',
            'কৃষি ও পরিবেশবান্ধব প্রকল্পে নির্দিষ্ট হারে ঋণ বিতরণ বাধ্যতামূলক।',
          ],
          bulletsEn: [
            'Low-cost BB refinance lines safeguarded for CMSME & women entrepreneurs.',
            'Scheduled banks required to meet annual agricultural & green lending targets.',
          ],
        ),
      ],
    ),
    MonetaryPolicyStatement(
      cycleKey: 'h2_fy26',
      label: 'H2 FY26',
      periodMonths: 'Jan–Jun 2026',
      publishedDate: '29 Jan 2026',
      pdfUrl:
          'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/policy_pdfs/mps_h2fy26.pdf',
      repoRate: 10.00,
      sdfRate: 8.50,
      slfRate: 11.50,
      crrRate: 4.00,
      slrRate: 13.00,
      bankRate: 4.00,
      callMoneyRate: 10.02,
      targets: [
        MonetaryTargetMetric(
          key: 'cpi_inflation',
          titleEn: 'CPI Inflation (P2P)',
          titleBn: 'মূল্যস্ফীতি (CPI)',
          actual: 10.37,
          target: 7.50,
          maxScale: 13.0,
          status: 'above_target',
          citizenBn:
              'খাদ্য ও পরিবহন ব্যয়ে উচ্চ চাপ থাকায় সাধারণ মানুষের জীবনযাত্রার ব্যয় বেশি ছিল।',
          citizenEn:
              'Elevated food and transport costs kept household budgets under pressure.',
          expertBn:
              'সংকোচনমূলক নীতি গ্রহণের পরও সরবরাহ সংকটের কারণে মূল্যস্ফীতি ১০.৩৭% এ ছিল।',
          expertEn:
              'Sticky supply-side inflation held headline CPI at 10.37% despite peak 10.00% Repo.',
          technicalVariance: '+2.87% above H2 FY26 target',
        ),
        MonetaryTargetMetric(
          key: 'private_credit',
          titleEn: 'Private Sector Credit Growth',
          titleBn: 'বেসরকারি খাতে ঋণ প্রবৃদ্ধি',
          actual: 9.20,
          target: 9.80,
          maxScale: 15.0,
          status: 'tightening',
          citizenBn: 'ব্যাংক ঋণের সুদ বেশি থাকায় নতুন বিনিয়োগ কিছুটা ধীর ছিল।',
          citizenEn:
              'Higher borrowing costs slowed new business capital expansion.',
          expertBn:
              'কঠোর তারল্য নীতির কারণে বেসরকারি খাতে ঋণ প্রবৃদ্ধি ৯.২০% এ নেমে আসে।',
          expertEn:
              'Tight liquidity and strict underwriting slowed private credit 60 bps below ceiling.',
          technicalVariance: '-0.60% vs MPS ceiling',
        ),
        MonetaryTargetMetric(
          key: 'public_credit',
          titleEn: 'Public Sector Credit Growth',
          titleBn: 'সরকারি খাতে ঋণ প্রবৃদ্ধি',
          actual: 15.10,
          target: 17.50,
          maxScale: 22.0,
          status: 'on_track',
          citizenBn: 'বাজেট ঘাটতি মেটাতে ব্যাংক ঋণ নিয়ন্ত্রণে রাখার চেষ্টা করা হয়।',
          citizenEn: 'Government bank borrowing stayed within planned limits.',
          expertBn: 'সরকারি ঋণ ১৫.১০% এ সীমাবদ্ধ ছিল।',
          expertEn: 'Public borrowing remained 240 bps below projection.',
          technicalVariance: '-2.40% vs target',
        ),
        MonetaryTargetMetric(
          key: 'm2_growth',
          titleEn: 'Broad Money (M2) Growth',
          titleBn: 'ব্যাপক মুদ্রা (M2) প্রবৃদ্ধি',
          actual: 8.10,
          target: 9.00,
          maxScale: 14.0,
          status: 'tightening',
          citizenBn: 'মুদ্রা সরবরাহ নিয়ন্ত্রিত থাকায় মূল্যস্ফীতির গতি কমতে শুরু করে।',
          citizenEn: 'Restrained money growth laid the groundwork for disinflation.',
          expertBn: 'রিজার্ভ মানি স্থিতিশীল থাকায় M2 প্রবৃদ্ধি ৮.১০% এ ছিল।',
          expertEn: 'Contained reserve money held M2 90 bps under MPS target.',
          technicalVariance: '-0.90% vs target',
        ),
        MonetaryTargetMetric(
          key: 'domestic_credit',
          titleEn: 'Domestic Credit Growth',
          titleBn: 'মোট অভ্যন্তরীণ ঋণ প্রবৃদ্ধি',
          actual: 10.40,
          target: 11.50,
          maxScale: 16.0,
          status: 'on_track',
          citizenBn: 'ঋণপ্রবাহ সংযত পর্যায়ে রাখা হয়েছিল।',
          citizenEn: 'Aggregate credit expansion stayed moderate.',
          expertBn: 'মোট অভ্যন্তরীণ ঋণ ১০.৪০% হারে বৃদ্ধি পায়।',
          expertEn: 'Domestic credit stayed well within the 11.50% envelope.',
          technicalVariance: '-1.10% vs target',
        ),
        MonetaryTargetMetric(
          key: 'gdp_growth',
          titleEn: 'Real GDP Growth',
          titleBn: 'প্রকৃত জিডিপি প্রবৃদ্ধি',
          actual: 4.95,
          target: 5.50,
          maxScale: 9.0,
          status: 'tightening',
          citizenBn: 'শিল্প ও ব্যবসায় কিছুটা ধীরগতি ছিল।',
          citizenEn: 'Industrial momentum stayed measured under tight credit.',
          expertBn: 'উচ্চ সুদহার ও আমদানি সংকোচনের কারণে প্রবৃদ্ধি ৪.৯৫% হয়।',
          expertEn: 'Tight import and credit conditions tempered FY26 output.',
          technicalVariance: '-0.55% vs projection',
        ),
      ],
      directives: [
        MonetaryDirectiveItem(
          categoryKey: 'fx',
          titleEn: 'Exchange Rate & FX',
          titleBn: 'বৈদেশিক মুদ্রা ও বিনিময় হার',
          summaryBn: '১২০ টাকার আশেপাশে বৈদেশিক মুদ্রা বাজার স্থিতিশীল রাখা।',
          summaryEn:
              'Anchored USD/BDT clearing around 120.00 while rebuilding gross reserves.',
          bulletsBn: ['বকেয়া আমদানি ও জ্বালানি বিল অগ্রাধিকার ভিত্তিতে পরিশোধ।'],
          bulletsEn: ['Cleared legacy import/energy payment backlogs steadily.'],
        ),
        MonetaryDirectiveItem(
          categoryKey: 'liquidity',
          titleEn: 'Liquidity & Money Market',
          titleBn: 'তারল্য ও মুদ্রা বাজার',
          summaryBn: '১০.০০% নীতি সুদহার বহাল ও শরিআহ তারল্য সহায়তা।',
          summaryEn: 'Held 10.00% policy rate steady across H2 FY26.',
          bulletsBn: ['ইসলামী ব্যাংকগুলোর তারল্য ঘাটতি মোকাবেলায় বিশেষ নজরদারি।'],
          bulletsEn: ['Enhanced liquidity monitoring for weak commercial banks.'],
        ),
      ],
    ),
    MonetaryPolicyStatement(
      cycleKey: 'h1_fy26',
      label: 'H1 FY26',
      periodMonths: 'Jul–Dec 2025',
      publishedDate: '31 Jul 2025',
      pdfUrl:
          'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/policy_pdfs/mps_h1fy26.pdf',
      repoRate: 9.50,
      sdfRate: 8.00,
      slfRate: 11.00,
      crrRate: 4.00,
      slrRate: 13.00,
      bankRate: 4.00,
      callMoneyRate: 9.65,
      targets: [
        MonetaryTargetMetric(
          key: 'cpi_inflation',
          titleEn: 'CPI Inflation (P2P)',
          titleBn: 'মূল্যস্ফীতি (CPI)',
          actual: 10.72,
          target: 8.00,
          maxScale: 13.0,
          status: 'above_target',
          citizenBn: 'নিত্যপণ্যের দামে ঊর্ধ্বগতি থাকায় সুদহার বাড়ানো শুরু হয়।',
          citizenEn: 'High consumer inflation prompted policy rate tightening.',
          expertBn: 'মূল্যস্ফীতি নিয়ন্ত্রণে রেপো ৯.৫০% এ উন্নীত করা হয়।',
          expertEn:
              'Policy rate lifted to 9.50% to curb 10.72% headline inflation.',
          technicalVariance: '+2.72% above target',
        ),
        MonetaryTargetMetric(
          key: 'private_credit',
          titleEn: 'Private Sector Credit Growth',
          titleBn: 'বেসরকারি খাতে ঋণ প্রবৃদ্ধি',
          actual: 9.50,
          target: 10.00,
          maxScale: 15.0,
          status: 'on_track',
          citizenBn: 'ব্যবসায়িক ঋণ ধীরে ধীরে ব্যয়বহুল হচ্ছিল।',
          citizenEn: 'Corporate borrowing became progressively tighter.',
          expertBn: 'বেসরকারি খাতের ঋণ ৯.৫০% প্রবৃদ্ধি অর্জন করে।',
          expertEn: 'Private credit remained 50 bps under ceiling.',
          technicalVariance: '-0.50% vs target',
        ),
        MonetaryTargetMetric(
          key: 'public_credit',
          titleEn: 'Public Sector Credit Growth',
          titleBn: 'সরকারি খাতে ঋণ প্রবৃদ্ধি',
          actual: 16.80,
          target: 18.00,
          maxScale: 22.0,
          status: 'on_track',
          citizenBn: 'সরকারি ঋণ কিছুটা কমিয়ে আনা শুরু হয়।',
          citizenEn: 'Public sector borrowing began moderating.',
          expertBn: 'সরকারের ব্যাংক ঋণ নির্ভরতা ১৮% সীমার নিচে ছিল।',
          expertEn: 'Public credit stayed below 18.00% MPS ceiling.',
          technicalVariance: '-1.20% vs target',
        ),
        MonetaryTargetMetric(
          key: 'm2_growth',
          titleEn: 'Broad Money (M2) Growth',
          titleBn: 'ব্যাপক মুদ্রা (M2) প্রবৃদ্ধি',
          actual: 8.50,
          target: 9.50,
          maxScale: 14.0,
          status: 'on_track',
          citizenBn: 'বাজারে টাকার প্রবাহ নিয়ন্ত্রিত ছিল।',
          citizenEn: 'Money growth stayed anchored.',
          expertBn: 'M2 প্রবৃদ্ধি ৮.৫০% এ সীমাবদ্ধ ছিল।',
          expertEn: 'Broad money stayed 100 bps below projection.',
          technicalVariance: '-1.00% vs target',
        ),
        MonetaryTargetMetric(
          key: 'domestic_credit',
          titleEn: 'Domestic Credit Growth',
          titleBn: 'মোট অভ্যন্তরীণ ঋণ প্রবৃদ্ধি',
          actual: 11.10,
          target: 12.00,
          maxScale: 16.0,
          status: 'on_track',
          citizenBn: 'সামগ্রিক ঋণ স্থিতিশীল ছিল।',
          citizenEn: 'Credit growth remained orderly.',
          expertBn: 'মোট অভ্যন্তরীণ ঋণ ১১.১০% ছিল।',
          expertEn: 'Total domestic credit expanded 11.10% YoY.',
          technicalVariance: '-0.90% vs target',
        ),
        MonetaryTargetMetric(
          key: 'gdp_growth',
          titleEn: 'Real GDP Growth',
          titleBn: 'প্রকৃত জিডিপি প্রবৃদ্ধি',
          actual: 4.80,
          target: 5.20,
          maxScale: 9.0,
          status: 'tightening',
          citizenBn: 'উচ্চ মূল্যস্ফীতির মধ্যে অর্থনীতি স্থিতিশীল রাখার চেষ্টা চলে।',
          citizenEn: 'Economy adjusted to stabilization measures.',
          expertBn: 'স্থিতিশীলতার স্বার্থে জিডিপি প্রবৃদ্ধি ৪.৮০% এ ছিল।',
          expertEn: 'Output moderated to 4.80% during macro stabilization.',
          technicalVariance: '-0.40% vs target',
        ),
      ],
      directives: [
        MonetaryDirectiveItem(
          categoryKey: 'fx',
          titleEn: 'Exchange Rate & FX',
          titleBn: 'বৈদেশিক মুদ্রা ও বিনিময় হার',
          summaryBn: 'অর্থ পাচার রোধ ও বৈধ রেমিট্যান্স বৃদ্ধিতে কড়াকড়ি।',
          summaryEn: 'Tightened FX oversight and boosted formal remittance routing.',
          bulletsBn: ['হুন্ডি প্রতিরোধে বৈদেশিক মুদ্রা লেনদেনে তদারকি জোরদার।'],
          bulletsEn: ['Strengthened anti-hundi enforcement across AD desks.'],
        ),
      ],
    ),
  ];

  static const List<FiscalPolicyBudget> fiscalBudgets = [
    FiscalPolicyBudget(
      fyKey: 'fy_2026_27',
      label: 'FY 2026–27',
      periodMonths: 'Jul 2026 – Jun 2027',
      pdfUrl:
          'https://objectstorage.ap-dcc-gazipur-1.oraclecloud15.com/n/axvjbnqprylg/b/V2Ministry/o/office-mof/2026/5/c229ec5f-66f8-4a4c-9beb-1e2e2ba71bce.pdf',
      totalBudgetCrore: 790000,
      revenueTargetCrore: 540000,
      nbrRevenueCrore: 495000,
      nonTaxRevenueCrore: 45000,
      deficitCrore: 250000,
      deficitGdpPct: 4.10,
      bankBorrowingCrore: 125000,
      nonBankBorrowingCrore: 30000,
      foreignBorrowingCrore: 95000,
      highlights: [
        FiscalHighlightItem(
          key: 'income_tax',
          titleEn: 'Personal Income Tax & Threshold',
          titleBn: 'ব্যক্তিগত আয়কর ও করমুক্ত সীমা',
          headlineValue: '৳3.75 Lakh',
          badgeLabel: 'CITIZEN TAX',
          citizenBn:
              'সাধারণ করদাতার জন্য করমুক্ত আয়সীমা ৩.৭৫ লক্ষ টাকা (নারী ও প্রবীণ নাগরিকদের জন্য ৪.২৫ লক্ষ টাকা)।',
          citizenEn:
              'Tax-free annual income threshold set at ৳3.75 lakh (৳4.25 lakh for women & senior citizens aged 65+).',
          expertBn:
              'রাজস্ব আহরণ বাড়াতে উচ্চ আয় স্ল্যাবে সর্বোচ্চ ৩০% করহার ও রিটার্ন দাখিল বাধ্যতামূলক করা হয়েছে।',
          expertEn:
              'Higher personal slabs reach 30% to broaden direct NBR revenue without burdening low-income earners.',
          slabs: [
            'Up to ৳3.75 Lakh: 0% (Women/Seniors: ৳4.25 Lakh)',
            'Next ৳3.00 Lakh: 10% · Next ৳4.00 Lakh: 15%',
            'Next ৳5.00 Lakh: 20% · Next ৳20.00 Lakh: 25%',
            'Above ৳35.75 Lakh: 30%',
          ],
        ),
        FiscalHighlightItem(
          key: 'excise_duty',
          titleEn: 'Bank Account Excise Duty Slabs',
          titleBn: 'ব্যাংক হিসাবের আবগারি শুল্ক',
          headlineValue: '৳0 – ৳50,000',
          badgeLabel: 'BANK ACCOUNT FEE',
          citizenBn:
              'বছরের যেকোনো সময় ব্যাংক ব্যালেন্স ১ লক্ষ টাকার নিচে থাকলে কোনো আবগারি শুল্ক কাটবে না।',
          citizenEn:
              'Zero annual excise duty if your peak balance stays under ৳1 lakh; small savers remain protected.',
          expertBn:
              'উচ্চ ব্যালেন্সের হিসাব থেকে স্থির শুল্ক সংগ্রহ ব্যাংকে ডিপোজিট স্প্লিটিং আচরণে প্রভাব ফেলে।',
          expertEn:
              'Annual statutory deduction collected once yearly based on highest daily credit balance per account.',
          slabs: [
            'Up to ৳1 Lakh: ৳0 (Exempt)',
            '৳1 Lakh – ৳5 Lakh: ৳150',
            '৳5 Lakh – ৳10 Lakh: ৳500',
            '৳10 Lakh – ৳1 Crore: ৳3,000',
            '৳1 Crore – ৳5 Crore: ৳15,000 · Above ৳5 Crore: ৳50,000',
          ],
        ),
        FiscalHighlightItem(
          key: 'deposit_tax',
          titleEn: 'Source Tax on Bank FDR & Sanchayapatra',
          titleBn: 'ব্যাংক আমানত ও সঞ্চয়পত্রে উৎস কর',
          headlineValue: '10% / 15%',
          badgeLabel: 'SAVINGS TAX',
          citizenBn:
              'টিআইএন (TIN) সনদ থাকলে ব্যাংক সুদের ওপর ১০% এবং টিআইএন না থাকলে ১৫% উৎস কর কাটা হবে।',
          citizenEn:
              '10% source tax on bank/FDR interest with valid e-TIN (15% without e-TIN); ৳5L+ Sanchayapatra taxed at 10%.',
          expertBn:
              'ডিপোজিট প্রোডাক্টে নেট রিয়েল রিটার্ন কমলেও সঞ্চয়পত্র ও ব্যাংক ট্রেজারি বন্ডের মধ্যে চাহিদার ভারসাম্য তৈরি হয়।',
          expertEn:
              'Final/advance AIT withholding influences household allocation between FDRs, DPS, and NSC/T-Bills.',
          slabs: [
            'Bank Savings / FDR Interest (With TIN): 10%',
            'Bank Savings / FDR Interest (Without TIN): 15%',
            'Sanchayapatra up to ৳5 Lakh: 5% · Above ৳5 Lakh: 10%',
            'Listed Company Dividend Income: 10%–15% AIT',
          ],
        ),
        FiscalHighlightItem(
          key: 'corp_tax',
          titleEn: 'Corporate Tax Rates (Banks & NBFIs)',
          titleBn: 'কর্পোরেট কর হার (ব্যাংক ও এনবিএফআই)',
          headlineValue: '37.5% / 40%',
          badgeLabel: 'BANKERS & CFO',
          citizenBn:
              'শেয়ারবাজারে তালিকাভুক্ত ব্যাংকগুলোর করহার কম থাকায় সাধারণ বিনিয়োগকারীরা তুলনামূলক ভালো লভ্যাংশ পেতে পারেন।',
          citizenEn:
              'Listed banks enjoy a lower 37.5% tax rate compared to 40% for non-listed banks, supporting shareholder payouts.',
          expertBn:
              'তালিকাভুক্ত ব্যাংক ৩৭.৫% ও অতালিকাভুক্ত ব্যাংক/এনবিএফআই ৪০.০% হারে কর দেয়; মার্চেন্ট ব্যাংকের জন্য ৩৭.৫% প্রযোজ্য।',
          expertEn:
              '250 bps listing incentive remains active; effective tax rate rises with higher disallowed NPL write-offs.',
          slabs: [
            'Listed Banks, Insurance & Financial Inst.: 37.5%',
            'Non-Listed Banks & NBFIs: 40.0%',
            'Merchant Banks: 37.5% · Mobile Financial Services (MFS): 37.5%',
            'General Listed Companies: 20%–22.5% (Cashless compliance)',
          ],
        ),
        FiscalHighlightItem(
          key: 'adp_subsidy',
          titleEn: 'ADP, Social Safety Net & Subsidies',
          titleBn: 'এডিপি, সামাজিক নিরাপত্তা ও ভর্তুকি',
          headlineValue: '৳2.30L Cr ADP',
          badgeLabel: 'FISCAL ALLOCATION',
          citizenBn:
              'কৃষি ভর্তুকি, বয়স্ক/বিধবা ভাতা ও টিসিবির মাধ্যমে নিত্যপণ্য সাশ্রয়ী রাখতে বড় বরাদ্দ রাখা হয়েছে।',
          citizenEn:
              'Prioritizes food & agri subsidies, TCB open-market essentials, and direct social safety allowances.',
          expertBn:
              'মূল্যস্ফীতি নিয়ন্ত্রণে রাখতে অপ্রয়োজনীয় মেগা প্রকল্প কমিয়ে এডিপি ২.৩০ লক্ষ কোটি টাকায় সংযত করা হয়েছে।',
          expertEn:
              'Disciplined ৳2,30,000 Cr ADP trims deficit to 4.10% of GDP while protecting power/agri subsidy arrears.',
          slabs: [
            'Annual Development Programme (ADP): ৳2,30,000 Crore',
            'Social Safety Net & Allowances: ৳1,28,500 Crore',
            'Agriculture, Food & Power Subsidies: ৳98,000 Crore',
            'Health & Education Combined Allocation: ৳1,34,000 Crore',
          ],
        ),
      ],
    ),
    FiscalPolicyBudget(
      fyKey: 'fy_2025_26',
      label: 'FY 2025–26',
      periodMonths: 'Jul 2025 – Jun 2026',
      pdfUrl:
          'https://objectstorage.ap-dcc-gazipur-1.oraclecloud15.com/n/axvjbnqprylg/b/V2Ministry/o/office-mof/2026/5/c229ec5f-66f8-4a4c-9beb-1e2e2ba71bce.pdf',
      totalBudgetCrore: 797000,
      revenueTargetCrore: 541000,
      nbrRevenueCrore: 480000,
      nonTaxRevenueCrore: 61000,
      deficitCrore: 256000,
      deficitGdpPct: 4.60,
      bankBorrowingCrore: 137500,
      nonBankBorrowingCrore: 23500,
      foreignBorrowingCrore: 95000,
      highlights: [
        FiscalHighlightItem(
          key: 'income_tax',
          titleEn: 'Personal Income Tax & Threshold',
          titleBn: 'ব্যক্তিগত আয়কর ও করমুক্ত সীমা',
          headlineValue: '৳3.50 Lakh',
          badgeLabel: 'CITIZEN TAX',
          citizenBn: 'সাধারণ করদাতার করমুক্ত আয়সীমা ৩.৫০ লক্ষ টাকা ছিল।',
          citizenEn:
              'Standard tax-free income threshold was ৳3.50 lakh for individual taxpayers.',
          expertBn: 'সর্বোচ্চ করহার ২৫%–৩০% স্ল্যাবে বিন্যস্ত ছিল।',
          expertEn: 'Personal tax progression topped out at 25%–30% brackets.',
          slabs: [
            'Up to ৳3.50 Lakh: 0%',
            'Above ৳3.50 Lakh: 5% to 30% progressive slabs',
          ],
        ),
        FiscalHighlightItem(
          key: 'excise_duty',
          titleEn: 'Bank Account Excise Duty Slabs',
          titleBn: 'ব্যাংক হিসাবের আবগারি শুল্ক',
          headlineValue: '৳0 – ৳50,000',
          badgeLabel: 'BANK ACCOUNT FEE',
          citizenBn: '১ লক্ষ টাকা পর্যন্ত ব্যালেন্সে কোনো আবগারি শুল্ক ছিল না।',
          citizenEn:
              'Accounts below ৳1 lakh remained exempt from annual excise duty.',
          expertBn:
              '১ লক্ষ থেকে ১০ লক্ষ পর্যন্ত স্ল্যাবে শুল্ক কাঠামো পুনর্বিন্যাস শুরু হয়।',
          expertEn:
              'Tiered excise fee schedule applied across commercial bank deposits.',
          slabs: [
            'Up to ৳1 Lakh: ৳0',
            '৳1L–৳5L: ৳150 · ৳5L–৳10L: ৳500',
            '৳10L–৳1Cr: ৳3,000 · Above ৳5Cr: ৳50,000',
          ],
        ),
        FiscalHighlightItem(
          key: 'deposit_tax',
          titleEn: 'Source Tax on Bank FDR & Sanchayapatra',
          titleBn: 'ব্যাংক আমানত ও সঞ্চয়পত্রে উৎস কর',
          headlineValue: '10% / 15%',
          badgeLabel: 'SAVINGS TAX',
          citizenBn:
              'টিআইএন থাকলে ব্যাংক মুনাফায় ১০% এবং না থাকলে ১৫% কর প্রযোজ্য ছিল।',
          citizenEn:
              '10% with e-TIN and 15% without e-TIN deducted on bank profits.',
          expertBn: 'সঞ্চয়পত্র নিট বিক্রির ওপর সীমা কঠোর করা হয়।',
          expertEn: 'Tighter NSC caps shifted retail liquidity toward T-Bills.',
          slabs: ['Bank Interest (TIN): 10% · No TIN: 15%'],
        ),
        FiscalHighlightItem(
          key: 'corp_tax',
          titleEn: 'Corporate Tax Rates (Banks & NBFIs)',
          titleBn: 'কর্পোরেট কর হার (ব্যাংক ও এনবিএফআই)',
          headlineValue: '37.5% / 40%',
          badgeLabel: 'BANKERS & CFO',
          citizenBn: 'তালিকাভুক্ত ব্যাংকের করহার ৩৭.৫% বহাল ছিল।',
          citizenEn: 'Listed banks maintained 37.5% corporate rate.',
          expertBn: 'তালিকাভুক্ত ৩৭.৫% ও অতালিকাভুক্ত ৪০% করহার কার্যকর ছিল।',
          expertEn: 'Unlisted banks remained at 40.0%.',
          slabs: [
            'Listed Banks: 37.5%',
            'Non-Listed Banks & NBFIs: 40.0%',
          ],
        ),
        FiscalHighlightItem(
          key: 'adp_subsidy',
          titleEn: 'ADP, Social Safety Net & Subsidies',
          titleBn: 'এডিপি, সামাজিক নিরাপত্তা ও ভর্তুকি',
          headlineValue: '৳2.65L Cr ADP',
          badgeLabel: 'FISCAL ALLOCATION',
          citizenBn:
              'সামাজিক সুরক্ষা ও মূল্যস্ফীতি নিয়ন্ত্রণে ভর্তুকি বরাদ্দ ছিল।',
          citizenEn: 'Focused on social protection and utility subsidies.',
          expertBn:
              'ব্যাংক ঋণ নির্ভরতা কমাতে এডিপি সংশোধন করে কমানো হয়।',
          expertEn:
              'Revised ADP trimmed lower-priority projects to curb bank borrowing.',
          slabs: ['Original ADP: ৳2,65,000 Crore (Revised down during H2)'],
        ),
      ],
    ),
  ];
}
