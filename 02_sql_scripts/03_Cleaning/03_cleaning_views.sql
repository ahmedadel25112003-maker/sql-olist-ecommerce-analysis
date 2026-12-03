/* ============================================================================
   FILE: 03_cleaning.sql
   PROJECT: Brazilian E-Commerce (Olist) - PostgreSQL Analysis
   PURPOSE: Clean and standardize Olist tables based on profiling findings
            (handling missing categories/translations, payment anomalies,
            review duplicates, and invalid/missing operational timestamps)
            while preserving raw tables intact.
============================================================================ */

-- 1. Clean products and map untranslated categories to readable English labels
CREATE OR REPLACE VIEW clean_products AS
SELECT
    p.product_id,
    COALESCE(
        ct.product_category_name_english,
        CASE p.product_category_name
            WHEN 'portateis_cozinha_e_preparadores_de_alimentos' THEN 'kitchen_portables_and_food_processors'
            WHEN 'pc_gamer' THEN 'pc_gamer'
            ELSE 'uncategorized'
        END
    ) AS product_category_english,
    p.product_category_name AS product_category_raw,
    p.product_name_lenght,
    p.product_description_lenght,
    p.product_photos_qty,
    NULLIF(p.product_weight_g, 0) AS product_weight_g,
    NULLIF(p.product_length_cm, 0) AS product_length_cm,
    NULLIF(p.product_height_cm, 0) AS product_height_cm,
    NULLIF(p.product_width_cm, 0) AS product_width_cm
FROM products p
LEFT JOIN category_translation ct
    ON p.product_category_name = ct.product_category_name;

-- 2. Clean orders and flag chronological or missing-timestamp anomalies
CREATE OR REPLACE VIEW clean_orders AS
SELECT
    o.order_id,
    o.customer_id,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    CASE
        WHEN o.order_status = 'delivered'
         AND o.order_delivered_customer_date IS NOT NULL
         AND o.order_approved_at IS NOT NULL
         AND o.order_delivered_carrier_date IS NOT NULL
         AND o.order_delivered_carrier_date >= o.order_approved_at
         AND o.order_delivered_customer_date >= o.order_delivered_carrier_date
        THEN TRUE
        ELSE FALSE
    END AS is_valid_delivered_timeline,
    CASE
        WHEN o.order_status = 'delivered'
         AND o.order_delivered_customer_date IS NOT NULL
         AND o.order_estimated_delivery_date IS NOT NULL
        THEN ROUND(
            (EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_estimated_delivery_date)) / 86400.0)::NUMERIC,
            2
        )
        ELSE NULL
    END AS delivery_delay_days
FROM orders o;

-- 3. Clean order_payments by excluding zero/negative values and invalid installment counts
CREATE OR REPLACE VIEW clean_order_payments AS
SELECT
    order_id,
    payment_sequential,
    payment_type,
    CASE
        WHEN payment_type = 'credit_card' AND payment_installments < 1 THEN 1
        ELSE payment_installments
    END AS payment_installments,
    payment_value
FROM order_payments
WHERE payment_type <> 'not_defined'
  AND payment_value > 0;

-- 4. Deduplicate order_reviews per review_id (keeping latest review_creation_date)
CREATE OR REPLACE VIEW clean_order_reviews AS
WITH ranked_reviews AS (
    SELECT
        review_id,
        order_id,
        review_score,
        review_comment_title,
        review_comment_message,
        review_creation_date,
        review_answer_timestamp,
        ROW_NUMBER() OVER (
            PARTITION BY review_id
            ORDER BY review_creation_date DESC NULLS LAST, review_answer_timestamp DESC NULLS LAST
        ) AS rn
    FROM order_reviews
    WHERE review_score BETWEEN 1 AND 5
)
SELECT
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date,
    review_answer_timestamp
FROM ranked_reviews
WHERE rn = 1;

-- 5. Aggregate geolocation by zip code prefix to prevent row multiplication on joins
CREATE OR REPLACE VIEW clean_geolocation AS
SELECT
    geolocation_zip_code_prefix,
    ROUND(AVG(geolocation_lat)::NUMERIC, 6) AS avg_lat,
    ROUND(AVG(geolocation_lng)::NUMERIC, 6) AS avg_lng,
    MODE() WITHIN GROUP (ORDER BY geolocation_city) AS representative_city,
    MODE() WITHIN GROUP (ORDER BY geolocation_state) AS representative_state
FROM geolocation
WHERE geolocation_lat IS NOT NULL
  AND geolocation_lng IS NOT NULL
GROUP BY geolocation_zip_code_prefix;