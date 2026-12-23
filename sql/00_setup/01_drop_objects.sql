-- =============================================================================
-- 00_setup/01_drop_objects.sql
-- Elimina todos los objetos en orden inverso de dependencias para que la
-- construcción se pueda repetir desde cero sobre una base de datos existente.
--
-- Es necesario porque, con PRAGMA foreign_keys = ON, eliminar una dimensión antes
-- que los hechos que la referencian provoca un error de clave foránea. Cada script
-- conserva además su propio DROP ... IF EXISTS para poder ejecutarse por separado.
-- =============================================================================

-- Marts y vistas (de las más derivadas a las básicas)
DROP VIEW IF EXISTS vw_fact_orders_export;
DROP VIEW IF EXISTS mart_satisfaction_by_delivery;
DROP VIEW IF EXISTS mart_route_logistics;
DROP VIEW IF EXISTS mart_seller_performance;
DROP VIEW IF EXISTS mart_category_performance;
DROP VIEW IF EXISTS mart_cohort_retention;
DROP VIEW IF EXISTS mart_logistics_populations;
DROP VIEW IF EXISTS mart_monthly_kpis;
DROP VIEW IF EXISTS vw_customer_summary;
DROP VIEW IF EXISTS vw_order_summary;
DROP VIEW IF EXISTS vw_payments_by_order;
DROP VIEW IF EXISTS vw_items_by_order;

-- Hechos (detalle antes que cabecera)
DROP TABLE IF EXISTS fact_reviews;
DROP TABLE IF EXISTS fact_payments;
DROP TABLE IF EXISTS fact_order_items;
DROP TABLE IF EXISTS fact_orders;

-- Dimensiones
DROP TABLE IF EXISTS dim_geolocation;
DROP TABLE IF EXISTS dim_product;
DROP TABLE IF EXISTS dim_seller;
DROP TABLE IF EXISTS dim_customer_person;
DROP TABLE IF EXISTS dim_customer;
DROP TABLE IF EXISTS dim_date;

-- Staging
DROP TABLE IF EXISTS stg_orders;
DROP TABLE IF EXISTS stg_order_items;
DROP TABLE IF EXISTS stg_order_payments;
DROP TABLE IF EXISTS stg_order_reviews;
DROP TABLE IF EXISTS stg_customers;
DROP TABLE IF EXISTS stg_sellers;
DROP TABLE IF EXISTS stg_products;
DROP TABLE IF EXISTS stg_product_category_name_translation;
DROP TABLE IF EXISTS stg_geolocation;
