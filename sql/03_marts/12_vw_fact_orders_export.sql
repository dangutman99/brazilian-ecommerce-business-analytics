-- =============================================================================
-- 03_marts/12_vw_fact_orders_export.sql
-- vw_fact_orders_export: fuente de la exportación fact_orders.csv para Power BI
-- (decisión D1 de la Fase 6).
--   Granularidad: order_id (99.441 pedidos), igual que fact_orders. Se lee de
--   vw_order_summary, que tiene una fila por pedido (validación V04), sin ningún JOIN
--   adicional: la granularidad no puede cambiar.
--   Contenido:
--   1. Las 34 columnas de fact_orders, en el mismo orden y sin transformar.
--   2. Atributos de pedido ya calculados y validados en vw_order_summary. No se recalcula
--      nada; se seleccionan tal cual:
--      - items_count, sellers_count: artículos y vendedores distintos del pedido (NULL en
--        los 775 pedidos sin artículos, ninguno entregado);
--      - is_single_seller: 1 con un único vendedor, 0 con varios, NULL sin artículos;
--      - shipping_scope: 'same_state' / 'inter_state', solo con un único vendedor;
--      - distance_km, distance_band, distance_band_order: Haversine cliente-vendedor,
--        solo con un único vendedor y las cuatro coordenadas; distance_band_order es la
--        clave de orden del tramo (V16);
--      - review_timing: momento de la última valoración (D5) respecto a la entrega;
--        NULL sin valoración;
--      - promise_status_at_answer: plazo vencido o no al responder, solo si se respondió
--        antes de la entrega (V12);
--      - main_payment_type: método del registro de pago de mayor importe (V11).
--   No incluye importes: los ingresos se siguen calculando desde fact_order_items (D2).
-- =============================================================================

DROP VIEW IF EXISTS vw_fact_orders_export;
CREATE VIEW vw_fact_orders_export AS
SELECT
    -- 1. Columnas de fact_orders (mismo orden)
    order_id,
    customer_id,
    customer_unique_id,
    purchase_date_key,
    customer_zip_code_prefix,
    customer_city,
    customer_state,
    customer_lat,
    customer_lng,
    order_status,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    delivery_time_days,
    estimated_delivery_time_days,
    delivery_delay_days,
    is_late_delivery,
    delivery_outcome,
    has_inconsistent_dates,
    has_minor_date_inconsistency,
    has_major_date_inconsistency,
    has_status_inconsistency,
    is_long_delivery,
    is_logistically_valid,
    is_in_trend_period,
    rule_delivery_before_carrier,
    rule_delivery_before_approval,
    rule_delivery_before_purchase,
    in_population_a,
    in_population_g_prime,
    in_population_g,
    in_population_e,
    -- 2. Atributos de pedido validados en vw_order_summary (sin recalcular)
    items_count,
    sellers_count,
    is_single_seller,
    shipping_scope,
    distance_km,
    distance_band,
    distance_band_order,
    review_timing,
    promise_status_at_answer,
    main_payment_type
FROM vw_order_summary;
