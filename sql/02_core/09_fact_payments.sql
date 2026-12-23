-- =============================================================================
-- 02_core/09_fact_payments.sql
-- fact_payments: registro de pago.
--   Granularidad: (order_id, payment_sequential), 103.886 registros.
--   Clave foránea: order_id → fact_orders (R4).
--   payment_value NUNCA se usa como ventas (D2). Para unir pagos con otras tablas
--   se agregan antes por pedido (vw_payments_by_order): unirlos sin agregar con los
--   artículos multiplicaría los importes.
--   has_invalid_installments excluye registros solo del análisis de cuotas (D6-D8).
-- =============================================================================

DROP TABLE IF EXISTS fact_payments;
CREATE TABLE fact_payments (
    order_id                 TEXT    NOT NULL REFERENCES fact_orders (order_id),
    payment_sequential       INTEGER NOT NULL,
    payment_type             TEXT    NOT NULL,
    payment_installments     INTEGER NOT NULL,
    payment_value            REAL    NOT NULL,
    has_invalid_installments INTEGER NOT NULL CHECK (has_invalid_installments IN (0, 1)),
    PRIMARY KEY (order_id, payment_sequential)
) STRICT;

INSERT INTO fact_payments
SELECT
    order_id,
    payment_sequential,
    payment_type,
    payment_installments,
    payment_value,
    has_invalid_installments
FROM stg_order_payments;
