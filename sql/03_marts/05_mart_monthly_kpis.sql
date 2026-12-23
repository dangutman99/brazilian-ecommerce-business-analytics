-- =============================================================================
-- 03_marts/05_mart_monthly_kpis.sql
-- mart_monthly_kpis: KPIs mensuales por mes de compra.
--   Granularidad: year_month del periodo de tendencias (D1: 2017-01 a 2018-08,
--   20 meses). Los meses de 2016 y de septiembre-octubre de 2018 quedan fuera por
--   estar incompletos; la consulta q1_2b los muestra para conciliar con el total.
--   Fecha: order_purchase_timestamp (relación con dim_date).
--
-- Poblaciones, denominadores y nulos de cada bloque de columnas:
--   - Pedidos: todos los estados. delivered_pct = entregados / pedidos.
--   - Ingresos (D2): solo pedidos 'delivered', desde fact_order_items (vía
--     vw_items_by_order). AOV = ingresos / pedidos entregados.
--   - Crecimiento: gross_sales_mom_pct = variación frente al mes anterior (NULL
--     en el primer mes). gross_sales_3m_moving_avg = media de los 3 últimos meses,
--     NULL hasta que hay 3 meses disponibles (no se promedian ventanas incompletas).
--   - Puntualidad: G′ (principal), con intervalo de Wilson al 95 % calculado con
--     los recuentos exactos; G como sensibilidad. Dentro de G′ y de G no hay
--     is_late_delivery NULL (comprobado en 05_validation).
--   - Duraciones: E. Mediana con funciones de ventana (media de los dos valores
--     centrales si el número de pedidos es par, como pandas).
--   - Satisfacción: valoración más reciente (D5) de los pedidos del mes, de
--     cualquier estado. mean_review_score usa solo los pedidos con valoración.
--   - Clientes: personas con algún pedido entregado en el mes. new_customers: su
--     primer pedido entregado (cohort_month) es de ese mes.
--   - undelivered_pct_of_orders: pedidos sin entrega registrada en la fecha de corte
--     (posible truncamiento al final del periodo).
-- Los porcentajes se guardan sin redondear; se redondean solo al presentarlos.
-- Técnicas: CTEs, FILTER, LAG, SUM/AVG OVER (ROWS), mediana con ROW_NUMBER, sqrt.
-- =============================================================================

DROP VIEW IF EXISTS mart_monthly_kpis;
CREATE VIEW mart_monthly_kpis AS
WITH trend_months AS (
    SELECT DISTINCT year_month FROM dim_date WHERE is_in_trend_period = 1
),
trend_orders AS MATERIALIZED (
    SELECT
        o.order_id,
        substr(o.purchase_date_key, 1, 7) AS year_month,
        o.order_status,
        o.customer_unique_id,
        o.delivery_outcome,
        o.is_late_delivery,
        o.delivery_time_days,
        o.estimated_delivery_time_days,
        o.in_population_g_prime,
        o.in_population_g,
        o.in_population_e,
        i.product_revenue,
        i.freight_revenue,
        i.gross_sales_value
    FROM fact_orders AS o
    LEFT JOIN vw_items_by_order AS i ON i.order_id = o.order_id   -- 1:1
    WHERE o.is_in_trend_period = 1
),
monthly_orders AS (
    SELECT
        year_month,
        COUNT(*)                                                              AS orders,
        COUNT(*) FILTER (WHERE order_status = 'delivered')                    AS delivered_orders,
        COUNT(*) FILTER (WHERE order_status IN ('canceled', 'unavailable'))   AS canceled_or_unavailable_orders,
        COUNT(*) FILTER (WHERE delivery_outcome IN ('undelivered_overdue', 'not_shipped')) AS undelivered_orders,
        SUM(product_revenue)   FILTER (WHERE order_status = 'delivered')      AS product_revenue,
        SUM(freight_revenue)   FILTER (WHERE order_status = 'delivered')      AS freight_revenue,
        SUM(gross_sales_value) FILTER (WHERE order_status = 'delivered')      AS gross_sales_value,
        SUM(is_late_delivery)  FILTER (WHERE in_population_g_prime = 1)       AS late_orders_g_prime,
        COUNT(*)               FILTER (WHERE in_population_g_prime = 1)       AS delivered_orders_g_prime,
        SUM(is_late_delivery)  FILTER (WHERE in_population_g = 1)             AS late_orders_g,
        COUNT(*)               FILTER (WHERE in_population_g = 1)             AS delivered_orders_g,
        COUNT(*)               FILTER (WHERE in_population_e = 1)             AS orders_e,
        AVG(delivery_time_days)           FILTER (WHERE in_population_e = 1)  AS mean_delivery_days_e,
        AVG(estimated_delivery_time_days) FILTER (WHERE in_population_e = 1)  AS mean_estimated_days_e
    FROM trend_orders
    GROUP BY year_month
),
ranked_durations AS (
    SELECT
        year_month,
        delivery_time_days,
        ROW_NUMBER() OVER (PARTITION BY year_month ORDER BY delivery_time_days) AS row_number_in_month,
        COUNT(*)     OVER (PARTITION BY year_month)                             AS rows_in_month
    FROM trend_orders
    WHERE in_population_e = 1
),
median_durations AS (
    -- Valor central (impar) o media de los dos centrales (par); división entera intencionada
    SELECT year_month, AVG(delivery_time_days) AS median_delivery_days_e
    FROM ranked_durations
    WHERE row_number_in_month IN ((rows_in_month + 1) / 2, (rows_in_month + 2) / 2)
    GROUP BY year_month
),
monthly_reviews AS (
    SELECT t.year_month, COUNT(*) AS reviews, AVG(r.review_score) AS mean_review_score
    FROM trend_orders AS t
    JOIN fact_reviews AS r ON r.order_id = t.order_id AND r.is_latest_review = 1   -- 1:1 (D5)
    GROUP BY t.year_month
),
monthly_customers AS (
    SELECT
        a.year_month,
        COUNT(*)                                                     AS active_customers,
        SUM(CASE WHEN p.cohort_month = a.year_month THEN 1 ELSE 0 END) AS new_customers
    FROM (SELECT DISTINCT year_month, customer_unique_id FROM trend_orders WHERE order_status = 'delivered') AS a
    JOIN dim_customer_person AS p ON p.customer_unique_id = a.customer_unique_id   -- muchos a uno
    GROUP BY a.year_month
),
monthly AS (
    SELECT
        m.year_month,
        o.orders,
        o.delivered_orders,
        o.canceled_or_unavailable_orders,
        o.delivered_orders * 100.0 / o.orders                       AS delivered_pct,
        o.product_revenue,
        o.freight_revenue,
        o.gross_sales_value,
        o.product_revenue / o.delivered_orders                       AS product_aov,
        o.gross_sales_value / o.delivered_orders                     AS total_aov,
        o.late_orders_g_prime,
        o.delivered_orders_g_prime,
        o.late_orders_g_prime * 1.0 / o.delivered_orders_g_prime     AS late_rate_g_prime,
        o.late_orders_g,
        o.delivered_orders_g,
        o.late_orders_g * 100.0 / o.delivered_orders_g               AS late_rate_pct_g,
        o.orders_e,
        d.median_delivery_days_e,
        o.mean_delivery_days_e,
        o.mean_estimated_days_e,
        o.undelivered_orders * 100.0 / o.orders                      AS undelivered_pct_of_orders,
        r.reviews,
        r.mean_review_score,
        c.active_customers,
        c.new_customers,
        c.active_customers - c.new_customers                         AS returning_customers
    FROM trend_months AS m
    LEFT JOIN monthly_orders    AS o ON o.year_month = m.year_month
    LEFT JOIN median_durations  AS d ON d.year_month = m.year_month
    LEFT JOIN monthly_reviews   AS r ON r.year_month = m.year_month
    LEFT JOIN monthly_customers AS c ON c.year_month = m.year_month
),
with_wilson AS (
    -- Intervalo de Wilson al 95 % (z = 1,96) sobre los recuentos exactos de G′
    SELECT
        monthly.*,
        (late_rate_g_prime + 1.96 * 1.96 / (2.0 * delivered_orders_g_prime)) / (1 + 1.96 * 1.96 / delivered_orders_g_prime) AS wilson_centre,
        1.96 * sqrt(late_rate_g_prime * (1 - late_rate_g_prime) / delivered_orders_g_prime
                    + 1.96 * 1.96 / (4.0 * delivered_orders_g_prime * delivered_orders_g_prime))
             / (1 + 1.96 * 1.96 / delivered_orders_g_prime)                                                            AS wilson_half_width
    FROM monthly
)
SELECT
    year_month,
    orders,
    delivered_orders,
    canceled_or_unavailable_orders,
    delivered_pct,
    product_revenue,
    freight_revenue,
    gross_sales_value,
    product_aov,
    total_aov,
    (gross_sales_value / LAG(gross_sales_value) OVER (ORDER BY year_month) - 1) * 100 AS gross_sales_mom_pct,
    SUM(gross_sales_value) OVER (ORDER BY year_month ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_gross_sales_value,
    CASE
        WHEN COUNT(*) OVER (ORDER BY year_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) = 3
        THEN AVG(gross_sales_value) OVER (ORDER BY year_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
    END AS gross_sales_3m_moving_avg,
    late_orders_g_prime,
    delivered_orders_g_prime,
    late_rate_g_prime * 100                        AS late_rate_pct_g_prime,
    (wilson_centre - wilson_half_width) * 100      AS ci95_low_pct_g_prime,
    (wilson_centre + wilson_half_width) * 100      AS ci95_high_pct_g_prime,
    late_orders_g,
    delivered_orders_g,
    late_rate_pct_g,
    orders_e,
    median_delivery_days_e,
    mean_delivery_days_e,
    mean_estimated_days_e,
    undelivered_pct_of_orders,
    reviews,
    mean_review_score,
    active_customers,
    new_customers,
    returning_customers,
    returning_customers * 100.0 / active_customers AS returning_pct
FROM with_wilson;
