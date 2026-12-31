-- =============================================================================
-- Banking Pulse BD — Supabase PostgreSQL Schema
-- Paste this entire script directly into the Supabase SQL Editor and run it.
-- =============================================================================

-- =============================================================================
-- 1. Core Public Tables (Circulars, Amendments & AI Summaries)
-- =============================================================================

-- 1. BANGLADESH BANK CIRCULARS
CREATE TABLE public.circulars (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  circular_no TEXT NOT NULL UNIQUE,          -- e.g., 'BRPD Circular No. 14'
  department TEXT NOT NULL,                  -- 'BRPD', 'FEID', 'DOS', 'DFIM', 'PSD', 'SMESPD', 'ACD'
  title TEXT NOT NULL,
  issue_date DATE NOT NULL,
  effective_date DATE,
  deadline_date DATE,                        -- Powers the automatic Deadline Calendar
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'amended', 'superseded')),
  is_master BOOLEAN NOT NULL DEFAULT false,
  pdf_url TEXT NOT NULL,                     -- Supabase Storage URL or BB official URL
  pdf_size_kb INTEGER,                       -- Shown in Offline Mode
  tags TEXT[] DEFAULT '{}',                  -- e.g., {'NPL', 'Loan Classification', 'LC'}
  search_vector TSVECTOR GENERATED ALWAYS AS (
    to_tsvector('english', coalesce(circular_no, '') || ' ' || coalesce(title, '') || ' ' || coalesce(department, ''))
  ) STORED,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. AMENDMENT & VERSION TRACKER (Links related circulars in a timeline)
CREATE TABLE public.circular_amendments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_circular_id UUID NOT NULL REFERENCES public.circulars(id) ON DELETE CASCADE,
  child_circular_id UUID NOT NULL REFERENCES public.circulars(id) ON DELETE CASCADE,
  relation_type TEXT NOT NULL CHECK (relation_type IN ('amends', 'supersedes', 'clarifies')),
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (parent_circular_id, child_circular_id)
);

-- 3. CACHED GEMINI AI SUMMARIES (Avoids redundant API calls per language)
CREATE TABLE public.circular_ai_summaries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  circular_id UUID NOT NULL REFERENCES public.circulars(id) ON DELETE CASCADE,
  language TEXT NOT NULL CHECK (language IN ('en', 'bn')),
  key_takeaways JSONB NOT NULL,              -- Array of 3-4 bullet strings
  who_it_affects TEXT[] DEFAULT '{}',        -- e.g., {'Scheduled Banks', 'AD Branches'}
  action_required TEXT,                      -- Highlighted compliance callout
  rich_summary JSONB,                        -- Executive summary, practical impact & referenced circulars
  generated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (circular_id, language)
);

-- =============================================================================
-- 2. Dynamic Banking Dashboard & In-App News Tables
-- =============================================================================

-- 4. DYNAMIC BANKING DASHBOARD METRICS (Bento Grid Cards)
CREATE TABLE public.dashboard_metrics (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  metric_key TEXT NOT NULL UNIQUE,           -- e.g., 'repo_rate', 'call_money', 'usd_bdt', 'forex_reserve_bpm6'
  category TEXT NOT NULL CHECK (category IN ('monetary_rates', 'forex_external', 'sector_macro')),
  title TEXT NOT NULL,                       -- e.g., 'Policy Rate (Repo)'
  display_value TEXT NOT NULL,               -- e.g., '10.00%', '$20.15B', '4.0% / 13.0%'
  numeric_value NUMERIC(14, 4),              -- Raw number for sorting/calculations
  delta_display TEXT,                        -- e.g., '+0.50%', '-0.12%'
  delta_direction TEXT CHECK (delta_direction IN ('up', 'down', 'neutral')),
  description TEXT,                          -- 2-line banker explanation shown in Bottom Sheet
  last_updated_label TEXT NOT NULL,          -- e.g., 'Today', 'Q3 2026'
  display_order INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 5. METRIC HISTORY (Powers Mini Sparklines & 6-Month/1-Year Charts)
CREATE TABLE public.dashboard_metric_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  metric_id UUID NOT NULL REFERENCES public.dashboard_metrics(id) ON DELETE CASCADE,
  recorded_date DATE NOT NULL,
  value NUMERIC(14, 4) NOT NULL,
  UNIQUE (metric_id, recorded_date)
);

-- 5B. MONETARY POLICY STATEMENTS (BB MPS Cycles)
CREATE TABLE public.monetary_policy_statements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  cycle_key TEXT NOT NULL UNIQUE,
  label TEXT NOT NULL,
  period_months TEXT NOT NULL,
  published_date TEXT NOT NULL,
  fiscal_year TEXT,
  stance TEXT,
  is_latest BOOLEAN NOT NULL DEFAULT false,
  pdf_url TEXT,
  source_url TEXT,
  repo_rate NUMERIC(6, 2) NOT NULL,
  sdf_rate NUMERIC(6, 2) NOT NULL,
  slf_rate NUMERIC(6, 2) NOT NULL,
  crr_rate NUMERIC(6, 2) NOT NULL,
  slr_rate NUMERIC(6, 2) NOT NULL,
  bank_rate NUMERIC(6, 2) NOT NULL,
  call_money_rate NUMERIC(6, 2) NOT NULL,
  targets_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  directives_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  citizen_impact_bn TEXT,
  economist_note_en TEXT,
  display_order INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 5C. FISCAL POLICY BUDGETS (MoF National Budget Cycles)
CREATE TABLE public.fiscal_policy_budgets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  fy_key TEXT NOT NULL UNIQUE,
  label TEXT NOT NULL,
  period_months TEXT NOT NULL,
  is_latest BOOLEAN NOT NULL DEFAULT false,
  pdf_url TEXT,
  total_budget_crore NUMERIC(12, 2) NOT NULL,
  revenue_target_crore NUMERIC(12, 2) NOT NULL,
  nbr_revenue_crore NUMERIC(12, 2) NOT NULL,
  non_tax_revenue_crore NUMERIC(12, 2) NOT NULL,
  deficit_crore NUMERIC(12, 2) NOT NULL,
  deficit_gdp_pct NUMERIC(5, 2) NOT NULL,
  bank_borrowing_crore NUMERIC(12, 2) NOT NULL,
  non_bank_borrowing_crore NUMERIC(12, 2) NOT NULL,
  foreign_borrowing_crore NUMERIC(12, 2) NOT NULL,
  highlights_json JSONB NOT NULL DEFAULT '[]'::jsonb,
  citizen_impact_bn TEXT,
  economist_note_en TEXT,
  display_order INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 6. IN-APP BANKING NEWS READER
CREATE TABLE public.news_articles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  category TEXT NOT NULL,                    -- e.g., 'Monetary Policy', 'Forex', 'Regulation'
  source_name TEXT NOT NULL,                 -- e.g., 'The Business Standard', 'Financial Express'
  published_at TIMESTAMPTZ NOT NULL,
  read_time_minutes INTEGER DEFAULT 3,
  language TEXT NOT NULL DEFAULT 'en' CHECK (language IN ('en', 'bn')),
  source_url TEXT UNIQUE,                    -- Resolved original publisher URL (for backup in-app WebView)
  image_url TEXT,                            -- Lead og:image cover thumbnail URL
  is_featured BOOLEAN NOT NULL DEFAULT false,
  key_takeaways JSONB NOT NULL DEFAULT '[]'::jsonb, -- Optional 2-bullet Banker's Takeaway
  content_markdown TEXT NOT NULL,            -- Clean native reader content (No external browser)
  related_circular_id UUID REFERENCES public.circulars(id) ON DELETE SET NULL,
  search_vector TSVECTOR GENERATED ALWAYS AS (
    to_tsvector('english', coalesce(title, '') || ' ' || coalesce(category, ''))
  ) STORED,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =============================================================================
-- 3. User-Specific Tables (Bookmarks, PDF Notes & Deadlines)
-- =============================================================================

-- 7. USER BOOKMARKS (Circulars & News)
CREATE TABLE public.user_bookmarks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  item_type TEXT NOT NULL CHECK (item_type IN ('circular', 'news')),
  circular_id UUID REFERENCES public.circulars(id) ON DELETE CASCADE,
  news_id UUID REFERENCES public.news_articles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (
    (item_type = 'circular' AND circular_id IS NOT NULL AND news_id IS NULL) OR
    (item_type = 'news' AND news_id IS NOT NULL AND circular_id IS NULL)
  )
);

-- 8. PDF HIGHLIGHTS & PERSONAL NOTES
CREATE TABLE public.user_pdf_annotations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  circular_id UUID NOT NULL REFERENCES public.circulars(id) ON DELETE CASCADE,
  annotation_type TEXT NOT NULL CHECK (annotation_type IN ('highlight', 'note')),
  page_number INTEGER NOT NULL,
  highlighted_text TEXT,
  note_content TEXT,
  color TEXT DEFAULT 'yellow' CHECK (color IN ('yellow', 'green', 'blue', 'pink')),
  bounds_json JSONB,                         -- Stores PDF text coordinates for re-rendering
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 9. DEADLINE TRACKER COMPLETION & REMINDERS
CREATE TABLE public.user_deadline_status (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  circular_id UUID NOT NULL REFERENCES public.circulars(id) ON DELETE CASCADE,
  is_completed BOOLEAN NOT NULL DEFAULT false,
  reminder_enabled BOOLEAN NOT NULL DEFAULT true,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, circular_id)
);

-- =============================================================================
-- 4. Performance Indexes & Row Level Security (RLS)
-- =============================================================================

-- FAST SEARCH & FILTER INDEXES
CREATE INDEX idx_circulars_dept_date ON public.circulars (department, issue_date DESC);
CREATE INDEX idx_circulars_deadline ON public.circulars (deadline_date) WHERE deadline_date IS NOT NULL;
CREATE INDEX idx_circulars_search ON public.circulars USING GIN (search_vector);
CREATE INDEX idx_news_search ON public.news_articles USING GIN (search_vector);
CREATE INDEX idx_metric_history_lookup ON public.dashboard_metric_history (metric_id, recorded_date DESC);

-- ENABLE ROW LEVEL SECURITY (RLS) ON ALL TABLES
ALTER TABLE public.circulars ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circular_amendments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circular_ai_summaries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dashboard_metrics ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dashboard_metric_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.news_articles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_bookmarks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_pdf_annotations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_deadline_status ENABLE ROW LEVEL SECURITY;

-- PUBLIC READ POLICIES (Anyone with the app can read circulars, metrics, and news)
CREATE POLICY "Public read circulars" ON public.circulars FOR SELECT USING (true);
CREATE POLICY "Public read amendments" ON public.circular_amendments FOR SELECT USING (true);
CREATE POLICY "Public read ai summaries" ON public.circular_ai_summaries FOR SELECT USING (true);
CREATE POLICY "Public read dashboard metrics" ON public.dashboard_metrics FOR SELECT USING (true);
CREATE POLICY "Public read metric history" ON public.dashboard_metric_history FOR SELECT USING (true);
CREATE POLICY "Public read news" ON public.news_articles FOR SELECT USING (true);

-- PRIVATE USER POLICIES (Users can only view/edit their own bookmarks, notes, and deadlines)
CREATE POLICY "Users manage own bookmarks" ON public.user_bookmarks
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users manage own annotations" ON public.user_pdf_annotations
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users manage own deadlines" ON public.user_deadline_status
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- 10. PRIVATE USER FEEDBACK (INSERT-only for public clients; server webhook emails creator)
CREATE TABLE public.user_feedback (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  category TEXT NOT NULL DEFAULT 'Suggestion',
  message TEXT NOT NULL CHECK (char_length(trim(message)) >= 2),
  contact_optional TEXT,
  app_version TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE public.user_feedback ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.user_feedback FROM anon, authenticated;
GRANT INSERT ON TABLE public.user_feedback TO anon, authenticated;
CREATE POLICY "Public insert user feedback only"
  ON public.user_feedback
  FOR INSERT
  TO anon, authenticated
  WITH CHECK (true);

-- =============================================================================
-- Quick Setup Notes
-- =============================================================================
-- 1. Storage Bucket: Create a public bucket named `circular-pdfs` to host
--    downloaded Bangladesh Bank PDFs for fast, reliable loading.
--    (Uncomment below to create it via SQL.)
--
-- INSERT INTO storage.buckets (id, name, public)
-- VALUES ('circular-pdfs', 'circular-pdfs', true)
-- ON CONFLICT (id) DO NOTHING;
--
-- CREATE POLICY "Public read circular pdfs"
--   ON storage.objects FOR SELECT
--   USING (bucket_id = 'circular-pdfs');
--
-- 2. Scraper Access: Your Python/Node.js scraper uses the Supabase `service_role`
--    key (which bypasses RLS) to insert new circulars, update dashboard metrics,
--    and pre-generate AI summaries. Never ship the `service_role` key in Flutter.
