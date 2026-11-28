"""Exploratory Data Analysis & KPI aggregation script."""

from __future__ import annotations

import json
from pathlib import Path

import pandas as pd

from src.config import PROCESSED_DIR


def generate_eda_summary(processed_dir: Path = PROCESSED_DIR) -> dict[str, object]:
    """Compute annual export KPIs, top markets, and quality inspection drivers."""
    fact_exp = pd.read_csv(processed_dir / "fact_export.csv")
    fact_prod = pd.read_csv(processed_dir / "fact_production.csv")
    fact_qual = pd.read_csv(processed_dir / "fact_quality_inspection.csv")
    dim_cty = pd.read_csv(processed_dir / "dim_country.csv")
    dim_prod = pd.read_csv(processed_dir / "dim_product.csv")

    exp_joined = fact_exp.merge(dim_cty, on="Country_ID", how="left").merge(dim_prod, on="Product_ID", how="left")
    qual_joined = fact_qual.merge(dim_prod, on="Product_ID", how="left")

    annual_export = (
        exp_joined.groupby("Year", as_index=False)
        .agg(
            Total_Export_MT=("Export_Quantity_MT", "sum"),
            Total_Value_USD=("Trade_Value_USD", "sum"),
        )
        .sort_values("Year")
    )
    annual_export["Avg_Price_USD_MT"] = (annual_export["Total_Value_USD"] / annual_export["Total_Export_MT"]).round(2)
    annual_export["YoY_Volume_Pct"] = (annual_export["Total_Export_MT"].pct_change() * 100).round(2)
    annual_export["YoY_Value_Pct"] = (annual_export["Total_Value_USD"].pct_change() * 100).round(2)

    top_markets = (
        exp_joined.groupby("Country_Name", as_index=False)
        .agg(
            Total_Export_MT=("Export_Quantity_MT", "sum"),
            Total_Value_USD=("Trade_Value_USD", "sum"),
        )
        .sort_values("Total_Value_USD", ascending=False)
    )
    top_markets["Avg_Price_USD_MT"] = (top_markets["Total_Value_USD"] / top_markets["Total_Export_MT"]).round(2)
    top_markets["Value_Share_Pct"] = (
        top_markets["Total_Value_USD"] / top_markets["Total_Value_USD"].sum() * 100
    ).round(2)

    total_batches = len(qual_joined)
    pass_batches = int((qual_joined["Inspection_Result"] == "Pass").sum())
    fail_batches = int((qual_joined["Inspection_Result"] == "Fail").sum())
    pass_rate = round(pass_batches / total_batches * 100, 2) if total_batches else 0.0

    defect_breakdown = (
        qual_joined[qual_joined["Inspection_Result"] == "Fail"]
        .groupby("Primary_Defect", as_index=False)
        .size()
        .rename(columns={"size": "Failed_Batches"})
        .sort_values("Failed_Batches", ascending=False)
    )

    quality_by_product = (
        qual_joined.groupby("Product_Name", as_index=False)
        .agg(
            Total_Batches=("Batch_ID", "count"),
            Pass_Batches=("Inspection_Result", lambda s: (s == "Pass").sum()),
            Avg_Moisture_Pct=("Moisture_Content_Pct", "mean"),
            Avg_Broken_Pct=("Broken_Grain_Rate_Pct", "mean"),
        )
    )
    quality_by_product["Pass_Rate_Pct"] = (
        quality_by_product["Pass_Batches"] / quality_by_product["Total_Batches"] * 100
    ).round(2)
    quality_by_product["Avg_Moisture_Pct"] = quality_by_product["Avg_Moisture_Pct"].round(2)
    quality_by_product["Avg_Broken_Pct"] = quality_by_product["Avg_Broken_Pct"].round(2)

    # Export-to-milled-production ratio check
    prod_vs_exp = annual_export.merge(
        fact_prod[["Year", "Paddy_Production_MT", "Milled_Equivalent_MT"]], on="Year", how="left"
    )
    prod_vs_exp["Export_Share_of_Milled_Pct"] = (
        prod_vs_exp["Total_Export_MT"] / prod_vs_exp["Milled_Equivalent_MT"] * 100
    ).round(2)

    summary = {
        "annual_export_kpis": prod_vs_exp.to_dict(orient="records"),
        "top_importing_markets": top_markets.head(10).to_dict(orient="records"),
        "quality_overview": {
            "total_batches": total_batches,
            "pass_batches": pass_batches,
            "fail_batches": fail_batches,
            "pass_rate_pct": pass_rate,
            "failure_rate_pct": round(100.0 - pass_rate, 2),
            "avg_moisture_pct": round(float(qual_joined["Moisture_Content_Pct"].mean()), 2),
            "avg_broken_pct": round(float(qual_joined["Broken_Grain_Rate_Pct"].mean()), 2),
            "is_synthetic_data": True,
        },
        "defect_drivers": defect_breakdown.to_dict(orient="records"),
        "quality_by_product": quality_by_product.to_dict(orient="records"),
    }

    out_path = processed_dir / "eda_summary_report.json"
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2)
    return summary


if __name__ == "__main__":
    report = generate_eda_summary()
    print(json.dumps(report, indent=2))
