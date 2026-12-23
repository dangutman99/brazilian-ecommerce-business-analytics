-- =============================================================================
-- 02_core/03_dim_customer_person.sql
-- dim_customer_person: la persona (cliente único).
--   Granularidad: customer_unique_id (96.096 personas). Es la única dimensión de
--                 clientes del modelo de Power BI (R2: 1:* con fact_orders).
--   Sin ubicación: 39 personas tienen registros en más de un estado y 250 en más
--                 de un código postal. Asignarles una sola ciudad o estado sería
--                 inventar un dato, así que la ubicación vive en el pedido
--                 (fact_orders).
--   Lógica única de recurrencia y cohortes (vw_customer_summary la reutiliza):
--     - Solo cuentan los pedidos con order_status = 'delivered'.
--     - cohort_month: mes del primer pedido entregado.
--     - days_to_second_purchase: diferencia en días naturales entre las fechas
--       (sin hora) de los dos primeros pedidos entregados, en orden cronológico.
--       Dos pedidos de la misma fecha natural dan 0 días.
--     - Orden: ROW_NUMBER por fecha de compra y order_id. El desempate solo afecta
--       a pedidos con la misma marca de tiempo, cuya diferencia es 0 en cualquier
--       orden, así que no altera el resultado.
--   Nulos (situaciones no evaluables, no se imputan):
--     - Sin pedidos entregados (2.738 personas): delivered_orders = 0 (recuento
--       real), y first_delivered_purchase_date, cohort_month e is_repeat_customer
--       en NULL. Así, una tasa de recurrencia sobre esta columna usa como
--       denominador solo las 93.358 personas evaluables.
--     - Con un solo pedido entregado: days_to_second_purchase, is_same_day_repeat
--       e is_other_day_repeat en NULL.
-- Técnicas: CTEs, ROW_NUMBER() OVER (PARTITION BY), agregación condicional,
-- julianday(date()).
-- =============================================================================

DROP TABLE IF EXISTS dim_customer_person;
CREATE TABLE dim_customer_person (
    customer_unique_id              TEXT    NOT NULL PRIMARY KEY,
    customer_records                INTEGER NOT NULL,  -- customer_id de la persona (= pedidos de cualquier estado)
    delivered_orders                INTEGER NOT NULL,
    has_delivered_order             INTEGER NOT NULL CHECK (has_delivered_order IN (0, 1)),
    first_delivered_purchase_date   TEXT,              -- 'YYYY-MM-DD'
    cohort_month                    TEXT,              -- 'YYYY-MM'
    is_repeat_customer              INTEGER CHECK (is_repeat_customer IN (0, 1)),
    days_to_second_purchase         INTEGER CHECK (days_to_second_purchase >= 0),
    is_same_day_repeat              INTEGER CHECK (is_same_day_repeat IN (0, 1)),
    is_other_day_repeat             INTEGER CHECK (is_other_day_repeat IN (0, 1)),
    has_multiple_customer_locations INTEGER NOT NULL CHECK (has_multiple_customer_locations IN (0, 1))
) STRICT;

INSERT INTO dim_customer_person
WITH person_records AS (
    -- Todos los registros de cliente de cada persona, con cualquier estado del pedido
    SELECT
        customer_unique_id,
        COUNT(*) AS customer_records,
        CASE WHEN COUNT(DISTINCT customer_zip_code_prefix) > 1 THEN 1 ELSE 0 END AS has_multiple_customer_locations
    FROM stg_customers
    GROUP BY customer_unique_id
),
delivered_purchases AS (
    -- Un pedido entregado por fila, numerado en orden cronológico dentro de la persona
    SELECT
        c.customer_unique_id,
        o.order_purchase_timestamp,
        ROW_NUMBER() OVER (
            PARTITION BY c.customer_unique_id
            ORDER BY o.order_purchase_timestamp, o.order_id
        ) AS purchase_number
    FROM stg_orders AS o
    JOIN stg_customers AS c ON c.customer_id = o.customer_id   -- 1:1 (customer_id único)
    WHERE o.order_status = 'delivered'
),
person_purchases AS (
    SELECT
        customer_unique_id,
        COUNT(*) AS delivered_orders,
        MAX(CASE WHEN purchase_number = 1 THEN date(order_purchase_timestamp) END) AS first_purchase_date,
        MAX(CASE WHEN purchase_number = 2 THEN date(order_purchase_timestamp) END) AS second_purchase_date
    FROM delivered_purchases
    GROUP BY customer_unique_id
),
person_metrics AS (
    SELECT
        r.customer_unique_id,
        r.customer_records,
        -- 0 es el recuento real de pedidos entregados, no una imputación
        COALESCE(p.delivered_orders, 0) AS delivered_orders,
        p.first_purchase_date,
        -- Diferencia exacta: las dos fechas son medianoches, así que julianday da días enteros
        CAST(julianday(p.second_purchase_date) - julianday(p.first_purchase_date) AS INTEGER) AS days_to_second_purchase,
        r.has_multiple_customer_locations
    FROM person_records AS r
    LEFT JOIN person_purchases AS p ON p.customer_unique_id = r.customer_unique_id
)
SELECT
    customer_unique_id,
    customer_records,
    delivered_orders,
    CASE WHEN delivered_orders > 0 THEN 1 ELSE 0 END                AS has_delivered_order,
    first_purchase_date                                              AS first_delivered_purchase_date,
    strftime('%Y-%m', first_purchase_date)                           AS cohort_month,
    CASE WHEN delivered_orders = 0 THEN NULL
         WHEN delivered_orders >= 2 THEN 1 ELSE 0 END                AS is_repeat_customer,
    days_to_second_purchase,
    CASE WHEN days_to_second_purchase IS NULL THEN NULL
         WHEN days_to_second_purchase = 0 THEN 1 ELSE 0 END          AS is_same_day_repeat,
    CASE WHEN days_to_second_purchase IS NULL THEN NULL
         WHEN days_to_second_purchase > 0 THEN 1 ELSE 0 END          AS is_other_day_repeat,
    has_multiple_customer_locations
FROM person_metrics;
