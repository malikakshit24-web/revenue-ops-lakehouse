# Revenue & Operations Lakehouse

**A Bronze / Silver / Gold lakehouse on Databricks that turns 1,067,371 raw retail transactions into tested revenue and operations metrics, ready for BI dashboards and forecasting.**

PySpark Auto Loader lands raw files into Delta Lake exactly once; dbt builds and tests every layer; a scheduled Lakeflow Job runs both daily. The same dbt project also runs locally on DuckDB, with identical results.

PySpark · Databricks (Auto Loader, Delta Lake, Lakeflow Jobs, Asset Bundles) · dbt · SQL · DuckDB · Python · GitHub Actions

[![CI](https://github.com/malikakshit24-web/revenue-ops-lakehouse/actions/workflows/ci.yml/badge.svg)](https://github.com/malikakshit24-web/revenue-ops-lakehouse/actions/workflows/ci.yml)

---

## Why

Raw transaction exports aren't revenue. This dataset is typical: the same days appear in two files, identical rows repeat, cancellations, write-offs, postage and bad-debt adjustments sit in the same table as sales, and product codes come in two letter cases. A dashboard built straight on top of it overstates revenue and double-counts orders.

This project makes every cleaning decision explicit, puts it in one layer, and tests it. Every published number is reconciled to the layer below.

## Architecture

```mermaid
flowchart LR
    csv[/landing volume<br/>CSV files/] -->|PySpark Auto Loader<br/>exactly once| raw
    raw[(raw.online_retail_ii<br/>Delta, 1,067,371 rows)] --> brz[bronze.brz_online_retail]
    seed[[seed: non_product_stock_codes]] --> slv
    brz --> slv[silver.slv_invoice_lines<br/>1,033,036 rows]
    slv --> sp[silver.slv_products]
    slv --> sc[silver.slv_customers]
    slv --> fs[gold.fct_sales]
    slv --> fr[gold.fct_returns]
    slv --> fi[gold.fct_invoices]
    sp --> dp[gold.dim_product]
    sc --> dc[gold.dim_customer]
    fs --> dc
    fr --> dc
    dd[gold.dim_date] -.-> fs
    fs --> adr[gold.agg_daily_revenue]
    fr --> adr
    fs --> amk[gold.agg_monthly_kpis]
    fr --> amk
    dc --> amk
    fs --> awd[gold.agg_weekly_demand]
    dc --> rfm[gold.customer_rfm_features]
```

| Layer | What it does | Models |
|---|---|---|
| **Bronze** | A faithful, untyped copy of the source plus a load timestamp. Nothing is dropped. | `brz_online_retail` |
| **Silver** | Types, cleans, de-duplicates and classifies every line. Every cleaning rule lives here. | `slv_invoice_lines`, `slv_products`, `slv_customers` |
| **Gold** | A star schema and the aggregates that BI and analytics read. | `fct_sales`, `fct_returns`, `fct_invoices`, `dim_date`, `dim_product`, `dim_customer`, `agg_daily_revenue`, `agg_monthly_kpis`, `agg_weekly_demand`, `customer_rfm_features` |

**14 models, 51 data tests, 1 seed.**

## What the data actually contained

Found by profiling the raw file before writing any model, and handled in Silver:

| Issue | Rows | How it's handled |
|---|---|---|
| The two source sheets overlap (Dec 1–9, 2010 appears in both) | 22,523 | Rows from the older sheet on or after `2010-12-01` are dropped. Every one of them exists in the newer sheet (verified). |
| Exact duplicate rows | 11,812 | Kept once |
| Stock codes in two letter cases (`84797b` / `84797B`) | 173 codes | Trimmed and upper-cased |
| Cancellations (`C…` invoices) | 19,104 | `line_type = cancellation` → `fct_returns` |
| Bad-debt adjustments (`A…` invoices) | 6 | `line_type = bad_debt_adjustment`, excluded from revenue |
| Postage, fees, discounts, vouchers, test codes | 4,606 | Classified via the `non_product_stock_codes` seed, excluded from product revenue |
| Stock write-offs (negative quantity or zero price, no cancellation) | 5,963 | `line_type = stock_adjustment`, excluded from revenue |
| Guest checkouts (no customer ID) | 235,151 | Kept for revenue; excluded from customer models |

Result: **1,067,371 raw rows → 1,033,036 Silver lines → 1,003,357 product sale lines** worth **£19.64M gross / £18.93M net** of refunds, across 39,516 orders from 5,852 identified customers plus guest checkouts.

## Tests: a failure stops the run

`dbt build` runs every model and its tests in dependency order. When a test fails, every model downstream of it is skipped, so bad data can't reach Gold.

| Test type | Count | Examples |
|---|---|---|
| Uniqueness and not-null | 30 | `line_id`, `invoice`, `customer_id`, `stock_code`, `date_day` |
| Accepted values | 5 | `line_type`, `invoice_type`, source sheet names |
| Referential integrity | 4 | every sale points to a product, customer and date in the dimensions |
| Custom generic: `positive`, `unique_combination` | 7 | sale quantity and price > 0; one row per day and country |
| **Reconciliation (singular)** | 5 | Silver row count equals distinct Bronze rows; daily revenue equals the fact tables to the penny; monthly KPIs equal the sum of days; invoice totals equal their lines; no overlap rows survive |

Proof that it stops: feeding the CI sample one row with an unknown source sheet fails a source test, and the run ends with `PASS=8 ERROR=1 SKIP=57`. Nothing downstream is built.

## Running it

### Locally (DuckDB)

Needs Python 3.12 and [uv](https://docs.astral.sh/uv/).

```bash
uv sync
mkdir -p data/raw
curl -L -o data/raw/online_retail_ii.zip "https://archive.ics.uci.edu/static/public/502/online+retail+ii.zip"
uv run python scripts/extract_raw.py          # workbook → data/raw/online_retail_ii.csv
DBT_PROFILES_DIR=. uv run dbt build           # all layers + all tests, under a minute
```

The warehouse is written to `lakehouse.duckdb`.

### On Databricks (Delta Lake + Lakeflow Jobs)

The same dbt project runs on Databricks; only the target changes. A daily Lakeflow Job, defined as a Databricks Asset Bundle, runs two tasks:

1. **`ingest_bronze`**: a PySpark job (`databricks/ingest_bronze.py`) that uses **Auto Loader** to append every new CSV in the landing volume to a Delta table, exactly once per file. Its checkpoint records which files are done, so re-runs never duplicate rows and a new file is picked up on the next run. Each row keeps its source file and load time.
2. **`dbt_build`**: builds and tests Silver and Gold on a SQL warehouse; a failing test stops the run.

**Verified on Databricks (Free Edition, serverless), 16 Dec 2026:** the job ran end to end in 88 seconds, and Databricks matches the local DuckDB build exactly.

| Check | Databricks | Local DuckDB |
|---|---|---|
| Rows landed by Auto Loader | 1,067,371 | 1,067,371 |
| Second run, same files | 0 new rows (exactly-once) | n/a |
| dbt build | 66 of 66 pass (1 seed, 14 models, 51 tests) | 66 of 66 pass |
| Silver invoice lines | 1,033,036 | 1,033,036 |
| `fct_sales` rows | 1,003,357 | 1,003,357 |
| Net revenue | £18,927,399.05 | £18,927,399.05 |
| Customers with RFM features | 5,852 | 5,852 |

The first deploy failed on one portability bug: the seed declared `varchar` columns, which Databricks rejects without a length. Typing them as `string`, valid in both engines, fixed it.

To deploy:

1. Upload `online_retail_ii.csv` to the volume `/Volumes/workspace/raw/landing/`.
2. Deploy and run the bundle:
   ```bash
   databricks bundle deploy -t prod --var="warehouse_id=<your SQL warehouse id>"
   databricks bundle run -t prod revenue_ops_lakehouse
   ```
3. Or run dbt from your machine: `uv sync --group databricks`, set `DATABRICKS_HOST`, `DATABRICKS_HTTP_PATH` and `DATABRICKS_TOKEN`, then `dbt build --target databricks`.

### CI

GitHub Actions runs `ruff` and the full `dbt build` on every push and **daily on a schedule**, against a committed 20,791-row sample (`data/sample/`, every line of about 2% of invoices). Sampling by invoice keeps cancellations, duplicates and the sheet overlap in the sample, so the cleaning rules and reconciliations are exercised every run.

## Project layout

```
models/
  bronze/   brz_online_retail + source definition and tests
  silver/   slv_invoice_lines, slv_products, slv_customers
  gold/     facts, dimensions and aggregates
seeds/      non_product_stock_codes.csv
tests/      reconciliation tests + generic tests (positive, unique_combination)
macros/     generate_schema_name (bronze / silver / gold schemas)
scripts/    extract_raw.py (workbook → CSV), make_sample.py (CI sample)
databricks/ ingest_bronze.py (PySpark Auto Loader → Delta)
resources/  lakehouse_job.yml (Lakeflow Job)
```

## Data

[Online Retail II](https://archive.ics.uci.edu/dataset/502/online+retail+ii), UCI Machine Learning Repository: Chen, D. (2012), licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Transactions of a UK online gift retailer, December 2009 to December 2011. Amounts are in pounds sterling.
