-- =============================================================================
-- 03_marts/02_vw_payments_by_order.sql
-- vw_payments_by_order: pagos agregados por pedido.
--   Granularidad: order_id (99.440 pedidos; 1 pedido no tiene registros de pago).
--   Agregar antes de unir evita inflar payment_value (+26,9 % si se uniera sin
--   agregar con los artículos).
--   - main_payment_type: método del registro de mayor importe. Desempate por
--     payment_sequential (los 188 empates de importe son siempre del mismo método).
--   - payment_methods: métodos distintos del pedido, ordenados alfabéticamente y
--     unidos con ' + ' (mismo formato que la Fase 4).
-- Técnicas: ROW_NUMBER() OVER (PARTITION BY), group_concat con ORDER BY, CTEs.
-- =============================================================================

DROP VIEW IF EXISTS vw_payments_by_order;
CREATE VIEW vw_payments_by_order AS
WITH ranked_payments AS (
    SELECT
        order_id,
        payment_type,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY payment_value DESC, payment_sequential
        ) AS value_rank
    FROM fact_payments
),
distinct_methods AS (
    SELECT DISTINCT order_id, payment_type FROM fact_payments
),
method_combinations AS (
    SELECT order_id, group_concat(payment_type, ' + ' ORDER BY payment_type) AS payment_methods
    FROM distinct_methods
    GROUP BY order_id
),
payment_totals AS (
    SELECT
        order_id,
        COUNT(*)                  AS payments_count,
        SUM(payment_value)        AS payment_total,
        MAX(payment_installments) AS max_installments
    FROM fact_payments
    GROUP BY order_id
)
SELECT
    t.order_id,
    t.payments_count,
    t.payment_total,
    t.max_installments,
    r.payment_type AS main_payment_type,
    m.payment_methods
FROM payment_totals AS t
JOIN ranked_payments AS r     ON r.order_id = t.order_id AND r.value_rank = 1   -- 1:1
JOIN method_combinations AS m ON m.order_id = t.order_id                        -- 1:1
;
