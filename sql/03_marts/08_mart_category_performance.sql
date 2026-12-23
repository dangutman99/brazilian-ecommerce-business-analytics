-- =============================================================================
-- 03_marts/08_mart_category_performance.sql
-- mart_category_performance: volumen frente a valor por categoría.
--   Granularidad: category_label (categoría en inglés; 'unknown' para los productos
--   sin categoría; las categorías _2 se mantienen separadas, D9).
--   Población: artículos de pedidos 'delivered' (110.197 artículos).
--   - items_sold: artículos (filas de fact_order_items); orders: pedidos distintos;
--     products: productos distintos. Un pedido con varias categorías cuenta en
--     cada una, así que la suma de orders supera a los pedidos entregados.
--   - Ingresos (D2) desde fact_order_items. La suma de product_revenue de todas las
--     categorías es el Product Revenue total (se comprueba en V13).
--   - Rankings con RANK() (empates con la misma posición, como method='min' en pandas).
--     Los rankings por importe se calculan sobre ROUND(product_revenue, 2): dos importes
--     iguales en BRL empatan aunque la suma en coma flotante difiera en la última cifra.
--     El redondeo solo se usa para ordenar; las columnas de importe no se redondean.
--   - cumulative_revenue_share_pct: curva de Pareto en orden de importe descendente
--     (al céntimo). Marco RANGE: las categorías empatadas comparten el mismo
--     acumulado; no se desempata por ningún identificador.
-- Técnicas: COUNT(DISTINCT), RANK, SUM() OVER, mediana con ROW_NUMBER.
-- =============================================================================

DROP VIEW IF EXISTS mart_category_performance;
CREATE VIEW mart_category_performance AS
WITH delivered_items AS MATERIALIZED (
    SELECT i.order_id, i.product_id, i.price, i.freight_value, p.category_label
    FROM fact_order_items AS i
    JOIN fact_orders AS o ON o.order_id = i.order_id      -- muchos a uno
    JOIN dim_product AS p ON p.product_id = i.product_id  -- muchos a uno
    WHERE o.order_status = 'delivered'
),
category_totals AS (
    SELECT
        category_label,
        COUNT(*)                   AS items_sold,
        COUNT(DISTINCT order_id)   AS orders,
        COUNT(DISTINCT product_id) AS products,
        SUM(price)                 AS product_revenue,
        SUM(freight_value)         AS freight_revenue,
        SUM(price) + SUM(freight_value) AS gross_sales_value,
        AVG(price)                 AS avg_price
    FROM delivered_items
    GROUP BY category_label
),
ranked_prices AS (
    SELECT
        category_label,
        price,
        ROW_NUMBER() OVER (PARTITION BY category_label ORDER BY price) AS row_number_in_category,
        COUNT(*)     OVER (PARTITION BY category_label)                AS rows_in_category
    FROM delivered_items
),
median_prices AS (
    SELECT category_label, AVG(price) AS median_price
    FROM ranked_prices
    WHERE row_number_in_category IN ((rows_in_category + 1) / 2, (rows_in_category + 2) / 2)
    GROUP BY category_label
)
SELECT
    t.category_label,
    t.items_sold,
    t.orders,
    t.products,
    t.product_revenue,
    t.freight_revenue,
    t.gross_sales_value,
    t.avg_price,
    m.median_price,
    t.product_revenue * 100.0 / SUM(t.product_revenue) OVER () AS product_revenue_share_pct,
    t.items_sold * 100.0 / SUM(t.items_sold) OVER ()           AS items_sold_share_pct,
    -- Los rankings por importe usan el importe al céntimo: dos importes iguales en BRL
    -- empatan aunque la suma en coma flotante difiera en la última cifra
    RANK() OVER (ORDER BY ROUND(t.product_revenue, 2) DESC)    AS revenue_rank,
    RANK() OVER (ORDER BY t.items_sold DESC)                   AS items_rank,
    RANK() OVER (ORDER BY t.orders DESC)                       AS orders_rank,
    -- RANGE: el acumulado incluye a todas las categorías con el mismo importe al céntimo
    SUM(t.product_revenue) OVER (ORDER BY ROUND(t.product_revenue, 2) DESC
                                 RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
        * 100.0 / SUM(t.product_revenue) OVER ()               AS cumulative_revenue_share_pct
FROM category_totals AS t
JOIN median_prices AS m ON m.category_label = t.category_label;
