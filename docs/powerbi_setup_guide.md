# Power BI Setup & Dashboard Build Guide (Step-by-Step)

This guide walks you through connecting Power BI Desktop to either **PostgreSQL** (recommended production setup) or the **processed CSV files** in `data/processed/`, configuring the Star Schema data model, pasting the DAX measures, and building the 3-page interactive dashboard.

---

## Step 1: Connect Data Source in Power BI Desktop

### Option A: Connect via PostgreSQL (Recommended for Portfolio Demo)
1. Ensure PostgreSQL is running and you have executed:
   - `sql/01_create_tables.sql`
   - `sql/02_load_data.sql` (or `python -m src.load_postgres`)
2. Open **Power BI Desktop** → **Get Data** → **Database** → **PostgreSQL database**.
3. Enter Server: `localhost:5432`, Database: `agri_analytics`, Data Connectivity mode: **Import**.
4. Select all 7 tables:
   - `dim_date`, `dim_country`, `dim_product`, `dim_quality_standard`
   - `fact_export`, `fact_production`, `fact_quality_inspection`
5. Click **Load**.

### Option B: Direct CSV Import (Fastest Offline Setup)
1. Open **Power BI Desktop** → **Get Data** → **Text/CSV**.
2. Load all 7 CSV files from `data/processed/`.
3. Verify in **Power Query Editor** that numeric columns (`Export_Quantity_MT`, `Trade_Value_USD`, `Moisture_Content_Pct`, etc.) are typed as `Decimal Number` and `Date_Key` is `Whole Number`.
4. Click **Close & Apply**.

---

## Step 2: Configure Star Schema Relationships (Model View)

Create the following **1-to-Many (`1:*`) Single-direction** relationships:

| From (Dimension `1`) | To (Fact `*`) | Join Column |
|---|---|---|
| `dim_date[Date_Key]` | `fact_export[Date_Key]` | `Date_Key` |
| `dim_date[Date_Key]` | `fact_production[Date_Key]` | `Date_Key` |
| `dim_date[Date_Key]` | `fact_quality_inspection[Date_Key]` | `Date_Key` |
| `dim_country[Country_ID]` | `fact_export[Country_ID]` | `Country_ID` |
| `dim_product[Product_ID]` | `fact_export[Product_ID]` | `Product_ID` |
| `dim_product[Product_ID]` | `fact_quality_inspection[Product_ID]` | `Product_ID` |
| `dim_product[Product_ID]` | `dim_quality_standard[Product_ID]` | `Product_ID` (`1:1`) |

> **Tip:** Right-click `dim_date` → **Mark as date table** → select `Full_Date`. This ensures `DATEADD` YoY measures calculate cleanly.

---

## Step 3: Add DAX Measures

1. Create a blank measure table (`Home` → `Enter Data` → name it `_Measures`).
2. Copy the DAX formulas from [`powerbi/dax_measures.dax`](../powerbi/dax_measures.dax) into `_Measures` using **New measure**.
3. Format currency measures (`$#,##0`), percentages (`0.0%`), and tonnage (`#,##0`).

---

## Step 4: Build the 3 Dashboard Pages

### Page 1 – Export Performance
**Question answered:** *How are Vietnam's rice export volume, value, and average price performing across markets and years?*
- **Top Slicers:** `dim_date[Year]`, `dim_country[Region]`, `dim_product[Rice_Category]`
- **KPI Cards (4):**
  - `Total Export Volume (Million MT)`
  - `Total Export Value (Billion USD)`
  - `Average Export Price (USD/MT)`
  - `YoY Export Value Growth (%)`
- **Visuals:**
  1. **Line and Clustered Column Chart:** X-axis = `dim_date[Year]`; Column Y-axis = `Total Export Volume (Million MT)`; Line Y-axis = `Average Export Price (USD/MT)`.
  2. **Horizontal Bar Chart (Top Importing Markets):** Y-axis = `dim_country[Country_Name]`; X-axis = `Total Export Value (Billion USD)`; Tooltip = `Market Value Share (%)`, `Average Export Price (USD/MT)`.
  3. **Donut / Stacked Bar Chart:** Export Volume share by `dim_product[Product_Name]` (HS 100630 vs 100640).
  4. **Combo Chart (Production vs. Export):** `Total Paddy Production (Million MT)` vs `Export to Milled Production Ratio (%)` by Year.

### Page 2 – Product Quality Monitoring
**Question answered:** *Are export rice batches meeting quality specifications, and what drives inspection failures?*
> **Required Banner Note on Page 2:** *"Note: Quality inspection metrics are based on 480 synthetic sample batches evaluated against TCVN 11888:2017 / Codex simulation thresholds—not actual SGS inspection data."*
- **Top Slicers:** `dim_date[Year]`, `dim_date[Season]`, `dim_product[Product_Name]`, `fact_quality_inspection[Export_Port]`, `fact_quality_inspection[Inspection_Result]`
- **KPI Cards (5):**
  - `Total Inspected Batches`
  - `Quality Pass Rate (%)`
  - `Inspection Failure Rate (%)`
  - `Average Moisture Content (%)`
  - `Average Broken Rice (%)`
- **Visuals:**
  1. **Clustered Bar Chart (Defect Pareto):** Y-axis = `fact_quality_inspection[Primary_Defect]` (filtered to `Fail`); X-axis = `Failed Batches`.
  2. **Line Chart (Seasonal Trend):** X-axis = `dim_date[Month_Name]` (sorted by `Month`); Y-axis = `Average Moisture Content (%)` & `Inspection Failure Rate (%)` (highlights May–Oct Wet Season risk).
  3. **Clustered Column Chart:** `Quality Pass Rate (%)` by `dim_product[Product_Name]`.
  4. **Conditional-Formatted Detail Table:** `Batch_ID`, `Inspection_Date`, `Product_Name`, `Export_Port`, `Moisture_Content_Pct`, `Broken_Grain_Rate_Pct`, `Foreign_Matter_Rate_Pct`, `Inspection_Result`, `Primary_Defect`.

### Page 3 – Business Insights & Executive Summary
**Question answered:** *Where are the best growth/pricing opportunities and operational quality risks?*
- **KPI Cards (3):** `Top Market Concentration (Top 3 Share %)`, `Affected Failed Tonnage (MT)`, `Live Insects Fail Batches`
- **Visuals:**
  1. **Scatter Chart (Market Attractiveness Matrix):** Details = `dim_country[Country_Name]`; X-axis = `Total Export Volume (Million MT)`; Y-axis = `Average Export Price (USD/MT)`; Size = `Total Export Value (Billion USD)` (shows EU/Singapore premium pricing vs. Philippines/Indonesia volume anchors).
  2. **Matrix / Heatmap:** `Origin_Province` × `Season` showing `Inspection Failure Rate (%)` and `Average Moisture Content (%)`.
  3. **Text Callout Cards:** 5 structured **Finding → Impact → Recommendation** cards (see `docs/business_insights_report.md`).

---

## Step 5: Save & Export Portfolio Screenshots
1. Save the Power BI file as `powerbi/agricultural_analytics.pbix`.
2. Export high-resolution screenshots of each page into `images/`:
   - `images/export_dashboard.png`
   - `images/quality_dashboard.png`
   - `images/insights_dashboard.png`
