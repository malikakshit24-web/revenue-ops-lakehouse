"""Bronze ingestion on Databricks with PySpark and Auto Loader.

Picks up every new CSV dropped in the landing volume and appends it to the
raw Delta table, exactly once per file. Auto Loader records which files it has
processed in a checkpoint, so re-running the job never duplicates rows, and a
new monthly file is loaded on the next run without reprocessing old ones.

Every column is read as a string, so nothing is lost or coerced on landing;
typing and cleaning happen in the dbt Silver layer. Two lineage columns record
which file each row came from and when it landed.

Runs as the first task of the Lakeflow Job in resources/lakehouse_job.yml.
"""

import argparse

from pyspark.sql import SparkSession
from pyspark.sql import functions as F
from pyspark.sql.types import StringType, StructField, StructType

SOURCE_COLUMNS = [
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


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--catalog", default="workspace")
    parser.add_argument("--schema", default="raw")
    parser.add_argument("--volume", default="landing")
    parser.add_argument("--table", default="online_retail_ii")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    spark = SparkSession.builder.getOrCreate()

    landing = f"/Volumes/{args.catalog}/{args.schema}/{args.volume}"
    target = f"{args.catalog}.{args.schema}.{args.table}"
    # Kept outside the landing volume so Auto Loader never scans its own state.
    checkpoint = f"/Volumes/{args.catalog}/{args.schema}/checkpoints/{args.table}"

    spark.sql(f"CREATE SCHEMA IF NOT EXISTS {args.catalog}.{args.schema}")
    for volume in (args.volume, "checkpoints"):
        spark.sql(f"CREATE VOLUME IF NOT EXISTS {args.catalog}.{args.schema}.{volume}")
    rows_before = (
        spark.table(target).count() if spark.catalog.tableExists(target) else 0
    )

    schema = StructType([StructField(c, StringType(), True) for c in SOURCE_COLUMNS])

    stream = (
        spark.readStream.format("cloudFiles")
        .option("cloudFiles.format", "csv")
        .option("header", "true")
        .option("quote", '"')
        .option("escape", '"')
        .option("pathGlobFilter", "online_retail_ii*.csv")
        .schema(schema)
        .load(landing)
        .withColumn("_source_file", F.col("_metadata.file_path"))
        .withColumn("_ingested_at", F.current_timestamp())
    )

    query = (
        stream.writeStream.format("delta")
        .option("checkpointLocation", checkpoint)
        .trigger(availableNow=True)  # process everything new, then stop
        .toTable(target)
    )
    query.awaitTermination()

    rows_after = spark.table(target).count()
    print(f"{target}: {rows_before:,} rows before, {rows_after:,} after")
    if rows_after == 0:
        raise RuntimeError(f"{target} is empty: no files found in {landing}")


if __name__ == "__main__":
    main()
