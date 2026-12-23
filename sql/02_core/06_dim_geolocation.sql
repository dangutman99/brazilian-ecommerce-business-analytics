-- =============================================================================
-- 02_core/06_dim_geolocation.sql
-- dim_geolocation: tabla de referencia de coordenadas.
--   Granularidad: código postal (19.015). Coordenadas medianas por código postal
--   (agregadas en la Fase 3).
--   No se relaciona en el modelo ni se exporta a Power BI: sus coordenadas ya
--   están copiadas en dim_customer (y de ahí en fact_orders) y en dim_seller.
--   5 códigos postales sin coordenadas válidas conservan NULL.
-- =============================================================================

DROP TABLE IF EXISTS dim_geolocation;
CREATE TABLE dim_geolocation (
    geolocation_zip_code_prefix TEXT    NOT NULL PRIMARY KEY,
    geolocation_lat             REAL,
    geolocation_lng             REAL,
    geolocation_city            TEXT,
    geolocation_state           TEXT,
    geolocation_point_count     INTEGER NOT NULL
) STRICT;

INSERT INTO dim_geolocation
SELECT
    geolocation_zip_code_prefix,
    geolocation_lat,
    geolocation_lng,
    geolocation_city,
    geolocation_state,
    geolocation_point_count
FROM stg_geolocation;
