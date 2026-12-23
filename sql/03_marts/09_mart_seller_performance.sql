-- =============================================================================
-- 03_marts/09_mart_seller_performance.sql
-- mart_seller_performance: ventas, puntualidad y satisfacción por vendedor.
--   Granularidad: seller_id, vendedores con al menos un artículo de un pedido
--   'delivered'. Los vendedores sin ventas entregadas no aparecen (se cuentan en
--   q4_2_seller_pareto).
--
--   Dos poblaciones distintas, cada una con su n:
--   1. Ventas (todos los artículos entregados del vendedor, también en pedidos con
--      varios vendedores): un artículo pertenece a un único vendedor, así que los
--      ingresos se atribuyen sin ambigüedad. orders = pedidos distintos con
--      artículos del vendedor.
--   2. Logística y satisfacción: SOLO pedidos con un único vendedor (decisión
--      aprobada). Las fechas y la valoración de un pedido con varios vendedores no
--      se pueden atribuir a uno concreto.
--      - Puntualidad: G′ ∩ un vendedor, con intervalo de Wilson al 95 %.
--      - Duración: E ∩ un vendedor, mediana con ventana.
--      - Satisfacción: valoración más reciente (D5) de los pedidos 'delivered' con
--        un único vendedor.
--      Las tasas y medias son NULL si el vendedor no tiene pedidos en la población
--      correspondiente (no evaluable); sus recuentos valen 0.
--   No se aplica ningún volumen mínimo en el mart: incluye a los 2.970 vendedores con
--   ventas entregadas. El umbral aprobado (50 observaciones del denominador de la
--   métrica ordenada) solo lo aplican los rankings de rendimiento q4_3b y q4_3c.
--
--   Rankings y Pareto por importe (decisión aprobada):
--   - revenue_rank = RANK() sobre ROUND(product_revenue, 2): los vendedores con el mismo
--     importe al céntimo comparten posición (169 grupos de empate, 461 vendedores).
--   - cumulative_revenue_share_pct: marco RANGE sobre el mismo importe al céntimo, así
--     que los vendedores empatados comparten el mismo acumulado. No se desempata por
--     seller_id ni por ningún otro identificador.
--   - El redondeo solo se usa para ordenar: product_revenue, freight_revenue y
--     gross_sales_value conservan su valor original.
-- Técnicas: CTEs, agregación condicional, RANK, SUM() OVER (Pareto), sqrt.
-- =============================================================================

DROP VIEW IF EXISTS mart_seller_performance;
CREATE VIEW mart_seller_performance AS
WITH seller_sales AS (
    SELECT
        i.seller_id,
        COUNT(*)                   AS items_sold,
        COUNT(DISTINCT i.order_id) AS orders,
        SUM(i.price)               AS product_revenue,
        SUM(i.freight_value)       AS freight_revenue,
        SUM(i.price) + SUM(i.freight_value) AS gross_sales_value
    FROM fact_order_items AS i
    JOIN fact_orders AS o ON o.order_id = i.order_id   -- muchos a uno
    WHERE o.order_status = 'delivered'
    GROUP BY i.seller_id
),
single_seller_orders AS MATERIALIZED (
    SELECT
        b.single_seller_id AS seller_id,
        o.order_status,
        o.in_population_g_prime,
        o.in_population_e,
        o.is_late_delivery,
        o.delivery_time_days,
        r.review_score
    FROM fact_orders AS o
    JOIN vw_items_by_order AS b ON b.order_id = o.order_id AND b.sellers_count = 1    -- 1:1
    LEFT JOIN fact_reviews AS r ON r.order_id = o.order_id AND r.is_latest_review = 1 -- 1:1 (D5)
),
seller_operations AS (
    SELECT
        seller_id,
        COUNT(*) FILTER (WHERE in_population_g_prime = 1)             AS single_seller_orders_g_prime,
        SUM(is_late_delivery) FILTER (WHERE in_population_g_prime = 1) AS late_orders_g_prime,
        COUNT(*) FILTER (WHERE in_population_e = 1)                   AS single_seller_orders_e,
        COUNT(review_score) FILTER (WHERE order_status = 'delivered') AS single_seller_reviews,
        AVG(review_score)   FILTER (WHERE order_status = 'delivered') AS mean_review_score,
        COUNT(*) FILTER (WHERE order_status = 'delivered' AND review_score = 1) AS score_1_reviews
    FROM single_seller_orders
    GROUP BY seller_id
),
ranked_durations AS (
    SELECT
        seller_id,
        delivery_time_days,
        ROW_NUMBER() OVER (PARTITION BY seller_id ORDER BY delivery_time_days) AS row_number_in_seller,
        COUNT(*)     OVER (PARTITION BY seller_id)                             AS rows_in_seller
    FROM single_seller_orders
    WHERE in_population_e = 1
),
median_durations AS (
    SELECT seller_id, AVG(delivery_time_days) AS median_delivery_days_e
    FROM ranked_durations
    WHERE row_number_in_seller IN ((rows_in_seller + 1) / 2, (rows_in_seller + 2) / 2)
    GROUP BY seller_id
),
combined AS (
    SELECT
        s.seller_id,
        d.seller_state,
        d.seller_city,
        s.items_sold,
        s.orders,
        s.product_revenue,
        s.freight_revenue,
        s.gross_sales_value,
        -- Recuentos reales: 0 si el vendedor solo vende en pedidos con varios vendedores
        COALESCE(op.single_seller_orders_g_prime, 0) AS single_seller_orders_g_prime,
        COALESCE(op.late_orders_g_prime, 0)          AS late_orders_g_prime,
        COALESCE(op.single_seller_orders_e, 0)       AS single_seller_orders_e,
        COALESCE(op.single_seller_reviews, 0)        AS single_seller_reviews,
        COALESCE(op.score_1_reviews, 0)              AS score_1_reviews,
        op.mean_review_score,
        md.median_delivery_days_e,
        CASE WHEN op.single_seller_orders_g_prime > 0
             THEN op.late_orders_g_prime * 1.0 / op.single_seller_orders_g_prime END AS late_rate
    FROM seller_sales AS s
    JOIN dim_seller AS d              ON d.seller_id = s.seller_id   -- muchos a uno
    LEFT JOIN seller_operations AS op ON op.seller_id = s.seller_id  -- 1:1
    LEFT JOIN median_durations AS md  ON md.seller_id = s.seller_id  -- 1:1
),
wilson AS (
    SELECT
        combined.*,
        CASE WHEN single_seller_orders_g_prime > 0 THEN
            (late_rate + 1.96 * 1.96 / (2.0 * single_seller_orders_g_prime)) / (1 + 1.96 * 1.96 / single_seller_orders_g_prime)
        END AS wilson_centre,
        CASE WHEN single_seller_orders_g_prime > 0 THEN
            1.96 * sqrt(late_rate * (1 - late_rate) / single_seller_orders_g_prime
                        + 1.96 * 1.96 / (4.0 * single_seller_orders_g_prime * single_seller_orders_g_prime))
                 / (1 + 1.96 * 1.96 / single_seller_orders_g_prime)
        END AS wilson_half_width
    FROM combined
)
SELECT
    seller_id,
    seller_state,
    seller_city,
    items_sold,
    orders,
    product_revenue,
    freight_revenue,
    gross_sales_value,
    product_revenue * 100.0 / SUM(product_revenue) OVER () AS product_revenue_share_pct,
    -- Ranking por importe al céntimo: hay vendedores con el mismo Product Revenue exacto
    -- en BRL cuya suma en coma flotante difiere en ~1e-13; deben empatar
    RANK() OVER (ORDER BY ROUND(product_revenue, 2) DESC)  AS revenue_rank,
    -- RANGE: el acumulado incluye a todos los vendedores con el mismo importe al céntimo
    SUM(product_revenue) OVER (ORDER BY ROUND(product_revenue, 2) DESC
                               RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
        * 100.0 / SUM(product_revenue) OVER ()             AS cumulative_revenue_share_pct,
    single_seller_orders_g_prime,
    late_orders_g_prime,
    late_rate * 100                                        AS late_rate_pct_g_prime,
    (wilson_centre - wilson_half_width) * 100              AS ci95_low_pct_g_prime,
    (wilson_centre + wilson_half_width) * 100              AS ci95_high_pct_g_prime,
    single_seller_orders_e,
    median_delivery_days_e,
    single_seller_reviews,
    mean_review_score,
    CASE WHEN single_seller_reviews > 0 THEN score_1_reviews * 100.0 / single_seller_reviews END AS score_1_pct
FROM wilson;
