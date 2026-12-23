-- =============================================================================
-- 04_analysis/05_payments_logistics.sql
-- Bloque 5. Payments & Logistics.
-- Pagos: payment_value describe cómo se paga, nunca las ventas (D2).
-- Logística: puntualidad sobre G′ (principal), G (sensibilidad) y A (referencia);
-- duraciones sobre E. Lateness en días naturales (D4).
-- =============================================================================

-- name: q5_1_payment_methods
-- Pregunta:     ¿Cómo pagan los clientes?
-- Granularidad: payment_type.
-- Población:    todos los registros de pago (103.886).
-- Denominador:  registros e importe totales; orders_using_method_pct sobre los
--               pedidos con algún pago (99.440). Un pedido con dos métodos cuenta en ambos.
-- Técnicas:     GROUP BY, COUNT(DISTINCT), cuotas con ventana, mediana particionada.
WITH ranked AS (
    SELECT payment_type, payment_value,
           ROW_NUMBER() OVER (PARTITION BY payment_type ORDER BY payment_value) AS rn,
           COUNT(*)     OVER (PARTITION BY payment_type)                         AS n
    FROM fact_payments
)
SELECT
    p.payment_type,
    COUNT(*)                                                     AS payment_records,
    COUNT(DISTINCT p.order_id)                                   AS orders_using_method,
    SUM(p.payment_value)                                         AS payment_value,
    AVG(p.payment_value)                                         AS mean_payment,
    (SELECT AVG(r.payment_value) FROM ranked AS r
     WHERE r.payment_type = p.payment_type AND r.rn IN ((r.n + 1) / 2, (r.n + 2) / 2)) AS median_payment,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER ()                     AS payment_records_share_pct,
    SUM(p.payment_value) * 100.0 / SUM(SUM(p.payment_value)) OVER () AS payment_value_share_pct,
    COUNT(DISTINCT p.order_id) * 100.0 / (SELECT COUNT(DISTINCT order_id) FROM fact_payments) AS orders_using_method_pct
FROM fact_payments AS p
GROUP BY p.payment_type
ORDER BY payment_value DESC;

-- name: q5_2_payment_records_per_order
-- Pregunta:     ¿Cuántos pedidos usan varios registros de pago?
-- Granularidad: número de registros por pedido (1, 2, 3 o más).
-- Población:    pedidos con algún pago (vw_payments_by_order, agregada antes).
-- Técnicas:     CASE, SUM() OVER ().
SELECT
    CASE WHEN payments_count >= 3 THEN '3+' ELSE CAST(payments_count AS TEXT) END AS payment_records_group,
    COUNT(*)                                 AS orders,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER () AS orders_share_pct
FROM vw_payments_by_order
GROUP BY payment_records_group
ORDER BY payment_records_group;

-- name: q5_2b_payment_combinations
-- Pregunta:     ¿Qué combinaciones de métodos se usan en los pedidos con varios pagos?
-- Granularidad: combinación de métodos (p. ej., 'credit_card + voucher').
-- Población:    pedidos con más de un registro de pago.
-- Técnicas:     group_concat ordenado (en vw_payments_by_order), cuota con ventana.
SELECT
    payment_methods,
    COUNT(*)                                 AS orders,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER () AS orders_share_pct
FROM vw_payments_by_order
WHERE payments_count > 1
GROUP BY payment_methods
ORDER BY orders DESC, payment_methods;

-- name: q5_3_installments
-- Pregunta:     ¿Cuánto se paga a plazos con tarjeta?
-- Granularidad: número de cuotas (01 a 09, y '10+').
-- Población:    registros 'credit_card' sin has_invalid_installments (la exclusión
--               solo se aplica en este análisis, D6-D8).
-- Denominador:  registros con tarjeta analizados.
-- Técnicas:     WHERE, CASE, cuota y acumulado con ventanas.
SELECT
    CASE WHEN payment_installments >= 10 THEN '10+' ELSE printf('%02d', payment_installments) END AS installments_group,
    COUNT(*)                                                  AS card_payments,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER ()                  AS share_pct,
    SUM(COUNT(*)) OVER (ORDER BY CASE WHEN payment_installments >= 10 THEN '10+' ELSE printf('%02d', payment_installments) END)
        * 100.0 / SUM(COUNT(*)) OVER ()                       AS cumulative_pct
FROM fact_payments
WHERE payment_type = 'credit_card' AND has_invalid_installments = 0
GROUP BY installments_group
ORDER BY installments_group;

-- name: q5_3b_installments_summary
-- Pregunta:     ¿Qué proporción de los pagos con tarjeta se hace a plazos?
-- Granularidad: una fila (V12: 66,85 % con más de una cuota).
-- Población:    la de q5_3; también se muestran los registros excluidos.
-- Técnicas:     agregación condicional, mediana con ROW_NUMBER.
WITH card_payments AS (
    SELECT payment_installments,
           ROW_NUMBER() OVER (ORDER BY payment_installments) AS rn, COUNT(*) OVER () AS n
    FROM fact_payments
    WHERE payment_type = 'credit_card' AND has_invalid_installments = 0
)
SELECT
    (SELECT COUNT(*) FROM fact_payments WHERE payment_type = 'credit_card')                              AS credit_card_records,
    (SELECT COUNT(*) FROM fact_payments WHERE payment_type = 'credit_card' AND has_invalid_installments = 1) AS excluded_invalid_installments,
    COUNT(*)                                                                    AS analysed_card_payments,
    AVG(payment_installments)                                                   AS mean_installments,
    AVG(CASE WHEN rn IN ((n + 1) / 2, (n + 2) / 2) THEN payment_installments END) AS median_installments,
    SUM(CASE WHEN payment_installments > 1 THEN 1 ELSE 0 END)                   AS installment_payments,
    SUM(CASE WHEN payment_installments > 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS installment_rate_pct
FROM card_payments;

-- name: q5_4_population_sensitivity
-- Pregunta:     ¿Cuál es la puntualidad real y cuánto depende de la población elegida?
-- Granularidad: población (A, G_prime, G, E).
-- Población:    cada una, con su numerador, denominador e intervalo de Wilson.
-- Técnicas:     consulta sobre mart_logistics_populations.
SELECT population, population_use, late_orders, delivered_orders, late_rate_pct, ci95_low_pct, ci95_high_pct,
       excluded_vs_a, late_orders_excluded_vs_a, median_delivery_days, mean_delivery_days
FROM mart_logistics_populations
ORDER BY population_order;

-- name: q5_5_monthly_punctuality
-- Pregunta:     ¿Cuándo empeora la logística?
-- Granularidad: mes de compra del periodo de tendencias.
-- Población:    G′ ∩ periodo de tendencias (los 263 pedidos de 2016 se concilian en q5_5b);
--               G como sensibilidad; E para el plazo mediano.
-- Técnicas:     consulta sobre mart_monthly_kpis (Wilson con sqrt).
SELECT year_month, late_orders_g_prime, delivered_orders_g_prime, late_rate_pct_g_prime,
       ci95_low_pct_g_prime, ci95_high_pct_g_prime, late_rate_pct_g, orders_e, median_delivery_days_e,
       mean_delivery_days_e, mean_estimated_days_e, undelivered_pct_of_orders
FROM mart_monthly_kpis
ORDER BY year_month;

-- name: q5_5b_peak_comparison
-- Pregunta:     ¿Son los picos (2017-11, 2018-02, 2018-03) distintos del resto?
-- Granularidad: grupo de periodo, más una fila de total.
-- Población:    G′ completa. La fila 'outside_trend_period' (2016) no interviene en
--               la comparación (D1), pero permite conciliar con el total
--               (6.533 / 96.386). G como sensibilidad.
-- Denominador:  pedidos de G′ del grupo; intervalo de Wilson al 95 %.
-- Técnicas:     CASE para agrupar meses, CTEs, UNION ALL para el total, sqrt.
WITH grouped AS (
    SELECT
        CASE
            WHEN is_in_trend_period = 0 THEN 'outside_trend_period'
            WHEN substr(purchase_date_key, 1, 7) IN ('2017-11', '2018-02', '2018-03') THEN 'peak_months'
            ELSE 'rest_of_trend_period'
        END AS period_group,
        in_population_g, is_late_delivery
    FROM fact_orders
    WHERE in_population_g_prime = 1
),
totals AS (
    SELECT
        period_group,
        CASE period_group WHEN 'peak_months' THEN 1 WHEN 'rest_of_trend_period' THEN 2 ELSE 3 END AS group_order,
        SUM(is_late_delivery) AS late_orders_g_prime,
        COUNT(*)              AS delivered_orders_g_prime,
        SUM(is_late_delivery) FILTER (WHERE in_population_g = 1) AS late_orders_g,
        COUNT(*) FILTER (WHERE in_population_g = 1)              AS delivered_orders_g
    FROM grouped
    GROUP BY period_group
    UNION ALL
    SELECT 'total_g_prime', 4, SUM(is_late_delivery), COUNT(*),
           SUM(is_late_delivery) FILTER (WHERE in_population_g = 1), COUNT(*) FILTER (WHERE in_population_g = 1)
    FROM grouped
),
rates AS (
    SELECT totals.*, late_orders_g_prime * 1.0 / delivered_orders_g_prime AS p, delivered_orders_g_prime AS n
    FROM totals
)
SELECT
    period_group,
    group_order,
    late_orders_g_prime,
    delivered_orders_g_prime,
    p * 100 AS late_rate_pct_g_prime,
    ((p + 1.96 * 1.96 / (2.0 * n)) - 1.96 * sqrt(p * (1 - p) / n + 1.96 * 1.96 / (4.0 * n * n))) / (1 + 1.96 * 1.96 / n) * 100 AS ci95_low_pct,
    ((p + 1.96 * 1.96 / (2.0 * n)) + 1.96 * sqrt(p * (1 - p) / n + 1.96 * 1.96 / (4.0 * n * n))) / (1 + 1.96 * 1.96 / n) * 100 AS ci95_high_pct,
    late_orders_g * 100.0 / delivered_orders_g AS late_rate_pct_g
FROM rates
ORDER BY group_order;

-- name: q5_6_duration_medians
-- Pregunta:     ¿Cuánto tarda cada etapa del proceso logístico?
-- Granularidad: métrica (una fila por duración).
-- Población:    E (94.786 pedidos). Plazos en días naturales (Fase 3); etapas en
--               horas o días exactos a partir de las marcas de tiempo.
-- Técnicas:     julianday, UNION ALL a formato largo, mediana con ROW_NUMBER particionado.
WITH durations AS (
    SELECT 'delivery_time_days' AS metric, 1 AS metric_order, delivery_time_days * 1.0 AS value FROM fact_orders WHERE in_population_e = 1
    UNION ALL
    SELECT 'estimated_delivery_time_days', 2, estimated_delivery_time_days * 1.0 FROM fact_orders WHERE in_population_e = 1
    UNION ALL
    SELECT 'delivery_delay_days', 3, delivery_delay_days * 1.0 FROM fact_orders WHERE in_population_e = 1
    UNION ALL
    SELECT 'purchase_to_approval_hours', 4, (julianday(order_approved_at) - julianday(order_purchase_timestamp)) * 24
    FROM fact_orders WHERE in_population_e = 1
    UNION ALL
    SELECT 'approval_to_carrier_days', 5, julianday(order_delivered_carrier_date) - julianday(order_approved_at)
    FROM fact_orders WHERE in_population_e = 1
    UNION ALL
    SELECT 'carrier_to_customer_days', 6, julianday(order_delivered_customer_date) - julianday(order_delivered_carrier_date)
    FROM fact_orders WHERE in_population_e = 1
),
ranked AS (
    SELECT metric, metric_order, value,
           ROW_NUMBER() OVER (PARTITION BY metric ORDER BY value) AS rn,
           COUNT(value) OVER (PARTITION BY metric)               AS n
    FROM durations
    WHERE value IS NOT NULL
)
SELECT
    metric,
    COUNT(*)                                                       AS orders,
    AVG(value)                                                     AS mean_value,
    AVG(CASE WHEN rn IN ((n + 1) / 2, (n + 2) / 2) THEN value END) AS median_value,
    MIN(value)                                                     AS min_value,
    MAX(value)                                                     AS max_value
FROM ranked
GROUP BY metric, metric_order
ORDER BY metric_order;

-- name: q5_6b_early_deliveries
-- Pregunta:     ¿Con cuánto margen se entrega respecto al plazo prometido?
-- Granularidad: una fila.
-- Población:    E.
-- Técnicas:     agregación condicional.
SELECT
    COUNT(*)                                                                   AS orders_e,
    SUM(CASE WHEN delivery_delay_days <= -7 THEN 1 ELSE 0 END)                 AS delivered_7_or_more_days_early,
    SUM(CASE WHEN delivery_delay_days <= -7 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS delivered_7_or_more_days_early_pct
FROM fact_orders
WHERE in_population_e = 1;

-- name: q5_7_delivery_outcome
-- Pregunta:     ¿Cómo se distribuyen los resultados de la entrega?
-- Granularidad: delivery_outcome.
-- Población:    todos los pedidos (99.441).
-- Técnicas:     GROUP BY, cuota con ventana.
SELECT delivery_outcome, COUNT(*) AS orders, COUNT(*) * 100.0 / SUM(COUNT(*)) OVER () AS orders_share_pct
FROM fact_orders
GROUP BY delivery_outcome
ORDER BY orders DESC;
