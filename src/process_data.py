"""Data cleaning, validation, and star-schema preparation using Pandas."""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pandas as pd

from src.config import COUNTRY_NAME_ALIASES, PROCESSED_DIR, QUALITY_STANDARDS, RAW_DIR


def standardize_country_name(name: object) -> str:
    """Trim whitespace and normalize partner country names."""
    if pd.isna(name):
        return "Unknown"
    cleaned = " ".join(str(name).strip().split())
    return COUNTRY_NAME_ALIASES.get(cleaned.lower(), cleaned.title())


def clean_production_data(raw_path: Path) -> pd.DataFrame:
    """Clean and validate Vietnam paddy rice production records."""
    df = pd.read_csv(raw_path)
    df = df.drop_duplicates(subset=["Year", "Country", "Item"]).copy()
    df["Year"] = df["Year"].astype(int)
    numeric_cols = [
        "Harvested_Area_Ha",
        "Yield_Ton_Per_Ha",
        "Paddy_Production_MT",
        "Milled_Equivalent_MT",
    ]
    for col in numeric_cols:
        df[col] = pd.to_numeric(df[col], errors="coerce")

    df = df.dropna(subset=["Harvested_Area_Ha", "Paddy_Production_MT"]).sort_values("Year")
    # Recompute yield from production / area to verify consistency
    df["Calculated_Yield_Ton_Per_Ha"] = (df["Paddy_Production_MT"] / df["Harvested_Area_Ha"]).round(3)
    df["Production_ID"] = [f"PROD_VN_{y}" for y in df["Year"]]
    return df.reset_index(drop=True)


def clean_export_data(raw_path: Path) -> tuple[pd.DataFrame, dict[str, int]]:
    """Clean UN Comtrade / customs export data and compute unit metrics."""
    df = pd.read_csv(raw_path)
    stats = {"raw_rows": int(len(df))}

    # Standardize text fields before deduplication
    df["Partner_Country"] = df["Partner_Country"].apply(standardize_country_name)
    df["HS_Code"] = df["HS_Code"].astype(str).str.strip()
    df["Product_ID"] = df["Product_ID"].astype(str).str.strip()
    df["Year"] = pd.to_numeric(df["Year"], errors="coerce").astype("Int64")
    df["Export_Quantity_KG"] = pd.to_numeric(df["Export_Quantity_KG"], errors="coerce")
    df["Trade_Value_USD"] = pd.to_numeric(df["Trade_Value_USD"], errors="coerce")

    # Drop invalid/missing quantity or value rows (e.g., suppressed UN Comtrade records)
    invalid_mask = (
        df["Year"].isna()
        | df["Export_Quantity_KG"].isna()
        | df["Trade_Value_USD"].isna()
        | (df["Export_Quantity_KG"] <= 0)
        | (df["Trade_Value_USD"] <= 0)
    )
    stats["invalid_or_missing_rows_dropped"] = int(invalid_mask.sum())
    df = df.loc[~invalid_mask].copy()

    # Deduplicate natural grain: Year + Partner_Country + Product_ID
    before_dedup = len(df)
    df = df.drop_duplicates(subset=["Year", "Partner_Country", "Product_ID"], keep="first").copy()
    stats["duplicates_removed"] = int(before_dedup - len(df))

    df["Year"] = df["Year"].astype(int)
    df["Export_Quantity_MT"] = (df["Export_Quantity_KG"] / 1000.0).round(2)
    df["Average_Price_USD_Per_MT"] = (df["Trade_Value_USD"] / df["Export_Quantity_MT"]).round(2)

    # Flag statistical price outliers using IQR per year (logged, not blindly dropped)
    q1 = df["Average_Price_USD_Per_MT"].quantile(0.25)
    q3 = df["Average_Price_USD_Per_MT"].quantile(0.75)
    iqr = q3 - q1
    df["Is_Price_Outlier"] = (df["Average_Price_USD_Per_MT"] < (q1 - 1.5 * iqr)) | (
        df["Average_Price_USD_Per_MT"] > (q3 + 1.5 * iqr)
    )
    stats["clean_rows"] = int(len(df))
    stats["price_outlier_flags"] = int(df["Is_Price_Outlier"].sum())
    return df.sort_values(["Year", "Trade_Value_USD"], ascending=[True, False]).reset_index(drop=True), stats


def clean_quality_data(raw_path: Path) -> tuple[pd.DataFrame, dict[str, int]]:
    """Validate synthetic quality inspection batches against documented thresholds."""
    df = pd.read_csv(raw_path)
    stats = {"raw_batches": int(len(df))}

    df = df.drop_duplicates(subset=["Batch_ID"]).copy()
    df["Inspection_Date"] = pd.to_datetime(df["Inspection_Date"], errors="coerce")
    df = df.dropna(subset=["Inspection_Date", "Product_ID"]).copy()
    df["Year"] = df["Inspection_Date"].dt.year
    df["Month"] = df["Inspection_Date"].dt.month
    df["Year_Month"] = df["Inspection_Date"].dt.strftime("%Y-%m")

    # Deterministic re-verification against QUALITY_STANDARDS
    def _evaluate_row(row: pd.Series) -> tuple[str, str]:
        spec = QUALITY_STANDARDS[row["Product_ID"]]
        reasons = []
        if row["Moisture_Content_Pct"] > spec["max_moisture_pct"]:
            reasons.append("Excess Moisture")
        if row["Broken_Grain_Rate_Pct"] > spec["max_broken_pct"]:
            reasons.append("Broken Rate Exceeded")
        if row["Foreign_Matter_Rate_Pct"] > spec["max_foreign_matter_pct"]:
            reasons.append("Foreign Matter Exceeded")
        if row["Chalky_Kernel_Pct"] > spec["max_chalky_pct"]:
            reasons.append("Chalky Kernel Exceeded")
        if row["Live_Insects_Count"] > spec["max_live_insects"]:
            reasons.append("Live Insects Detected")
        return ("Fail" if reasons else "Pass"), (reasons[0] if reasons else "None")

    eval_results = df.apply(_evaluate_row, axis=1)
    df["Inspection_Result"] = [r[0] for r in eval_results]
    df["Primary_Defect"] = [r[1] for r in eval_results]
    df["Inspection_Date"] = df["Inspection_Date"].dt.strftime("%Y-%m-%d")
    df["Date_Key"] = df["Inspection_Date"].str.replace("-", "", regex=False).astype(int)

    stats["clean_batches"] = int(len(df))
    stats["pass_batches"] = int((df["Inspection_Result"] == "Pass").sum())
    stats["fail_batches"] = int((df["Inspection_Result"] == "Fail").sum())
    return df.sort_values(["Inspection_Date", "Batch_ID"]).reset_index(drop=True), stats


def build_star_schema(
    df_prod: pd.DataFrame,
    df_export: pd.DataFrame,
    df_quality: pd.DataFrame,
    standards_path: Path,
    output_dir: Path,
) -> dict[str, int]:
    """Create normalized dimension and fact CSV tables for SQL & Power BI."""
    output_dir.mkdir(parents=True, exist_ok=True)

    # Dim_Country
    region_map = {
        "Philippines": ("Southeast Asia", "PHL"),
        "Indonesia": ("Southeast Asia", "IDN"),
        "Malaysia": ("Southeast Asia", "MYS"),
        "Singapore": ("Southeast Asia", "SGP"),
        "China": ("East Asia", "CHN"),
        "Ghana": ("West Africa", "GHA"),
        "Cote d'Ivoire": ("West Africa", "CIV"),
        "Senegal": ("West Africa", "SEN"),
        "European Union (Selected)": ("Europe", "EUR"),
        "Rest of World": ("Other", "ROW"),
    }
    countries = sorted(df_export["Partner_Country"].unique())
    dim_country = pd.DataFrame(
        [
            {
                "Country_ID": f"CTY_{idx:03d}",
                "Country_Name": c,
                "ISO3_Code": region_map.get(c, ("Other", "OTH"))[1],
                "Region": region_map.get(c, ("Other", "OTH"))[0],
            }
            for idx, c in enumerate(countries, start=1)
        ]
    )
    country_lookup = dict(zip(dim_country["Country_Name"], dim_country["Country_ID"]))

    # Dim_Product & Dim_Quality_Standard
    dim_quality_std = pd.read_csv(standards_path)
    dim_product = dim_quality_std[["Product_ID", "Product_Name", "HS_Code", "Rice_Category"]].copy()
    dim_product["HS_Heading"] = "1006"

    # Dim_Date (daily dates covering 2019-01-01 to 2024-12-31 for annual & daily joins)
    all_dates = pd.date_range("2019-01-01", "2024-12-31", freq="D")
    dim_date = pd.DataFrame(
        {
            "Date_Key": all_dates.strftime("%Y%m%d").astype(int),
            "Full_Date": all_dates.strftime("%Y-%m-%d"),
            "Year": all_dates.year,
            "Quarter": all_dates.quarter,
            "Month": all_dates.month,
            "Month_Name": all_dates.strftime("%b"),
            "Season": np.where(all_dates.month.isin([5, 6, 7, 8, 9, 10]), "Wet Season", "Dry Season"),
        }
    )

    # Fact_Export
    fact_export = df_export.copy()
    fact_export["Country_ID"] = fact_export["Partner_Country"].map(country_lookup)
    fact_export["Date_Key"] = (fact_export["Year"].astype(str) + "0101").astype(int)
    fact_export.insert(0, "Export_ID", [f"EXP_{i:05d}" for i in range(1, len(fact_export) + 1)])
    fact_export = fact_export[
        [
            "Export_ID",
            "Year",
            "Date_Key",
            "Country_ID",
            "Product_ID",
            "Export_Quantity_KG",
            "Export_Quantity_MT",
            "Trade_Value_USD",
            "Average_Price_USD_Per_MT",
            "Is_Price_Outlier",
            "Data_Source",
        ]
    ]

    # Fact_Production
    fact_production = df_prod[
        [
            "Production_ID",
            "Year",
            "Country",
            "Harvested_Area_Ha",
            "Yield_Ton_Per_Ha",
            "Calculated_Yield_Ton_Per_Ha",
            "Paddy_Production_MT",
            "Milled_Equivalent_MT",
            "Data_Source",
        ]
    ].copy()
    fact_production["Date_Key"] = (fact_production["Year"].astype(str) + "0101").astype(int)

    # Fact_Quality_Inspection
    fact_quality = df_quality[
        [
            "Batch_ID",
            "Date_Key",
            "Inspection_Date",
            "Year",
            "Month",
            "Product_ID",
            "Export_Port",
            "Origin_Province",
            "Inspector_Code",
            "Batch_Weight_MT",
            "Moisture_Content_Pct",
            "Broken_Grain_Rate_Pct",
            "Foreign_Matter_Rate_Pct",
            "Chalky_Kernel_Pct",
            "Live_Insects_Count",
            "Inspection_Result",
            "Primary_Defect",
            "All_Fail_Reasons",
            "Is_Synthetic",
        ]
    ].copy()

    outputs = {
        "dim_country.csv": dim_country,
        "dim_product.csv": dim_product,
        "dim_date.csv": dim_date,
        "dim_quality_standard.csv": dim_quality_std,
        "fact_export.csv": fact_export,
        "fact_production.csv": fact_production,
        "fact_quality_inspection.csv": fact_quality,
    }
    row_counts = {}
    for fname, table in outputs.items():
        table.to_csv(output_dir / fname, index=False)
        row_counts[fname] = int(len(table))
    return row_counts


def run_pipeline() -> dict[str, object]:
    """Execute full cleaning and star-schema build pipeline."""
    df_prod = clean_production_data(RAW_DIR / "rice_production.csv")
    df_export, export_stats = clean_export_data(RAW_DIR / "rice_export.csv")
    df_quality, quality_stats = clean_quality_data(RAW_DIR / "quality_inspection_sample.csv")

    table_counts = build_star_schema(
        df_prod=df_prod,
        df_export=df_export,
        df_quality=df_quality,
        standards_path=RAW_DIR / "quality_standards.csv",
        output_dir=PROCESSED_DIR,
    )
    summary = {
        "export_cleaning": export_stats,
        "quality_cleaning": quality_stats,
        "processed_table_row_counts": table_counts,
    }
    with open(PROCESSED_DIR / "pipeline_validation_log.json", "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2)
    return summary


if __name__ == "__main__":
    result = run_pipeline()
    print(json.dumps(result, indent=2))
