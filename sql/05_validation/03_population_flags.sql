-- =============================================================================
-- 05_validation/03_population_flags.sql
-- Validaciones de las poblaciones logísticas en SQL (complementan V05 y V06, que
-- comparan la pertenencia pedido a pedido con Python en el notebook 05).
-- Formato: check_name | expected_value | actual_value
-- =============================================================================

-- name: population_sizes
-- Tamaños y entregas tardías de cada población (cifras aprobadas en la Fase 4).
SELECT 'A: pedidos' AS check_name, 96470 AS expected_value, (SELECT SUM(in_population_a) FROM fact_orders) AS actual_value
UNION ALL SELECT 'A: tardías', 6534, (SELECT SUM(is_late_delivery) FROM fact_orders WHERE in_population_a = 1)
UNION ALL SELECT 'G′: pedidos', 96386, (SELECT SUM(in_population_g_prime) FROM fact_orders)
UNION ALL SELECT 'G′: tardías', 6533, (SELECT SUM(is_late_delivery) FROM fact_orders WHERE in_population_g_prime = 1)
UNION ALL SELECT 'G: pedidos', 95082, (SELECT SUM(in_population_g) FROM fact_orders)
UNION ALL SELECT 'G: tardías', 6509, (SELECT SUM(is_late_delivery) FROM fact_orders WHERE in_population_g = 1)
UNION ALL SELECT 'E: pedidos', 94786, (SELECT SUM(in_population_e) FROM fact_orders)
UNION ALL SELECT 'E: tardías', 6217, (SELECT SUM(is_late_delivery) FROM fact_orders WHERE in_population_e = 1)
UNION ALL SELECT 'A − G′ (inconsistencias que afectan a la fecha de entrega)', 84,
       (SELECT SUM(in_population_a) - SUM(in_population_g_prime) FROM fact_orders)
UNION ALL SELECT 'Regla: entrega antes que el transportista', 23, (SELECT SUM(rule_delivery_before_carrier) FROM fact_orders)
UNION ALL SELECT 'Regla: entrega antes que la aprobación', 61, (SELECT SUM(rule_delivery_before_approval) FROM fact_orders)
UNION ALL SELECT 'Regla: entrega antes que la compra', 0, (SELECT SUM(rule_delivery_before_purchase) FROM fact_orders)
UNION ALL SELECT 'Entregas de más de 60 días conservadas en G′', 298,
       (SELECT COUNT(*) FROM fact_orders WHERE in_population_g_prime = 1 AND is_long_delivery = 1);

-- name: population_consistency
-- Coherencia interna: E ⊆ G ⊆ G′ ⊆ A, G′ = A sin reglas, sin nulos de is_late_delivery dentro de A.
SELECT 'E fuera de G' AS check_name, 0 AS expected_value,
       (SELECT COUNT(*) FROM fact_orders WHERE in_population_e = 1 AND in_population_g = 0) AS actual_value
UNION ALL SELECT 'G fuera de G′', 0, (SELECT COUNT(*) FROM fact_orders WHERE in_population_g = 1 AND in_population_g_prime = 0)
UNION ALL SELECT 'G′ fuera de A', 0, (SELECT COUNT(*) FROM fact_orders WHERE in_population_g_prime = 1 AND in_population_a = 0)
UNION ALL SELECT 'G′ distinta de A sin ninguna de las tres reglas', 0,
       (SELECT COUNT(*) FROM fact_orders
        WHERE in_population_g_prime <> (in_population_a = 1 AND rule_delivery_before_carrier = 0
                                        AND rule_delivery_before_approval = 0 AND rule_delivery_before_purchase = 0))
UNION ALL SELECT 'Pedidos de A con is_late_delivery NULL', 0,
       (SELECT COUNT(*) FROM fact_orders WHERE in_population_a = 1 AND is_late_delivery IS NULL)
UNION ALL SELECT 'Pedidos fuera de A con is_late_delivery definido', 0,
       (SELECT COUNT(*) FROM fact_orders WHERE in_population_a = 0 AND is_late_delivery IS NOT NULL)
UNION ALL SELECT 'Pedidos de A que no son delivered', 0,
       (SELECT COUNT(*) FROM fact_orders WHERE in_population_a = 1 AND order_status <> 'delivered')
UNION ALL SELECT 'Fechas que no son texto ISO de 19 caracteres', 0,
       (SELECT COUNT(*) FROM fact_orders
        WHERE length(order_purchase_timestamp) <> 19
           OR (order_approved_at IS NOT NULL AND length(order_approved_at) <> 19)
           OR (order_delivered_carrier_date IS NOT NULL AND length(order_delivered_carrier_date) <> 19)
           OR (order_delivered_customer_date IS NOT NULL AND length(order_delivered_customer_date) <> 19)
           OR length(order_estimated_delivery_date) <> 19);

-- name: v12_satisfaction_group_membership
-- V12. Pertenencia de cada pedido a los tres grupos de satisfacción (se compara
-- order_id a order_id con Python). Población: valoración más reciente (D5).
--   - on_time_answered_after:   delivery_outcome = 'on_time' y respondida después de la entrega
--   - late_answered_after:      delivery_outcome = 'late' y respondida después de la entrega
--   - late_expired_before:      delivery_outcome = 'late', respondida antes de la entrega y
--                               date(respuesta) > date(fecha estimada)
SELECT
    order_id,
    review_score,
    CASE
        WHEN delivery_outcome = 'on_time' AND review_timing = 'answered_after_delivery' THEN 'on_time_answered_after'
        WHEN delivery_outcome = 'late'    AND review_timing = 'answered_after_delivery' THEN 'late_answered_after'
        WHEN delivery_outcome = 'late'    AND review_timing = 'answered_before_delivery'
             AND promise_status_at_answer = 'expired_at_answer'                       THEN 'late_expired_before'
    END AS satisfaction_group
FROM vw_order_summary
WHERE review_score IS NOT NULL
  AND (   (delivery_outcome IN ('on_time', 'late') AND review_timing = 'answered_after_delivery')
       OR (delivery_outcome = 'late' AND review_timing = 'answered_before_delivery'
           AND promise_status_at_answer = 'expired_at_answer'));

-- name: v15_inter_state_item_keys
-- V15. Artículos enviados a otro estado (granularidad: artículo). Devuelve las claves
-- (order_id, order_item_id) para compararlas con Python.
SELECT i.order_id, i.order_item_id
FROM fact_order_items AS i
JOIN fact_orders AS o ON o.order_id = i.order_id
JOIN dim_seller AS s  ON s.seller_id = i.seller_id
WHERE o.order_status = 'delivered' AND s.seller_state <> o.customer_state;
