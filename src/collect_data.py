"""Data collection module for FAOSTAT, UN Comtrade, and Synthetic Quality data.

Supports:
1. Fetching live public trade records from the UN Comtrade Preview API (HS 1006,
   Reporter Viet Nam = 704, 2019-2024) when internet access is available.
2. Generating/verifying the raw CSV files under data/raw/ so the downstream
   cleaning, SQL, and Power BI workflow is 100% reproducible offline.
"""

from __future__ import annotations

import argparse
import csv
import random
from datetime import date, timedelta
from pathlib import Path
from typing import Any

import pandas as pd
import requests

from src.config import QUALITY_STANDARDS, RAW_DIR


UN_COMTRADE_PREVIEW_URL = "https://comtradeapi.un.org/public/v1/preview/C/A/HS"


def fetch_un_comtrade_vietnam_rice(
    start_year: int = 2019,
    end_year: int = 2024,
    hs_codes: str = "1006,100620,100630,100640",
    timeout: int = 30,
) -> pd.DataFrame:
    """Query UN Comtrade public preview API for Vietnam rice exports (Reporter=704)."""
    periods = ",".join(str(y) for y in range(start_year, end_year + 1))
    params = {
        "reporterCode": "704",  # Viet Nam
        "period": periods,
        "cmdCode": hs_codes,
        "flowCode": "X",  # Export
    }
    response = requests.get(UN_COMTRADE_PREVIEW_URL, params=params, timeout=timeout)
    response.raise_for_status()
    payload: dict[str, Any] = response.json()
    records = payload.get("data", [])
    if not records:
        raise ValueError("UN Comtrade returned 0 records for the requested parameters.")
    return pd.DataFrame(records)


def generate_synthetic_quality_dataset(
    n_batches: int = 480,
    seed: int = 42,
    output_path: Path | None = None,
) -> pd.DataFrame:
    """Generate a synthetic rice quality inspection dataset (480 batches, 2022-2024).

    IMPORTANT: This dataset is 100% synthetic sample data for portfolio simulation.
    Pass/Fail rules are evaluated deterministically against QUALITY_STANDARDS.
    """
    rng = random.Random(seed)
    product_codes = list(QUALITY_STANDARDS.keys())
    # Weighted towards export volume leaders: 5% White, Fragrant, 15% White, 10% White, Broken
    product_weights = [0.28, 0.30, 0.16, 0.16, 0.10]
    ports = ["Cat Lai (HCMC)", "Hiep Phuoc (HCMC)", "Can Tho Port", "Cai Mep (BR-VT)"]
    regions = ["Mekong Delta - An Giang", "Mekong Delta - Dong Thap", "Mekong Delta - Can Tho", "Mekong Delta - Kien Giang", "Mekong Delta - Long An"]
    inspectors = ["Inspector_A", "Inspector_B", "Inspector_C", "Inspector_D"]

    start_dt = date(2022, 1, 5)
    rows: list[dict[str, Any]] = []

    for idx in range(1, n_batches + 1):
        product_id = rng.choices(product_codes, weights=product_weights, k=1)[0]
        spec = QUALITY_STANDARDS[product_id]
        insp_date = start_dt + timedelta(days=int((idx - 1) * (1085 / n_batches)) + rng.randint(0, 2))

        # Introduce realistic seasonal humidity impact (wet season May-Oct slightly higher moisture)
        is_wet_season = 5 <= insp_date.month <= 10
        moisture_base = 13.15 if not is_wet_season else 13.48
        moisture_sd = 0.40 if not is_wet_season else 0.45
        moisture = round(max(11.8, min(16.0, rng.gauss(moisture_base, moisture_sd))), 2)

        if product_id == "PROD_BRK_100":
            broken_pct = round(max(65.0, min(100.0, rng.gauss(91.0, 4.5))), 2)
        else:
            target_broken = spec["max_broken_pct"] * 0.72
            broken_pct = round(max(0.8, min(spec["max_broken_pct"] * 1.45, rng.gauss(target_broken, spec["max_broken_pct"] * 0.14))), 2)

        foreign_matter = round(max(0.01, min(0.80, rng.expovariate(1.0 / (spec["max_foreign_matter_pct"] * 0.25)))), 3)
        chalky_pct = round(max(0.3, min(11.5, rng.gauss(spec["max_chalky_pct"] * 0.62, 0.65))), 2)
        live_insects = 1 if rng.random() < 0.008 else 0
        lot_weight_mt = rng.choice([250, 500, 1000, 1500, 2000, 2500])

        fail_reasons: list[str] = []
        if moisture > spec["max_moisture_pct"]:
            fail_reasons.append("Excess Moisture")
        if broken_pct > spec["max_broken_pct"]:
            fail_reasons.append("Broken Rate Exceeded")
        if foreign_matter > spec["max_foreign_matter_pct"]:
            fail_reasons.append("Foreign Matter Exceeded")
        if chalky_pct > spec["max_chalky_pct"]:
            fail_reasons.append("Chalky Kernel Exceeded")
        if live_insects > spec["max_live_insects"]:
            fail_reasons.append("Live Insects Detected")

        result = "Fail" if fail_reasons else "Pass"
        primary_defect = fail_reasons[0] if fail_reasons else "None"

        rows.append(
            {
                "Batch_ID": f"VN-RICE-{insp_date.year}-{idx:04d}",
                "Product_ID": product_id,
                "Product_Type": spec["product_name"],
                "HS_Code": spec["hs_code"],
                "Inspection_Date": insp_date.isoformat(),
                "Export_Port": rng.choice(ports),
                "Origin_Province": rng.choice(regions),
                "Inspector_Code": rng.choice(inspectors),
                "Batch_Weight_MT": lot_weight_mt,
                "Moisture_Content_Pct": moisture,
                "Broken_Grain_Rate_Pct": broken_pct,
                "Foreign_Matter_Rate_Pct": foreign_matter,
                "Chalky_Kernel_Pct": chalky_pct,
                "Live_Insects_Count": live_insects,
                "Inspection_Result": result,
                "Primary_Defect": primary_defect,
                "All_Fail_Reasons": "; ".join(fail_reasons) if fail_reasons else "None",
                "Standard_Reference": spec["standard_ref"],
                "Is_Synthetic": True,
            }
        )

    df = pd.DataFrame(rows)
    if output_path is not None:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        df.to_csv(output_path, index=False, quoting=csv.QUOTE_MINIMAL)
    return df


def main() -> None:
    parser = argparse.ArgumentParser(description="Collect or verify raw project datasets.")
    parser.add_argument(
        "--source",
        choices=["local", "api"],
        default="local",
        help="Use 'api' to fetch live UN Comtrade preview data, or 'local' to validate existing CSVs and regenerate synthetic quality data.",
    )
    args = parser.parse_args()

    RAW_DIR.mkdir(parents=True, exist_ok=True)
    quality_path = RAW_DIR / "quality_inspection_sample.csv"
    df_quality = generate_synthetic_quality_dataset(n_batches=480, seed=42, output_path=quality_path)
    print(f"[OK] Generated synthetic quality dataset: {quality_path} ({len(df_quality)} rows)")

    if args.source == "api":
        try:
            df_comtrade = fetch_un_comtrade_vietnam_rice()
            api_out = RAW_DIR / "rice_export_comtrade_api.csv"
            df_comtrade.to_csv(api_out, index=False)
            print(f"[OK] Downloaded live UN Comtrade data: {api_out} ({len(df_comtrade)} rows)")
        except Exception as exc:
            print(f"[WARN] Live UN Comtrade API fetch failed ({exc}). Falling back to local raw files.")

    for expected in ["rice_production.csv", "rice_export.csv", "quality_standards.csv", "quality_inspection_sample.csv"]:
        path = RAW_DIR / expected
        if path.exists():
            print(f"[OK] Verified raw file: {path}")
        else:
            print(f"[MISSING] Expected raw file not found: {path}")


if __name__ == "__main__":
    main()
