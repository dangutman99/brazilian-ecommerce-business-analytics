-- =============================================================================
-- 02_core/05_dim_product.sql
-- dim_product: producto, con su categoría.
--   Granularidad: product_id (32.951 productos).
--   La categoría se integra aquí (no hay dimensión de categorías aparte): una
--   dimensión propia añadiría una relación más en Power BI sin aportar nada.
--   - LEFT JOIN con la traducción: un INNER JOIN perdería los 610 productos sin
--     categoría.
--   - category_label: categoría en inglés, o 'unknown' si el producto no tiene
--     categoría. Es la misma etiqueta de análisis de la Fase 4. Las columnas
--     originales conservan el NULL.
--   - Las categorías con sufijo _2 se mantienen separadas (D9).
--   - is_manual_translation es NULL en los productos sin categoría (no evaluable).
-- =============================================================================

DROP TABLE IF EXISTS dim_product;
CREATE TABLE dim_product (
    product_id                    TEXT    NOT NULL PRIMARY KEY,
    product_category_name         TEXT,
    product_category_name_english TEXT,
    category_label                TEXT    NOT NULL,
    is_manual_translation         INTEGER CHECK (is_manual_translation IN (0, 1)),
    product_name_length           INTEGER,
    product_description_length    INTEGER,
    product_photos_qty            INTEGER,
    product_weight_g              INTEGER,
    product_length_cm             INTEGER,
    product_height_cm             INTEGER,
    product_width_cm              INTEGER,
    has_invalid_measurements      INTEGER NOT NULL CHECK (has_invalid_measurements IN (0, 1))
) STRICT;

INSERT INTO dim_product
SELECT
    p.product_id,
    p.product_category_name,
    t.product_category_name_english,
    COALESCE(t.product_category_name_english, 'unknown') AS category_label,  -- etiqueta de análisis explícita
    t.is_manual_translation,
    p.product_name_length,
    p.product_description_length,
    p.product_photos_qty,
    p.product_weight_g,
    p.product_length_cm,
    p.product_height_cm,
    p.product_width_cm,
    p.has_invalid_measurements
FROM stg_products AS p
LEFT JOIN stg_product_category_name_translation AS t   -- muchos a uno
    ON t.product_category_name = p.product_category_name;
