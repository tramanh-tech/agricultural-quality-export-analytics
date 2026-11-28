"""Load processed star-schema CSV tables into PostgreSQL."""

from __future__ import annotations

import argparse
import os
from pathlib import Path

import pandas as pd
from sqlalchemy import create_engine, text

from src.config import PROCESSED_DIR, SQL_DIR


LOAD_ORDER = [
    ("dim_date.csv", "dim_date"),
    ("dim_country.csv", "dim_country"),
    ("dim_product.csv", "dim_product"),
    ("dim_quality_standard.csv", "dim_quality_standard"),
    ("fact_production.csv", "fact_production"),
    ("fact_export.csv", "fact_export"),
    ("fact_quality_inspection.csv", "fact_quality_inspection"),
]


def main() -> None:
    parser = argparse.ArgumentParser(description="Create tables and load processed data into PostgreSQL.")
    parser.add_argument(
        "--db-url",
        default=os.getenv("DATABASE_URL", "postgresql+psycopg2://postgres:postgres@localhost:5432/agri_analytics"),
        help="SQLAlchemy database URL (or set DATABASE_URL env var).",
    )
    parser.add_argument(
        "--skip-ddl",
        action="store_true",
        help="Skip executing sql/01_create_tables.sql before loading CSVs.",
    )
    args = parser.parse_args()

    engine = create_engine(args.db_url)
    with engine.begin() as conn:
        if not args.skip_ddl:
            ddl_sql = (SQL_DIR / "01_create_tables.sql").read_text(encoding="utf-8")
            conn.execute(text(ddl_sql))
            print("[OK] Executed DDL from sql/01_create_tables.sql")

        # Truncate in reverse dependency order for idempotent reloads
        conn.execute(
            text(
                "TRUNCATE TABLE fact_quality_inspection, fact_export, fact_production, "
                "dim_quality_standard, dim_product, dim_country, dim_date CASCADE;"
            )
        )

    for csv_name, table_name in LOAD_ORDER:
        csv_path: Path = PROCESSED_DIR / csv_name
        df = pd.read_csv(csv_path)
        df.columns = [c.lower() for c in df.columns]
        df.to_sql(table_name, engine, if_exists="append", index=False, method="multi", chunksize=1000)
        print(f"[OK] Loaded {len(df)} rows into {table_name}")


if __name__ == "__main__":
    main()
