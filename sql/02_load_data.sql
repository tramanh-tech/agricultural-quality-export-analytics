-- =============================================================================
-- 02_load_data.sql
-- Load processed CSV files into PostgreSQL using \copy (psql client command)
-- Run from the repository root: psql -U postgres -d agri_analytics -f sql/02_load_data.sql
-- =============================================================================

TRUNCATE TABLE
    fact_quality_inspection,
    fact_export,
    fact_production,
    dim_quality_standard,
    dim_product,
    dim_country,
    dim_date
CASCADE;

\copy dim_date FROM 'data/processed/dim_date.csv' WITH (FORMAT csv, HEADER true);
\copy dim_country FROM 'data/processed/dim_country.csv' WITH (FORMAT csv, HEADER true);
\copy dim_product FROM 'data/processed/dim_product.csv' WITH (FORMAT csv, HEADER true);
\copy dim_quality_standard FROM 'data/processed/dim_quality_standard.csv' WITH (FORMAT csv, HEADER true);
\copy fact_production FROM 'data/processed/fact_production.csv' WITH (FORMAT csv, HEADER true);
\copy fact_export FROM 'data/processed/fact_export.csv' WITH (FORMAT csv, HEADER true);
\copy fact_quality_inspection FROM 'data/processed/fact_quality_inspection.csv' WITH (FORMAT csv, HEADER true);
