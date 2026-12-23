-- =============================================================================
-- 04_analysis/03_product_category.sql
-- Bloque 3. Product & Category Analytics.
-- Población común: artículos de pedidos 'delivered' (110.197). Las categorías salen
-- de dim_product.category_label ('unknown' para los productos sin categoría; las
-- categorías _2 se mantienen separadas). Siempre LEFT JOIN o JOIN muchos a uno,
-- para no perder los productos sin categoría.
-- =============================================================================

-- name: q3_1_category_volume_vs_value
-- Pregunta:     ¿Qué categorías generan volumen y cuáles generan valor?
-- Granularidad: categoría (las 15 de mayor Product Revenue).
-- Población:    artículos de pedidos 'delivered'.
-- Denominador:  cuotas sobre el total de artículos y de Product Revenue.
-- Lectura:      rank_gap = posición por artículos − posición por ingresos. Un valor
--               positivo indica una categoría de mayor valor que volumen.
-- Técnicas:     RANK (en el mart), orden y diferencia de posiciones.
SELECT
    category_label, items_sold, orders, products, product_revenue, avg_price, median_price,
    product_revenue_share_pct, items_sold_share_pct, revenue_rank, items_rank, orders_rank,
    items_rank - revenue_rank AS rank_gap
FROM mart_category_performance
ORDER BY revenue_rank, category_label
LIMIT 15;

-- name: q3_1b_categories_of_interest
-- Pregunta:     ¿Cómo quedan las categorías _2 (separadas, D9) y los productos sin categoría?
-- Granularidad: categoría.
-- Técnicas:     filtro con IN sobre el mart.
SELECT category_label, items_sold, orders, product_revenue, avg_price, revenue_rank
FROM mart_category_performance
WHERE category_label IN ('home_appliances', 'home_appliances_2', 'home_comfort', 'home_comfort_2', 'unknown')
ORDER BY category_label;

-- name: q3_2_category_pareto
-- Pregunta:     ¿Pocas categorías concentran los ingresos?
-- Granularidad: una fila de resumen.
-- Población:    categorías con ventas entregadas.
-- Denominador:  Product Revenue total.
-- Empates:      categories_to_reach_80_pct cuenta todas las categorías con importe al
--               céntimo mayor o igual que el del primer grupo cuyo acumulado (marco
--               RANGE del mart) alcanza el 80 %, igual que q4_2 (hoy no hay empates).
-- Técnicas:     porcentaje acumulado con ventana (en el mart) y agregación condicional.
WITH categories AS MATERIALIZED (
    SELECT revenue_rank, product_revenue, product_revenue_share_pct, cumulative_revenue_share_pct,
           ROUND(product_revenue, 2) AS revenue_rounded_brl
    FROM mart_category_performance
),
reach_80 AS (
    SELECT COUNT(*) AS categories_to_reach_80_pct
    FROM categories
    WHERE revenue_rounded_brl >= (SELECT MAX(revenue_rounded_brl) FROM categories WHERE cumulative_revenue_share_pct >= 80)
)
SELECT
    COUNT(*)                                                                       AS categories_with_sales,
    SUM(CASE WHEN revenue_rank <= 10 THEN product_revenue_share_pct ELSE 0 END)    AS top_10_revenue_share_pct,
    (SELECT categories_to_reach_80_pct FROM reach_80)                              AS categories_to_reach_80_pct,
    (SELECT categories_to_reach_80_pct FROM reach_80) * 100.0 / COUNT(*)           AS categories_to_reach_80_pct_share,
    SUM(product_revenue)                                                           AS product_revenue
FROM categories;

-- name: q3_3_price_bands
-- Pregunta:     ¿Cómo pesa el flete según el precio del artículo?
-- Granularidad: tramo de precio (Fase 4, cerrado por la derecha: (0, 25], ..., > 1.000).
-- Población:    artículos de pedidos 'delivered'; todos tienen price > 0.
-- Denominador:  artículos e ingresos totales; el ratio flete/precio es por artículo.
-- Técnicas:     CASE, mediana con ROW_NUMBER particionado, SUM() OVER ().
WITH delivered_items AS (
    SELECT i.price, i.freight_value, i.freight_value / i.price AS freight_to_price,
           CASE
               WHEN i.price <= 25   THEN 1
               WHEN i.price <= 50   THEN 2
               WHEN i.price <= 100  THEN 3
               WHEN i.price <= 200  THEN 4
               WHEN i.price <= 500  THEN 5
               WHEN i.price <= 1000 THEN 6
               ELSE 7
           END AS band_order
    FROM fact_order_items AS i
    JOIN fact_orders AS o ON o.order_id = i.order_id
    WHERE o.order_status = 'delivered'
),
ranked AS (
    SELECT band_order, price, freight_value, freight_to_price,
           ROW_NUMBER() OVER (PARTITION BY band_order ORDER BY freight_value)    AS rn_freight,
           ROW_NUMBER() OVER (PARTITION BY band_order ORDER BY freight_to_price) AS rn_ratio,
           COUNT(*)     OVER (PARTITION BY band_order)                           AS n
    FROM delivered_items
)
SELECT
    band_order,
    CASE band_order WHEN 1 THEN '0-25' WHEN 2 THEN '25-50' WHEN 3 THEN '50-100' WHEN 4 THEN '100-200'
                    WHEN 5 THEN '200-500' WHEN 6 THEN '500-1,000' ELSE '>1,000' END            AS price_band,
    COUNT(*)                                                                                  AS items_sold,
    SUM(price)                                                                                AS product_revenue,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER ()                                                  AS items_sold_share_pct,
    SUM(price) * 100.0 / SUM(SUM(price)) OVER ()                                              AS product_revenue_share_pct,
    AVG(CASE WHEN rn_freight IN ((n + 1) / 2, (n + 2) / 2) THEN freight_value END)            AS median_freight,
    AVG(CASE WHEN rn_ratio   IN ((n + 1) / 2, (n + 2) / 2) THEN freight_to_price END)         AS median_freight_to_price
FROM ranked
GROUP BY band_order
ORDER BY band_order;

-- name: q3_3b_freight_summary
-- Pregunta:     ¿Cuántos artículos pagan más de flete que de precio?
-- Granularidad: una fila.
-- Población:    artículos de pedidos 'delivered'.
-- Técnicas:     agregación condicional, mediana con ROW_NUMBER.
WITH delivered_items AS (
    SELECT i.freight_value, i.freight_value / i.price AS freight_to_price
    FROM fact_order_items AS i
    JOIN fact_orders AS o ON o.order_id = i.order_id
    WHERE o.order_status = 'delivered'
),
ranked AS (
    SELECT freight_to_price, ROW_NUMBER() OVER (ORDER BY freight_to_price) AS rn, COUNT(*) OVER () AS n
    FROM delivered_items
)
SELECT
    (SELECT COUNT(*) FROM delivered_items)                                         AS items_sold,
    (SELECT AVG(freight_to_price) FROM ranked WHERE rn IN ((n + 1) / 2, (n + 2) / 2)) AS median_freight_to_price,
    (SELECT COUNT(*) FROM delivered_items WHERE freight_to_price > 1)              AS items_freight_above_price,
    (SELECT COUNT(*) * 100.0 / (SELECT COUNT(*) FROM delivered_items)
     FROM delivered_items WHERE freight_to_price > 1)                              AS items_freight_above_price_pct,
    (SELECT COUNT(*) FROM delivered_items WHERE freight_value = 0)                 AS items_free_shipping;

-- name: q3_4_top_products_by_category
-- Pregunta:     ¿Cuáles son los productos estrella de cada categoría?
-- Granularidad: producto (los 3 con más unidades vendidas de cada una de las 10
--               categorías con más Product Revenue).
-- Población:    artículos de pedidos 'delivered'.
-- Desempate:    a igualdad de unidades, más ingresos al céntimo (ROUND(..., 2); los
--               ingresos mostrados no se redondean). product_id solo fija un orden
--               determinista si persistiera un empate exacto; se ha comprobado que no hay
--               ninguno dentro del top 3 ni en el corte del puesto 3 / 4, así que no
--               decide qué productos entran ni en qué posición.
-- Técnicas:     ROW_NUMBER() OVER (PARTITION BY) filtrado en una subconsulta.
WITH product_sales AS (
    SELECT p.category_label, i.product_id,
           COUNT(*) AS units_sold, COUNT(DISTINCT i.order_id) AS orders,
           SUM(i.price) AS product_revenue, AVG(i.price) AS avg_price
    FROM fact_order_items AS i
    JOIN fact_orders AS o ON o.order_id = i.order_id
    JOIN dim_product AS p ON p.product_id = i.product_id
    WHERE o.order_status = 'delivered'
    GROUP BY p.category_label, i.product_id
)
SELECT category_label, category_revenue_rank, product_rank, product_id, units_sold, orders, product_revenue, avg_price,
       units_sold * 100.0 / category_units AS share_of_category_units_pct
FROM (
    SELECT s.*,
           c.revenue_rank AS category_revenue_rank,
           c.items_sold   AS category_units,
           ROW_NUMBER() OVER (PARTITION BY s.category_label
                              ORDER BY s.units_sold DESC, ROUND(s.product_revenue, 2) DESC, s.product_id) AS product_rank
    FROM product_sales AS s
    JOIN mart_category_performance AS c ON c.category_label = s.category_label
) AS ranked_products
WHERE product_rank <= 3 AND category_revenue_rank <= 10
ORDER BY category_revenue_rank, product_rank;
