-- =============================================================================
-- 04_analysis/04_seller_geographic.sql
-- Bloque 4. Seller & Geographic Analytics.
-- Ubicación del cliente: la de cada pedido (fact_orders). Una persona con pedidos
-- en dos estados cuenta en ambos, como en la Fase 4.
-- Métricas logísticas y de satisfacción por vendedor, ruta, distancia o ámbito:
-- solo pedidos con un único vendedor (decisión aprobada).
-- =============================================================================

-- name: q4_1_state_summary
-- Pregunta:     ¿Dónde están los clientes, los vendedores y los ingresos?
-- Granularidad: estado (unión de los estados de clientes y de vendedores).
-- Población:    customers = personas distintas con pedidos de cualquier estado en
--               ese estado (la suma, 96.136, supera las 96.096 personas: quien tiene
--               pedidos en dos estados cuenta en ambos); sellers = vendedores
--               registrados; pedidos e ingresos = pedidos 'delivered' por estado del
--               cliente.
-- Denominador:  cuotas sobre la suma de cada columna (mismo criterio que la Fase 4).
-- Nulos:        0 = recuento real en estados sin vendedores o sin pedidos entregados;
--               el AOV es NULL si no hay pedidos entregados (no evaluable).
-- Técnicas:     varias CTEs, UNION para la lista de estados, LEFT JOIN, COUNT(DISTINCT).
WITH states AS (
    SELECT customer_state AS state FROM fact_orders
    UNION
    SELECT seller_state FROM dim_seller
),
customers AS (
    SELECT customer_state AS state, COUNT(DISTINCT customer_unique_id) AS customers
    FROM fact_orders
    GROUP BY customer_state
),
sellers AS (
    SELECT seller_state AS state, COUNT(*) AS sellers
    FROM dim_seller
    GROUP BY seller_state
),
sales AS (
    SELECT o.customer_state AS state,
           COUNT(*)               AS delivered_orders,
           SUM(i.product_revenue) AS product_revenue,
           SUM(i.freight_revenue) AS freight_revenue,
           SUM(i.gross_sales_value) AS gross_sales_value
    FROM fact_orders AS o
    JOIN vw_items_by_order AS i ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY o.customer_state
),
combined AS (
    SELECT
        s.state,
        COALESCE(c.customers, 0)         AS customers,
        COALESCE(v.sellers, 0)           AS sellers,
        COALESCE(x.delivered_orders, 0)  AS delivered_orders,
        COALESCE(x.gross_sales_value, 0) AS gross_sales_value,
        x.product_revenue,
        x.freight_revenue
    FROM states AS s
    LEFT JOIN customers AS c ON c.state = s.state
    LEFT JOIN sellers   AS v ON v.state = s.state
    LEFT JOIN sales     AS x ON x.state = s.state
)
SELECT
    state,
    customers,
    sellers,
    delivered_orders,
    gross_sales_value,
    gross_sales_value / NULLIF(delivered_orders, 0)            AS total_aov,
    product_revenue / NULLIF(delivered_orders, 0)              AS product_aov,
    freight_revenue * 100.0 / NULLIF(gross_sales_value, 0)     AS freight_share_pct,
    customers * 100.0 / SUM(customers) OVER ()                 AS customers_share_pct,
    sellers * 100.0 / SUM(sellers) OVER ()                     AS sellers_share_pct,
    delivered_orders * 100.0 / SUM(delivered_orders) OVER ()   AS delivered_orders_share_pct,
    gross_sales_value * 100.0 / SUM(gross_sales_value) OVER () AS gross_sales_value_share_pct
FROM combined
ORDER BY gross_sales_value DESC;

-- name: q4_1b_state_logistics
-- Pregunta:     ¿Qué estados de destino sufren más retrasos y plazos más largos?
-- Granularidad: estado del cliente (ubicación del pedido).
-- Población:    G′ para la puntualidad (todos los vendedores; la entrega es del pedido
--               al cliente) y G como sensibilidad; E para las duraciones.
-- Denominador:  pedidos de cada población en el estado. small_sample = menos de 150
--               pedidos en G′ (mismo umbral de lectura que la Fase 4).
-- Técnicas:     agregación condicional, mediana con ROW_NUMBER particionado.
WITH state_orders AS (
    SELECT customer_state, in_population_g_prime, in_population_g, in_population_e,
           is_late_delivery, delivery_time_days, estimated_delivery_time_days
    FROM fact_orders
    WHERE in_population_a = 1
),
ranked AS (
    SELECT customer_state, delivery_time_days, estimated_delivery_time_days,
           ROW_NUMBER() OVER (PARTITION BY customer_state ORDER BY delivery_time_days)           AS rn_delivery,
           ROW_NUMBER() OVER (PARTITION BY customer_state ORDER BY estimated_delivery_time_days) AS rn_estimated,
           COUNT(*)     OVER (PARTITION BY customer_state)                                       AS n
    FROM state_orders
    WHERE in_population_e = 1
),
medians AS (
    SELECT customer_state,
           AVG(CASE WHEN rn_delivery  IN ((n + 1) / 2, (n + 2) / 2) THEN delivery_time_days END)           AS median_delivery_days_e,
           AVG(CASE WHEN rn_estimated IN ((n + 1) / 2, (n + 2) / 2) THEN estimated_delivery_time_days END) AS median_estimated_days_e
    FROM ranked
    GROUP BY customer_state
)
SELECT
    s.customer_state,
    SUM(s.is_late_delivery) FILTER (WHERE s.in_population_g_prime = 1)  AS late_orders_g_prime,
    COUNT(*) FILTER (WHERE s.in_population_g_prime = 1)                 AS delivered_orders_g_prime,
    SUM(s.is_late_delivery) FILTER (WHERE s.in_population_g_prime = 1) * 100.0
        / COUNT(*) FILTER (WHERE s.in_population_g_prime = 1)           AS late_rate_pct_g_prime,
    SUM(s.is_late_delivery) FILTER (WHERE s.in_population_g = 1) * 100.0
        / COUNT(*) FILTER (WHERE s.in_population_g = 1)                 AS late_rate_pct_g,
    COUNT(*) FILTER (WHERE s.in_population_e = 1)                       AS orders_e,
    m.median_delivery_days_e,
    m.median_estimated_days_e,
    CASE WHEN COUNT(*) FILTER (WHERE s.in_population_g_prime = 1) < 150 THEN 1 ELSE 0 END AS small_sample
FROM state_orders AS s
JOIN medians AS m ON m.customer_state = s.customer_state
GROUP BY s.customer_state
ORDER BY m.median_delivery_days_e, s.customer_state;

-- name: q4_2_seller_pareto
-- Pregunta:     ¿Dependemos de pocos vendedores?
-- Granularidad: una fila de resumen, calculada sobre filas de vendedor.
-- Población:    los 2.970 vendedores con al menos un artículo de un pedido 'delivered'
--               (mart_seller_performance). Los 125 vendedores registrados sin ventas
--               entregadas se cuentan aparte. El umbral de 50 observaciones de los
--               rankings de rendimiento NO se aplica aquí: la concentración usa a todos
--               los vendedores con ventas.
-- Métrica:      Product Revenue = SUM(price) de los artículos de pedidos entregados (D2);
--               nunca payment_value.
-- Denominador:  Product Revenue total de esos vendedores. El 10 % y el 20 % superiores
--               son ceil(n × 0,10) y ceil(n × 0,20) vendedores, en orden de importe al
--               céntimo. Si un empate cayera en el corte, la cuota no cambia, porque los
--               vendedores empatados aportan el mismo importe.
-- Empates:      sellers_to_reach_80_pct cuenta a todos los vendedores con importe al
--               céntimo mayor o igual que el del primer grupo de empate cuyo acumulado
--               (marco RANGE del mart) alcanza el 80 %; un grupo empatado no se parte.
-- Dependencia:  con los 3.095 vendedores registrados como universo, el 10 % serían 310
--               vendedores y la cuota sería del 68,03 % (frente al 67,11 % con 2.970).
-- Técnicas:     ventanas acumuladas (en el mart), agregación condicional, subconsultas.
WITH sellers AS MATERIALIZED (
    SELECT product_revenue, ROUND(product_revenue, 2) AS revenue_rounded_brl, cumulative_revenue_share_pct
    FROM mart_seller_performance
),
ranked AS (
    SELECT product_revenue, revenue_rounded_brl,
           ROW_NUMBER() OVER (ORDER BY revenue_rounded_brl DESC) AS seller_position,  -- sin desempate por identificador
           COUNT(*) OVER () AS sellers_with_sales
    FROM sellers
),
reach_80 AS (
    SELECT COUNT(*) AS sellers_to_reach_80_pct
    FROM sellers
    WHERE revenue_rounded_brl >= (SELECT MAX(revenue_rounded_brl) FROM sellers WHERE cumulative_revenue_share_pct >= 80)
)
SELECT
    (SELECT COUNT(*) FROM dim_seller)                                                          AS registered_sellers,
    MAX(sellers_with_sales)                                                                    AS sellers_with_delivered_sales,
    (SELECT COUNT(*) FROM dim_seller) - MAX(sellers_with_sales)                                AS sellers_without_delivered_sales,
    (MAX(sellers_with_sales) + 9) / 10                                                         AS top_10pct_sellers,
    SUM(CASE WHEN seller_position <= (sellers_with_sales + 9) / 10 THEN product_revenue ELSE 0 END) * 100.0
        / SUM(product_revenue)                                                                 AS top_10pct_sellers_revenue_share_pct,
    (MAX(sellers_with_sales) * 2 + 9) / 10                                                     AS top_20pct_sellers,
    SUM(CASE WHEN seller_position <= (sellers_with_sales * 2 + 9) / 10 THEN product_revenue ELSE 0 END) * 100.0
        / SUM(product_revenue)                                                                 AS top_20pct_sellers_revenue_share_pct,
    (SELECT sellers_to_reach_80_pct FROM reach_80)                                             AS sellers_to_reach_80_pct,
    (SELECT sellers_to_reach_80_pct FROM reach_80) * 100.0 / MAX(sellers_with_sales)           AS sellers_to_reach_80_pct_share,
    SUM(product_revenue)                                                                       AS product_revenue
FROM ranked;

-- name: q4_3_seller_volume_coverage
-- Pregunta:     ¿Cuántos vendedores tienen volumen suficiente para entrar en los rankings
--               de rendimiento?
-- Granularidad: una fila.
-- Parámetros:   umbral aprobado de 50 observaciones del denominador de cada métrica:
--               - min_orders  = 50 pedidos de G′ con un único vendedor (puntualidad, q4_3b);
--               - min_reviews = 50 valoraciones más recientes de pedidos 'delivered' con un
--                 único vendedor (satisfacción, q4_3c).
-- Técnicas:     CTE de parámetros, agregación condicional.
WITH parameters AS (SELECT 50 AS min_orders, 50 AS min_reviews),
sellers AS MATERIALIZED (
    SELECT single_seller_orders_g_prime, single_seller_reviews FROM mart_seller_performance
)
SELECT
    (SELECT min_orders FROM parameters)                                              AS min_orders,
    (SELECT min_reviews FROM parameters)                                             AS min_reviews,
    COUNT(*)                                                                         AS sellers_with_sales,
    SUM(CASE WHEN single_seller_orders_g_prime >= (SELECT min_orders FROM parameters) THEN 1 ELSE 0 END) AS sellers_meeting_min_orders,
    SUM(single_seller_orders_g_prime)                                                AS single_seller_orders_g_prime,
    SUM(CASE WHEN single_seller_orders_g_prime >= (SELECT min_orders FROM parameters)
             THEN single_seller_orders_g_prime ELSE 0 END) * 100.0
        / SUM(single_seller_orders_g_prime)                                          AS orders_covered_pct,
    SUM(CASE WHEN single_seller_reviews >= (SELECT min_reviews FROM parameters) THEN 1 ELSE 0 END) AS sellers_meeting_min_reviews,
    SUM(single_seller_reviews)                                                       AS single_seller_reviews,
    SUM(CASE WHEN single_seller_reviews >= (SELECT min_reviews FROM parameters)
             THEN single_seller_reviews ELSE 0 END) * 100.0
        / SUM(single_seller_reviews)                                                 AS reviews_covered_pct
FROM sellers;

-- name: q4_3b_worst_punctuality_sellers
-- Pregunta:     ¿Qué vendedores rinden peor en puntualidad?
-- Granularidad: vendedor (los 15 con mayor tasa de retraso).
-- Población:    G′ con un único vendedor. El ranking SOLO representa a los vendedores
--               con 50 o más pedidos en esa población (415), que es exactamente el
--               denominador de late_rate_pct_g_prime. El RANK se calcula entre ellos.
-- Denominador:  single_seller_orders_g_prime, con su intervalo de Wilson al 95 %.
--               Las columnas de contexto llevan su propio n: single_seller_orders_e para
--               la mediana del plazo (E) y single_seller_reviews para la nota media; el
--               umbral no se exige a esas columnas.
-- Empates:      RANK sin desempate por identificador; el orden de presentación usa el
--               volumen como segundo criterio. No hay empate en el puesto 15.
-- Técnicas:     filtro por volumen mínimo sobre el mart, RANK.
WITH parameters AS (SELECT 50 AS min_orders),
eligible AS MATERIALIZED (
    SELECT seller_id, seller_state, single_seller_orders_g_prime, late_orders_g_prime, late_rate_pct_g_prime,
           ci95_low_pct_g_prime, ci95_high_pct_g_prime, single_seller_orders_e, median_delivery_days_e,
           single_seller_reviews, mean_review_score, product_revenue
    FROM mart_seller_performance
    WHERE single_seller_orders_g_prime >= (SELECT min_orders FROM parameters)
)
SELECT
    RANK() OVER (ORDER BY late_rate_pct_g_prime DESC) AS punctuality_rank,
    seller_id, seller_state, single_seller_orders_g_prime, late_orders_g_prime,
    late_rate_pct_g_prime, ci95_low_pct_g_prime, ci95_high_pct_g_prime,
    single_seller_orders_e, median_delivery_days_e, single_seller_reviews, mean_review_score, product_revenue
FROM eligible
ORDER BY late_rate_pct_g_prime DESC, single_seller_orders_g_prime DESC
LIMIT 15;

-- name: q4_3c_lowest_rated_sellers
-- Pregunta:     ¿Qué vendedores tienen peor satisfacción y cómo es su puntualidad?
-- Granularidad: vendedor (los 15 con menor nota media).
-- Población:    valoraciones más recientes (D5) de pedidos 'delivered' con un único
--               vendedor. El ranking SOLO representa a los vendedores con 50 o más
--               valoraciones (411), que es el denominador de mean_review_score.
-- Contexto:     la tasa de retraso se muestra con su propio n (single_seller_orders_g_prime).
-- Empates:      RANK sin desempate por identificador. No hay empate en el puesto 15.
-- Técnicas:     filtro por volumen mínimo, RANK.
WITH parameters AS (SELECT 50 AS min_reviews),
eligible AS MATERIALIZED (
    SELECT seller_id, seller_state, single_seller_reviews, mean_review_score, score_1_pct,
           single_seller_orders_g_prime, late_rate_pct_g_prime, product_revenue
    FROM mart_seller_performance
    WHERE single_seller_reviews >= (SELECT min_reviews FROM parameters)
)
SELECT
    RANK() OVER (ORDER BY mean_review_score) AS satisfaction_rank,
    seller_id, seller_state, single_seller_reviews, mean_review_score, score_1_pct,
    single_seller_orders_g_prime, late_rate_pct_g_prime, product_revenue
FROM eligible
ORDER BY mean_review_score, single_seller_reviews DESC
LIMIT 15;

-- name: q4_4_route_matrix
-- Pregunta:     ¿Qué rutas concentran los pedidos y cuáles son más lentas o caras?
-- Granularidad: ruta estado del vendedor → estado del cliente (las 15 con más pedidos).
-- Población:    pedidos 'delivered' con un único vendedor (flete); G′ (puntualidad)
--               y E (plazos) dentro de esos pedidos.
-- Técnicas:     consulta sobre mart_route_logistics, orden por volumen.
SELECT seller_state, customer_state, is_same_state, delivered_orders, mean_order_freight, median_order_freight,
       late_orders_g_prime, delivered_orders_g_prime, late_rate_pct_g_prime, orders_e, median_delivery_days_e
FROM mart_route_logistics
ORDER BY delivered_orders DESC, seller_state, customer_state
LIMIT 15;

-- name: q4_4b_route_scope_summary
-- Pregunta:     ¿Cómo difieren el flete y la puntualidad entre rutas del mismo estado y entre estados?
-- Granularidad: is_same_state (2 filas), con el pedido como unidad en ambos grupos.
-- Población:    solo pedidos con un único vendedor (los pedidos con varios vendedores
--               se excluyen de los dos grupos por igual). Todos tienen estado del
--               cliente y del vendedor, así que ningún pedido queda sin clasificar.
--               - Flete: pedidos 'delivered' (denominador delivered_orders). Flete por
--                 pedido = suma del freight_value de sus artículos; mean_order_freight es
--                 un ratio de sumas (SUM(flete) / pedidos).
--               - Puntualidad: G′ con un único vendedor (denominador delivered_orders_g_prime),
--                 con la definición aprobada de is_late_delivery (D4).
--               Las tasas se recalculan con recuentos, no con medias de tasas.
-- Conciliación: 96.478 entregados − 1.275 con varios vendedores = 95.203 (flete).
--               95.203 − 71 = 95.132 (puntualidad). Los 71 son 8 pedidos sin fecha de
--               entrega (no están en A) y 63 excluidos por las reglas de G′: 59 por la
--               de aprobación y 4 por la del transportista. Por ámbito, son 10 entre
--               estados y 61 en el mismo estado.
--               Retrasos: 4.961 + 1.559 = 6.520; más 13 de pedidos con varios vendedores
--               dan los 6.533 de G′.
-- Lectura:      asociación descriptiva entre el ámbito del envío, el flete y los retrasos;
--               no demuestra que cruzar de estado sea la causa.
-- Técnicas:     ratio de sumas sobre el mart.
SELECT
    is_same_state,
    COUNT(*)                                                   AS routes,
    SUM(delivered_orders)                                      AS delivered_orders,
    SUM(freight_revenue) / SUM(delivered_orders)               AS mean_order_freight,
    SUM(late_orders_g_prime)                                   AS late_orders_g_prime,
    SUM(delivered_orders_g_prime)                              AS delivered_orders_g_prime,
    SUM(late_orders_g_prime) * 100.0 / SUM(delivered_orders_g_prime) AS late_rate_pct_g_prime
FROM mart_route_logistics
GROUP BY is_same_state
ORDER BY is_same_state;

-- name: q4_5_distance_bands
-- Pregunta:     ¿Cómo varían la puntualidad y el plazo según la distancia cliente-vendedor?
-- Granularidad: tramo de distancia (Haversine en vw_order_summary, con las coordenadas
--               medianas por código postal de la Fase 3 y recorte a [0, 1]).
-- Población:    pedidos de G′ con un único vendedor (95.132). La distancia solo existe
--               con las cuatro coordenadas; los 471 pedidos sin ellas (259 sin
--               coordenadas del cliente, 213 sin las del vendedor, 1 sin ambas) van en
--               la fila 'no_distance_available', fuera de los tramos y sin distancia imputada.
-- Tramos:       [0, 50], (50, 200], (200, 500], (500, 1.000], (1.000, 2.000], > 2.000 km.
--               Son excluyentes (CASE en orden) y cubren cualquier distancia ≥ 0.
-- Denominador:  delivered_orders_g_prime de cada tramo, con la misma definición de
--               retraso (D4); G como sensibilidad; E para la mediana del plazo.
-- Lectura:      asociación descriptiva; la distancia no se presenta como causa de los retrasos.
-- Técnicas:     funciones matemáticas (en la vista), CASE, mediana particionada.
WITH single_seller_orders AS MATERIALIZED (
    -- 'no_distance_available' es una etiqueta de agrupación: no se imputa ninguna distancia
    SELECT COALESCE(distance_band, 'no_distance_available') AS distance_band,
           COALESCE(distance_band_order, 99)                AS distance_band_order,
           in_population_g, in_population_e, is_late_delivery, delivery_time_days
    FROM vw_order_summary
    WHERE in_population_g_prime = 1 AND is_single_seller = 1
),
ranked AS (
    SELECT distance_band_order, delivery_time_days,
           ROW_NUMBER() OVER (PARTITION BY distance_band_order ORDER BY delivery_time_days) AS rn,
           COUNT(*)     OVER (PARTITION BY distance_band_order)                             AS n
    FROM single_seller_orders
    WHERE in_population_e = 1
),
medians AS (
    SELECT distance_band_order, AVG(delivery_time_days) AS median_delivery_days_e
    FROM ranked
    WHERE rn IN ((n + 1) / 2, (n + 2) / 2)
    GROUP BY distance_band_order
),
totals AS (
    SELECT
        distance_band_order,
        distance_band,
        SUM(is_late_delivery)                                       AS late_orders_g_prime,
        COUNT(*)                                                    AS delivered_orders_g_prime,
        SUM(is_late_delivery) * 100.0 / COUNT(*)                    AS late_rate_pct_g_prime,
        SUM(is_late_delivery) FILTER (WHERE in_population_g = 1) * 100.0
            / COUNT(*) FILTER (WHERE in_population_g = 1)           AS late_rate_pct_g,
        COUNT(*) FILTER (WHERE in_population_e = 1)                 AS orders_e
    FROM single_seller_orders
    GROUP BY distance_band_order, distance_band
)
SELECT t.*, m.median_delivery_days_e
FROM totals AS t
LEFT JOIN medians AS m ON m.distance_band_order = t.distance_band_order
ORDER BY t.distance_band_order;

-- name: q4_6a_interstate_items
-- Pregunta:     ¿Qué parte de los artículos se envía a otro estado? (granularidad: ARTÍCULO)
-- Granularidad: una fila (V15).
-- Población:    artículos de pedidos 'delivered' (110.197). JOIN muchos a uno con
--               fact_orders (estado del cliente del pedido) y dim_seller.
-- Esperado:     70.331 / 110.197 = 63,82 %. No se mezcla con la cifra por envío.
-- Técnicas:     agregación condicional sobre JOINs muchos a uno.
SELECT
    SUM(CASE WHEN s.seller_state <> o.customer_state THEN 1 ELSE 0 END)           AS inter_state_items,
    COUNT(*)                                                                      AS delivered_items,
    SUM(CASE WHEN s.seller_state <> o.customer_state THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS inter_state_items_pct
FROM fact_order_items AS i
JOIN fact_orders AS o ON o.order_id = i.order_id
JOIN dim_seller AS s  ON s.seller_id = i.seller_id
WHERE o.order_status = 'delivered';

-- name: q4_6b_interstate_shipments
-- Pregunta:     ¿Y qué parte de los envíos? (granularidad: ENVÍO = pedido × vendedor)
-- Granularidad: una fila. Cifra distinta de la anterior, con su propia etiqueta.
-- Población:    pares (order_id, seller_id) distintos de pedidos 'delivered' (97.819).
-- Esperado:     62.633 / 97.819 = 64,03 %.
-- Técnicas:     SELECT DISTINCT en una CTE para cambiar de granularidad.
WITH shipments AS (
    SELECT DISTINCT i.order_id, i.seller_id, o.customer_state, s.seller_state
    FROM fact_order_items AS i
    JOIN fact_orders AS o ON o.order_id = i.order_id
    JOIN dim_seller AS s  ON s.seller_id = i.seller_id
    WHERE o.order_status = 'delivered'
)
SELECT
    SUM(CASE WHEN seller_state <> customer_state THEN 1 ELSE 0 END)                AS inter_state_shipments,
    COUNT(*)                                                                      AS shipments,
    SUM(CASE WHEN seller_state <> customer_state THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS inter_state_shipments_pct
FROM shipments;

-- name: q4_6c_scope_logistics
-- Pregunta:     ¿Se entregan peor los envíos entre estados?
-- Granularidad: shipping_scope ('same_state' / 'inter_state').
-- Población:    G′ con un único vendedor (95.132) para la puntualidad; E con un
--               único vendedor para el plazo.
-- Técnicas:     agregación condicional, mediana con ROW_NUMBER particionado.
WITH single_seller_orders AS (
    SELECT o.order_id, o.in_population_g_prime, o.in_population_e, o.is_late_delivery, o.delivery_time_days,
           CASE WHEN s.seller_state = o.customer_state THEN 'same_state' ELSE 'inter_state' END AS shipping_scope
    FROM fact_orders AS o
    JOIN vw_items_by_order AS b ON b.order_id = o.order_id AND b.sellers_count = 1
    JOIN dim_seller AS s        ON s.seller_id = b.single_seller_id
    WHERE o.in_population_g_prime = 1
),
ranked AS (
    SELECT shipping_scope, delivery_time_days,
           ROW_NUMBER() OVER (PARTITION BY shipping_scope ORDER BY delivery_time_days) AS rn,
           COUNT(*)     OVER (PARTITION BY shipping_scope)                             AS n
    FROM single_seller_orders
    WHERE in_population_e = 1
)
SELECT
    o.shipping_scope,
    SUM(o.is_late_delivery)                       AS late_orders_g_prime,
    COUNT(*)                                      AS delivered_orders_g_prime,
    SUM(o.is_late_delivery) * 100.0 / COUNT(*)    AS late_rate_pct_g_prime,
    COUNT(*) FILTER (WHERE o.in_population_e = 1) AS orders_e,
    (SELECT AVG(r.delivery_time_days) FROM ranked AS r
     WHERE r.shipping_scope = o.shipping_scope AND r.rn IN ((r.n + 1) / 2, (r.n + 2) / 2)) AS median_delivery_days_e
FROM single_seller_orders AS o
GROUP BY o.shipping_scope
ORDER BY o.shipping_scope;
