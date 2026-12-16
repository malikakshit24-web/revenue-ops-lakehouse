"""Convert the UCI Online Retail II workbook into one CSV for the Bronze layer.

The workbook has two sheets (Year 2009-2010 and Year 2010-2011) with the same
columns. Rows are copied as-is; the only addition is the sheet they came from,
so Bronze stays a faithful copy of the source.

Usage:
    uv run python scripts/extract_raw.py [zip_or_xlsx] [out_csv]
"""

import csv
import io
import sys
import zipfile
from datetime import datetime
from pathlib import Path

from openpyxl import load_workbook

DEFAULT_SRC = Path("data/raw/online_retail_ii.zip")
DEFAULT_OUT = Path("data/raw/online_retail_ii.csv")
COLUMNS = [
    "invoice",
    "stock_code",
    "description",
    "quantity",
    "invoice_date",
    "price",
    "customer_id",
    "country",
    "source_sheet",
]


def open_workbook(src: Path):
    if src.suffix == ".zip":
        with zipfile.ZipFile(src) as zf:
            name = next(n for n in zf.namelist() if n.lower().endswith(".xlsx"))
            data = io.BytesIO(zf.read(name))
        return load_workbook(data, read_only=True, data_only=True)
    return load_workbook(src, read_only=True, data_only=True)


def fmt(value) -> str:
    if value is None:
        return ""
    if isinstance(value, datetime):
        return value.strftime("%Y-%m-%d %H:%M:%S")
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    return str(value)


def main() -> None:
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_SRC
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT_OUT
    wb = open_workbook(src)

    rows = 0
    with out.open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(COLUMNS)
        for sheet in wb.worksheets:
            it = sheet.iter_rows(values_only=True)
            next(it)  # header row
            for row in it:
                if all(v is None for v in row):
                    continue
                writer.writerow([fmt(v) for v in row[:8]] + [sheet.title])
                rows += 1
    print(f"wrote {rows:,} rows to {out}")


if __name__ == "__main__":
    main()
