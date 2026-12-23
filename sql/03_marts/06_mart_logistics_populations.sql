-- =============================================================================
-- 03_marts/06_mart_logistics_populations.sql
-- mart_logistics_populations: análisis de sensibilidad de las poblaciones.
--   Granularidad: población (4 filas: A, G_prime, G, E), sobre todo el histórico.
--   Uso aprobado: A referencia; G_prime principal para la puntualidad; G
--   sensibilidad; E principal para las duraciones.
--   Denominador: pedidos de cada población (ningún is_late_delivery NULL dentro).
--   Intervalo de Wilson al 95 % con los recuentos exactos. Mediana de
--   delivery_time_days con funciones de ventana (sin percentil 95, decisión aprobada).
-- Técnicas: UNION ALL para pasar de columnas a filas, agregación, ventanas, sqrt.
-- =============================================================================

DROP VIEW IF EXISTS mart_logistics_populations;
CREATE VIEW mart_logistics_populations AS
WITH population_orders AS MATERIALIZED (
    SELECT 1 AS population_order, 'A' AS population, is_late_delivery, delivery_time_days
    FROM fact_orders WHERE in_population_a = 1
    UNION ALL
    SELECT 2, 'G_prime', is_late_delivery, delivery_time_days FROM fact_orders WHERE in_population_g_prime = 1
    UNION ALL
    SELECT 3, 'G', is_late_delivery, delivery_time_days FROM fact_orders WHERE in_population_g = 1
    UNION ALL
    SELECT 4, 'E', is_late_delivery, delivery_time_days FROM fact_orders WHERE in_population_e = 1
),
population_totals AS (
    SELECT
        population_order,
        population,
        SUM(is_late_delivery)   AS late_orders,
        COUNT(*)                AS delivered_orders,
        AVG(delivery_time_days) AS mean_delivery_days
    FROM population_orders
    GROUP BY population_order, population
),
ranked AS (
    SELECT
        population_order,
        delivery_time_days,
        ROW_NUMBER() OVER (PARTITION BY population_order ORDER BY delivery_time_days) AS row_number_in_population,
        COUNT(*)     OVER (PARTITION BY population_order)                             AS rows_in_population
    FROM population_orders
),
medians AS (
    SELECT population_order, AVG(delivery_time_days) AS median_delivery_days
    FROM ranked
    WHERE row_number_in_population IN ((rows_in_population + 1) / 2, (rows_in_population + 2) / 2)
    GROUP BY population_order
),
rates AS (
    SELECT t.*, m.median_delivery_days, t.late_orders * 1.0 / t.delivered_orders AS late_rate
    FROM population_totals AS t
    JOIN medians AS m ON m.population_order = t.population_order
),
wilson AS (
    SELECT
        rates.*,
        (late_rate + 1.96 * 1.96 / (2.0 * delivered_orders)) / (1 + 1.96 * 1.96 / delivered_orders) AS wilson_centre,
        1.96 * sqrt(late_rate * (1 - late_rate) / delivered_orders + 1.96 * 1.96 / (4.0 * delivered_orders * delivered_orders))
             / (1 + 1.96 * 1.96 / delivered_orders) AS wilson_half_width
    FROM rates
)
SELECT
    population_order,
    population,
    CASE population
        WHEN 'A'       THEN 'Delivered orders with a customer delivery date'
        WHEN 'G_prime' THEN 'A excluding inconsistencies that involve the delivery date'
        WHEN 'G'       THEN 'A excluding any date or status inconsistency'
        WHEN 'E'       THEN 'G excluding deliveries over 60 days (is_logistically_valid)'
    END AS definition,
    CASE population
        WHEN 'A'       THEN 'Reference'
        WHEN 'G_prime' THEN 'Main: punctuality'
        WHEN 'G'       THEN 'Sensitivity'
        WHEN 'E'       THEN 'Main: durations'
    END AS population_use,
    late_orders,
    delivered_orders,
    late_rate * 100                                                           AS late_rate_pct,
    (wilson_centre - wilson_half_width) * 100                                 AS ci95_low_pct,
    (wilson_centre + wilson_half_width) * 100                                 AS ci95_high_pct,
    (SELECT delivered_orders FROM population_totals WHERE population = 'A') - delivered_orders AS excluded_vs_a,
    (SELECT late_orders FROM population_totals WHERE population = 'A') - late_orders           AS late_orders_excluded_vs_a,
    median_delivery_days,
    mean_delivery_days
FROM wilson;
