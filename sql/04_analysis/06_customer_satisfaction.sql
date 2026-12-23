-- =============================================================================
-- 04_analysis/06_customer_satisfaction.sql
-- Bloque 6. Customer Satisfaction.
-- Población común: la valoración más reciente de cada pedido (D5, 98.673 pedidos).
-- Limitaciones (Fase 4): selección retrospectiva (solo se observan pedidos que
-- acabaron entregándose) y uso de información futura (delivery_outcome y la fecha
-- de entrega se conocen después de valorar). Los grupos describen, no explican.
-- =============================================================================

-- name: q6_1_score_distribution
-- Pregunta:     ¿Cómo valoran los clientes?
-- Granularidad: review_score (1 a 5).
-- Población:    pedidos con valoración más reciente, de cualquier estado.
-- Técnicas:     cuota y acumulado con ventanas.
SELECT
    review_score,
    COUNT(*)                                                                AS reviews,
    COUNT(*) * 100.0 / SUM(COUNT(*)) OVER ()                                AS share_pct,
    SUM(COUNT(*)) OVER (ORDER BY review_score) * 100.0 / SUM(COUNT(*)) OVER () AS cumulative_pct
FROM fact_reviews
WHERE is_latest_review = 1
GROUP BY review_score
ORDER BY review_score;

-- name: q6_1b_score_summary
-- Pregunta:     ¿Cuál es la nota media y qué peso tienen los extremos?
-- Granularidad: una fila.
-- Población:    la de q6_1.
-- Técnicas:     agregación condicional, mediana con ROW_NUMBER.
WITH ranked AS (
    SELECT review_score, ROW_NUMBER() OVER (ORDER BY review_score) AS rn, COUNT(*) OVER () AS n
    FROM fact_reviews
    WHERE is_latest_review = 1
)
SELECT
    COUNT(*)                                                         AS reviews,
    AVG(review_score)                                                AS mean_score,
    AVG(CASE WHEN rn IN ((n + 1) / 2, (n + 2) / 2) THEN review_score END) AS median_score,
    SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_1_pct,
    SUM(CASE WHEN review_score = 5 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_5_pct
FROM ranked;

-- name: q6_2_satisfaction_by_delivery
-- Pregunta:     ¿Importa el resultado de la entrega y el momento de la valoración?
-- Granularidad: delivery_outcome × review_timing × promise_status_at_answer.
-- Población:    pedidos con valoración (mart_satisfaction_by_delivery).
-- Técnicas:     consulta sobre el mart (CASE sobre fechas en vw_order_summary).
SELECT delivery_outcome, review_timing, promise_status_at_answer, reviews, reviews_share_pct,
       mean_score, median_score, score_1_pct, score_5_pct
FROM mart_satisfaction_by_delivery
ORDER BY mean_score DESC;

-- name: q6_3_score_by_delay_band
-- Pregunta:     ¿Cuánto penaliza el retraso cuando el cliente valora después de recibir el pedido?
-- Granularidad: tramo de retraso respecto a la fecha prometida (tramos de la Fase 4,
--               cerrados por la derecha, en días naturales).
-- Población:    pedidos de E con valoración respondida después de la entrega.
-- Denominador:  valoraciones del tramo.
-- Técnicas:     CASE con tramos, agregación condicional, mediana particionada.
WITH answered_after AS (
    SELECT review_score,
           CASE
               WHEN delivery_delay_days <= -15 THEN 1
               WHEN delivery_delay_days <= -8  THEN 2
               WHEN delivery_delay_days <= -1  THEN 3
               WHEN delivery_delay_days <= 0   THEN 4
               WHEN delivery_delay_days <= 3   THEN 5
               WHEN delivery_delay_days <= 7   THEN 6
               WHEN delivery_delay_days <= 14  THEN 7
               ELSE 8
           END AS band_order
    FROM vw_order_summary
    WHERE in_population_e = 1 AND is_review_answered_before_delivery = 0
),
ranked AS (
    SELECT band_order, review_score,
           ROW_NUMBER() OVER (PARTITION BY band_order ORDER BY review_score) AS rn,
           COUNT(*)     OVER (PARTITION BY band_order)                       AS n
    FROM answered_after
)
SELECT
    band_order,
    CASE band_order
        WHEN 1 THEN '15+ days early'  WHEN 2 THEN '8-14 days early' WHEN 3 THEN '1-7 days early'
        WHEN 4 THEN 'on estimated day' WHEN 5 THEN '1-3 days late'  WHEN 6 THEN '4-7 days late'
        WHEN 7 THEN '8-14 days late'  ELSE 'more than 14 days late'
    END                                                              AS delay_band,
    COUNT(*)                                                         AS reviews,
    AVG(review_score)                                                AS mean_score,
    AVG(CASE WHEN rn IN ((n + 1) / 2, (n + 2) / 2) THEN review_score END) AS median_score,
    SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_1_pct,
    SUM(CASE WHEN review_score = 5 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_5_pct
FROM ranked
GROUP BY band_order
ORDER BY band_order;

-- name: q6_4_score_by_promise_status
-- Pregunta:     ¿Cómo valoran quienes responden antes de recibir el pedido?
-- Granularidad: promise_status_at_answer × delivery_outcome.
-- Población:    pedidos con valoración respondida antes de la entrega (de cualquier
--               estado con fecha de entrega).
-- Definición:   plazo vencido = date(respuesta) > date(fecha estimada), por día natural.
-- Técnicas:     comparación de fechas de calendario, agregación condicional.
SELECT
    promise_status_at_answer,
    delivery_outcome,
    COUNT(*)                                                         AS reviews,
    AVG(review_score)                                                AS mean_score,
    SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_1_pct,
    SUM(CASE WHEN review_score = 5 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_5_pct
FROM vw_order_summary
WHERE is_review_answered_before_delivery = 1
GROUP BY promise_status_at_answer, delivery_outcome
ORDER BY promise_status_at_answer, delivery_outcome;

-- name: q6_5_score_by_order_composition
-- Pregunta:     ¿Por qué se valoran peor los pedidos complejos?
-- Granularidad: composición del pedido (varios vendedores / un vendedor con 2 o más
--               artículos / un vendedor con 1 artículo).
-- Población:    pedidos 'delivered' con valoración.
-- Control:      la tasa de retraso de cada grupo (A, todos tienen fecha de entrega
--               salvo 8 pedidos 'delivered' sin fecha, que no cuentan en la tasa).
-- Técnicas:     CASE, agregación condicional, AVG sobre un indicador que admite NULL.
SELECT
    CASE
        WHEN sellers_count > 1  THEN 'multiple_sellers'
        WHEN items_count >= 2   THEN 'single_seller_2_or_more_items'
        ELSE 'single_seller_1_item'
    END                                                              AS order_composition,
    COUNT(*)                                                         AS reviews,
    AVG(review_score)                                                AS mean_score,
    SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_1_pct,
    AVG(is_late_delivery) * 100                                      AS late_rate_pct,   -- AVG ignora los NULL
    COUNT(is_late_delivery)                                          AS orders_with_late_flag
FROM vw_order_summary
WHERE order_status = 'delivered' AND review_score IS NOT NULL
GROUP BY order_composition
ORDER BY mean_score DESC;

-- name: q6_5b_sellers_group_on_time
-- Pregunta:     ¿Persiste la diferencia entre uno y varios vendedores sin retrasos?
-- Granularidad: sellers_group.
-- Población:    pedidos 'delivered' puntuales (on_time) con valoración respondida
--               después de la entrega: se controla el efecto del retraso.
-- Técnicas:     CASE, filtro de control.
SELECT
    CASE WHEN sellers_count > 1 THEN 'multiple_sellers' ELSE 'single_seller' END AS sellers_group,
    COUNT(*)                                                         AS reviews,
    AVG(review_score)                                                AS mean_score,
    SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS score_1_pct
FROM vw_order_summary
WHERE order_status = 'delivered' AND delivery_outcome = 'on_time'
  AND review_timing = 'answered_after_delivery'
GROUP BY sellers_group
ORDER BY sellers_group;

-- name: q6_6_monthly_satisfaction_vs_punctuality
-- Pregunta:     ¿La satisfacción sigue a la logística mes a mes?
-- Granularidad: mes de compra del periodo de tendencias.
-- Población:    valoraciones de los pedidos del mes (D5) y G′ del mes.
-- Lectura:      asociación temporal, no causalidad.
-- Técnicas:     JOIN de dos agregados mensuales (en mart_monthly_kpis), LAG.
SELECT
    year_month,
    reviews,
    mean_review_score,
    late_rate_pct_g_prime,
    mean_review_score - LAG(mean_review_score) OVER (ORDER BY year_month)         AS mean_score_change,
    late_rate_pct_g_prime - LAG(late_rate_pct_g_prime) OVER (ORDER BY year_month) AS late_rate_change_pp
FROM mart_monthly_kpis
ORDER BY year_month;
