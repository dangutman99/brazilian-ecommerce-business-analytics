-- =============================================================================
-- 03_marts/11_mart_satisfaction_by_delivery.sql
-- mart_satisfaction_by_delivery: satisfacción según la entrega y el momento de la
-- valoración.
--   Granularidad: delivery_outcome × review_timing × promise_status_at_answer.
--   Población: pedidos con valoración más reciente (D5, 98.673), de cualquier estado.
--   Definiciones (vw_order_summary):
--   - review_timing: respondida antes o después de la entrega (marcas de tiempo;
--     una igualdad cuenta como "después"), o sin entrega registrada.
--   - promise_status_at_answer: solo para las respondidas antes de la entrega; el
--     plazo había vencido si date(respuesta) > date(fecha estimada). En el resto de
--     filas la etiqueta es 'not_applicable' (es una etiqueta de agrupación, no un
--     valor imputado).
--   Los tres grupos de la validación V12 son filas de este mart:
--   - on_time × answered_after_delivery                       (n = 89.263, media 4,29)
--   - late × answered_after_delivery                          (n = 1.907,  media 3,72)
--   - late × answered_before_delivery × expired_at_answer     (n = 4.430,  media 1,63)
--   Limitaciones: selección retrospectiva (solo se observan pedidos que acabaron
--   entregándose) y uso de información futura (delivery_outcome y la fecha de
--   entrega se conocen después de responder): estos grupos describen, no explican.
-- Técnicas: CASE sobre fechas, agregación condicional, mediana con ventana.
-- =============================================================================

DROP VIEW IF EXISTS mart_satisfaction_by_delivery;
CREATE VIEW mart_satisfaction_by_delivery AS
WITH reviewed_orders AS MATERIALIZED (
    SELECT
        delivery_outcome,
        review_timing,
        COALESCE(promise_status_at_answer, 'not_applicable') AS promise_status_at_answer,
        review_score
    FROM vw_order_summary
    WHERE review_score IS NOT NULL
),
group_totals AS (
    SELECT
        delivery_outcome,
        review_timing,
        promise_status_at_answer,
        COUNT(*)                                    AS reviews,
        AVG(review_score)                           AS mean_score,
        COUNT(*) FILTER (WHERE review_score = 1) * 100.0 / COUNT(*) AS score_1_pct,
        COUNT(*) FILTER (WHERE review_score = 5) * 100.0 / COUNT(*) AS score_5_pct
    FROM reviewed_orders
    GROUP BY delivery_outcome, review_timing, promise_status_at_answer
),
ranked AS (
    SELECT delivery_outcome, review_timing, promise_status_at_answer, review_score,
           ROW_NUMBER() OVER (PARTITION BY delivery_outcome, review_timing, promise_status_at_answer ORDER BY review_score) AS rn,
           COUNT(*)     OVER (PARTITION BY delivery_outcome, review_timing, promise_status_at_answer)                       AS n
    FROM reviewed_orders
),
medians AS (
    SELECT delivery_outcome, review_timing, promise_status_at_answer, AVG(review_score) AS median_score
    FROM ranked
    WHERE rn IN ((n + 1) / 2, (n + 2) / 2)
    GROUP BY delivery_outcome, review_timing, promise_status_at_answer
)
SELECT
    t.delivery_outcome,
    t.review_timing,
    t.promise_status_at_answer,
    t.reviews,
    t.reviews * 100.0 / SUM(t.reviews) OVER () AS reviews_share_pct,
    t.mean_score,
    m.median_score,
    t.score_1_pct,
    t.score_5_pct
FROM group_totals AS t
JOIN medians AS m
    ON  m.delivery_outcome = t.delivery_outcome
    AND m.review_timing = t.review_timing
    AND m.promise_status_at_answer = t.promise_status_at_answer;
