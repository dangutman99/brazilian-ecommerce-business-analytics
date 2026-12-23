-- =============================================================================
-- 04_analysis/02_customer_analytics.sql
-- Bloque 2. Customer Analytics.
-- La persona es customer_unique_id. customer_id es el registro de cliente de un
-- pedido (uno por pedido) y nunca se usa para contar personas.
-- Recurrencia y cohortes: solo pedidos 'delivered' (dim_customer_person).
-- =============================================================================

-- name: q2_1_customer_counts
-- Pregunta:     ¿Cuántos clientes hay y cuántos repiten según la definición usada?
-- Granularidad: definición (una fila por población).
-- Población:    (1) todos los pedidos, como en la Fase 2; (2) solo pedidos
--               entregados, definición aprobada en la Fase 4.
-- Denominador:  personas de cada población.
-- Técnicas:     COUNT(DISTINCT), HAVING, subconsultas.
SELECT 'customer_records (customer_id)' AS population,
       (SELECT COUNT(*) FROM dim_customer) AS persons_or_records, NULL AS repeat_persons, NULL AS repeat_pct
UNION ALL
SELECT 'all_order_statuses (Phase 2)',
       (SELECT COUNT(*) FROM dim_customer_person),
       (SELECT COUNT(*) FROM (SELECT customer_unique_id FROM fact_orders GROUP BY customer_unique_id HAVING COUNT(*) > 1)),
       (SELECT COUNT(*) FROM (SELECT customer_unique_id FROM fact_orders GROUP BY customer_unique_id HAVING COUNT(*) > 1)) * 100.0
           / (SELECT COUNT(*) FROM dim_customer_person)
UNION ALL
SELECT 'delivered_orders_only (Phase 4)',
       (SELECT COUNT(*) FROM dim_customer_person WHERE has_delivered_order = 1),
       (SELECT SUM(is_repeat_customer) FROM dim_customer_person),
       (SELECT AVG(is_repeat_customer) * 100 FROM dim_customer_person);   -- AVG ignora los NULL: denominador 93.358

-- name: q2_2_repeat_purchase
-- Pregunta:     ¿La recompra es real o son compras del mismo día?
-- Granularidad: una fila.
-- Población:    personas con pedidos entregados (93.358); recurrentes: 2 o más.
-- Denominador:  same_day_pct_of_repeat sobre los recurrentes; other_day_pct_of_customers
--               sobre las personas con pedidos entregados.
-- Nulos:        days_to_second_purchase es NULL para las personas con un solo pedido
--               entregado y se excluye de la mediana (COUNT de la columna).
-- Técnicas:     agregación condicional, mediana con ROW_NUMBER.
WITH customers AS MATERIALIZED (
    SELECT is_repeat_customer, is_same_day_repeat, is_other_day_repeat, days_to_second_purchase
    FROM vw_customer_summary
),
repeat_days AS (
    SELECT days_to_second_purchase,
           ROW_NUMBER() OVER (ORDER BY days_to_second_purchase) AS rn,
           COUNT(*) OVER () AS n
    FROM customers
    WHERE days_to_second_purchase IS NOT NULL
)
SELECT
    COUNT(*)                                                  AS customers_with_delivered_orders,
    SUM(is_repeat_customer)                                   AS repeat_customers,
    SUM(is_same_day_repeat)                                   AS same_day_repeat,
    SUM(is_other_day_repeat)                                  AS other_day_repeat,
    SUM(is_same_day_repeat) * 100.0 / SUM(is_repeat_customer) AS same_day_pct_of_repeat,
    SUM(is_other_day_repeat) * 100.0 / COUNT(*)               AS other_day_pct_of_customers,
    (SELECT AVG(days_to_second_purchase) FROM repeat_days WHERE rn IN ((n + 1) / 2, (n + 2) / 2)) AS median_days_to_second_purchase,
    AVG(days_to_second_purchase)                              AS mean_days_to_second_purchase   -- AVG ignora los NULL
FROM customers;

-- name: q2_2b_orders_per_customer
-- Pregunta:     ¿Cuántos pedidos entregados hace cada persona y cuánto aportan los recurrentes?
-- Granularidad: grupo de pedidos por persona (1, 2, 3, 4 o más).
-- Población:    personas con pedidos entregados.
-- Técnicas:     CASE, SUM() OVER ().
SELECT
    CASE WHEN delivered_orders >= 4 THEN '4+' ELSE CAST(delivered_orders AS TEXT) END AS delivered_orders_group,
    COUNT(*)                                                  AS customers,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER ()                  AS customers_share_pct,
    SUM(delivered_orders)                                     AS delivered_orders,
    SUM(gross_sales_value)                                    AS gross_sales_value,
    SUM(gross_sales_value) * 100.0 / SUM(SUM(gross_sales_value)) OVER () AS gross_sales_value_share_pct
FROM vw_customer_summary
GROUP BY delivered_orders_group
ORDER BY delivered_orders_group;

-- name: q2_3_monthly_new_returning
-- Pregunta:     ¿El crecimiento procede de clientes nuevos o de clientes que vuelven?
-- Granularidad: mes de compra del periodo de tendencias.
-- Población:    personas con algún pedido entregado en el mes.
-- Denominador:  returning_pct sobre las personas activas del mes.
-- Técnicas:     cohort_month (mes del primer pedido entregado) frente al mes de compra.
SELECT year_month, active_customers, new_customers, returning_customers, returning_pct
FROM mart_monthly_kpis
ORDER BY year_month;

-- name: q2_4_cohort_retention_matrix
-- Pregunta:     ¿Cuántos clientes de cada cohorte vuelven a comprar en los meses siguientes?
-- Granularidad: cohorte (mes del primer pedido entregado) del periodo de tendencias.
-- Población:    personas de la cohorte (cohort_size es el denominador).
-- Nulos:        NULL en los meses que aún no se pueden observar para la cohorte
--               (posteriores al último mes con datos), no 0.
-- Técnicas:     pivotado condicional con MAX(CASE ...).
SELECT
    cohort_month,
    MAX(cohort_size)                                                      AS cohort_size,
    MAX(CASE WHEN months_since_first_purchase = 1  THEN retention_pct END) AS month_1_pct,
    MAX(CASE WHEN months_since_first_purchase = 2  THEN retention_pct END) AS month_2_pct,
    MAX(CASE WHEN months_since_first_purchase = 3  THEN retention_pct END) AS month_3_pct,
    MAX(CASE WHEN months_since_first_purchase = 6  THEN retention_pct END) AS month_6_pct,
    MAX(CASE WHEN months_since_first_purchase = 12 THEN retention_pct END) AS month_12_pct,
    SUM(CASE WHEN months_since_first_purchase >= 1 THEN active_customers ELSE 0 END) AS person_months_active_after_first
FROM mart_cohort_retention
WHERE is_cohort_in_trend_period = 1
GROUP BY cohort_month
ORDER BY cohort_month;

-- name: q2_4b_cohort_retention_average
-- Pregunta:     ¿Cuál es la retención media ponderada por meses desde la primera compra?
-- Granularidad: months_since_first_purchase (1 a 12).
-- Población:    cohortes del periodo de tendencias (2017-01 a 2018-08) que ya se pueden
--               observar en ese mes: cohorte + k <= 2018-08, último mes con pedidos
--               entregados. Ejemplo: k = 1 usa las 19 cohortes 2017-01 a 2018-07; k = 12,
--               las 8 cohortes 2017-01 a 2017-08. Una cohorte reciente nunca entra en el
--               denominador de un mes que aún no ha podido observar.
-- Numerador:    personas (no pedidos) de esas cohortes con algún pedido entregado en el
--               mes natural cohorte + k. Un mes sin compras cuenta como 0 activos.
-- Denominador:  suma de cohort_size de esas cohortes (media ponderada por personas, no
--               media de porcentajes).
-- Técnicas:     agregación sobre el mart, ratio de sumas.
SELECT
    months_since_first_purchase,
    COUNT(*)                                        AS observable_cohorts,
    SUM(cohort_size)                                AS customers_observable,
    SUM(active_customers)                           AS active_customers,
    SUM(active_customers) * 100.0 / SUM(cohort_size) AS weighted_retention_pct
FROM mart_cohort_retention
WHERE is_cohort_in_trend_period = 1 AND months_since_first_purchase BETWEEN 1 AND 12
GROUP BY months_since_first_purchase
ORDER BY months_since_first_purchase;

-- name: q2_5_spend_deciles
-- Pregunta:     ¿Cómo se concentra el gasto entre los clientes?
-- Granularidad: decil de gasto (1 = el 10 % que más gasta).
-- Población:    personas con pedidos entregados (93.358); gasto = Gross Sales Value.
-- Denominador:  gasto total de la población.
-- Nota:         NTILE asigna una persona más a los primeros deciles cuando n no es
--               múltiplo de 10; el decil 1 tiene ceil(n / 10) personas, como en la Fase 4.
--               Un decil tiene un tamaño fijo, así que dos personas con el mismo gasto
--               pueden caer en deciles contiguos; customer_unique_id solo fija ese orden.
--               Los importes y cuotas de cada decil no dependen de él, porque las personas
--               empatadas aportan el mismo gasto.
-- Técnicas:     NTILE, subconsulta, porcentaje acumulado.
WITH ranked AS (
    SELECT gross_sales_value,
           NTILE(10) OVER (ORDER BY gross_sales_value DESC, customer_unique_id) AS spend_decile
    FROM vw_customer_summary
),
deciles AS (
    SELECT spend_decile, COUNT(*) AS customers, SUM(gross_sales_value) AS gross_sales_value,
           AVG(gross_sales_value) AS mean_spend, MIN(gross_sales_value) AS min_spend, MAX(gross_sales_value) AS max_spend
    FROM ranked
    GROUP BY spend_decile
)
SELECT
    spend_decile,
    customers,
    gross_sales_value,
    mean_spend,
    min_spend,
    max_spend,
    gross_sales_value * 100.0 / SUM(gross_sales_value) OVER () AS spend_share_pct,
    SUM(gross_sales_value) OVER (ORDER BY spend_decile) * 100.0 / SUM(gross_sales_value) OVER () AS cumulative_spend_share_pct
FROM deciles
ORDER BY spend_decile;

-- name: q2_5b_spend_by_customer_type
-- Pregunta:     ¿Gastan más los clientes recurrentes?
-- Granularidad: tipo de cliente (compra única / recurrente).
-- Población:    personas con pedidos entregados.
-- Técnicas:     CASE, mediana con ROW_NUMBER particionado.
WITH typed AS (
    SELECT CASE WHEN is_repeat_customer = 1 THEN 'repeat_customer' ELSE 'single_purchase' END AS customer_type,
           gross_sales_value
    FROM vw_customer_summary
),
ranked AS (
    SELECT customer_type, gross_sales_value,
           ROW_NUMBER() OVER (PARTITION BY customer_type ORDER BY gross_sales_value) AS rn,
           COUNT(*) OVER (PARTITION BY customer_type) AS n
    FROM typed
)
SELECT
    customer_type,
    MAX(n)                                                                       AS customers,
    SUM(gross_sales_value)                                                       AS gross_sales_value,
    AVG(gross_sales_value)                                                       AS mean_spend,
    AVG(CASE WHEN rn IN ((n + 1) / 2, (n + 2) / 2) THEN gross_sales_value END)   AS median_spend
FROM ranked
GROUP BY customer_type
ORDER BY customer_type;
