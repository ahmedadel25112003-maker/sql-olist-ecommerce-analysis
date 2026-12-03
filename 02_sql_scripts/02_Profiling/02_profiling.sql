/* ============================================================================
   FILE: 02_profiling.sql
   PROJECT: Brazilian E-Commerce (Olist) - PostgreSQL Analysis
   PURPOSE: Data quality profiling to detect missing values, chronological
            anomalies, duplicates, untranslated categories, and outliers.
============================================================================ */

-- 1. Inspect order status distribution and missing operational timestamps
SELECT
    order_status,
    COUNT(*) AS total_orders,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS pct_of_total,
    COUNT(*) FILTER (WHERE order_approved_at IS NULL) AS missing_approved,
    COUNT(*) FILTER (WHERE order_delivered_carrier_date IS NULL) AS missing_carrier,
    COUNT(*) FILTER (WHERE order_delivered_customer_date IS NULL) AS missing_delivered,
    COUNT(*) FILTER (WHERE order_estimated_delivery_date IS NULL) AS missing_estimated
FROM orders
GROUP BY order_status
ORDER BY total_orders DESC;

-- 2. Check for illogical timestamp sequences among delivered orders
SELECT
    COUNT(*) FILTER (WHERE order_approved_at < order_purchase_timestamp) AS approved_before_purchase,
    COUNT(*) FILTER (WHERE order_delivered_carrier_date < order_approved_at) AS carrier_before_approved,
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_delivered_carrier_date) AS delivered_before_carrier,
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_purchase_timestamp) AS delivered_before_purchase
FROM orders
WHERE order_status = 'delivered';

-- 3. Check missing categories, invalid weights, and missing dimensions in products
SELECT
    COUNT(*) AS total_products,
    COUNT(*) FILTER (WHERE product_category_name IS NULL) AS missing_category,
    COUNT(*) FILTER (WHERE product_weight_g IS NULL OR product_weight_g <= 0) AS invalid_weight,
    COUNT(*) FILTER (WHERE product_length_cm IS NULL OR product_height_cm IS NULL OR product_width_cm IS NULL) AS missing_dimensions
FROM products;

-- 4. Identify product categories missing an English translation
SELECT
    p.product_category_name,
    COUNT(*) AS products_count
FROM products p
LEFT JOIN category_translation ct
    ON p.product_category_name = ct.product_category_name
WHERE p.product_category_name IS NOT NULL
  AND ct.product_category_name_english IS NULL
GROUP BY p.product_category_name
ORDER BY products_count DESC;

-- 5. Inspect price and freight value distributions, zero/negative values, and free shipping
SELECT
    MIN(price) AS min_price,
    MAX(price) AS max_price,
    ROUND(AVG(price), 2) AS avg_price,
    COUNT(*) FILTER (WHERE price <= 0) AS zero_or_negative_price,
    MIN(freight_value) AS min_freight,
    MAX(freight_value) AS max_freight,
    COUNT(*) FILTER (WHERE freight_value = 0) AS free_freight_items,
    COUNT(*) FILTER (WHERE freight_value < 0) AS negative_freight
FROM order_items;

-- 6. Check payment amounts and installment counts for anomalies
SELECT
    payment_type,
    COUNT(*) AS transactions_count,
    COUNT(*) FILTER (WHERE payment_value <= 0) AS zero_or_negative_payments,
    COUNT(*) FILTER (WHERE payment_installments = 0) AS zero_installments,
    MIN(payment_installments) AS min_installments,
    MAX(payment_installments) AS max_installments
FROM order_payments
GROUP BY payment_type
ORDER BY transactions_count DESC;

-- 7. Check duplicate review IDs, invalid review scores, and missing review comments
SELECT
    COUNT(*) AS total_reviews,
    COUNT(DISTINCT review_id) AS unique_review_ids,
    COUNT(*) - COUNT(DISTINCT review_id) AS duplicate_review_ids,
    COUNT(DISTINCT order_id) AS unique_reviewed_orders,
    COUNT(*) FILTER (WHERE review_score NOT BETWEEN 1 AND 5 OR review_score IS NULL) AS invalid_scores,
    COUNT(*) FILTER (WHERE review_comment_message IS NULL) AS missing_comments
FROM order_reviews;

-- 8. Check geolocation row volume, unique zip code prefixes, and missing coordinates
SELECT
    COUNT(*) AS total_geo_rows,
    COUNT(DISTINCT geolocation_zip_code_prefix) AS unique_zip_prefixes,
    COUNT(*) FILTER (WHERE geolocation_lat IS NULL OR geolocation_lng IS NULL) AS missing_coordinates
FROM geolocation;

-- 9. Check for orders that have no associated items or no associated payments
SELECT
    COUNT(*) FILTER (WHERE oi.order_id IS NULL) AS orders_without_items,
    COUNT(*) FILTER (WHERE op.order_id IS NULL) AS orders_without_payments
FROM orders o
LEFT JOIN (SELECT DISTINCT order_id FROM order_items) oi ON o.order_id = oi.order_id
LEFT JOIN (SELECT DISTINCT order_id FROM order_payments) op ON o.order_id = op.order_id;