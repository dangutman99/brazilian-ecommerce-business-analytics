-- =============================================================================
-- 03_marts/04_vw_customer_summary.sql
-- vw_customer_summary: resumen por persona con pedidos entregados.
--   Granularidad: customer_unique_id, solo personas con algún pedido entregado
--   (93.358). Nunca se usa customer_id.
--   Las columnas de recurrencia y cohorte se toman de dim_customer_person (lógica
--   única, sin duplicarla). Esta vista añade el gasto y la última compra, que
--   salen de los pedidos entregados y de los artículos (D2).
--   Resultados esperados: 2.801 recurrentes, 1.972 con recompra en otro día
--   natural y 829 el mismo día natural (V10).
-- =============================================================================

DROP VIEW IF EXISTS vw_customer_summary;
CREATE VIEW vw_customer_summary AS
WITH person_spend AS (
    SELECT
        o.customer_unique_id,
        COUNT(*)                            AS delivered_orders,
        MAX(date(o.order_purchase_timestamp)) AS last_delivered_purchase_date,
        SUM(i.product_revenue)              AS product_revenue,
        SUM(i.freight_revenue)              AS freight_revenue,
        SUM(i.gross_sales_value)            AS gross_sales_value
    FROM fact_orders AS o
    LEFT JOIN vw_items_by_order AS i ON i.order_id = o.order_id   -- 1:1
    WHERE o.order_status = 'delivered'
    GROUP BY o.customer_unique_id
)
SELECT
    p.customer_unique_id,
    p.delivered_orders,
    p.first_delivered_purchase_date,
    s.last_delivered_purchase_date,
    p.cohort_month,
    p.is_repeat_customer,
    p.days_to_second_purchase,
    p.is_same_day_repeat,
    p.is_other_day_repeat,
    p.has_multiple_customer_locations,
    s.product_revenue,
    s.freight_revenue,
    s.gross_sales_value
FROM dim_customer_person AS p
JOIN person_spend AS s ON s.customer_unique_id = p.customer_unique_id   -- 1:1
WHERE p.has_delivered_order = 1;
