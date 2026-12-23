-- =============================================================================
-- Banking Pulse BD — Idempotent Seed Data for Supabase SQL Editor
-- Matches supabase/schema.sql verbatim and mirrors Phase 1–4 mock datasets.
-- Safe to re-run multiple times (uses deterministic UUIDs + ON CONFLICT).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. BANGLADESH BANK CIRCULARS (12 circulars across all 7 departments)
-- -----------------------------------------------------------------------------
INSERT INTO public.circulars (
  id, circular_no, department, title, issue_date, effective_date, deadline_date,
  status, pdf_url, pdf_size_kb, tags
) VALUES
  (
    '10000000-0000-0000-0000-000000000001',
    'BRPD Circular No. 14',
    'BRPD',
    'Revised Master Guidelines on Loan Classification and Provisioning Standards',
    '2026-12-22', '2027-01-01', '2026-12-31',
    'amended',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/brpd_circular_14_2026.pdf',
    6,
    ARRAY['NPL', 'Loan Classification', 'Provisioning', 'BRPD', 'Credit Risk', 'CL-1']
  ),
  (
    '10000000-0000-0000-0000-000000000002',
    'FEID Circular Letter No. 22',
    'FEID',
    'Updated LC Margin Requirements and Export Proceeds Realization Reporting',
    '2026-12-19', '2026-12-20', '2027-01-07',
    'amended',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/feid_circular_22_2026.pdf',
    4,
    ARRAY['LC', 'FX', 'Export Proceeds', 'FEID', 'Remittance', 'Authorized Dealer']
  ),
  (
    '10000000-0000-0000-0000-000000000003',
    'DOS Circular No. 08',
    'DOS',
    'Bi-Weekly CRR & SLR Compliance Submission and Liquidity Coverage Templates',
    '2026-12-15', '2027-01-01', '2027-01-15',
    'active',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/dos_circular_08_2026.pdf',
    6,
    ARRAY['CRR', 'SLR', 'LCR', 'NSFR', 'Liquidity', 'DOS']
  ),
  (
    '10000000-0000-0000-0000-000000000004',
    'PSD Circular No. 11',
    'PSD',
    'Interoperable BanglaQR Settlement Windows and Daily MFS Transaction Limits',
    '2026-12-06', '2027-01-15', '2027-01-20',
    'amended',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/psd_circular_11_2026.pdf',
    6,
    ARRAY['PSD', 'MFS', 'BanglaQR', 'Payments', 'IDTP', 'Fintech']
  ),
  (
    '10000000-0000-0000-0000-000000000005',
    'DFIM Circular No. 05',
    'DFIM',
    'Corporate Governance & Independent Director Disclosures for Finance Companies',
    '2026-11-28', '2026-12-01', '2027-01-31',
    'active',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/dfim_circular_05_2026.pdf',
    6,
    ARRAY['DFIM', 'NBFI', 'Governance', 'Risk Committee', 'Board']
  ),
  (
    '10000000-0000-0000-0000-000000000006',
    'SMESPD Circular No. 07',
    'SMESPD',
    'Refinance Scheme Expansion for Women Entrepreneurs and CMSME Green Clusters',
    '2026-11-18', '2026-12-01', NULL,
    'active',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/smespd_circular_07_2026.pdf',
    6,
    ARRAY['SMESPD', 'CMSME', 'Refinance', 'Green Finance', 'Women']
  ),
  (
    '10000000-0000-0000-0000-000000000007',
    'ACD Circular No. 04',
    'ACD',
    'FY26-27 Agricultural & Rural Credit Disbursement Targets and Cold-Storage Lines',
    '2026-11-04', '2026-11-10', '2027-02-15',
    'active',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/acd_circular_04_2026.pdf',
    6,
    ARRAY['ACD', 'Agriculture', 'Rural Credit', 'Cold Storage']
  ),
  (
    '10000000-0000-0000-0000-000000000008',
    'BRPD Circular Letter No. 12',
    'BRPD',
    'Transitional Past-Due Recognition Framework for Term and Working Capital Loans',
    '2025-08-14', '2025-09-01', NULL,
    'superseded',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/brpd_circular_14_2026.pdf',
    6,
    ARRAY['NPL', 'Loan Classification', 'BRPD', 'Transitional']
  ),
  (
    '10000000-0000-0000-0000-000000000009',
    'BRPD Circular No. 05',
    'BRPD',
    'Baseline Loan Classification, Deferral Review & General Provisioning Rules',
    '2023-05-22', '2023-06-01', NULL,
    'superseded',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/brpd_circular_14_2026.pdf',
    6,
    ARRAY['NPL', 'Loan Classification', 'Provisioning', 'BRPD']
  ),
  (
    '10000000-0000-0000-0000-000000000010',
    'FEID Circular No. 09',
    'FEID',
    'Authorized Dealer Branch Standards for Export Proceeds & FX Settlement',
    '2024-06-11', '2024-07-01', NULL,
    'superseded',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/feid_circular_22_2026.pdf',
    4,
    ARRAY['FEID', 'FX', 'Export Proceeds', 'LC']
  ),
  (
    '10000000-0000-0000-0000-000000000011',
    'PSD Circular No. 03',
    'PSD',
    'BanglaQR Interoperable Merchant Acquiring & Settlement Rulebook',
    '2024-03-19', '2024-04-15', NULL,
    'superseded',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/brpd_circular_14_2026.pdf',
    6,
    ARRAY['PSD', 'BanglaQR', 'MFS', 'Payments']
  ),
  (
    '10000000-0000-0000-0000-000000000012',
    'BRPD Circular No. 09',
    'BRPD',
    'Repo Rate Alignment and Commercial Lending Reference Spread Transparency',
    '2026-10-29', '2026-11-01', NULL,
    'active',
    'https://ovulqiuwikzcmzphhpxo.supabase.co/storage/v1/object/public/circular-pdfs/brpd_circular_14_2026.pdf',
    6,
    ARRAY['Repo', 'Monetary Policy', 'Interest Rate', 'BRPD', 'ALCO']
  )
ON CONFLICT (circular_no) DO UPDATE SET
  department = EXCLUDED.department,
  title = EXCLUDED.title,
  issue_date = EXCLUDED.issue_date,
  effective_date = EXCLUDED.effective_date,
  deadline_date = EXCLUDED.deadline_date,
  status = EXCLUDED.status,
  pdf_url = EXCLUDED.pdf_url,
  pdf_size_kb = EXCLUDED.pdf_size_kb,
  tags = EXCLUDED.tags;

-- -----------------------------------------------------------------------------
-- 2. CIRCULAR AMENDMENTS (Linked timeline chains)
-- -----------------------------------------------------------------------------
INSERT INTO public.circular_amendments (
  parent_circular_id, child_circular_id, relation_type, notes
) VALUES
  (
    '10000000-0000-0000-0000-000000000009',
    '10000000-0000-0000-0000-000000000008',
    'amends',
    'Phased transition to 90-day past-due recognition norms.'
  ),
  (
    '10000000-0000-0000-0000-000000000008',
    '10000000-0000-0000-0000-000000000001',
    'supersedes',
    'Full master guideline superseding earlier transitional relaxations.'
  ),
  (
    '10000000-0000-0000-0000-000000000010',
    '10000000-0000-0000-0000-000000000002',
    'amends',
    'Updated LC margin brackets and weekly NOP verification.'
  ),
  (
    '10000000-0000-0000-0000-000000000011',
    '10000000-0000-0000-0000-000000000004',
    'amends',
    'Weekend T+0 clearing and revised MFS daily limit caps.'
  )
ON CONFLICT (parent_circular_id, child_circular_id) DO UPDATE SET
  relation_type = EXCLUDED.relation_type,
  notes = EXCLUDED.notes;

-- -----------------------------------------------------------------------------
-- 3. CACHED GEMINI AI SUMMARIES (English & Bangla)
-- -----------------------------------------------------------------------------
INSERT INTO public.circular_ai_summaries (
  circular_id, language, key_takeaways, who_it_affects, action_required
) VALUES
  (
    '10000000-0000-0000-0000-000000000001',
    'en',
    '[
      "Aligns overdue bucketing rules with international risk-based supervision standards effective Q1 2027.",
      "Supersedes BRPD Circular No. 05 (2023) and transitional letter No. 12 (2025).",
      "Rescheduled loans require demonstrable cash-flow recovery before upgrade.",
      "Quarterly board-reviewed provisioning adequacy certificate is mandatory."
    ]'::jsonb,
    ARRAY['Scheduled Banks', 'Risk Committees', 'Credit Admin'],
    'Submit the Board-reviewed Provisioning Adequacy Certificate via the EDW portal on or before 31 December 2026 (5:00 PM BST).'
  ),
  (
    '10000000-0000-0000-0000-000000000001',
    'bn',
    '[
      "আন্তর্জাতিক ঝুঁকিভিত্তিক তদারকির সাথে সামঞ্জস্য রেখে ঋণ শ্রেণিকরণ ও প্রভিশনিংয়ের সময়সীমা কঠোর করা হয়েছে।",
      "পূর্ববর্তী BRPD সার্কুলার ০৫ (২০২৩) ও ১২ (২০২৫) রহিত করে নতুন মাস্টার নীতিমালা ১ জানুয়ারি ২০২৭ থেকে কার্যকর হবে।",
      "পুনঃতফসিলকৃত ঋণ আনক্লাসিফায়েড করার আগে ধারাবাহিক নগদ পরিশোধের প্রমাণ থাকতে হবে।",
      "প্রতি প্রান্তিকে পরিচালনা পর্ষদ কর্তৃক পর্যালোচিত প্রভিশনিং পর্যাপ্ততা সনদ দাখিল বাধ্যতামূলক।"
    ]'::jsonb,
    ARRAY['তফসিলি ব্যাংক', 'ঝুঁকি ব্যবস্থাপনা', 'ক্রেডিট কমিটি'],
    '৩১ ডিসেম্বর ২০২৬ (বিকেল ৫:০০টা বিএসটি)-এর মধ্যে ইডিডব্লিউ পোর্টালে বোর্ড-অনুমোদিত প্রভিশনিং সনদ দাখিল করুন।'
  ),
  (
    '10000000-0000-0000-0000-000000000002',
    'en',
    '[
      "Streamlines digital reporting of overdue export bills for Authorized Dealer branches.",
      "Capital machinery and energy imports retain prioritized FX settlement queues.",
      "Weekly Net Open Position reconciliation is required from AD treasury desks."
    ]'::jsonb,
    ARRAY['AD Branches', 'Treasury Desks', 'Trade Finance'],
    'File the first consolidated weekly digital export-proceeds report by 07 January 2027.'
  ),
  (
    '10000000-0000-0000-0000-000000000002',
    'bn',
    '[
      "বৈদেশিক মুদ্রা বাজার স্থিতিশীল রাখতে রপ্তানি আয় প্রত্যাবাসনের ডিজিটাল রিপোর্টিং আরও সহজ করা হয়েছে।",
      "নিত্যপ্রয়োজনীয় পণ্য ও মূলধনী যন্ত্রপাতি আমদানিতে এলসি মার্জিন ও নিষ্পত্তিতে অগ্রাধিকার বজায় থাকবে।",
      "এডি শাখা ও ট্রেজারি ডেস্ককে সাপ্তাহিক নেট ওপেন পজিশন (NOP) সমন্বয় প্রতিবেদন দিতে হবে।"
    ]'::jsonb,
    ARRAY['এডি শাখা', 'ট্রেজারি ডেস্ক', 'ট্রেড ফাইন্যান্স'],
    '০৭ জানুয়ারি ২০২৭ তারিখের মধ্যে প্রথম সাপ্তাহিক ডিজিটাল প্রতিবেদন দাখিল করুন।'
  )
ON CONFLICT (circular_id, language) DO UPDATE SET
  key_takeaways = EXCLUDED.key_takeaways,
  who_it_affects = EXCLUDED.who_it_affects,
  action_required = EXCLUDED.action_required,
  generated_at = now();

-- -----------------------------------------------------------------------------
-- 4. DYNAMIC BANKING DASHBOARD METRICS (9 Bento Cards)
-- -----------------------------------------------------------------------------
INSERT INTO public.dashboard_metrics (
  id, metric_key, category, title, display_value, numeric_value,
  delta_display, delta_direction, description, last_updated_label, display_order
) VALUES
  (
    '20000000-0000-0000-0000-000000000001',
    'policy_rate_repo', 'monetary_rates', 'Policy Rate (Repo)', '10.00%', 10.0000,
    '+0.50%', 'up',
    'Raises overnight central bank borrowing costs, tightening market liquidity and pressuring deposit repricing across commercial banks. Review floating-rate loan spreads and ALCO funding buffers ahead of the next MPC cycle.',
    'Today', 1
  ),
  (
    '20000000-0000-0000-0000-000000000002',
    'call_money_rate', 'monetary_rates', 'Call Money Rate (Weighted Avg)', '9.85%', 9.8500,
    '-0.12%', 'down',
    'Measures the weighted cost of overnight uncollateralized funds traded among banks, signaling immediate taka liquidity stress. A modest dip below the repo rate indicates eased short-term treasury settlement demand.',
    'Today', 2
  ),
  (
    '20000000-0000-0000-0000-000000000003',
    'tbill_91d_yield', 'monetary_rates', '91-Day T-Bill Yield', '11.65%', 11.6500,
    '+0.15%', 'up',
    'Serves as the primary benchmark for short-term sovereign risk-free returns and shapes corporate lending pricing. Higher auction cut-off yields boost SLR portfolio carry while lifting competition for term deposits.',
    'Today', 3
  ),
  (
    '20000000-0000-0000-0000-000000000004',
    'usd_bdt_interbank', 'forex_external', 'USD/BDT Interbank', '৳120.00', 120.0000,
    '0.00%', 'neutral',
    'Tracks the weighted interbank spot exchange rate under Bangladesh Bank’s crawling peg corridor, anchoring LC settlement quotes. Flat volatility helps importers hedge near-term trade bills while managing Net Open Position limits.',
    'Today', 4
  ),
  (
    '20000000-0000-0000-0000-000000000005',
    'forex_reserve_bpm6', 'forex_external', 'Forex Reserve (BPM6)', '$20.15B', 20.1500,
    '+$0.32B', 'up',
    'Represents IMF BPM6-aligned net usable reserves excluding encumbered funds, supporting roughly 3.8 months of import cover. Sustained reserve accumulation strengthens foreign correspondent bank confidence and trade confirmation lines.',
    'Today', 5
  ),
  (
    '20000000-0000-0000-0000-000000000006',
    'monthly_remittance', 'forex_external', 'Monthly Remittance', '$2.40B', 2.4000,
    '+12.4%', 'up',
    'Total wage-earner inflows routed through formal banking channels, providing the largest organic dollar supply for AD branches. Strong growth eases FX clearing queues and generates fee and spread income for treasury desks.',
    'Nov 2026', 6
  ),
  (
    '20000000-0000-0000-0000-000000000007',
    'inflation_p2p', 'sector_macro', 'Point-to-Point Inflation', '9.92%', 9.9200,
    '-0.45%', 'down',
    'Year-on-year headline CPI change guiding Bangladesh Bank’s policy rate trajectory and real return expectations for savers. Easing below 10% lowers near-term hike risk while protecting household deposit retention.',
    'Nov 2026', 7
  ),
  (
    '20000000-0000-0000-0000-000000000008',
    'npl_ratio', 'sector_macro', 'Banking Sector NPL Ratio', '12.60%', 12.6000,
    '+1.10%', 'up',
    'Share of total loans classified as non-performing across scheduled banks, directly impacting provisioning needs and CRAR ratios. Elevated NPLs call for tighter early-warning monitoring, restructuring discipline, and collateral recovery.',
    'Q3 2026', 8
  ),
  (
    '20000000-0000-0000-0000-000000000009',
    'crr_slr', 'sector_macro', 'CRR / SLR', '4.0% / 13.0%', 17.0000,
    '0.00%', 'neutral',
    'Bi-weekly Cash Reserve Ratio (4.0% daily avg / 3.5% floor) and Statutory Liquidity Ratio (13.0% conventional) set minimum liquidity buffers. Combined 17.0% requirement remains unchanged, preserving predictable treasury deployment into G-Secs.',
    'Q3 2026', 9
  )
ON CONFLICT (metric_key) DO UPDATE SET
  category = EXCLUDED.category,
  title = EXCLUDED.title,
  display_value = EXCLUDED.display_value,
  numeric_value = EXCLUDED.numeric_value,
  delta_display = EXCLUDED.delta_display,
  delta_direction = EXCLUDED.delta_direction,
  description = EXCLUDED.description,
  last_updated_label = EXCLUDED.last_updated_label,
  display_order = EXCLUDED.display_order,
  updated_at = now();

-- -----------------------------------------------------------------------------
-- 5. METRIC HISTORY (6 monthly points per metric for sparklines & charts)
-- -----------------------------------------------------------------------------
INSERT INTO public.dashboard_metric_history (metric_id, recorded_date, value) VALUES
  -- Policy Rate (Repo)
  ('20000000-0000-0000-0000-000000000001', '2026-07-01', 8.50),
  ('20000000-0000-0000-0000-000000000001', '2026-08-01', 9.00),
  ('20000000-0000-0000-0000-000000000001', '2026-09-01', 9.50),
  ('20000000-0000-0000-0000-000000000001', '2026-10-01', 9.50),
  ('20000000-0000-0000-0000-000000000001', '2026-11-01', 10.00),
  ('20000000-0000-0000-0000-000000000001', '2026-12-01', 10.00),
  -- Call Money Rate
  ('20000000-0000-0000-0000-000000000002', '2026-07-01', 9.35),
  ('20000000-0000-0000-0000-000000000002', '2026-08-01', 9.68),
  ('20000000-0000-0000-0000-000000000002', '2026-09-01', 9.92),
  ('20000000-0000-0000-0000-000000000002', '2026-10-01', 10.10),
  ('20000000-0000-0000-0000-000000000002', '2026-11-01', 9.97),
  ('20000000-0000-0000-0000-000000000002', '2026-12-01', 9.85),
  -- 91-Day T-Bill Yield
  ('20000000-0000-0000-0000-000000000003', '2026-07-01', 11.18),
  ('20000000-0000-0000-0000-000000000003', '2026-08-01', 11.30),
  ('20000000-0000-0000-0000-000000000003', '2026-09-01', 11.42),
  ('20000000-0000-0000-0000-000000000003', '2026-10-01', 11.48),
  ('20000000-0000-0000-0000-000000000003', '2026-11-01', 11.50),
  ('20000000-0000-0000-0000-000000000003', '2026-12-01', 11.65),
  -- USD/BDT Interbank
  ('20000000-0000-0000-0000-000000000004', '2026-07-01', 117.80),
  ('20000000-0000-0000-0000-000000000004', '2026-08-01', 118.60),
  ('20000000-0000-0000-0000-000000000004', '2026-09-01', 119.50),
  ('20000000-0000-0000-0000-000000000004', '2026-10-01', 119.95),
  ('20000000-0000-0000-0000-000000000004', '2026-11-01', 120.00),
  ('20000000-0000-0000-0000-000000000004', '2026-12-01', 120.00),
  -- Forex Reserve (BPM6)
  ('20000000-0000-0000-0000-000000000005', '2026-07-01', 19.28),
  ('20000000-0000-0000-0000-000000000005', '2026-08-01', 19.45),
  ('20000000-0000-0000-0000-000000000005', '2026-09-01', 19.56),
  ('20000000-0000-0000-0000-000000000005', '2026-10-01', 19.76),
  ('20000000-0000-0000-0000-000000000005', '2026-11-01', 19.83),
  ('20000000-0000-0000-0000-000000000005', '2026-12-01', 20.15),
  -- Monthly Remittance
  ('20000000-0000-0000-0000-000000000006', '2026-06-01', 1.98),
  ('20000000-0000-0000-0000-000000000006', '2026-07-01', 1.91),
  ('20000000-0000-0000-0000-000000000006', '2026-08-01', 2.22),
  ('20000000-0000-0000-0000-000000000006', '2026-09-01', 2.14),
  ('20000000-0000-0000-0000-000000000006', '2026-10-01', 2.31),
  ('20000000-0000-0000-0000-000000000006', '2026-11-01', 2.40),
  -- Point-to-Point Inflation
  ('20000000-0000-0000-0000-000000000007', '2026-06-01', 10.68),
  ('20000000-0000-0000-0000-000000000007', '2026-07-01', 10.56),
  ('20000000-0000-0000-0000-000000000007', '2026-08-01', 10.45),
  ('20000000-0000-0000-0000-000000000007', '2026-09-01', 10.37),
  ('20000000-0000-0000-0000-000000000007', '2026-10-01', 10.14),
  ('20000000-0000-0000-0000-000000000007', '2026-11-01', 9.92),
  -- Banking Sector NPL Ratio (Quarterly)
  ('20000000-0000-0000-0000-000000000008', '2025-06-30', 10.30),
  ('20000000-0000-0000-0000-000000000008', '2025-09-30', 10.75),
  ('20000000-0000-0000-0000-000000000008', '2025-12-31', 11.10),
  ('20000000-0000-0000-0000-000000000008', '2026-03-31', 11.50),
  ('20000000-0000-0000-0000-000000000008', '2026-06-30', 12.05),
  ('20000000-0000-0000-0000-000000000008', '2026-09-30', 12.60),
  -- CRR / SLR
  ('20000000-0000-0000-0000-000000000009', '2026-07-01', 17.00),
  ('20000000-0000-0000-0000-000000000009', '2026-08-01', 17.00),
  ('20000000-0000-0000-0000-000000000009', '2026-09-01', 17.00),
  ('20000000-0000-0000-0000-000000000009', '2026-10-01', 17.00),
  ('20000000-0000-0000-0000-000000000009', '2026-11-01', 17.00),
  ('20000000-0000-0000-0000-000000000009', '2026-12-01', 17.00)
ON CONFLICT (metric_id, recorded_date) DO UPDATE SET
  value = EXCLUDED.value;

-- -----------------------------------------------------------------------------
-- 6. IN-APP BANKING NEWS ARTICLES (6 stories linked to circulars)
-- -----------------------------------------------------------------------------
INSERT INTO public.news_articles (
  id, title, category, source_name, published_at, read_time_minutes,
  content_markdown, related_circular_id
) VALUES
  (
    '30000000-0000-0000-0000-000000000001',
    'Banks Brace for Tighter Provisioning as BB Issues Master Loan Classification Rules',
    'Banking Regulation',
    'Financial Brief BD',
    '2026-12-23T08:45:00+06:00',
    4,
    'Commercial banks across Bangladesh are updating internal credit-risk models after Bangladesh Bank issued BRPD Circular No. 14, establishing a unified framework for loan classification and provisioning ahead of 2027.

Treasury and risk officers say the master circular marks a decisive transition away from pandemic-era deferrals, bringing local overdue aging standards closer to international risk-based supervision norms.

While well-capitalized Tier-1 banks had already provisioned conservatively during Q2 and Q3, smaller institutions with elevated legacy NPL ratios face tighter year-end earnings pressure and heightened collateral recovery targets.

Credit administration teams should complete portfolio re-bucketing checks before the 31 December 2026 compliance certification window to ensure seamless board sign-off and accurate off-site reporting.',
    '10000000-0000-0000-0000-000000000001'
  ),
  (
    '30000000-0000-0000-0000-000000000002',
    'Remittance Momentum & Updated LC Margins Ease AD Branch Settlement Queues',
    'Forex',
    'Dhaka Markets',
    '2026-12-21T14:15:00+06:00',
    3,
    'Authorized Dealer branches report notably smoother dollar liquidity in December after formal remittance inflows held firmly above $2.3B per month and BPM6 reserves crossed the $20B mark.

Bangladesh Bank’s latest FEID Circular Letter No. 22 pairs digital export-proceeds verification with updated cash LC margin brackets, enabling faster turnaround on essential raw-material shipments.

Trade finance desks advise corporate clients to synchronize deferred export realization tracking early each week to avoid automated exception flags ahead of the 7 January portal cutoff.',
    '10000000-0000-0000-0000-000000000002'
  ),
  (
    '30000000-0000-0000-0000-000000000003',
    'Treasury Yields Firm Up as Banks Price In Sustained 10.00% Policy Rate',
    'Monetary Policy',
    'Banking Desk',
    '2026-12-18T10:00:00+06:00',
    3,
    'Primary dealer auctions closed with firmer short-term yields this week as treasury desks positioned portfolios for an extended period of tight monetary conditions around the 10.00% repo rate.

Point-to-point inflation easing toward 9.92% has tempered expectations of an immediate follow-up hike, yet bankers remain cautious about term-deposit competition heading into year-end balance sheet closing.

Under BRPD Circular No. 09, banks must maintain full transparency when resetting floating corporate loan rates, publishing updated reference spreads monthly and providing advance customer notices.',
    '10000000-0000-0000-0000-000000000012'
  ),
  (
    '30000000-0000-0000-0000-000000000004',
    'Off-Site Supervision Tightens Automated Checks for Bi-Weekly CRR & SLR Returns',
    'Monetary Policy',
    'Monetary Watch BD',
    '2026-12-16T16:30:00+06:00',
    2,
    'Bank treasury operations teams are mapping internal core-banking extracts to the refreshed templates introduced by DOS Circular No. 08 for bi-weekly reserve maintenance and LCR stress buckets.

Although headline reserve requirements remain unchanged at a combined 17.0%, off-site supervisors emphasized stricter timestamp discipline for intraday liquidity disclosures.

Institutions adopting automated XML validation early are expected to reduce end-of-day reconciliation delays ahead of the 15 January 2027 compliance close.',
    '10000000-0000-0000-0000-000000000003'
  ),
  (
    '30000000-0000-0000-0000-000000000005',
    'Weekend T+0 BanglaQR Settlement Aims to Accelerate Merchant Cashless Adoption',
    'Digital Payments',
    'FinTech Bangladesh',
    '2026-12-09T11:20:00+06:00',
    3,
    'Retail acquirers and mobile financial service operators welcomed PSD Circular No. 11’s extension of same-day settlement to weekend BanglaQR transactions, removing a major hurdle for SME merchants.

Alongside faster clearing, Bangladesh Bank raised operational resilience standards—requiring real-time two-factor scoring on high-value agent cash-outs and strict switching uptime reporting.

Digital banking heads project measurable growth in QR retail volume during Q1 2027 once upgraded reconciliation APIs pass live sandbox certification.',
    '10000000-0000-0000-0000-000000000004'
  ),
  (
    '30000000-0000-0000-0000-000000000006',
    'CMSME Green Refinance Window Opens With Simplified Onboarding for Women-Led Firms',
    'SME & Credit',
    'Enterprise & Banking',
    '2026-11-24T09:10:00+06:00',
    3,
    'Small-business lending divisions have received fresh momentum from SMESPD Circular No. 07, expanding access to lower-cost Bangladesh Bank refinance funds for energy-efficient CMSME clusters.

Branch managers noted that the newly authorized single-page credit assessment template significantly cuts documentation overhead for verified women-owned micro-enterprises.

Lenders meeting the 15% women-entrepreneur allocation threshold can also leverage faster quarterly disbursement reimbursement through the central bank portal.',
    '10000000-0000-0000-0000-000000000006'
  )
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title,
  category = EXCLUDED.category,
  source_name = EXCLUDED.source_name,
  published_at = EXCLUDED.published_at,
  read_time_minutes = EXCLUDED.read_time_minutes,
  content_markdown = EXCLUDED.content_markdown,
  related_circular_id = EXCLUDED.related_circular_id;
