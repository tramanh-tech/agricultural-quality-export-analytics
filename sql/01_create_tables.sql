-- =============================================================================
-- 01_create_tables.sql
-- Star Schema for Agricultural Product Quality & Export Analytics (PostgreSQL)
-- =============================================================================

DROP VIEW IF EXISTS vw_export_summary;
DROP VIEW IF EXISTS vw_quality_batch_summary;

DROP TABLE IF EXISTS fact_quality_inspection CASCADE;
DROP TABLE IF EXISTS fact_export CASCADE;
DROP TABLE IF EXISTS fact_production CASCADE;
DROP TABLE IF EXISTS dim_quality_standard CASCADE;
DROP TABLE IF EXISTS dim_product CASCADE;
DROP TABLE IF EXISTS dim_country CASCADE;
DROP TABLE IF EXISTS dim_date CASCADE;

CREATE TABLE dim_date (
    date_key      INTEGER PRIMARY KEY,
    full_date     DATE NOT NULL,
    year          INTEGER NOT NULL,
    quarter       INTEGER NOT NULL,
    month         INTEGER NOT NULL,
    month_name    VARCHAR(10) NOT NULL,
    season        VARCHAR(20) NOT NULL
);

CREATE TABLE dim_country (
    country_id    VARCHAR(16) PRIMARY KEY,
    country_name  VARCHAR(100) NOT NULL UNIQUE,
    iso3_code     VARCHAR(10) NOT NULL,
    region        VARCHAR(60) NOT NULL
);

CREATE TABLE dim_product (
    product_id    VARCHAR(20) PRIMARY KEY,
    product_name  VARCHAR(120) NOT NULL,
    hs_code       VARCHAR(10) NOT NULL,
    rice_category VARCHAR(60) NOT NULL,
    hs_heading    VARCHAR(10) NOT NULL
);

CREATE TABLE dim_quality_standard (
    product_id              VARCHAR(20) PRIMARY KEY REFERENCES dim_product(product_id),
    product_name            VARCHAR(120) NOT NULL,
    hs_code                 VARCHAR(10) NOT NULL,
    rice_category           VARCHAR(60) NOT NULL,
    max_moisture_pct        NUMERIC(5, 2) NOT NULL,
    max_broken_pct          NUMERIC(5, 2) NOT NULL,
    max_foreign_matter_pct  NUMERIC(5, 3) NOT NULL,
    max_chalky_pct          NUMERIC(5, 2) NOT NULL,
    max_live_insects        INTEGER NOT NULL,
    standard_reference      VARCHAR(120) NOT NULL
);

CREATE TABLE fact_production (
    production_id                 VARCHAR(20) PRIMARY KEY,
    year                          INTEGER NOT NULL,
    country                       VARCHAR(60) NOT NULL,
    harvested_area_ha             NUMERIC(14, 2) NOT NULL,
    yield_ton_per_ha              NUMERIC(6, 3) NOT NULL,
    calculated_yield_ton_per_ha   NUMERIC(6, 3) NOT NULL,
    paddy_production_mt           NUMERIC(14, 2) NOT NULL,
    milled_equivalent_mt          NUMERIC(14, 2) NOT NULL,
    data_source                   VARCHAR(120) NOT NULL,
    date_key                      INTEGER NOT NULL REFERENCES dim_date(date_key)
);

CREATE TABLE fact_export (
    export_id                 VARCHAR(20) PRIMARY KEY,
    year                      INTEGER NOT NULL,
    date_key                  INTEGER NOT NULL REFERENCES dim_date(date_key),
    country_id                VARCHAR(16) NOT NULL REFERENCES dim_country(country_id),
    product_id                VARCHAR(20) NOT NULL REFERENCES dim_product(product_id),
    export_quantity_kg        NUMERIC(16, 2) NOT NULL CHECK (export_quantity_kg > 0),
    export_quantity_mt        NUMERIC(14, 2) NOT NULL CHECK (export_quantity_mt > 0),
    trade_value_usd           NUMERIC(16, 2) NOT NULL CHECK (trade_value_usd > 0),
    average_price_usd_per_mt  NUMERIC(10, 2) NOT NULL,
    is_price_outlier          BOOLEAN NOT NULL DEFAULT FALSE,
    data_source               VARCHAR(150) NOT NULL
);

CREATE TABLE fact_quality_inspection (
    batch_id                 VARCHAR(30) PRIMARY KEY,
    date_key                 INTEGER NOT NULL REFERENCES dim_date(date_key),
    inspection_date          DATE NOT NULL,
    year                     INTEGER NOT NULL,
    month                    INTEGER NOT NULL,
    product_id               VARCHAR(20) NOT NULL REFERENCES dim_product(product_id),
    export_port              VARCHAR(80) NOT NULL,
    origin_province          VARCHAR(80) NOT NULL,
    inspector_code           VARCHAR(30) NOT NULL,
    batch_weight_mt          NUMERIC(10, 2) NOT NULL,
    moisture_content_pct     NUMERIC(5, 2) NOT NULL,
    broken_grain_rate_pct    NUMERIC(5, 2) NOT NULL,
    foreign_matter_rate_pct  NUMERIC(5, 3) NOT NULL,
    chalky_kernel_pct        NUMERIC(5, 2) NOT NULL,
    live_insects_count       INTEGER NOT NULL,
    inspection_result        VARCHAR(10) NOT NULL CHECK (inspection_result IN ('Pass', 'Fail')),
    primary_defect           VARCHAR(60) NOT NULL,
    all_fail_reasons         TEXT NOT NULL,
    is_synthetic             BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE INDEX idx_fact_export_year_country ON fact_export(year, country_id);
CREATE INDEX idx_fact_export_product ON fact_export(product_id);
CREATE INDEX idx_fact_quality_date_product ON fact_quality_inspection(year, month, product_id);
CREATE INDEX idx_fact_quality_result ON fact_quality_inspection(inspection_result);

CREATE VIEW vw_export_summary AS
SELECT
    e.export_id,
    e.year,
    c.country_name,
    c.region,
    p.product_name,
    p.hs_code,
    p.rice_category,
    e.export_quantity_mt,
    e.trade_value_usd,
    e.average_price_usd_per_mt,
    e.is_price_outlier
FROM fact_export e
JOIN dim_country c ON e.country_id = c.country_id
JOIN dim_product p ON e.product_id = p.product_id;

CREATE VIEW vw_quality_batch_summary AS
SELECT
    q.batch_id,
    q.inspection_date,
    d.year,
    d.quarter,
    d.month_name,
    d.season,
    p.product_name,
    p.rice_category,
    q.export_port,
    q.origin_province,
    q.batch_weight_mt,
    q.moisture_content_pct,
    s.max_moisture_pct,
    q.broken_grain_rate_pct,
    s.max_broken_pct,
    q.foreign_matter_rate_pct,
    s.max_foreign_matter_pct,
    q.chalky_kernel_pct,
    q.live_insects_count,
    q.inspection_result,
    q.primary_defect,
    q.is_synthetic
FROM fact_quality_inspection q
JOIN dim_date d ON q.date_key = d.date_key
JOIN dim_product p ON q.product_id = p.product_id
JOIN dim_quality_standard s ON q.product_id = s.product_id;
