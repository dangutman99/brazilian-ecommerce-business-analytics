-- =============================================================================
-- 03_marts/07_mart_cohort_retention.sql
-- mart_cohort_retention: retención de clientes por cohorte.
--   Granularidad: cohort_month × months_since_first_purchase.
--   Población: personas (customer_unique_id) con algún pedido entregado (93.358).
--   - Cohorte: mes del primer pedido entregado (dim_customer_person.cohort_month).
--   - Actividad: la persona tiene al menos un pedido entregado en ese mes de compra.
--   - Denominador: cohort_size, personas de la cohorte. El mes 0 vale 100 % por
--     definición.
--   - Rejilla completa: cada cohorte tiene una fila por mes desde su primer mes
--     hasta el último mes con pedidos entregados (2018-08). active_customers = 0
--     es un recuento real (nadie compró), no un valor imputado.
--   - is_cohort_in_trend_period marca las cohortes de 2017-01 a 2018-08 (D1); las
--     cohortes de 2016 son pequeñas e incompletas.
--   - Los meses son naturales: k = 1 es el mes natural siguiente al de la primera
--     compra, no "30 días después". Las recompras dentro del mismo mes de la primera
--     compra (incluidas las del mismo día) quedan en k = 0 y no cuentan como retención.
--   - Censura por la derecha: una cohorte solo tiene filas hasta 2018-08, así que las
--     cohortes recientes no entran en los meses que aún no han podido observarse.
--   - Limitación: el último mes observado (2018-08) tiene un 97,5 % de pedidos
--     entregados en la fecha de corte, frente al 97,9-98,9 % de mayo a julio. Los
--     pedidos aún no entregados no cuentan como actividad, lo que puede infraestimar
--     ligeramente la retención en los meses que caen en 2018-08.
-- Técnicas: aritmética de meses (año × 12 + mes), COUNT(DISTINCT), CTEs.
-- =============================================================================

DROP VIEW IF EXISTS mart_cohort_retention;
CREATE VIEW mart_cohort_retention AS
WITH cohort_people AS (
    SELECT
        customer_unique_id,
        cohort_month,
        CAST(substr(cohort_month, 1, 4) AS INTEGER) * 12 + CAST(substr(cohort_month, 6, 2) AS INTEGER) AS cohort_index
    FROM dim_customer_person
    WHERE has_delivered_order = 1
),
cohort_sizes AS (
    SELECT cohort_month, cohort_index, COUNT(*) AS cohort_size
    FROM cohort_people
    GROUP BY cohort_month, cohort_index
),
activity AS (
    SELECT DISTINCT
        customer_unique_id,
        substr(purchase_date_key, 1, 7) AS activity_month
    FROM fact_orders
    WHERE order_status = 'delivered'
),
calendar_months AS (
    SELECT DISTINCT
        year_month,
        CAST(substr(year_month, 1, 4) AS INTEGER) * 12 + CAST(substr(year_month, 6, 2) AS INTEGER) AS month_index
    FROM dim_date
    WHERE year_month <= (SELECT MAX(activity_month) FROM activity)
),
cohort_grid AS (
    SELECT
        s.cohort_month,
        s.cohort_size,
        m.year_month AS activity_month,
        m.month_index - s.cohort_index AS months_since_first_purchase
    FROM cohort_sizes AS s
    JOIN calendar_months AS m ON m.month_index >= s.cohort_index
),
cohort_activity AS (
    SELECT
        p.cohort_month,
        a.activity_month,
        COUNT(DISTINCT a.customer_unique_id) AS active_customers
    FROM activity AS a
    JOIN cohort_people AS p ON p.customer_unique_id = a.customer_unique_id   -- muchos a uno
    GROUP BY p.cohort_month, a.activity_month
)
SELECT
    g.cohort_month,
    g.months_since_first_purchase,
    g.activity_month,
    g.cohort_size,
    COALESCE(c.active_customers, 0)                    AS active_customers,  -- 0 = nadie de la cohorte compró ese mes
    COALESCE(c.active_customers, 0) * 100.0 / g.cohort_size AS retention_pct,
    CASE WHEN g.cohort_month BETWEEN '2017-01' AND '2018-08' THEN 1 ELSE 0 END AS is_cohort_in_trend_period
FROM cohort_grid AS g
LEFT JOIN cohort_activity AS c
    ON c.cohort_month = g.cohort_month AND c.activity_month = g.activity_month;
