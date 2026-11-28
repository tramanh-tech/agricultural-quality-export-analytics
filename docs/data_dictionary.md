# Data Dictionary & Provenance Notice

## 1. Data Provenance & Transparency

| Dataset Group | Source | Scope | Real vs. Synthetic |
|---|---|---|---|
| **Production (`rice_production.csv`)** | FAOSTAT / GSO Vietnam / MARD public reference | Vietnam paddy & milled rice (2019–2024) | Public aggregate reference |
| **Exports (`rice_export.csv`)** | Anchored to UN Comtrade HS 1006 / Vietnam Customs / World Bank public totals & top partner reports | 10 partner groups × HS 1006 sub-codes (2019–2024) | Structured reference dataset (live UN Comtrade API script provided in `src/collect_data.py`) |
| **Quality Standards (`quality_standards.csv`)** | Thresholds inspired by **TCVN 11888:2017** (White Rice, replacing TCVN 5644:2008) & **Codex CXS 198-1995** | 5 rice grades (`PROD_FRG_05`, `PROD_WHT_05`, `PROD_WHT_10`, `PROD_WHT_15`, `PROD_BRK_100`) | Documented simulation specification |
| **Quality Inspection (`quality_inspection_sample.csv`)** | Generated deterministically (`seed=42`) | 480 export pre-shipment batches (2022–2024) | **100% Synthetic Sample Data** (`Is_Synthetic = True`), NOT SGS internal inspection records |

---

## 2. Star Schema Tables (`data/processed/`)

### Dimension Tables
1. **`dim_date.csv`** (2,192 rows, `2019-01-01` to `2024-12-31`)
   - `Date_Key` (PK, integer `YYYYMMDD`), `Full_Date`, `Year`, `Quarter`, `Month`, `Month_Name`, `Season` (`Wet Season` May–Oct vs `Dry Season` Nov–Apr).
2. **`dim_country.csv`** (10 rows)
   - `Country_ID` (PK), `Country_Name`, `ISO3_Code`, `Region`.
3. **`dim_product.csv`** (5 rows)
   - `Product_ID` (PK), `Product_Name`, `HS_Code` (`100630` Milled, `100640` Broken), `Rice_Category`, `HS_Heading` (`1006`).
4. **`dim_quality_standard.csv`** (5 rows)
   - `Product_ID` (PK/FK), `Max_Moisture_Pct`, `Max_Broken_Pct`, `Max_Foreign_Matter_Pct`, `Max_Chalky_Pct`, `Max_Live_Insects`, `Standard_Reference`.

### Fact Tables
1. **`fact_export.csv`** (186 cleaned rows)
   - `Export_ID` (PK), `Year`, `Date_Key` (FK), `Country_ID` (FK), `Product_ID` (FK)
   - `Export_Quantity_KG`, `Export_Quantity_MT`, `Trade_Value_USD`, `Average_Price_USD_Per_MT`, `Is_Price_Outlier`, `Data_Source`.
2. **`fact_production.csv`** (6 annual rows)
   - `Production_ID` (PK), `Year`, `Date_Key` (FK), `Country`, `Harvested_Area_Ha`, `Yield_Ton_Per_Ha`, `Calculated_Yield_Ton_Per_Ha`, `Paddy_Production_MT`, `Milled_Equivalent_MT`.
3. **`fact_quality_inspection.csv`** (480 synthetic batch rows)
   - `Batch_ID` (PK), `Date_Key` (FK), `Inspection_Date`, `Year`, `Month`, `Product_ID` (FK)
   - `Export_Port`, `Origin_Province`, `Inspector_Code`, `Batch_Weight_MT`
   - `Moisture_Content_Pct`, `Broken_Grain_Rate_Pct`, `Foreign_Matter_Rate_Pct`, `Chalky_Kernel_Pct`, `Live_Insects_Count`
   - `Inspection_Result` (`Pass`/`Fail`), `Primary_Defect`, `All_Fail_Reasons`, `Is_Synthetic`.
