-- =============================================================================
-- 02_core/04_dim_seller.sql
-- dim_seller: vendedor.
--   Granularidad: seller_id (3.095 vendedores).
--   Coordenadas copiadas desde la geolocalización (LEFT JOIN por código postal).
--   Se copian en lugar de relacionar dim_geolocation dos veces (clientes y
--   vendedores), que crearía rutas de filtro ambiguas en Power BI.
-- Nulos: 7 vendedores sin coordenadas y 1 con ciudad desconocida
-- (was_city_set_unknown = 1) conservan NULL.
-- =============================================================================

DROP TABLE IF EXISTS dim_seller;
CREATE TABLE dim_seller (
    seller_id              TEXT    NOT NULL PRIMARY KEY,
    seller_zip_code_prefix TEXT    NOT NULL,
    seller_city            TEXT,
    seller_state           TEXT    NOT NULL,
    seller_lat             REAL,
    seller_lng             REAL,
    was_city_corrected     INTEGER NOT NULL CHECK (was_city_corrected IN (0, 1)),
    was_city_set_unknown   INTEGER NOT NULL CHECK (was_city_set_unknown IN (0, 1))
) STRICT;

INSERT INTO dim_seller
SELECT
    s.seller_id,
    s.seller_zip_code_prefix,
    s.seller_city,
    s.seller_state,
    g.geolocation_lat AS seller_lat,
    g.geolocation_lng AS seller_lng,
    s.was_city_corrected,
    s.was_city_set_unknown
FROM stg_sellers AS s
LEFT JOIN stg_geolocation AS g   -- muchos a uno
    ON g.geolocation_zip_code_prefix = s.seller_zip_code_prefix;
