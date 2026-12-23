-- =============================================================================
-- 05_validation/02_referential_integrity.sql
-- V03. Integridad referencial del core: 0 huérfanos en cada clave foránea.
-- SQLite ya valida las claves foráneas al cargar (PRAGMA foreign_keys = ON); esta
-- comprobación lo confirma de forma explícita y reproducible.
-- Formato: check_name | expected_value | actual_value
-- =============================================================================

-- name: v03_orphans
SELECT 'fact_orders.customer_id sin dim_customer' AS check_name, 0 AS expected_value,
       (SELECT COUNT(*) FROM fact_orders AS f LEFT JOIN dim_customer AS d ON d.customer_id = f.customer_id
        WHERE d.customer_id IS NULL) AS actual_value
UNION ALL SELECT 'fact_orders.customer_unique_id sin dim_customer_person', 0,
       (SELECT COUNT(*) FROM fact_orders AS f LEFT JOIN dim_customer_person AS d ON d.customer_unique_id = f.customer_unique_id
        WHERE d.customer_unique_id IS NULL)
UNION ALL SELECT 'fact_orders.purchase_date_key sin dim_date', 0,
       (SELECT COUNT(*) FROM fact_orders AS f LEFT JOIN dim_date AS d ON d.date_key = f.purchase_date_key
        WHERE d.date_key IS NULL)
UNION ALL SELECT 'fact_order_items.order_id sin fact_orders', 0,
       (SELECT COUNT(*) FROM fact_order_items AS i LEFT JOIN fact_orders AS o ON o.order_id = i.order_id WHERE o.order_id IS NULL)
UNION ALL SELECT 'fact_order_items.product_id sin dim_product', 0,
       (SELECT COUNT(*) FROM fact_order_items AS i LEFT JOIN dim_product AS p ON p.product_id = i.product_id WHERE p.product_id IS NULL)
UNION ALL SELECT 'fact_order_items.seller_id sin dim_seller', 0,
       (SELECT COUNT(*) FROM fact_order_items AS i LEFT JOIN dim_seller AS s ON s.seller_id = i.seller_id WHERE s.seller_id IS NULL)
UNION ALL SELECT 'fact_payments.order_id sin fact_orders', 0,
       (SELECT COUNT(*) FROM fact_payments AS p LEFT JOIN fact_orders AS o ON o.order_id = p.order_id WHERE o.order_id IS NULL)
UNION ALL SELECT 'fact_reviews.order_id sin fact_orders', 0,
       (SELECT COUNT(*) FROM fact_reviews AS r LEFT JOIN fact_orders AS o ON o.order_id = r.order_id WHERE o.order_id IS NULL)
UNION ALL SELECT 'Infracciones según PRAGMA foreign_key_check', 0,
       (SELECT COUNT(*) FROM pragma_foreign_key_check);

-- name: v03_customer_geography
-- V03 / V18. La ubicación del cliente en fact_orders es la de su registro en dim_customer.
SELECT 'Pedidos con ubicación o persona distinta de dim_customer' AS check_name, 0 AS expected_value,
       (SELECT COUNT(*)
        FROM fact_orders AS f
        JOIN dim_customer AS c ON c.customer_id = f.customer_id
        WHERE f.customer_unique_id IS NOT c.customer_unique_id
           OR f.customer_zip_code_prefix IS NOT c.customer_zip_code_prefix
           OR f.customer_city IS NOT c.customer_city
           OR f.customer_state IS NOT c.customer_state
           OR f.customer_lat IS NOT c.customer_lat
           OR f.customer_lng IS NOT c.customer_lng) AS actual_value
UNION ALL SELECT 'Pedidos comparados', 99441,
       (SELECT COUNT(*) FROM fact_orders AS f JOIN dim_customer AS c ON c.customer_id = f.customer_id);
