-- =============================================================================
-- 01_staging/01_create_staging.sql
-- Capa de staging: copia 1:1 de los nueve CSV procesados (data/processed/).
--
-- - Sin lógica de negocio: mismas columnas y mismos nombres que los CSV.
-- - Tablas STRICT: SQLite rechaza cualquier valor que no sea del tipo declarado.
-- - Fechas como texto ISO 'YYYY-MM-DD HH:MM:SS' (CHECK de formato). Con este formato,
--   la comparación de texto equivale a la comparación cronológica, en la que se
--   basan las reglas de G′.
-- - Booleanos como INTEGER 0 / 1. Solo is_late_delivery admite NULL (no evaluable).
-- - Códigos postales como texto de 5 dígitos (se conservan los ceros iniciales).
-- - Las claves primarias reproducen la granularidad validada en la Fase 2.
-- La carga la hace src/sql_database.load_staging desde load_processed_datasets.
-- =============================================================================

DROP TABLE IF EXISTS stg_orders;
CREATE TABLE stg_orders (
    order_id                      TEXT    NOT NULL PRIMARY KEY,
    customer_id                   TEXT    NOT NULL,
    order_status                  TEXT    NOT NULL,
    order_purchase_timestamp      TEXT    NOT NULL CHECK (length(order_purchase_timestamp) = 19 AND order_purchase_timestamp GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]'),
    order_approved_at             TEXT             CHECK (order_approved_at IS NULL OR (length(order_approved_at) = 19 AND order_approved_at GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]')),
    order_delivered_carrier_date  TEXT             CHECK (order_delivered_carrier_date IS NULL OR (length(order_delivered_carrier_date) = 19 AND order_delivered_carrier_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]')),
    order_delivered_customer_date TEXT             CHECK (order_delivered_customer_date IS NULL OR (length(order_delivered_customer_date) = 19 AND order_delivered_customer_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]')),
    order_estimated_delivery_date TEXT    NOT NULL CHECK (length(order_estimated_delivery_date) = 19 AND order_estimated_delivery_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]'),
    delivery_time_days            INTEGER,
    estimated_delivery_time_days  INTEGER NOT NULL,
    delivery_delay_days           INTEGER,
    is_late_delivery              INTEGER          CHECK (is_late_delivery IN (0, 1)),
    delivery_outcome              TEXT    NOT NULL,
    has_inconsistent_dates        INTEGER NOT NULL CHECK (has_inconsistent_dates IN (0, 1)),
    has_minor_date_inconsistency  INTEGER NOT NULL CHECK (has_minor_date_inconsistency IN (0, 1)),
    has_major_date_inconsistency  INTEGER NOT NULL CHECK (has_major_date_inconsistency IN (0, 1)),
    has_status_inconsistency      INTEGER NOT NULL CHECK (has_status_inconsistency IN (0, 1)),
    is_long_delivery              INTEGER NOT NULL CHECK (is_long_delivery IN (0, 1)),
    is_logistically_valid         INTEGER NOT NULL CHECK (is_logistically_valid IN (0, 1)),
    is_in_trend_period            INTEGER NOT NULL CHECK (is_in_trend_period IN (0, 1))
) STRICT;

DROP TABLE IF EXISTS stg_order_items;
CREATE TABLE stg_order_items (
    order_id                  TEXT    NOT NULL,
    order_item_id             INTEGER NOT NULL,
    product_id                TEXT    NOT NULL,
    seller_id                 TEXT    NOT NULL,
    shipping_limit_date       TEXT    NOT NULL CHECK (length(shipping_limit_date) = 19 AND shipping_limit_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]'),
    price                     REAL    NOT NULL,
    freight_value             REAL    NOT NULL,
    is_shipping_limit_outlier INTEGER NOT NULL CHECK (is_shipping_limit_outlier IN (0, 1)),
    PRIMARY KEY (order_id, order_item_id)
) STRICT;

DROP TABLE IF EXISTS stg_order_payments;
CREATE TABLE stg_order_payments (
    order_id                 TEXT    NOT NULL,
    payment_sequential       INTEGER NOT NULL,
    payment_type             TEXT    NOT NULL,
    payment_installments     INTEGER NOT NULL,
    payment_value            REAL    NOT NULL,
    has_invalid_installments INTEGER NOT NULL CHECK (has_invalid_installments IN (0, 1)),
    PRIMARY KEY (order_id, payment_sequential)
) STRICT;

DROP TABLE IF EXISTS stg_order_reviews;
CREATE TABLE stg_order_reviews (
    review_id                 TEXT    NOT NULL,
    order_id                  TEXT    NOT NULL,
    review_score              INTEGER NOT NULL,
    review_comment_title      TEXT,
    review_comment_message    TEXT,
    review_creation_date      TEXT    NOT NULL CHECK (length(review_creation_date) = 19 AND review_creation_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]'),
    review_answer_timestamp   TEXT    NOT NULL CHECK (length(review_answer_timestamp) = 19 AND review_answer_timestamp GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] [0-9][0-9]:[0-9][0-9]:[0-9][0-9]'),
    has_comment               INTEGER NOT NULL CHECK (has_comment IN (0, 1)),
    is_latest_review          INTEGER NOT NULL CHECK (is_latest_review IN (0, 1)),
    is_review_before_purchase INTEGER NOT NULL CHECK (is_review_before_purchase IN (0, 1)),
    PRIMARY KEY (review_id, order_id)
) STRICT;

DROP TABLE IF EXISTS stg_customers;
CREATE TABLE stg_customers (
    customer_id              TEXT    NOT NULL PRIMARY KEY,
    customer_unique_id       TEXT    NOT NULL,
    customer_zip_code_prefix TEXT    NOT NULL CHECK (customer_zip_code_prefix GLOB '[0-9][0-9][0-9][0-9][0-9]'),
    customer_city            TEXT,
    customer_state           TEXT    NOT NULL,
    was_city_set_unknown     INTEGER NOT NULL CHECK (was_city_set_unknown IN (0, 1)),
    was_city_corrected       INTEGER NOT NULL CHECK (was_city_corrected IN (0, 1))
) STRICT;

DROP TABLE IF EXISTS stg_sellers;
CREATE TABLE stg_sellers (
    seller_id              TEXT    NOT NULL PRIMARY KEY,
    seller_zip_code_prefix TEXT    NOT NULL CHECK (seller_zip_code_prefix GLOB '[0-9][0-9][0-9][0-9][0-9]'),
    seller_city            TEXT,
    seller_state           TEXT    NOT NULL,
    was_city_set_unknown   INTEGER NOT NULL CHECK (was_city_set_unknown IN (0, 1)),
    was_city_corrected     INTEGER NOT NULL CHECK (was_city_corrected IN (0, 1))
) STRICT;

DROP TABLE IF EXISTS stg_products;
CREATE TABLE stg_products (
    product_id                 TEXT    NOT NULL PRIMARY KEY,
    product_category_name      TEXT,
    product_name_length        INTEGER,
    product_description_length INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           INTEGER,
    product_length_cm          INTEGER,
    product_height_cm          INTEGER,
    product_width_cm           INTEGER,
    has_invalid_measurements   INTEGER NOT NULL CHECK (has_invalid_measurements IN (0, 1))
) STRICT;

DROP TABLE IF EXISTS stg_product_category_name_translation;
CREATE TABLE stg_product_category_name_translation (
    product_category_name         TEXT    NOT NULL PRIMARY KEY,
    product_category_name_english TEXT    NOT NULL,
    is_manual_translation         INTEGER NOT NULL CHECK (is_manual_translation IN (0, 1))
) STRICT;

DROP TABLE IF EXISTS stg_geolocation;
CREATE TABLE stg_geolocation (
    geolocation_zip_code_prefix TEXT    NOT NULL PRIMARY KEY CHECK (geolocation_zip_code_prefix GLOB '[0-9][0-9][0-9][0-9][0-9]'),
    geolocation_lat             REAL,
    geolocation_lng             REAL,
    geolocation_city            TEXT,
    geolocation_state           TEXT,
    geolocation_point_count     INTEGER NOT NULL
) STRICT;
