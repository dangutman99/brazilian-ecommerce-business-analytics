-- =============================================================================
-- 02_core/11_indexes.sql
-- Índices sobre las claves foráneas y los filtros más usados.
-- Las claves primarias ya tienen índice propio; aquí se añaden los que no son
-- prefijo de una clave primaria.
-- =============================================================================

CREATE INDEX IF NOT EXISTS ix_fact_orders_customer_unique_id ON fact_orders (customer_unique_id);
CREATE INDEX IF NOT EXISTS ix_fact_orders_purchase_date_key  ON fact_orders (purchase_date_key);
CREATE INDEX IF NOT EXISTS ix_fact_orders_status             ON fact_orders (order_status);
CREATE INDEX IF NOT EXISTS ix_fact_order_items_product_id    ON fact_order_items (product_id);
CREATE INDEX IF NOT EXISTS ix_fact_order_items_seller_id     ON fact_order_items (seller_id);
CREATE INDEX IF NOT EXISTS ix_fact_reviews_order_id          ON fact_reviews (order_id, is_latest_review);
CREATE INDEX IF NOT EXISTS ix_dim_customer_unique_id         ON dim_customer (customer_unique_id);
