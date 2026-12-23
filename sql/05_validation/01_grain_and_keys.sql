-- =============================================================================
-- 05_validation/01_grain_and_keys.sql
-- Validaciones de granularidad, claves y recuentos (V02, V04 y V17).
-- Todas las consultas devuelven el mismo formato:
--     check_name | expected_value | actual_value
-- y la validación se supera si expected_value = actual_value en todas las filas.
-- Los valores esperados son recuentos de staging (fuente) o cifras de la Fase 4.
-- =============================================================================

-- name: v02_primary_key_uniqueness
-- V02. Ninguna clave primaria del core se repite (duplicados = 0).
SELECT 'dim_date: date_key duplicados' AS check_name, 0 AS expected_value,
       (SELECT COUNT(*) FROM (SELECT date_key FROM dim_date GROUP BY date_key HAVING COUNT(*) > 1)) AS actual_value
UNION ALL SELECT 'dim_customer: customer_id duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT customer_id FROM dim_customer GROUP BY customer_id HAVING COUNT(*) > 1))
UNION ALL SELECT 'dim_customer_person: customer_unique_id duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT customer_unique_id FROM dim_customer_person GROUP BY customer_unique_id HAVING COUNT(*) > 1))
UNION ALL SELECT 'dim_seller: seller_id duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT seller_id FROM dim_seller GROUP BY seller_id HAVING COUNT(*) > 1))
UNION ALL SELECT 'dim_product: product_id duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT product_id FROM dim_product GROUP BY product_id HAVING COUNT(*) > 1))
UNION ALL SELECT 'dim_geolocation: código postal duplicado', 0,
       (SELECT COUNT(*) FROM (SELECT geolocation_zip_code_prefix FROM dim_geolocation GROUP BY 1 HAVING COUNT(*) > 1))
UNION ALL SELECT 'fact_orders: order_id duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT order_id FROM fact_orders GROUP BY order_id HAVING COUNT(*) > 1))
UNION ALL SELECT 'fact_orders: customer_id duplicados (relación 1:1 con dim_customer)', 0,
       (SELECT COUNT(*) FROM (SELECT customer_id FROM fact_orders GROUP BY customer_id HAVING COUNT(*) > 1))
UNION ALL SELECT 'fact_order_items: (order_id, order_item_id) duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT order_id, order_item_id FROM fact_order_items GROUP BY 1, 2 HAVING COUNT(*) > 1))
UNION ALL SELECT 'fact_payments: (order_id, payment_sequential) duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT order_id, payment_sequential FROM fact_payments GROUP BY 1, 2 HAVING COUNT(*) > 1))
UNION ALL SELECT 'fact_reviews: (review_id, order_id) duplicados', 0,
       (SELECT COUNT(*) FROM (SELECT review_id, order_id FROM fact_reviews GROUP BY 1, 2 HAVING COUNT(*) > 1))
UNION ALL SELECT 'fact_reviews: pedidos con más de una valoración más reciente (D5)', 0,
       (SELECT COUNT(*) FROM (SELECT order_id FROM fact_reviews WHERE is_latest_review = 1 GROUP BY order_id HAVING COUNT(*) > 1));

-- name: v02_core_row_counts
-- V02. Cada tabla del core conserva las filas de su fuente (ningún JOIN las multiplica ni las pierde).
SELECT 'dim_customer = stg_customers' AS check_name,
       (SELECT COUNT(*) FROM stg_customers) AS expected_value, (SELECT COUNT(*) FROM dim_customer) AS actual_value
UNION ALL SELECT 'dim_customer_person = personas distintas en stg_customers',
       (SELECT COUNT(DISTINCT customer_unique_id) FROM stg_customers), (SELECT COUNT(*) FROM dim_customer_person)
UNION ALL SELECT 'dim_seller = stg_sellers', (SELECT COUNT(*) FROM stg_sellers), (SELECT COUNT(*) FROM dim_seller)
UNION ALL SELECT 'dim_product = stg_products', (SELECT COUNT(*) FROM stg_products), (SELECT COUNT(*) FROM dim_product)
UNION ALL SELECT 'dim_geolocation = stg_geolocation', (SELECT COUNT(*) FROM stg_geolocation), (SELECT COUNT(*) FROM dim_geolocation)
UNION ALL SELECT 'fact_orders = stg_orders', (SELECT COUNT(*) FROM stg_orders), (SELECT COUNT(*) FROM fact_orders)
UNION ALL SELECT 'fact_order_items = stg_order_items', (SELECT COUNT(*) FROM stg_order_items), (SELECT COUNT(*) FROM fact_order_items)
UNION ALL SELECT 'fact_payments = stg_order_payments', (SELECT COUNT(*) FROM stg_order_payments), (SELECT COUNT(*) FROM fact_payments)
UNION ALL SELECT 'fact_reviews = stg_order_reviews', (SELECT COUNT(*) FROM stg_order_reviews), (SELECT COUNT(*) FROM fact_reviews)
UNION ALL SELECT 'Valoraciones más recientes (D5)', 98673, (SELECT COUNT(*) FROM fact_reviews WHERE is_latest_review = 1)
UNION ALL SELECT 'Productos con categoría pero sin traducción', 0,
       (SELECT COUNT(*) FROM dim_product WHERE product_category_name IS NOT NULL AND product_category_name_english IS NULL)
UNION ALL SELECT 'Productos con category_label = unknown', 610, (SELECT COUNT(*) FROM dim_product WHERE category_label = 'unknown')
UNION ALL SELECT 'Registros de cliente sin coordenadas', 279, (SELECT COUNT(*) FROM dim_customer WHERE customer_lat IS NULL)
UNION ALL SELECT 'Vendedores sin coordenadas', 7, (SELECT COUNT(*) FROM dim_seller WHERE seller_lat IS NULL);

-- name: v02_dim_date_coverage
-- V02. dim_date es continua y cubre todas las fechas de compra.
SELECT 'dim_date: primer día' AS check_name, '2016-09-04' AS expected_value, (SELECT MIN(date_key) FROM dim_date) AS actual_value
UNION ALL SELECT 'dim_date: último día', '2018-11-12', (SELECT MAX(date_key) FROM dim_date)
UNION ALL SELECT 'dim_date: días sin huecos (último − primero + 1)',
       CAST((SELECT CAST(julianday(MAX(date_key)) - julianday(MIN(date_key)) AS INTEGER) + 1 FROM dim_date) AS TEXT),
       CAST((SELECT COUNT(*) FROM dim_date) AS TEXT)
UNION ALL SELECT 'is_in_trend_period de fact_orders = el de dim_date (discrepancias)', '0',
       CAST((SELECT COUNT(*) FROM fact_orders AS f JOIN dim_date AS d ON d.date_key = f.purchase_date_key
             WHERE f.is_in_trend_period <> d.is_in_trend_period) AS TEXT);

-- name: v04_view_grain
-- V04. Cada vista conserva su granularidad y no multiplica filas ni importes.
SELECT 'vw_items_by_order = pedidos distintos con artículos' AS check_name,
       (SELECT COUNT(DISTINCT order_id) FROM fact_order_items) AS expected_value, (SELECT COUNT(*) FROM vw_items_by_order) AS actual_value
UNION ALL SELECT 'vw_items_by_order: artículos sumados = filas de fact_order_items',
       (SELECT COUNT(*) FROM fact_order_items), (SELECT SUM(items_count) FROM vw_items_by_order)
UNION ALL SELECT 'vw_payments_by_order = pedidos distintos con pagos',
       (SELECT COUNT(DISTINCT order_id) FROM fact_payments), (SELECT COUNT(*) FROM vw_payments_by_order)
UNION ALL SELECT 'vw_payments_by_order: registros sumados = filas de fact_payments',
       (SELECT COUNT(*) FROM fact_payments), (SELECT SUM(payments_count) FROM vw_payments_by_order)
UNION ALL SELECT 'vw_order_summary = fact_orders', (SELECT COUNT(*) FROM fact_orders), (SELECT COUNT(*) FROM vw_order_summary)
UNION ALL SELECT 'vw_order_summary: order_id distintos', (SELECT COUNT(*) FROM fact_orders), (SELECT COUNT(DISTINCT order_id) FROM vw_order_summary)
UNION ALL SELECT 'vw_order_summary: pedidos con valoración = valoraciones más recientes',
       (SELECT COUNT(*) FROM fact_reviews WHERE is_latest_review = 1), (SELECT COUNT(review_score) FROM vw_order_summary)
UNION ALL SELECT 'vw_customer_summary = personas con algún pedido entregado',
       (SELECT COUNT(*) FROM dim_customer_person WHERE has_delivered_order = 1), (SELECT COUNT(*) FROM vw_customer_summary)
UNION ALL SELECT 'vw_customer_summary: pedidos entregados sumados',
       (SELECT COUNT(*) FROM fact_orders WHERE order_status = 'delivered'), (SELECT SUM(delivered_orders) FROM vw_customer_summary);

-- name: v04_view_amounts
-- V04. Los importes no se multiplican al pasar por las vistas (en céntimos, para comparar enteros).
SELECT 'Gross Sales Value total: fact_order_items = vw_items_by_order' AS check_name,
       (SELECT CAST(ROUND(SUM(price + freight_value) * 100) AS INTEGER) FROM fact_order_items) AS expected_value,
       (SELECT CAST(ROUND(SUM(gross_sales_value) * 100) AS INTEGER) FROM vw_items_by_order) AS actual_value
UNION ALL SELECT 'Gross Sales Value entregado: fact_order_items = vw_order_summary',
       (SELECT CAST(ROUND(SUM(i.price + i.freight_value) * 100) AS INTEGER)
        FROM fact_order_items AS i JOIN fact_orders AS o ON o.order_id = i.order_id WHERE o.order_status = 'delivered'),
       (SELECT CAST(ROUND(SUM(gross_sales_value) * 100) AS INTEGER) FROM vw_order_summary WHERE order_status = 'delivered')
UNION ALL SELECT 'Gross Sales Value entregado: vw_customer_summary',
       (SELECT CAST(ROUND(SUM(i.price + i.freight_value) * 100) AS INTEGER)
        FROM fact_order_items AS i JOIN fact_orders AS o ON o.order_id = i.order_id WHERE o.order_status = 'delivered'),
       (SELECT CAST(ROUND(SUM(gross_sales_value) * 100) AS INTEGER) FROM vw_customer_summary)
UNION ALL SELECT 'payment_value total: fact_payments = vw_payments_by_order',
       (SELECT CAST(ROUND(SUM(payment_value) * 100) AS INTEGER) FROM fact_payments),
       (SELECT CAST(ROUND(SUM(payment_total) * 100) AS INTEGER) FROM vw_payments_by_order)
UNION ALL SELECT 'payment_value total: vw_order_summary',
       (SELECT CAST(ROUND(SUM(payment_value) * 100) AS INTEGER) FROM fact_payments),
       (SELECT CAST(ROUND(SUM(payment_total) * 100) AS INTEGER) FROM vw_order_summary);

-- name: v17_customer_person_integrity
-- V17. Integridad de dim_customer_person.
SELECT 'Filas de dim_customer_person' AS check_name, 96096 AS expected_value, (SELECT COUNT(*) FROM dim_customer_person) AS actual_value
UNION ALL SELECT 'Personas distintas en stg_customers', 96096, (SELECT COUNT(DISTINCT customer_unique_id) FROM stg_customers)
UNION ALL SELECT 'customer_unique_id de fact_orders sin persona (huérfanos)', 0,
       (SELECT COUNT(*) FROM fact_orders AS f LEFT JOIN dim_customer_person AS p ON p.customer_unique_id = f.customer_unique_id
        WHERE p.customer_unique_id IS NULL)
UNION ALL SELECT 'Personas sin pedidos en fact_orders', 0,
       (SELECT COUNT(*) FROM dim_customer_person AS p
        WHERE NOT EXISTS (SELECT 1 FROM fact_orders AS f WHERE f.customer_unique_id = p.customer_unique_id))
UNION ALL SELECT 'SUM(customer_records) = registros de cliente', 99441, (SELECT SUM(customer_records) FROM dim_customer_person)
UNION ALL SELECT 'SUM(delivered_orders) = pedidos entregados', 96478, (SELECT SUM(delivered_orders) FROM dim_customer_person)
UNION ALL SELECT 'Personas con algún pedido entregado', 93358, (SELECT COUNT(*) FROM dim_customer_person WHERE has_delivered_order = 1)
UNION ALL SELECT 'Personas con is_repeat_customer NULL (sin pedidos entregados)', 2738,
       (SELECT COUNT(*) FROM dim_customer_person WHERE is_repeat_customer IS NULL)
UNION ALL SELECT 'is_repeat_customer NULL solo si no hay pedidos entregados (incoherencias)', 0,
       (SELECT COUNT(*) FROM dim_customer_person WHERE (is_repeat_customer IS NULL) <> (has_delivered_order = 0))
UNION ALL SELECT 'cohort_month NULL solo si no hay pedidos entregados (incoherencias)', 0,
       (SELECT COUNT(*) FROM dim_customer_person WHERE (cohort_month IS NULL) <> (has_delivered_order = 0))
UNION ALL SELECT 'days_to_second_purchase definido solo si es recurrente (incoherencias)', 0,
       (SELECT COUNT(*) FROM dim_customer_person WHERE (days_to_second_purchase IS NOT NULL) <> (COALESCE(is_repeat_customer, 0) = 1))
UNION ALL SELECT 'Personas con varias ubicaciones (más de un código postal)', 250,
       (SELECT SUM(has_multiple_customer_locations) FROM dim_customer_person)
UNION ALL SELECT 'Personas con registros en más de un estado', 39,
       (SELECT COUNT(*) FROM (SELECT customer_unique_id FROM dim_customer GROUP BY 1 HAVING COUNT(DISTINCT customer_state) > 1))
UNION ALL SELECT 'Personas con registros en más de una ciudad', 122,
       (SELECT COUNT(*) FROM (SELECT customer_unique_id FROM dim_customer GROUP BY 1 HAVING COUNT(DISTINCT customer_city) > 1))
UNION ALL SELECT 'Recurrentes (2 o más pedidos entregados)', 2801, (SELECT SUM(is_repeat_customer) FROM dim_customer_person)
UNION ALL SELECT 'Recompra en otro día natural', 1972, (SELECT SUM(is_other_day_repeat) FROM dim_customer_person)
UNION ALL SELECT 'Recompra el mismo día natural', 829, (SELECT SUM(is_same_day_repeat) FROM dim_customer_person);
