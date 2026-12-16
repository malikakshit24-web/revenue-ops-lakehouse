"""Write a small, committed sample of the raw CSV for CI.

Sampling is by invoice (every line of a chosen invoice is kept), so the sample
still contains cancellations, the overlapping sheet rows and duplicate lines,
and the reconciliation tests exercise the same cleaning rules as the full data.

Usage:
    uv run python scripts/make_sample.py [raw_csv] [out_csv] [one_in_n_invoices]
"""

import sys

import duckdb

src = sys.argv[1] if len(sys.argv) > 1 else "data/raw/online_retail_ii.csv"
out = sys.argv[2] if len(sys.argv) > 2 else "data/sample/online_retail_ii_sample.csv"
one_in = int(sys.argv[3]) if len(sys.argv) > 3 else 50

con = duckdb.connect()
con.execute(
    f"""
    copy (
        select *
        from read_csv('{src}', header = true, all_varchar = true)
        where hash(invoice) % {one_in} = 0
           or invoice like 'A%'
    ) to '{out}' (header, delimiter ',')
    """
)
(rows,) = con.execute(
    f"select count(*) from read_csv('{out}', header = true)"
).fetchone()
print(f"wrote {rows:,} rows to {out}")
