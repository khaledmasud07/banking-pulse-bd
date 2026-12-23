# Banking Pulse BD — Python Scraper & Sync Pipeline

Automated Python 3.11+ ingestion scaffold targeting [`supabase/schema.sql`](../supabase/schema.sql) and the `circular-pdfs` Supabase Storage bucket.

## Scripts

| File | Target Table(s) / Bucket | Purpose |
| --- | --- | --- |
| `scrape_circulars.py` | `public.circulars` + `circular-pdfs` bucket | Fetches latest circulars for `BRPD`, `FEID`, `DOS`, `DFIM`, `PSD`, skips existing `circular_no`, uploads PDFs to Supabase Storage, and upserts metadata. |
| `scrape_dashboard.py` | `public.dashboard_metrics` + `public.dashboard_metric_history` | Scrapes Policy Rate (Repo), Call Money Rate, 91-Day T-Bill Yield, USD/BDT Interbank, and Forex Reserve (BPM6), computes delta vs previous row, and records daily history. |
| `generate_summaries.py` | `public.circular_ai_summaries` | Finds circulars missing `'en'` or `'bn'` summaries, extracts leading PDF text (via `pypdf`), calls Gemini (`google-genai`) with structured JSON output, and saves results. |

## Local Setup

1. **Create a virtual environment (Python 3.11+):**
   ```bash
   cd scraper
   python -m venv .venv
   # Windows PowerShell:
   .venv\Scripts\Activate.ps1
   # macOS / Linux:
   source .venv/bin/activate
   ```

2. **Install dependencies:**
   ```bash
   pip install -r requirements.txt
   ```

3. **Configure environment variables:**
   ```bash
   cp .env.example .env
   ```
   Fill in `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and optionally `GEMINI_API_KEY`.
   > **Security:** Never commit `scraper/.env` and never bundle `SUPABASE_SERVICE_ROLE_KEY` into the Flutter client app.

4. **Test safely with `--dry-run`:**
   ```bash
   python scrape_circulars.py --dry-run
   python scrape_dashboard.py --dry-run
   python generate_summaries.py --dry-run
   ```

5. **Run live sync:**
   ```bash
   python scrape_circulars.py
   python scrape_dashboard.py
   python generate_summaries.py --limit 10
   ```

## GitHub Actions Automation

The scheduled workflow at [`.github/workflows/bb_sync.yml`](../.github/workflows/bb_sync.yml) runs every **3 hours** (`0 */3 * * *` UTC) and supports manual **`workflow_dispatch`** runs with optional `dry_run` and `skip_summaries` flags.

Add these **Repository Secrets** under **Settings → Secrets and variables → Actions**:
- `SUPABASE_URL` — Your Supabase project URL (`https://<ref>.supabase.co`)
- `SUPABASE_SERVICE_ROLE_KEY` — Your project's `service_role` key (bypasses RLS for ingestion)
- `GEMINI_API_KEY` *(optional)* — Google AI Studio / Gemini API key for pre-generating EN/BN summaries

## Maintenance Notes

- Official Bangladesh Bank HTML layouts (`bb.org.bd`) occasionally change column order or query parameters. When running for the first time against live pages, run with `--dry-run` and adjust the CSS selectors/regexes in `parse_circular_listing()` and `scrape_dashboard.py` as needed.
- Ensure a public Storage bucket named `circular-pdfs` exists in Supabase before running `scrape_circulars.py` live.
