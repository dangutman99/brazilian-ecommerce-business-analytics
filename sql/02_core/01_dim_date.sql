-- =============================================================================
-- 02_core/01_dim_date.sql
-- dim_date: dimensión temporal.
--   Granularidad: un día natural.
--   Clave:        date_key, texto 'YYYY-MM-DD'.
--   Rango:        de la primera fecha de compra (2016-09-04) a la última fecha
--                 registrada en los pedidos (fecha estimada de 2018-11-12). Se
--                 calcula desde los datos, no se escribe a mano.
--   Relación:     única, con fact_orders.purchase_date_key = date(order_purchase_timestamp).
--                 El resto de fechas de los pedidos se usan como atributos, sin
--                 relación, para que haya una sola ruta temporal en el modelo.
-- Técnica: CTE recursiva que genera un día por fila.
-- =============================================================================

DROP TABLE IF EXISTS dim_date;
CREATE TABLE dim_date (
    date_key           TEXT    NOT NULL PRIMARY KEY CHECK (date_key GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
    year               INTEGER NOT NULL,
    quarter            INTEGER NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month              INTEGER NOT NULL CHECK (month BETWEEN 1 AND 12),
    year_month         TEXT    NOT NULL,                                   -- 'YYYY-MM'
    day                INTEGER NOT NULL CHECK (day BETWEEN 1 AND 31),
    day_of_week        INTEGER NOT NULL CHECK (day_of_week BETWEEN 1 AND 7), -- ISO: 1 = lunes, 7 = domingo
    day_name           TEXT    NOT NULL,
    is_weekend         INTEGER NOT NULL CHECK (is_weekend IN (0, 1)),
    is_in_trend_period INTEGER NOT NULL CHECK (is_in_trend_period IN (0, 1)) -- D1: 2017-01 a 2018-08
) STRICT;

INSERT INTO dim_date
WITH RECURSIVE
date_bounds AS (
    -- Cada MAX agregado ignora los nulos de su columna; el MAX escalar toma el mayor
    SELECT
        MIN(date(order_purchase_timestamp)) AS start_date,
        MAX(
            MAX(date(order_purchase_timestamp)),
            MAX(date(order_approved_at)),
            MAX(date(order_delivered_carrier_date)),
            MAX(date(order_delivered_customer_date)),
            MAX(date(order_estimated_delivery_date))
        ) AS end_date
    FROM stg_orders
),
calendar (date_key) AS (
    SELECT start_date FROM date_bounds
    UNION ALL
    SELECT date(calendar.date_key, '+1 day')
    FROM calendar
    CROSS JOIN date_bounds
    WHERE calendar.date_key < date_bounds.end_date
)
SELECT
    date_key,
    CAST(strftime('%Y', date_key) AS INTEGER)                    AS year,
    (CAST(strftime('%m', date_key) AS INTEGER) + 2) / 3          AS quarter,  -- división entera intencionada
    CAST(strftime('%m', date_key) AS INTEGER)                    AS month,
    strftime('%Y-%m', date_key)                                  AS year_month,
    CAST(strftime('%d', date_key) AS INTEGER)                    AS day,
    (CAST(strftime('%w', date_key) AS INTEGER) + 6) % 7 + 1      AS day_of_week,
    CASE strftime('%w', date_key)
        WHEN '0' THEN 'Sunday'    WHEN '1' THEN 'Monday'   WHEN '2' THEN 'Tuesday'
        WHEN '3' THEN 'Wednesday' WHEN '4' THEN 'Thursday' WHEN '5' THEN 'Friday'
        ELSE 'Saturday'
    END                                                          AS day_name,
    CASE WHEN strftime('%w', date_key) IN ('0', '6') THEN 1 ELSE 0 END AS is_weekend,
    CASE WHEN strftime('%Y-%m', date_key) BETWEEN '2017-01' AND '2018-08' THEN 1 ELSE 0 END AS is_in_trend_period
FROM calendar;
