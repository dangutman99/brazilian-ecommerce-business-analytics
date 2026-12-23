-- =============================================================================
-- 02_core/10_fact_reviews.sql
-- fact_reviews: valoración de un pedido.
--   Granularidad: (review_id, order_id), 99.224 valoraciones.
--   Clave foránea: order_id → fact_orders (R5).
--   D5: el análisis usa una valoración por pedido, la más reciente
--   (is_latest_review = 1, 98.673 pedidos). Toda medida debe filtrarla.
--   Los textos de los comentarios se conservan en SQLite, pero no se exportan.
-- =============================================================================

DROP TABLE IF EXISTS fact_reviews;
CREATE TABLE fact_reviews (
    review_id                 TEXT    NOT NULL,
    order_id                  TEXT    NOT NULL REFERENCES fact_orders (order_id),
    review_score              INTEGER NOT NULL CHECK (review_score BETWEEN 1 AND 5),
    review_comment_title      TEXT,
    review_comment_message    TEXT,
    review_creation_date      TEXT    NOT NULL,
    review_answer_timestamp   TEXT    NOT NULL,
    has_comment               INTEGER NOT NULL CHECK (has_comment IN (0, 1)),
    is_latest_review          INTEGER NOT NULL CHECK (is_latest_review IN (0, 1)),
    is_review_before_purchase INTEGER NOT NULL CHECK (is_review_before_purchase IN (0, 1)),
    PRIMARY KEY (review_id, order_id)
) STRICT;

INSERT INTO fact_reviews
SELECT
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date,
    review_answer_timestamp,
    has_comment,
    is_latest_review,
    is_review_before_purchase
FROM stg_order_reviews;
