-- =============================================================================
-- 02_core/07_fact_orders.sql
-- fact_orders: cabecera del pedido.
--   Granularidad: order_id (99.441 pedidos).
--   Claves foráneas:
--     - customer_id        → dim_customer (1:1; solo integridad en SQLite)
--     - customer_unique_id → dim_customer_person (R2 en Power BI, 1:*)
--     - purchase_date_key  → dim_date (R1): date(order_purchase_timestamp)
--   Sin importes: Product Revenue, Freight Revenue y Gross Sales Value se calculan
--   siempre desde fact_order_items, para que no haya dos caminos de suma.
--
-- Ubicación del cliente en el pedido: código postal, ciudad, estado y coordenadas
-- del registro de cliente de ese pedido (cada customer_id tiene exactamente un
-- pedido). Es la ubicación con la que se analiza por estado en la Fase 4.
--
-- Fechas disponibles y su uso:
--   - order_purchase_timestamp (→ dim_date): tendencias, KPIs mensuales, cohortes y
--     evolución logística y de satisfacción por mes de compra.
--   - order_approved_at, order_delivered_carrier_date: etapas logísticas y reglas de G′.
--   - order_delivered_customer_date: plazos, puntualidad, reglas de G′ y momento de
--     la valoración.
--   - order_estimated_delivery_date: puntualidad (D4) y plazo vencido al responder.
--
-- Reglas que afectan a la fecha de entrega (base de G′). Cada regla vale 1 si se
-- incumple. El COALESCE(..., 0) es deliberado y acotado a las reglas: una regla no
-- puede incumplirse si falta una de sus dos fechas (en Python, comparar con NaT
-- devuelve False). No es una conversión general de nulos a 0.
--   - rule_delivery_before_carrier:  entrega al cliente < entrega al transportista
--   - rule_delivery_before_approval: entrega al cliente < aprobación
--   - rule_delivery_before_purchase: entrega al cliente < compra
--
-- Poblaciones logísticas (siempre 0 o 1: la pertenencia siempre es evaluable):
--   - A:  delivered con fecha de entrega al cliente (referencia).
--   - G′: A sin las inconsistencias que afectan a la fecha de entrega (principal
--         para la puntualidad).
--   - G:  A sin ninguna inconsistencia temporal ni de estado (sensibilidad).
--   - E:  is_logistically_valid (principal para las duraciones).
-- is_late_delivery conserva NULL fuera de A (no evaluable).
-- =============================================================================

DROP TABLE IF EXISTS fact_orders;
CREATE TABLE fact_orders (
    order_id                      TEXT    NOT NULL PRIMARY KEY,
    customer_id                   TEXT    NOT NULL UNIQUE REFERENCES dim_customer (customer_id),
    customer_unique_id            TEXT    NOT NULL REFERENCES dim_customer_person (customer_unique_id),
    purchase_date_key             TEXT    NOT NULL REFERENCES dim_date (date_key),
    -- Ubicación del cliente asociada al pedido
    customer_zip_code_prefix      TEXT    NOT NULL,
    customer_city                 TEXT,
    customer_state                TEXT    NOT NULL,
    customer_lat                  REAL,
    customer_lng                  REAL,
    -- Estado y fechas
    order_status                  TEXT    NOT NULL,
    order_purchase_timestamp      TEXT    NOT NULL,
    order_approved_at             TEXT,
    order_delivered_carrier_date  TEXT,
    order_delivered_customer_date TEXT,
    order_estimated_delivery_date TEXT    NOT NULL,
    -- Variables logísticas de la Fase 3 (días naturales, D4)
    delivery_time_days            INTEGER,
    estimated_delivery_time_days  INTEGER NOT NULL,
    delivery_delay_days           INTEGER,
    is_late_delivery              INTEGER CHECK (is_late_delivery IN (0, 1)),
    delivery_outcome              TEXT    NOT NULL,
    -- Indicadores de calidad de la Fase 3
    has_inconsistent_dates        INTEGER NOT NULL CHECK (has_inconsistent_dates IN (0, 1)),
    has_minor_date_inconsistency  INTEGER NOT NULL CHECK (has_minor_date_inconsistency IN (0, 1)),
    has_major_date_inconsistency  INTEGER NOT NULL CHECK (has_major_date_inconsistency IN (0, 1)),
    has_status_inconsistency      INTEGER NOT NULL CHECK (has_status_inconsistency IN (0, 1)),
    is_long_delivery              INTEGER NOT NULL CHECK (is_long_delivery IN (0, 1)),
    is_logistically_valid         INTEGER NOT NULL CHECK (is_logistically_valid IN (0, 1)),
    is_in_trend_period            INTEGER NOT NULL CHECK (is_in_trend_period IN (0, 1)),
    -- Reglas que afectan a la fecha de entrega
    rule_delivery_before_carrier  INTEGER NOT NULL CHECK (rule_delivery_before_carrier IN (0, 1)),
    rule_delivery_before_approval INTEGER NOT NULL CHECK (rule_delivery_before_approval IN (0, 1)),
    rule_delivery_before_purchase INTEGER NOT NULL CHECK (rule_delivery_before_purchase IN (0, 1)),
    -- Poblaciones logísticas
    in_population_a               INTEGER NOT NULL CHECK (in_population_a IN (0, 1)),
    in_population_g_prime         INTEGER NOT NULL CHECK (in_population_g_prime IN (0, 1)),
    in_population_g               INTEGER NOT NULL CHECK (in_population_g IN (0, 1)),
    in_population_e               INTEGER NOT NULL CHECK (in_population_e IN (0, 1))
) STRICT;

INSERT INTO fact_orders
SELECT
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    date(o.order_purchase_timestamp) AS purchase_date_key,
    c.customer_zip_code_prefix,
    c.customer_city,
    c.customer_state,
    c.customer_lat,
    c.customer_lng,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    o.delivery_time_days,
    o.estimated_delivery_time_days,
    o.delivery_delay_days,
    o.is_late_delivery,
    o.delivery_outcome,
    o.has_inconsistent_dates,
    o.has_minor_date_inconsistency,
    o.has_major_date_inconsistency,
    o.has_status_inconsistency,
    o.is_long_delivery,
    o.is_logistically_valid,
    o.is_in_trend_period,
    COALESCE(o.order_delivered_customer_date < o.order_delivered_carrier_date, 0) AS rule_delivery_before_carrier,
    COALESCE(o.order_delivered_customer_date < o.order_approved_at, 0)            AS rule_delivery_before_approval,
    COALESCE(o.order_delivered_customer_date < o.order_purchase_timestamp, 0)     AS rule_delivery_before_purchase,
    CASE
        WHEN o.order_status = 'delivered'
         AND o.order_delivered_customer_date IS NOT NULL
        THEN 1 ELSE 0
    END AS in_population_a,
    -- Expresión aprobada de G′ (validada pedido a pedido contra Python, V05)
    CASE
        WHEN o.order_status = 'delivered'
         AND o.order_delivered_customer_date IS NOT NULL
         AND NOT COALESCE(o.order_delivered_customer_date < o.order_delivered_carrier_date, 0)
         AND NOT COALESCE(o.order_delivered_customer_date < o.order_approved_at, 0)
         AND NOT COALESCE(o.order_delivered_customer_date < o.order_purchase_timestamp, 0)
        THEN 1 ELSE 0
    END AS in_population_g_prime,
    CASE
        WHEN o.order_status = 'delivered'
         AND o.order_delivered_customer_date IS NOT NULL
         AND o.has_inconsistent_dates = 0
         AND o.has_status_inconsistency = 0
        THEN 1 ELSE 0
    END AS in_population_g,
    o.is_logistically_valid AS in_population_e
FROM stg_orders AS o
-- 1:1: cada customer_id tiene exactamente un pedido (se comprueba en V04)
JOIN dim_customer AS c ON c.customer_id = o.customer_id;
