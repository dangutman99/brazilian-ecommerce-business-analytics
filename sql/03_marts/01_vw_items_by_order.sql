-- =============================================================================
-- 03_marts/01_vw_items_by_order.sql
-- vw_items_by_order: artículos agregados por pedido.
--   Granularidad: order_id (98.666 pedidos con artículos; los 775 pedidos sin
--   artículos no aparecen y en vw_order_summary quedan con NULL).
--   Se agrega ANTES de cualquier JOIN con pagos o valoraciones para no multiplicar
--   importes. Mismas definiciones que src.data_cleaning.aggregate_items_by_order:
--   gross_sales_value = product_revenue + freight_revenue.
--   single_seller_id: el vendedor si el pedido tiene uno solo; NULL si tiene varios
--   (sus fechas no se pueden atribuir a un vendedor concreto).
-- =============================================================================

DROP VIEW IF EXISTS vw_items_by_order;
CREATE VIEW vw_items_by_order AS
SELECT
    order_id,
    COUNT(*)                                       AS items_count,
    COUNT(DISTINCT seller_id)                      AS sellers_count,
    SUM(price)                                     AS product_revenue,
    SUM(freight_value)                             AS freight_revenue,
    SUM(price) + SUM(freight_value)                AS gross_sales_value,
    CASE WHEN COUNT(DISTINCT seller_id) = 1 THEN MIN(seller_id) END AS single_seller_id
FROM fact_order_items
GROUP BY order_id;
