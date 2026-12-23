-- =============================================================================
-- 04_analysis/01_business_performance.sql
-- Bloque 1. Business Performance.
-- Cada consulta empieza con un marcador '-- name: <nombre>' y una cabecera con:
-- pregunta, granularidad, población, denominador, nulos y técnicas.
-- Definiciones D2: Product Revenue = SUM(price); Freight Revenue =
-- SUM(freight_value); Gross Sales Value = SUM(price + freight_value), sobre
-- pedidos 'delivered' y siempre desde fact_order_items. payment_value nunca es venta.
-- =============================================================================

-- name: q1_1_commercial_kpis
-- Pregunta:     ¿Cuánto se ha vendido en todo el histórico y en el periodo de tendencias?
-- Granularidad: periodo (2 filas).
-- Población:    pedidos 'delivered'; el periodo de tendencias es 2017-01 a 2018-08 (D1).
-- Denominador:  AOV = ingresos / pedidos entregados del periodo.
-- Nulos:        todos los pedidos entregados tienen artículos (0 sin artículos).
-- Técnicas:     agregación condicional con FILTER, CTE, UNION ALL.
WITH delivered_orders AS (
    SELECT o.order_id, o.is_in_trend_period, i.product_revenue, i.freight_revenue, i.gross_sales_value
    FROM fact_orders AS o
    JOIN vw_items_by_order AS i ON i.order_id = o.order_id   -- 1:1
    WHERE o.order_status = 'delivered'
),
periods AS (
    SELECT
        COUNT(*)                                                  AS orders_full,
        SUM(product_revenue)                                      AS product_revenue_full,
        SUM(freight_revenue)                                      AS freight_revenue_full,
        SUM(gross_sales_value)                                    AS gross_sales_value_full,
        COUNT(*)               FILTER (WHERE is_in_trend_period = 1) AS orders_trend,
        SUM(product_revenue)   FILTER (WHERE is_in_trend_period = 1) AS product_revenue_trend,
        SUM(freight_revenue)   FILTER (WHERE is_in_trend_period = 1) AS freight_revenue_trend,
        SUM(gross_sales_value) FILTER (WHERE is_in_trend_period = 1) AS gross_sales_value_trend
    FROM delivered_orders
)
SELECT 'full_history' AS period, orders_full AS delivered_orders, product_revenue_full AS product_revenue,
       freight_revenue_full AS freight_revenue, gross_sales_value_full AS gross_sales_value,
       product_revenue_full / orders_full AS product_aov, gross_sales_value_full / orders_full AS total_aov,
       freight_revenue_full * 100.0 / gross_sales_value_full AS freight_share_of_gross_pct
FROM periods
UNION ALL
SELECT 'trend_period_2017_01_2018_08', orders_trend, product_revenue_trend, freight_revenue_trend, gross_sales_value_trend,
       product_revenue_trend / orders_trend, gross_sales_value_trend / orders_trend,
       freight_revenue_trend * 100.0 / gross_sales_value_trend
FROM periods;

-- name: q1_2_monthly_trend
-- Pregunta:     ¿Cómo evolucionan los pedidos y los ingresos mes a mes?
-- Granularidad: mes de compra del periodo de tendencias (20 filas).
-- Población:    pedidos de todos los estados (volumen) y 'delivered' (ingresos).
-- Denominador:  crecimiento frente al mes anterior; media móvil de 3 meses completa.
-- Nulos:        NULL en el crecimiento del primer mes y en la media móvil de los dos
--               primeros meses (ventana incompleta, no se calcula).
-- Técnicas:     LAG, SUM() OVER, AVG() OVER (ROWS) (definidas en mart_monthly_kpis).
SELECT
    year_month, orders, delivered_orders, canceled_or_unavailable_orders, delivered_pct,
    product_revenue, freight_revenue, gross_sales_value, total_aov,
    gross_sales_mom_pct, cumulative_gross_sales_value, gross_sales_3m_moving_avg
FROM mart_monthly_kpis
ORDER BY year_month;

-- name: q1_2b_months_outside_trend
-- Pregunta:     ¿Qué meses quedan fuera del periodo de tendencias y cuánto pesan?
-- Granularidad: mes de compra fuera de 2017-01 a 2018-08.
-- Población:    todos los pedidos; ingresos solo de 'delivered'.
-- Uso:          conciliar mart_monthly_kpis con el histórico (las filas excluidas
--               se muestran, no se ocultan).
-- Técnicas:     FILTER, LEFT JOIN de una tabla agregada.
SELECT
    substr(o.purchase_date_key, 1, 7)                                            AS year_month,
    COUNT(*)                                                                     AS orders,
    COUNT(*) FILTER (WHERE o.order_status = 'delivered')                         AS delivered_orders,
    COUNT(*) FILTER (WHERE o.order_status IN ('canceled', 'unavailable'))        AS canceled_or_unavailable_orders,
    COALESCE(SUM(i.gross_sales_value) FILTER (WHERE o.order_status = 'delivered'), 0) AS gross_sales_value  -- 0 = sin ventas entregadas
FROM fact_orders AS o
LEFT JOIN vw_items_by_order AS i ON i.order_id = o.order_id   -- 1:1
WHERE o.is_in_trend_period = 0
GROUP BY year_month
ORDER BY year_month;

-- name: q1_3_year_over_year
-- Pregunta:     ¿Cuál es el crecimiento interanual comparable (enero-agosto)?
-- Granularidad: métrica (una fila por métrica, con 2017, 2018 y crecimiento).
-- Población:    pedidos de enero-agosto de cada año; ingresos de 'delivered'.
-- Denominador:  growth_pct = 2018 / 2017 − 1.
-- Técnicas:     CTE, agregación condicional por año, UNION ALL.
WITH by_year AS (
    SELECT
        SUM(orders)            FILTER (WHERE year_month BETWEEN '2017-01' AND '2017-08') AS orders_2017,
        SUM(orders)            FILTER (WHERE year_month BETWEEN '2018-01' AND '2018-08') AS orders_2018,
        SUM(delivered_orders)  FILTER (WHERE year_month BETWEEN '2017-01' AND '2017-08') AS delivered_2017,
        SUM(delivered_orders)  FILTER (WHERE year_month BETWEEN '2018-01' AND '2018-08') AS delivered_2018,
        SUM(gross_sales_value) FILTER (WHERE year_month BETWEEN '2017-01' AND '2017-08') AS gross_2017,
        SUM(gross_sales_value) FILTER (WHERE year_month BETWEEN '2018-01' AND '2018-08') AS gross_2018
    FROM mart_monthly_kpis
)
SELECT 'orders' AS metric, orders_2017 AS jan_aug_2017, orders_2018 AS jan_aug_2018,
       (orders_2018 * 1.0 / orders_2017 - 1) * 100 AS growth_pct FROM by_year
UNION ALL
SELECT 'delivered_orders', delivered_2017, delivered_2018, (delivered_2018 * 1.0 / delivered_2017 - 1) * 100 FROM by_year
UNION ALL
SELECT 'gross_sales_value', gross_2017, gross_2018, (gross_2018 / gross_2017 - 1) * 100 FROM by_year
UNION ALL
SELECT 'total_aov', gross_2017 / delivered_2017, gross_2018 / delivered_2018,
       ((gross_2018 / delivered_2018) / (gross_2017 / delivered_2017) - 1) * 100 FROM by_year;

-- name: q1_4_order_status
-- Pregunta:     ¿Cuántos pedidos se entregan y cuántos se pierden?
-- Granularidad: order_status, con su grupo de negocio.
-- Población:    todos los pedidos (99.441).
-- Denominador:  total de pedidos (SUM() OVER ()).
-- Técnicas:     CASE, porcentaje con ventana sobre el total.
SELECT
    order_status,
    CASE
        WHEN order_status = 'delivered' THEN 'delivered'
        WHEN order_status IN ('canceled', 'unavailable') THEN 'canceled_or_unavailable'
        ELSE 'in_progress_or_no_delivery_recorded'
    END AS status_group,
    COUNT(*) AS orders,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER () AS orders_share_pct
FROM fact_orders
GROUP BY order_status
ORDER BY orders DESC;

-- name: q1_5_order_value_bands
-- Pregunta:     ¿Cómo se distribuye el importe por pedido?
-- Granularidad: tramo de Gross Sales Value por pedido (tramos de la Fase 4,
--               cerrados por la derecha: (0, 50], (50, 100], ... , > 1.000).
-- Población:    pedidos 'delivered' (96.478); todos tienen importe > 0.
-- Denominador:  pedidos e ingresos totales de la población.
-- Técnicas:     CASE, SUM() OVER (), orden de presentación explícito.
WITH order_values AS (
    SELECT i.gross_sales_value
    FROM fact_orders AS o
    JOIN vw_items_by_order AS i ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
),
banded AS (
    SELECT
        gross_sales_value,
        CASE
            WHEN gross_sales_value <= 50   THEN 1
            WHEN gross_sales_value <= 100  THEN 2
            WHEN gross_sales_value <= 200  THEN 3
            WHEN gross_sales_value <= 500  THEN 4
            WHEN gross_sales_value <= 1000 THEN 5
            ELSE 6
        END AS band_order
    FROM order_values
)
SELECT
    band_order,
    CASE band_order WHEN 1 THEN '0-50' WHEN 2 THEN '50-100' WHEN 3 THEN '100-200'
                    WHEN 4 THEN '200-500' WHEN 5 THEN '500-1,000' ELSE '>1,000' END AS order_value_band,
    COUNT(*)                                                      AS orders,
    SUM(gross_sales_value)                                        AS gross_sales_value,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER ()                      AS orders_share_pct,
    SUM(gross_sales_value) * 100.0 / SUM(SUM(gross_sales_value)) OVER () AS gross_sales_value_share_pct
FROM banded
GROUP BY band_order
ORDER BY band_order;

-- name: q1_5b_top_order_concentration
-- Pregunta:     ¿Qué parte de los ingresos concentra el 10 % de pedidos de mayor importe?
-- Granularidad: una fila.
-- Población:    pedidos 'delivered'. El 10 % superior son los ceil(n × 0,10)
--               pedidos con mayor Gross Sales Value (mismo criterio que la Fase 4).
-- Técnicas:     ROW_NUMBER, subconsulta, división entera controlada.
WITH order_values AS (
    SELECT i.gross_sales_value,
           ROW_NUMBER() OVER (ORDER BY i.gross_sales_value DESC) AS value_rank,
           COUNT(*) OVER () AS total_orders
    FROM fact_orders AS o
    JOIN vw_items_by_order AS i ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
)
SELECT
    MAX(total_orders)                                                    AS delivered_orders,
    SUM(CASE WHEN value_rank <= (total_orders + 9) / 10 THEN 1 ELSE 0 END) AS top_orders,
    SUM(CASE WHEN value_rank <= (total_orders + 9) / 10 THEN gross_sales_value ELSE 0 END) * 100.0
        / SUM(gross_sales_value)                                         AS top_10pct_orders_revenue_share_pct
FROM order_values;
