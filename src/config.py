"""Configuration constants, paths, and quality reference thresholds."""

from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = BASE_DIR / "data"
RAW_DIR = DATA_DIR / "raw"
PROCESSED_DIR = DATA_DIR / "processed"
SQL_DIR = BASE_DIR / "sql"
IMAGES_DIR = BASE_DIR / "images"

# Reference quality thresholds inspired by TCVN 11888:2017 (White Rice,
# replacing TCVN 5644:2008) & Codex CXS 198-1995 for simulation purposes.
# NOTE: These are documented simulation thresholds, NOT proprietary SGS criteria.
QUALITY_STANDARDS = {
    "PROD_FRG_05": {
        "product_name": "Fragrant Jasmine Rice (5% Broken)",
        "hs_code": "100630",
        "rice_category": "Fragrant Milled Rice",
        "max_moisture_pct": 14.0,
        "max_broken_pct": 5.0,
        "max_foreign_matter_pct": 0.10,
        "max_chalky_pct": 2.0,
        "max_live_insects": 0,
        "standard_ref": "TCVN 11888:2017 (Grade 5% / Fragrant Simulation)",
    },
    "PROD_WHT_05": {
        "product_name": "White Rice 5% Broken",
        "hs_code": "100630",
        "rice_category": "Long-Grain White Rice",
        "max_moisture_pct": 14.0,
        "max_broken_pct": 5.0,
        "max_foreign_matter_pct": 0.10,
        "max_chalky_pct": 3.0,
        "max_live_insects": 0,
        "standard_ref": "TCVN 11888:2017 (5% Broken Simulation)",
    },
    "PROD_WHT_10": {
        "product_name": "White Rice 10% Broken",
        "hs_code": "100630",
        "rice_category": "Long-Grain White Rice",
        "max_moisture_pct": 14.0,
        "max_broken_pct": 10.0,
        "max_foreign_matter_pct": 0.20,
        "max_chalky_pct": 5.0,
        "max_live_insects": 0,
        "standard_ref": "TCVN 11888:2017 (10% Broken Simulation)",
    },
    "PROD_WHT_15": {
        "product_name": "White Rice 15% Broken",
        "hs_code": "100630",
        "rice_category": "Long-Grain White Rice",
        "max_moisture_pct": 14.0,
        "max_broken_pct": 15.0,
        "max_foreign_matter_pct": 0.25,
        "max_chalky_pct": 7.0,
        "max_live_insects": 0,
        "standard_ref": "TCVN 11888:2017 (15% Broken Simulation)",
    },
    "PROD_BRK_100": {
        "product_name": "100% Broken Rice",
        "hs_code": "100640",
        "rice_category": "Broken Rice",
        "max_moisture_pct": 14.5,
        "max_broken_pct": 100.0,
        "max_foreign_matter_pct": 0.50,
        "max_chalky_pct": 10.0,
        "max_live_insects": 0,
        "standard_ref": "Codex CXS 198-1995 / Commercial Spec Simulation",
    },
}

COUNTRY_NAME_ALIASES = {
    "philippines": "Philippines",
    "republic of the philippines": "Philippines",
    "indonesia": "Indonesia",
    "china": "China",
    "china, mainland": "China",
    "ghana": "Ghana",
    "malaysia": "Malaysia",
    "cote d'ivoire": "Cote d'Ivoire",
    "ivory coast": "Cote d'Ivoire",
    "singapore": "Singapore",
    "senegal": "Senegal",
    "european union": "European Union (Selected)",
    "rest of world": "Rest of World",
}
