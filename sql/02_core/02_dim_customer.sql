-- =============================================================================
-- 02_core/02_dim_customer.sql
-- dim_customer: registro de cliente asociado a cada pedido.
--   Granularidad: customer_id (99.441 registros). NO representa a una persona:
--                 una persona (customer_unique_id, 96.096) puede tener varios
--                 registros, uno por pedido, con ubicaciones distintas.
--   Uso:          tabla interna de SQLite. Sirve para cargar la ubicación y el
--                 customer_unique_id en fact_orders, mantener la integridad
--                 referencial por customer_id y auditar las correcciones de ciudad.
--                 No se exporta a Power BI (la dimensión de clientes del modelo es
--                 dim_customer_person).
--   Nunca se cuentan personas con COUNT(customer_id): se usa customer_unique_id.
-- Coordenadas: LEFT JOIN con la geolocalización agregada por código postal. Los
-- 279 registros sin coordenadas (278 con un código postal ausente de geolocation y
-- 1 con un código postal sin coordenadas válidas) conservan NULL; no se imputan.
-- =============================================================================

DROP TABLE IF EXISTS dim_customer;
CREATE TABLE dim_customer (
    customer_id              TEXT    NOT NULL PRIMARY KEY,
    customer_unique_id       TEXT    NOT NULL,
    customer_zip_code_prefix TEXT    NOT NULL,
    customer_city            TEXT,
    customer_state           TEXT    NOT NULL,
    customer_lat             REAL,
    customer_lng             REAL,
    was_city_corrected       INTEGER NOT NULL CHECK (was_city_corrected IN (0, 1)),
    was_city_set_unknown     INTEGER NOT NULL CHECK (was_city_set_unknown IN (0, 1))
) STRICT;

INSERT INTO dim_customer
SELECT
    c.customer_id,
    c.customer_unique_id,
    c.customer_zip_code_prefix,
    c.customer_city,
    c.customer_state,
    g.geolocation_lat AS customer_lat,
    g.geolocation_lng AS customer_lng,
    c.was_city_corrected,
    c.was_city_set_unknown
FROM stg_customers AS c
-- Muchos a uno: geolocation tiene una fila por código postal (clave primaria)
LEFT JOIN stg_geolocation AS g
    ON g.geolocation_zip_code_prefix = c.customer_zip_code_prefix;
