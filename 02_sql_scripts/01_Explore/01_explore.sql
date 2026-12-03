/* ============================================================================
   FILE: 01_explore.sql
   PROJECT: Brazilian E-Commerce (Olist) - PostgreSQL Analysis
   PURPOSE: Initial exploration of table volumes, date range, unique entities,
            and payment method distribution before data quality profiling.
============================================================================ */

-- 1. Check row counts across all imported tables to verify data completeness
SELECT 'category_translation' AS table_name, COUNT(*) AS row_count FROM category_translation
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'geolocation', COUNT(*) FROM geolocation
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM order_payments
UNION ALL SELECT 'order_reviews', COUNT(*) FROM order_reviews
ORDER BY row_count DESC;

-- 2. Inspect the overall order timeline (first order, last order, and total span)
SELECT
    MIN(order_purchase_timestamp) AS first_order_date,
    MAX(order_purchase_timestamp) AS last_order_date,
    AGE(MAX(order_purchase_timestamp), MIN(order_purchase_timestamp)) AS dataset_duration
FROM orders;

-- 3. Count unique business entities (unique customers vs. order-level customer IDs,
--    sellers, products, and geographic states)
SELECT
    (SELECT COUNT(DISTINCT customer_id) FROM customers) AS total_order_customer_ids,
    (SELECT COUNT(DISTINCT customer_unique_id) FROM customers) AS actual_unique_customers,
    (SELECT COUNT(DISTINCT seller_id) FROM sellers) AS total_sellers,
    (SELECT COUNT(DISTINCT product_id) FROM products) AS total_products,
    (SELECT COUNT(DISTINCT customer_state) FROM customers) AS customer_states_count,
    (SELECT COUNT(DISTINCT seller_state) FROM sellers) AS seller_states_count;

-- 4. Summarize payment methods, average payment value, and maximum installments
SELECT
    payment_type,
    COUNT(*) AS usage_count,
    ROUND(AVG(payment_value), 2) AS avg_payment_value,
    MAX(payment_installments) AS max_installments
FROM order_payments
GROUP BY payment_type
ORDER BY usage_count DESC;