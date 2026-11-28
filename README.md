# Agricultural Product Quality & Export Analytics Dashboard

**Business Intelligence · Data Analytics · Agriculture (Vietnamese Rice, 2019–2024)**

An end-to-end Business Intelligence portfolio project combining **Python**, **PostgreSQL**, and **Power BI** to analyze Vietnam's rice production and export performance (HS 1006) alongside simulated pre-shipment quality inspection monitoring.

> **Transparency Notice on Quality Data:** Public agricultural trade and production records are anchored to FAOSTAT / GSO Vietnam / UN Comtrade HS 1006 references. The pre-shipment quality inspection dataset (`480 batches`, 2022–2024) is **100% synthetic sample data** evaluated against documented **TCVN 11888:2017** & **Codex CXS 198-1995** simulation thresholds—**not actual SGS inspection data**.

---

## 1. Business Problem & Objectives

Agricultural exporters and inspection stakeholders need unified visibility across three operational pillars:
1. **Data Analysis:** Consolidating raw production, customs trade (HS 1006), and batch inspection records; cleaning unit mismatches, duplicates, and country naming inconsistencies.
2. **Business Understanding:** Tracking export volume, trade value, weighted average export price (`USD/MT`), market concentration, and physical grain quality tolerances (moisture %, broken rice %, foreign matter %, chalky kernels, live insects).
3. **Digitalisation:** Designing a PostgreSQL Star Schema and a 3-page interactive Power BI dashboard that supports operational monitoring and data-driven decision-making.

---

## 2. Architecture & Data Pipeline

```text
[1. Data Collection]          [2. Python Cleaning & EDA]       [3. PostgreSQL Star Schema]      [4. Power BI Dashboard]
FAOSTAT / GSO Production  ──▶  Pandas validation, dedup,   ──▶  4 Dimensions + 3 Facts      ──▶  Page 1: Export Performance
UN Comtrade HS 1006       ──▶  KG->MT, Avg Price, IQR flag ──▶  Views & 10 SQL Queries      ──▶  Page 2: Quality Monitoring
Synthetic Quality (480)   ──▶  TCVN 11888:2017 rule check  ──▶  Indexes & Referential Keys  ──▶  Page 3: Business Insights
```

### Repository Structure
```text
agricultural-quality-export-analytics/
├── data/
│   ├── raw/
│   │   ├── rice_production.csv              # Vietnam rice production, area, yield (2019-2024)
│   │   ├── rice_export.csv                  # Exports by partner & HS 1006 sub-code (with raw anomalies)
│   │   ├── quality_standards.csv            # Documented TCVN 11888:2017 / Codex simulation thresholds
│   │   └── quality_inspection_sample.csv    # 480 synthetic inspection batches (2022-2024)
│   └── processed/
│       ├── dim_country.csv                  # 10 partner country / region records
│       ├── dim_date.csv                     # 2,192 daily date rows (2019-2024, Wet/Dry Season)
│       ├── dim_product.csv                  # 5 rice grades across HS 100630 & 100640
│       ├── dim_quality_standard.csv         # Grade-level spec limits
│       ├── fact_export.csv                  # 186 cleaned export records
│       ├── fact_production.csv              # 6 annual production records
│       ├── fact_quality_inspection.csv      # 480 validated synthetic quality batches
│       ├── pipeline_validation_log.json     # Cleaning audit counts
│       └── eda_summary_report.json          # Computed KPIs & defect summary
├── src/
│   ├── config.py                            # Paths, aliases, and quality standards
│   ├── collect_data.py                      # UN Comtrade API client + synthetic batch generator
│   ├── process_data.py                      # Pandas ETL cleaning + Star Schema builder
│   ├── eda_analysis.py                      # Automated KPI & defect driver summary
│   └── load_postgres.py                     # SQLAlchemy PostgreSQL table loader
├── notebooks/
│   ├── 01_data_collection.ipynb
│   ├── 02_data_cleaning.ipynb
│   └── 03_exploratory_analysis.ipynb
├── sql/
│   ├── 01_create_tables.sql                 # PostgreSQL DDL, constraints, indexes, views
│   ├── 02_load_data.sql                     # psql \copy script
│   └── 03_analysis_queries.sql              # 10 analytical business & quality SQL queries
├── powerbi/
│   └── dax_measures.dax                     # Complete DAX measures for all 3 dashboard pages
├── docs/
│   ├── data_dictionary.md
│   ├── powerbi_setup_guide.md               # Step-by-step PostgreSQL/CSV -> Power BI walkthrough
│   └── business_insights_report.md          # Finding -> Impact -> Recommendation report
├── scripts/
│   └── generate_datasets.ps1                # Offline zero-dependency PowerShell dataset generator
└── requirements.txt
```

---

## 3. Key Findings (Verified From `data/processed/eda_summary_report.json`)

- **Export Growth & Price Surge:** Vietnam's rice exports rose from **6.34M MT ($2.79B, $439.59/MT)** in 2019 to **9.03M MT ($5.68B, $629.36/MT)** in 2024 (+42.4% volume, +103.9% value).
- **Market Dynamics:** The **Philippines** leads with **37.80%** of cumulative export value ($8.70B), **Indonesia** expanded sharply in 2023–2024 ($1.66B total, $577.18/MT), while the **EU ($790.19/MT)** and **Singapore ($625.24/MT)** deliver the highest unit prices.
- **Quality Monitoring *(Synthetic Data)*:** Across 480 simulated batches, **Quality Pass Rate is 86.04%** (413 Pass / 67 Fail, **13.96% Failure Rate**). **Excess Moisture** is the top failure driver (29/67 failures), with Wet Season (May–Oct) failure rates reaching **17.21%** vs. **10.59%** in Dry Season.
- Full **Finding → Impact → Recommendation** write-up: [`docs/business_insights_report.md`](docs/business_insights_report.md).

---

## 4. How to Run End-to-End

### A. Python Pipeline
```bash
pip install -r requirements.txt

# 1. Collect / verify raw data (use --source api to query live UN Comtrade Preview API)
python -m src.collect_data --source local

# 2. Clean raw files & generate Star Schema CSVs in data/processed/
python -m src.process_data

# 3. Run EDA KPI & quality driver aggregation
python -m src.eda_analysis
```

### B. PostgreSQL Database
```bash
createdb agri_analytics
psql -U postgres -d agri_analytics -f sql/01_create_tables.sql
psql -U postgres -d agri_analytics -f sql/02_load_data.sql
psql -U postgres -d agri_analytics -f sql/03_analysis_queries.sql
```
*(Or load via Python: `python -m src.load_postgres --db-url postgresql+psycopg2://postgres:postgres@localhost:5432/agri_analytics`)*

### C. Power BI Dashboard
Follow the step-by-step instructions in [`docs/powerbi_setup_guide.md`](docs/powerbi_setup_guide.md) to connect Power BI Desktop to PostgreSQL (or `data/processed/*.csv`), wire the Star Schema relationships, paste [`powerbi/dax_measures.dax`](powerbi/dax_measures.dax), and assemble the 3 dashboard pages.

---

## 5. Limitations & Ethical Disclosure
- Quality inspection records are **synthetic sample data** created solely to demonstrate inspection monitoring workflows; they must never be presented as real SGS audit data.
- Because the trade dataset and synthetic quality dataset originate from separate sources without batch-to-shipment keys, no causal link is inferred between quality failure rates and export unit prices.
- `rice_export.csv` is structured from publicly reported annual totals and partner shares; live UN Comtrade HS 1006 extraction is implemented in `src/collect_data.py` (`--source api`) for environments with internet access.
