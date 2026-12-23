-- =============================================================================
-- 02_core/08_fact_order_items.sql
-- fact_order_items: artículo vendido.
--   Granularidad: (order_id, order_item_id), 112.650 artículos.
--   Claves foráneas: order_id → fact_orders (R3), product_id → dim_product (R6),
--                    seller_id → dim_seller (R7).
--   Única fuente de ingresos (D2), sobre pedidos 'delivered':
--     Product Revenue = SUM(price), Freight Revenue = SUM(freight_value),
--     Gross Sales Value = SUM(price + freight_value).
--   Un pedido puede tener varios vendedores (1.278 pedidos): las fechas del pedido
--   no se atribuyen a un vendedor concreto (ver vw_items_by_order).
-- =============================================================================

DROP TABLE IF EXISTS fact_order_items;
CREATE TABLE fact_order_items (
    order_id                  TEXT    NOT NULL REFERENCES fact_orders (order_id),
    order_item_id             INTEGER NOT NULL,
    product_id                TEXT    NOT NULL REFERENCES dim_product (product_id),
    seller_id                 TEXT    NOT NULL REFERENCES dim_seller (seller_id),
    shipping_limit_date       TEXT    NOT NULL,
    price                     REAL    NOT NULL,
    freight_value             REAL    NOT NULL,
    is_shipping_limit_outlier INTEGER NOT NULL CHECK (is_shipping_limit_outlier IN (0, 1)),
    PRIMARY KEY (order_id, order_item_id)
) STRICT;

INSERT INTO fact_order_items
SELECT
    order_id,
    order_item_id,
    product_id,
    seller_id,
    shipping_limit_date,
    price,
    freight_value,
    is_shipping_limit_outlier
FROM stg_order_items;
