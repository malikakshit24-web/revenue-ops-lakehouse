-- Bronze landing on Databricks (Free Edition uses the "workspace" catalog).
-- Upload data/raw/online_retail_ii.csv to the volume /Volumes/workspace/raw/landing/
-- first. COPY INTO is idempotent: a file that was already loaded is skipped,
-- so re-running the job never duplicates rows.

CREATE SCHEMA IF NOT EXISTS workspace.raw;

CREATE VOLUME IF NOT EXISTS workspace.raw.landing;

CREATE TABLE IF NOT EXISTS workspace.raw.online_retail_ii (
    invoice      STRING,
    stock_code   STRING,
    description  STRING,
    quantity     STRING,
    invoice_date STRING,
    price        STRING,
    customer_id  STRING,
    country      STRING,
    source_sheet STRING
);

COPY INTO workspace.raw.online_retail_ii
FROM '/Volumes/workspace/raw/landing/'
FILEFORMAT = CSV
PATTERN = 'online_retail_ii*.csv'
FORMAT_OPTIONS ('header' = 'true', 'inferSchema' = 'false', 'quote' = '"', 'escape' = '"')
COPY_OPTIONS ('mergeSchema' = 'false');
