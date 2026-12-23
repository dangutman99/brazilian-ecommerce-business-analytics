-- =============================================================================
-- 03_marts/10_mart_route_logistics.sql
-- mart_route_logistics: matriz de rutas estado del vendedor → estado del cliente.
--   Granularidad: seller_state × customer_state.
--   Población: pedidos con un único vendedor (la ruta de un pedido con varios
--   vendedores no es única; decisión aprobada). Cada bloque con su n:
--   - Flete: pedidos 'delivered' con un vendedor. Flete por pedido = suma del
--     freight_value de sus artículos; se dan la media y la mediana por ruta.
--   - Puntualidad: G′ ∩ un vendedor (late_rate_pct_g_prime).
--   - Duración: E ∩ un vendedor (mediana de delivery_time_days).
--   Las rutas solo aparecen si tienen algún pedido entregado con un vendedor.
--   Tasas y medianas NULL si la ruta no tiene pedidos en esa población.
--   Conciliación:
--   - La suma de delivered_orders de todas las rutas es 95.203 pedidos entregados con
--     un único vendedor.
--   - La suma de delivered_orders_g_prime es G′ ∩ un vendedor (95.132 pedidos), con
--     6.520 retrasos.
--   - La diferencia de 71 pedidos son las exclusiones de G′: 8 sin fecha de entrega y
--     63 por las reglas de la fecha de entrega (59 de aprobación, 4 de transportista).
--   Todos los pedidos tienen estado del cliente y del vendedor: ninguno queda sin ruta
--   ni se asigna artificialmente a una. Las diferencias entre rutas son asociaciones
--   descriptivas, no efectos causales de la distancia o del cruce de estado.
-- Técnicas: JOIN de dimensiones con la cabecera, agregación condicional, mediana.
-- =============================================================================

DROP VIEW IF EXISTS mart_route_logistics;
CREATE VIEW mart_route_logistics AS
WITH route_orders AS MATERIALIZED (
    SELECT
        s.seller_state,
        o.customer_state,
        o.order_status,
        o.in_population_g_prime,
        o.in_population_e,
        o.is_late_delivery,
        o.delivery_time_days,
        b.freight_revenue
    FROM fact_orders AS o
    JOIN vw_items_by_order AS b ON b.order_id = o.order_id AND b.sellers_count = 1   -- 1:1
    JOIN dim_seller AS s        ON s.seller_id = b.single_seller_id                  -- muchos a uno
    WHERE o.order_status = 'delivered'
),
route_totals AS (
    SELECT
        seller_state,
        customer_state,
        COUNT(*)                                                       AS delivered_orders,
        SUM(freight_revenue)                                           AS freight_revenue,
        AVG(freight_revenue)                                           AS mean_order_freight,
        SUM(is_late_delivery) FILTER (WHERE in_population_g_prime = 1) AS late_orders_g_prime,
        COUNT(*) FILTER (WHERE in_population_g_prime = 1)              AS delivered_orders_g_prime,
        COUNT(*) FILTER (WHERE in_population_e = 1)                    AS orders_e
    FROM route_orders
    GROUP BY seller_state, customer_state
),
ranked_freight AS (
    SELECT seller_state, customer_state, freight_revenue,
           ROW_NUMBER() OVER (PARTITION BY seller_state, customer_state ORDER BY freight_revenue) AS rn,
           COUNT(*)     OVER (PARTITION BY seller_state, customer_state)                         AS n
    FROM route_orders
),
median_freight AS (
    SELECT seller_state, customer_state, AVG(freight_revenue) AS median_order_freight
    FROM ranked_freight
    WHERE rn IN ((n + 1) / 2, (n + 2) / 2)
    GROUP BY seller_state, customer_state
),
ranked_durations AS (
    SELECT seller_state, customer_state, delivery_time_days,
           ROW_NUMBER() OVER (PARTITION BY seller_state, customer_state ORDER BY delivery_time_days) AS rn,
           COUNT(*)     OVER (PARTITION BY seller_state, customer_state)                             AS n
    FROM route_orders
    WHERE in_population_e = 1
),
median_durations AS (
    SELECT seller_state, customer_state, AVG(delivery_time_days) AS median_delivery_days_e
    FROM ranked_durations
    WHERE rn IN ((n + 1) / 2, (n + 2) / 2)
    GROUP BY seller_state, customer_state
)
SELECT
    t.seller_state,
    t.customer_state,
    CASE WHEN t.seller_state = t.customer_state THEN 1 ELSE 0 END AS is_same_state,
    t.delivered_orders,
    t.freight_revenue,
    t.mean_order_freight,
    f.median_order_freight,
    t.late_orders_g_prime,
    t.delivered_orders_g_prime,
    CASE WHEN t.delivered_orders_g_prime > 0
         THEN t.late_orders_g_prime * 100.0 / t.delivered_orders_g_prime END AS late_rate_pct_g_prime,
    t.orders_e,
    d.median_delivery_days_e
FROM route_totals AS t
JOIN median_freight AS f        ON f.seller_state = t.seller_state AND f.customer_state = t.customer_state
LEFT JOIN median_durations AS d ON d.seller_state = t.seller_state AND d.customer_state = t.customer_state;
