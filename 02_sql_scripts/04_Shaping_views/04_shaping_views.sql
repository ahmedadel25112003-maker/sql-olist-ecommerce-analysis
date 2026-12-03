/* ============================================================================
   FILE: 04_shaping.sql
   PROJECT: Brazilian E-Commerce (Olist) - PostgreSQL Analysis
   PURPOSE: Build analytical views and enriched datasets combining cleaned
            entities, delivery lead times, freight ratios, payment behavior,
            and geographic attributes to support all 7 business axes.
============================================================================ */

-- 1. Order-level analytical mart combining orders, customers, payments, and reviews
CREATE OR REPLACE VIEW mart_orders_enriched AS
WITH order_item_agg AS (
    SELECT
        oi.order_id,
        COUNT(*) AS items_count,
        COUNT(DISTINCT oi.product_id) AS distinct_products_count,
        COUNT(DISTINCT oi.seller_id) AS distinct_sellers_count,
        ROUND(SUM(oi.price)::NUMERIC, 2) AS items_revenue,
        ROUND(SUM(oi.freight_value)::NUMERIC, 2) AS freight_total,
        ROUND((SUM(oi.price) + SUM(oi.freight_value))::NUMERIC, 2) AS order_gross_value,
        CASE
            WHEN SUM(oi.price) > 0
            THEN ROUND((SUM(oi.freight_value) / SUM(oi.price))::NUMERIC, 4)
            ELSE NULL
        END AS freight_to_price_ratio
    FROM order_items oi
    GROUP BY oi.order_id
),
order_payment_agg AS (
    SELECT
        cop.order_id,
        ROUND(SUM(cop.payment_value)::NUMERIC, 2) AS total_payment_value,
        MAX(cop.payment_installments) AS max_installments,
        ROUND(AVG(cop.payment_installments)::NUMERIC, 2) AS avg_installments,
        STRING_AGG(DISTINCT cop.payment_type, ', ' ORDER BY cop.payment_type) AS payment_methods_used,
        (ARRAY_AGG(cop.payment_type ORDER BY cop.payment_value DESC))[1] AS primary_payment_type
    FROM clean_order_payments cop
    GROUP BY cop.order_id
),
order_review_agg AS (
    SELECT
        cor.order_id,
        ROUND(AVG(cor.review_score)::NUMERIC, 2) AS avg_review_score,
        MIN(cor.review_score) AS min_review_score,
        COUNT(*) FILTER (WHERE cor.review_comment_message IS NOT NULL AND TRIM(cor.review_comment_message) <> '') AS comments_count
    FROM clean_order_reviews cor
    GROUP BY cor.order_id
)
SELECT
    co.order_id,
    co.customer_id,
    c.customer_unique_id,
    c.customer_zip_code_prefix,
    c.customer_city,
    c.customer_state,
    co.order_status,
    co.order_purchase_timestamp,
    DATE_TRUNC('month', co.order_purchase_timestamp)::DATE AS order_month,
    EXTRACT(YEAR FROM co.order_purchase_timestamp)::INT AS order_year,
    EXTRACT(MONTH FROM co.order_purchase_timestamp)::INT AS order_month_num,
    co.order_approved_at,
    co.order_delivered_carrier_date,
    co.order_delivered_customer_date,
    co.order_estimated_delivery_date,
    co.is_valid_delivered_timeline,
    co.delivery_delay_days,
    CASE
        WHEN co.order_status = 'delivered'
         AND co.order_delivered_customer_date IS NOT NULL
         AND co.order_estimated_delivery_date IS NOT NULL
         AND co.order_delivered_customer_date > co.order_estimated_delivery_date
        THEN TRUE
        ELSE FALSE
    END AS is_late_delivery,
    CASE
        WHEN co.is_valid_delivered_timeline
        THEN ROUND((EXTRACT(EPOCH FROM (co.order_delivered_carrier_date - co.order_approved_at)) / 86400.0)::NUMERIC, 2)
        ELSE NULL
    END AS seller_prep_days,
    CASE
        WHEN co.is_valid_delivered_timeline
        THEN ROUND((EXTRACT(EPOCH FROM (co.order_delivered_customer_date - co.order_delivered_carrier_date)) / 86400.0)::NUMERIC, 2)
        ELSE NULL
    END AS carrier_transit_days,
    CASE
        WHEN co.order_status = 'delivered'
         AND co.order_delivered_customer_date IS NOT NULL
         AND co.order_purchase_timestamp IS NOT NULL
        THEN ROUND((EXTRACT(EPOCH FROM (co.order_delivered_customer_date - co.order_purchase_timestamp)) / 86400.0)::NUMERIC, 2)
        ELSE NULL
    END AS total_delivery_days,
    COALESCE(oia.items_count, 0) AS items_count,
    COALESCE(oia.distinct_products_count, 0) AS distinct_products_count,
    COALESCE(oia.distinct_sellers_count, 0) AS distinct_sellers_count,
    COALESCE(oia.items_revenue, 0.00) AS items_revenue,
    COALESCE(oia.freight_total, 0.00) AS freight_total,
    COALESCE(oia.order_gross_value, 0.00) AS order_gross_value,
    oia.freight_to_price_ratio,
    COALESCE(opa.total_payment_value, 0.00) AS total_payment_value,
    COALESCE(opa.max_installments, 0) AS max_installments,
    opa.avg_installments,
    opa.payment_methods_used,
    opa.primary_payment_type,
    ora.avg_review_score,
    ora.min_review_score,
    COALESCE(ora.comments_count, 0) AS comments_count
FROM clean_orders co
JOIN customers c
    ON co.customer_id = c.customer_id
LEFT JOIN order_item_agg oia
    ON co.order_id = oia.order_id
LEFT JOIN order_payment_agg opa
    ON co.order_id = opa.order_id
LEFT JOIN order_review_agg ora
    ON co.order_id = ora.order_id;

-- 2. Item-level analytical view for category, seller, and geographic corridor analysis
CREATE OR REPLACE VIEW mart_order_items_enriched AS
SELECT
    oi.order_id,
    oi.order_item_id,
    oi.product_id,
    cp.product_category_english,
    cp.product_weight_g,
    oi.seller_id,
    s.seller_zip_code_prefix,
    s.seller_city,
    s.seller_state,
    moe.customer_unique_id,
    moe.customer_zip_code_prefix,
    moe.customer_city,
    moe.customer_state,
    (s.seller_state IS DISTINCT FROM moe.customer_state) AS is_interstate_order,
    moe.order_status,
    moe.order_purchase_timestamp,
    moe.order_month,
    moe.is_late_delivery,
    moe.delivery_delay_days,
    moe.total_delivery_days,
    moe.avg_review_score,
    oi.price,
    oi.freight_value,
    (oi.price + oi.freight_value) AS item_total_value,
    CASE
        WHEN oi.price > 0
        THEN ROUND((oi.freight_value / oi.price)::NUMERIC, 4)
        ELSE NULL
    END AS item_freight_to_price_ratio
FROM order_items oi
JOIN mart_orders_enriched moe
    ON oi.order_id = moe.order_id
JOIN clean_products cp
    ON oi.product_id = cp.product_id
JOIN sellers s
    ON oi.seller_id = s.seller_id;