-- =============================================================================
-- 03_analysis_queries.sql
-- Business Intelligence & Quality Monitoring Analytical Queries (PostgreSQL)
-- =============================================================================

-- Query 1: Annual Rice Export Volume, Value, Avg Price, and YoY Growth (2019-2024)
WITH annual_totals AS (
    SELECT
        year,
        ROUND(SUM(export_quantity_mt), 2) AS total_export_mt,
        ROUND(SUM(trade_value_usd) / 1000000.0, 2) AS total_value_musd,
        ROUND(SUM(trade_value_usd) / NULLIF(SUM(export_quantity_mt), 0), 2) AS weighted_avg_price_usd_mt
    FROM fact_export
    GROUP BY year
)
SELECT
    year,
    total_export_mt,
    total_value_musd,
    weighted_avg_price_usd_mt,
    ROUND(
        (total_export_mt - LAG(total_export_mt) OVER (ORDER BY year))
        * 100.0 / NULLIF(LAG(total_export_mt) OVER (ORDER BY year), 0),
        2
    ) AS yoy_volume_growth_pct,
    ROUND(
        (total_value_musd - LAG(total_value_musd) OVER (ORDER BY year))
        * 100.0 / NULLIF(LAG(total_value_musd) OVER (ORDER BY year), 0),
        2
    ) AS yoy_value_growth_pct
FROM annual_totals
ORDER BY year;

-- Query 2: Top Importing Countries by Cumulative Export Value & Share (2019-2024)
SELECT
    c.country_name,
    c.region,
    ROUND(SUM(e.export_quantity_mt), 2) AS total_export_mt,
    ROUND(SUM(e.trade_value_usd) / 1000000.0, 2) AS total_value_musd,
    ROUND(SUM(e.trade_value_usd) / NULLIF(SUM(e.export_quantity_mt), 0), 2) AS avg_price_usd_mt,
    ROUND(
        SUM(e.trade_value_usd) * 100.0 / SUM(SUM(e.trade_value_usd)) OVER (),
        2
    ) AS value_share_pct
FROM fact_export e
JOIN dim_country c ON e.country_id = c.country_id
GROUP BY c.country_name, c.region
ORDER BY total_value_musd DESC;

-- Query 3: Highest Average Export Price Markets (2024, excluding 'Rest of World')
SELECT
    c.country_name,
    c.region,
    ROUND(SUM(e.export_quantity_mt), 2) AS export_mt_2024,
    ROUND(SUM(e.trade_value_usd) / 1000000.0, 2) AS export_musd_2024,
    ROUND(SUM(e.trade_value_usd) / NULLIF(SUM(e.export_quantity_mt), 0), 2) AS avg_price_usd_mt
FROM fact_export e
JOIN dim_country c ON e.country_id = c.country_id
WHERE e.year = 2024
  AND c.country_name <> 'Rest of World'
GROUP BY c.country_name, c.region
ORDER BY avg_price_usd_mt DESC;

-- Query 4: Export Product Mix & Price Realization by Rice Grade / HS Code
SELECT
    p.hs_code,
    p.product_name,
    ROUND(SUM(e.export_quantity_mt), 2) AS total_export_mt,
    ROUND(SUM(e.trade_value_usd) / 1000000.0, 2) AS total_value_musd,
    ROUND(SUM(e.trade_value_usd) / NULLIF(SUM(e.export_quantity_mt), 0), 2) AS avg_price_usd_mt,
    ROUND(
        SUM(e.export_quantity_mt) * 100.0 / SUM(SUM(e.export_quantity_mt)) OVER (),
        2
    ) AS volume_share_pct
FROM fact_export e
JOIN dim_product p ON e.product_id = p.product_id
GROUP BY p.hs_code, p.product_name
ORDER BY total_value_musd DESC;

-- Query 5: Domestic Milled Rice Production vs Export Absorption Rate (2019-2024)
SELECT
    pr.year,
    pr.paddy_production_mt,
    pr.milled_equivalent_mt,
    ROUND(SUM(ex.export_quantity_mt), 2) AS total_export_mt,
    ROUND(SUM(ex.export_quantity_mt) * 100.0 / NULLIF(pr.milled_equivalent_mt, 0), 2) AS export_to_milled_ratio_pct
FROM fact_production pr
JOIN fact_export ex ON pr.year = ex.year
GROUP BY pr.year, pr.paddy_production_mt, pr.milled_equivalent_mt
ORDER BY pr.year;

-- Query 6: Overall Quality Inspection Pass / Failure Rate (Synthetic Sample Data)
SELECT
    COUNT(*) AS total_batches_inspected,
    ROUND(SUM(batch_weight_mt), 2) AS total_inspected_weight_mt,
    SUM(CASE WHEN inspection_result = 'Pass' THEN 1 ELSE 0 END) AS pass_batches,
    SUM(CASE WHEN inspection_result = 'Fail' THEN 1 ELSE 0 END) AS fail_batches,
    ROUND(
        SUM(CASE WHEN inspection_result = 'Pass' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    ) AS quality_pass_rate_pct,
    ROUND(
        SUM(CASE WHEN inspection_result = 'Fail' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    ) AS inspection_failure_rate_pct
FROM fact_quality_inspection;

-- Query 7: Quality Failure Breakdown by Primary Defect Driver
SELECT
    primary_defect,
    COUNT(*) AS failed_batches,
    ROUND(SUM(batch_weight_mt), 2) AS affected_tonnage_mt,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_of_failures_pct
FROM fact_quality_inspection
WHERE inspection_result = 'Fail'
GROUP BY primary_defect
ORDER BY failed_batches DESC;

-- Query 8: Quality Metrics by Rice Product Grade vs Documented Thresholds
SELECT
    p.product_name,
    COUNT(*) AS batches,
    ROUND(AVG(q.moisture_content_pct), 2) AS avg_moisture_pct,
    s.max_moisture_pct AS spec_max_moisture_pct,
    ROUND(AVG(q.broken_grain_rate_pct), 2) AS avg_broken_pct,
    s.max_broken_pct AS spec_max_broken_pct,
    ROUND(AVG(q.foreign_matter_rate_pct), 3) AS avg_foreign_matter_pct,
    ROUND(
        SUM(CASE WHEN q.inspection_result = 'Pass' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    ) AS pass_rate_pct
FROM fact_quality_inspection q
JOIN dim_product p ON q.product_id = p.product_id
JOIN dim_quality_standard s ON q.product_id = s.product_id
GROUP BY p.product_name, s.max_moisture_pct, s.max_broken_pct
ORDER BY pass_rate_pct ASC;

-- Query 9: Seasonal Impact on Moisture & Failure Rate (Wet vs Dry Season)
SELECT
    d.season,
    COUNT(*) AS total_batches,
    ROUND(AVG(q.moisture_content_pct), 2) AS avg_moisture_pct,
    SUM(CASE WHEN q.moisture_content_pct > s.max_moisture_pct THEN 1 ELSE 0 END) AS moisture_fail_count,
    ROUND(
        SUM(CASE WHEN q.inspection_result = 'Fail' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    ) AS failure_rate_pct
FROM fact_quality_inspection q
JOIN dim_date d ON q.date_key = d.date_key
JOIN dim_quality_standard s ON q.product_id = s.product_id
GROUP BY d.season
ORDER BY failure_rate_pct DESC;

-- Query 10: Quality Performance by Origin Province & Export Port (Operational Monitoring)
SELECT
    origin_province,
    export_port,
    COUNT(*) AS batches_inspected,
    ROUND(
        SUM(CASE WHEN inspection_result = 'Pass' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    ) AS pass_rate_pct,
    ROUND(AVG(moisture_content_pct), 2) AS avg_moisture_pct
FROM fact_quality_inspection
GROUP BY origin_province, export_port
HAVING COUNT(*) >= 10
ORDER BY pass_rate_pct ASC, avg_moisture_pct DESC;
