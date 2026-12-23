-- =============================================================================
-- 03_marts/03_vw_order_summary.sql
-- vw_order_summary: tabla analítica por pedido (equivalente SQL de la tabla
-- order_table de la Fase 4).
--   Granularidad: order_id (99.441 pedidos). Todos los JOIN son 1:1 o muchos a uno
--   sobre tablas ya agregadas por pedido: no se multiplica ninguna fila (V04).
--   Contenido:
--     - fact_orders completo (estado, fechas, poblaciones, ubicación del cliente);
--     - artículos agregados (vw_items_by_order) y pagos agregados (vw_payments_by_order);
--     - la valoración más reciente del pedido (D5: is_latest_review = 1);
--     - variables derivadas para los bloques de vendedores, rutas y satisfacción.
--   Los importes de esta vista son por pedido. Para totales de ingresos se suman
--   solo sobre pedidos 'delivered'.
--
-- Variables derivadas y tratamiento de nulos:
--   - is_single_seller: 1 si el pedido tiene un solo vendedor, 0 si tiene varios,
--     NULL si no tiene artículos (775 pedidos, ninguno entregado).
--   - shipping_scope: 'same_state' / 'inter_state' solo con un único vendedor; NULL
--     en otro caso (el ámbito de un pedido con varios vendedores no es único).
--   - distance_km: distancia Haversine cliente-vendedor. Solo si el pedido tiene un
--     único vendedor Y las cuatro coordenadas existen; NULL en otro caso (no se
--     imputa). El valor intermedio se recorta a [0, 1] antes de asin(sqrt(...))
--     para evitar errores de precisión numérica.
--   - distance_band: tramos de la Fase 4, cerrados por la derecha; el primero
--     incluye el 0: [0, 50], (50, 200], (200, 500], (500, 1.000], (1.000, 2.000], > 2.000.
--   - is_review_answered_before_delivery: review_answer_timestamp <
--     order_delivered_customer_date (una igualdad cuenta como "después"). NULL si
--     no hay valoración o no hay fecha de entrega.
--   - review_timing: 'answered_before_delivery', 'answered_after_delivery' o
--     'no_delivery_recorded' (valoración sin fecha de entrega). NULL sin valoración.
--   - promise_status_at_answer: solo para valoraciones respondidas antes de la
--     entrega. 'expired_at_answer' si date(respuesta) > date(fecha estimada), por día
--     natural (coherente con D4); 'within_promise_at_answer' en otro caso.
-- Técnicas: LEFT JOIN de tablas agregadas, CASE, funciones matemáticas, CTE.
-- =============================================================================

DROP VIEW IF EXISTS vw_order_summary;
CREATE VIEW vw_order_summary AS
WITH latest_reviews AS (
    SELECT order_id, review_id, review_score, review_creation_date, review_answer_timestamp, has_comment
    FROM fact_reviews
    WHERE is_latest_review = 1          -- una fila por pedido (V02)
),
base AS (
    SELECT
        f.*,
        substr(f.purchase_date_key, 1, 7) AS purchase_month,
        i.items_count,
        i.sellers_count,
        i.product_revenue,
        i.freight_revenue,
        i.gross_sales_value,
        i.single_seller_id,
        s.seller_state AS single_seller_state,
        s.seller_lat   AS single_seller_lat,
        s.seller_lng   AS single_seller_lng,
        p.payments_count,
        p.payment_total,
        p.max_installments,
        p.main_payment_type,
        p.payment_methods,
        r.review_id,
        r.review_score,
        r.review_creation_date,
        r.review_answer_timestamp,
        r.has_comment
    FROM fact_orders AS f
    LEFT JOIN vw_items_by_order AS i    ON i.order_id = f.order_id          -- 1:1
    LEFT JOIN dim_seller AS s           ON s.seller_id = i.single_seller_id  -- muchos a uno
    LEFT JOIN vw_payments_by_order AS p ON p.order_id = f.order_id          -- 1:1
    LEFT JOIN latest_reviews AS r       ON r.order_id = f.order_id          -- 1:1
),
haversine AS (
    SELECT
        base.*,
        CASE
            WHEN sellers_count = 1
             AND customer_lat IS NOT NULL AND customer_lng IS NOT NULL
             AND single_seller_lat IS NOT NULL AND single_seller_lng IS NOT NULL
            THEN MIN(1.0, MAX(0.0,
                     sin((radians(single_seller_lat) - radians(customer_lat)) / 2)
                   * sin((radians(single_seller_lat) - radians(customer_lat)) / 2)
                   + cos(radians(customer_lat)) * cos(radians(single_seller_lat))
                   * sin((radians(single_seller_lng) - radians(customer_lng)) / 2)
                   * sin((radians(single_seller_lng) - radians(customer_lng)) / 2)
                 ))
        END AS haversine_a
    FROM base
),
derived AS (
    SELECT
        haversine.*,
        CASE WHEN sellers_count IS NULL THEN NULL WHEN sellers_count = 1 THEN 1 ELSE 0 END AS is_single_seller,
        CASE
            WHEN sellers_count = 1 AND single_seller_state = customer_state THEN 'same_state'
            WHEN sellers_count = 1 THEN 'inter_state'
        END AS shipping_scope,
        2 * 6371.0 * asin(sqrt(haversine_a)) AS distance_km,
        CASE
            WHEN review_score IS NULL OR order_delivered_customer_date IS NULL THEN NULL
            WHEN review_answer_timestamp < order_delivered_customer_date THEN 1
            ELSE 0
        END AS is_review_answered_before_delivery
    FROM haversine
)
SELECT
    derived.*,
    CASE
        WHEN distance_km IS NULL THEN NULL
        WHEN distance_km <= 50   THEN '0-50 km'
        WHEN distance_km <= 200  THEN '50-200 km'
        WHEN distance_km <= 500  THEN '200-500 km'
        WHEN distance_km <= 1000 THEN '500-1,000 km'
        WHEN distance_km <= 2000 THEN '1,000-2,000 km'
        ELSE '>2,000 km'
    END AS distance_band,
    CASE
        WHEN distance_km IS NULL THEN NULL
        WHEN distance_km <= 50   THEN 1
        WHEN distance_km <= 200  THEN 2
        WHEN distance_km <= 500  THEN 3
        WHEN distance_km <= 1000 THEN 4
        WHEN distance_km <= 2000 THEN 5
        ELSE 6
    END AS distance_band_order,
    CASE
        WHEN review_score IS NULL THEN NULL
        WHEN is_review_answered_before_delivery = 1 THEN 'answered_before_delivery'
        WHEN is_review_answered_before_delivery = 0 THEN 'answered_after_delivery'
        ELSE 'no_delivery_recorded'
    END AS review_timing,
    CASE
        WHEN is_review_answered_before_delivery = 1
         AND date(review_answer_timestamp) > date(order_estimated_delivery_date) THEN 'expired_at_answer'
        WHEN is_review_answered_before_delivery = 1 THEN 'within_promise_at_answer'
    END AS promise_status_at_answer
FROM derived;
