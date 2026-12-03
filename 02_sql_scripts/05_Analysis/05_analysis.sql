/* ============================================================================
   FILE: 05_analysis.sql
   PROJECT: Brazilian E-Commerce (Olist) - PostgreSQL Analysis
   PURPOSE: Business analysis queries addressing all 7 strategic axes:
            1. Customer Retention & First-Order Experience
            2. Logistics Bottlenecks & Customer Satisfaction (CSAT)
            3. Revenue Mix & Freight-to-Price Friction
            4. Seller Risk & Performance Segmentation
            5. Payments & Installments Impact
            6. Growth Trajectory & Peak Seasonality Pressure
            7. Geographic Supply-Demand Gap & Interstate Friction
============================================================================ */

-- ----------------------------------------------------------------------------
-- AXIS 1: Customer Retention & First-Order Experience
-- Measures repeat purchase rate and compares first-order delay/review score
-- between one-time buyers and repeat buyers.
-- ----------------------------------------------------------------------------
WITH customer_orders AS (
    SELECT
        customer_unique_id,
        order_id,
        order_purchase_timestamp,
        is_late_delivery,
        avg_review_score,
        order_gross_value,
        ROW_NUMBER() OVER (
            PARTITION BY customer_unique_id
            ORDER BY order_purchase_timestamp ASC, order_id ASC
        ) AS order_seq,
        COUNT(*) OVER (PARTITION BY customer_unique_id) AS total_customer_orders
    FROM mart_orders_enriched
    WHERE order_status = 'delivered'
),
first_orders AS (
    SELECT
        customer_unique_id,
        CASE WHEN total_customer_orders > 1 THEN 'Repeat Buyer' ELSE 'One-Time Buyer' END AS buyer_type,
        is_late_delivery AS first_order_late,
        avg_review_score AS first_order_review_score,
        order_gross_value AS first_order_value
    FROM customer_orders
    WHERE order_seq = 1
)
SELECT
    buyer_type,
    COUNT(*) AS customers_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS pct_of_customers,
    ROUND(AVG(CASE WHEN first_order_late THEN 1.0 ELSE 0.0 END) * 100.0, 2) AS first_order_late_pct,
    ROUND(AVG(first_order_review_score)::NUMERIC, 2) AS avg_first_order_score,
    ROUND(AVG(first_order_value)::NUMERIC, 2) AS avg_first_order_value
FROM first_orders
GROUP BY buyer_type
ORDER BY customers_count DESC;


-- ----------------------------------------------------------------------------
-- AXIS 2: Logistics Bottlenecks & Customer Satisfaction (CSAT)
-- Evaluates late delivery rate, seller prep vs. carrier transit lead times,
-- and how delivery timeliness impacts average review scores.
-- ----------------------------------------------------------------------------
SELECT
    CASE
        WHEN delivery_delay_days IS NULL THEN 'Unknown / No Delivery Date'
        WHEN delivery_delay_days <= 0 THEN 'On-Time or Early'
        WHEN delivery_delay_days BETWEEN 0.01 AND 3 THEN 'Slightly Late (1-3 days)'
        WHEN delivery_delay_days BETWEEN 3.01 AND 7 THEN 'Moderately Late (4-7 days)'
        ELSE 'Severely Late (>7 days)'
    END AS delivery_timeliness_bucket,
    COUNT(*) AS delivered_orders,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS pct_of_delivered,
    ROUND(AVG(seller_prep_days)::NUMERIC, 2) AS avg_seller_prep_days,
    ROUND(AVG(carrier_transit_days)::NUMERIC, 2) AS avg_carrier_transit_days,
    ROUND(AVG(total_delivery_days)::NUMERIC, 2) AS avg_total_delivery_days,
    ROUND(AVG(avg_review_score)::NUMERIC, 2) AS avg_review_score,
    ROUND(
        (COUNT(*) FILTER (WHERE avg_review_score <= 2) * 100.0 / NULLIF(COUNT(avg_review_score), 0))::NUMERIC,
        2
    ) AS low_score_1_2_pct
FROM mart_orders_enriched
WHERE order_status = 'delivered'
GROUP BY 1
ORDER BY delivered_orders DESC;


-- ----------------------------------------------------------------------------
-- AXIS 3: Revenue Mix & Freight-to-Price Friction
-- Identifies top revenue-generating categories (Pareto mix) and categories
-- where freight cost represents a heavy burden relative to item price.
-- ----------------------------------------------------------------------------
WITH category_metrics AS (
    SELECT
        product_category_english,
        COUNT(*) AS items_sold,
        COUNT(DISTINCT order_id) AS orders_count,
        ROUND(SUM(price)::NUMERIC, 2) AS product_revenue,
        ROUND(SUM(freight_value)::NUMERIC, 2) AS freight_revenue,
        ROUND(SUM(item_total_value)::NUMERIC, 2) AS gross_merchandise_value,
        ROUND(AVG(item_freight_to_price_ratio)::NUMERIC, 4) AS avg_freight_to_price_ratio
    FROM mart_order_items_enriched
    WHERE order_status IN ('delivered', 'shipped', 'approved', 'invoiced', 'processing')
    GROUP BY product_category_english
    HAVING COUNT(*) >= 50
),
with_total AS (
    SELECT
        *,
        SUM(product_revenue) OVER() AS total_all_categories_revenue
    FROM category_metrics
)
SELECT
    product_category_english,
    items_sold,
    orders_count,
    product_revenue,
    freight_revenue,
    gross_merchandise_value,
    ROUND((product_revenue * 100.0 / NULLIF(total_all_categories_revenue, 0))::NUMERIC, 2) AS revenue_share_pct,
    ROUND(
        SUM(product_revenue * 100.0 / NULLIF(total_all_categories_revenue, 0)) OVER (ORDER BY product_revenue DESC)::NUMERIC,
        2
    ) AS cumulative_revenue_pct,
    avg_freight_to_price_ratio
FROM with_total
ORDER BY product_revenue DESC
LIMIT 20;


-- ----------------------------------------------------------------------------
-- AXIS 4: Seller Risk & Performance Segmentation
-- Segments active sellers by volume, late delivery rate, and low review rate
-- to highlight high-volume operational risks.
-- ----------------------------------------------------------------------------
WITH seller_stats AS (
    SELECT
        seller_id,
        seller_state,
        COUNT(*) AS items_sold,
        COUNT(DISTINCT order_id) AS orders_count,
        ROUND(SUM(price)::NUMERIC, 2) AS total_sales,
        ROUND(AVG(CASE WHEN is_late_delivery THEN 1.0 ELSE 0.0 END) * 100.0, 2) AS late_delivery_pct,
        ROUND(AVG(avg_review_score)::NUMERIC, 2) AS avg_review_score,
        ROUND(
            (COUNT(*) FILTER (WHERE avg_review_score <= 2) * 100.0 / NULLIF(COUNT(avg_review_score), 0))::NUMERIC,
            2
        ) AS low_score_pct
    FROM mart_order_items_enriched
    WHERE order_status = 'delivered'
    GROUP BY seller_id, seller_state
    HAVING COUNT(DISTINCT order_id) >= 20
)
SELECT
    CASE
        WHEN avg_review_score >= 4.2 AND late_delivery_pct <= 8 THEN 'Top Performers'
        WHEN avg_review_score < 3.8 OR late_delivery_pct > 15 THEN 'High Operational Risk'
        ELSE 'Needs Monitoring'
    END AS seller_segment,
    COUNT(*) AS sellers_count,
    SUM(orders_count) AS total_orders,
    ROUND(SUM(total_sales)::NUMERIC, 2) AS total_sales_value,
    ROUND(AVG(late_delivery_pct)::NUMERIC, 2) AS avg_late_pct,
    ROUND(AVG(avg_review_score)::NUMERIC, 2) AS segment_avg_score
FROM seller_stats
GROUP BY 1
ORDER BY total_sales_value DESC;


-- ----------------------------------------------------------------------------
-- AXIS 5: Payments & Installments Impact
-- Examines how payment methods and installment tiers affect average order value
-- (AOV) and order cancellation/unavailability rates.
-- ----------------------------------------------------------------------------
SELECT
    COALESCE(primary_payment_type, 'no_payment') AS payment_type,
    CASE
        WHEN primary_payment_type <> 'credit_card' THEN 'Non-Installment / Single'
        WHEN max_installments = 1 THEN '1 Installment (Upfront)'
        WHEN max_installments BETWEEN 2 AND 6 THEN '2-6 Installments'
        WHEN max_installments BETWEEN 7 AND 12 THEN '7-12 Installments'
        ELSE '13+ Installments'
    END AS installment_tier,
    COUNT(*) AS orders_count,
    ROUND(AVG(order_gross_value)::NUMERIC, 2) AS avg_order_value,
    ROUND(
        (COUNT(*) FILTER (WHERE order_status IN ('canceled', 'unavailable')) * 100.0 / COUNT(*))::NUMERIC,
        2
    ) AS cancel_or_unavailable_pct
FROM mart_orders_enriched
GROUP BY 1, 2
HAVING COUNT(*) >= 30
ORDER BY orders_count DESC;


-- ----------------------------------------------------------------------------
-- AXIS 6: Growth Trajectory & Peak Seasonality Pressure
-- Tracks monthly order volume and revenue growth while testing whether peak
-- months degrade delivery timeliness and customer review scores.
-- ----------------------------------------------------------------------------
SELECT
    order_month,
    COUNT(*) AS total_orders,
    ROUND(SUM(order_gross_value)::NUMERIC, 2) AS monthly_gmv,
    ROUND(
        (AVG(CASE WHEN order_status = 'delivered' AND is_late_delivery THEN 1.0
                 WHEN order_status = 'delivered' AND NOT is_late_delivery THEN 0.0
                 ELSE NULL END) * 100.0)::NUMERIC,
        2
    ) AS delivered_late_pct,
    ROUND(AVG(avg_review_score)::NUMERIC, 2) AS avg_review_score
FROM mart_orders_enriched
GROUP BY order_month
ORDER BY order_month;


-- ----------------------------------------------------------------------------
-- AXIS 7: Geographic Supply-Demand Gap & Interstate Friction
-- Compares intra-state vs. interstate fulfillment on delivery time, late rate,
-- freight burden, and top states with supply-demand imbalance.
-- ----------------------------------------------------------------------------
-- 7A. Intra-state vs. Interstate logistics & freight impact
SELECT
    CASE WHEN is_interstate_order THEN 'Interstate (Cross-State)' ELSE 'Intra-State (Same State)' END AS shipping_scope,
    COUNT(*) AS items_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS share_of_items_pct,
    ROUND(AVG(total_delivery_days)::NUMERIC, 2) AS avg_delivery_days,
    ROUND(AVG(CASE WHEN is_late_delivery THEN 1.0 ELSE 0.0 END) * 100.0, 2) AS late_delivery_pct,
    ROUND(AVG(freight_value)::NUMERIC, 2) AS avg_freight_value,
    ROUND(AVG(item_freight_to_price_ratio)::NUMERIC, 4) AS avg_freight_to_price_ratio
FROM mart_order_items_enriched
WHERE order_status = 'delivered'
GROUP BY is_interstate_order;

-- 7B. State-level demand (customer items) vs. supply (seller items) gap
WITH demand_by_state AS (
    SELECT customer_state AS state_code, COUNT(*) AS customer_demand_items
    FROM mart_order_items_enriched
    GROUP BY customer_state
),
supply_by_state AS (
    SELECT seller_state AS state_code, COUNT(*) AS seller_supply_items
    FROM mart_order_items_enriched
    GROUP BY seller_state
)
SELECT
    COALESCE(d.state_code, s.state_code) AS state_code,
    COALESCE(d.customer_demand_items, 0) AS demand_items,
    COALESCE(s.seller_supply_items, 0) AS supply_items,
    (COALESCE(d.customer_demand_items, 0) - COALESCE(s.seller_supply_items, 0)) AS net_demand_surplus_items,
    ROUND(
        (COALESCE(d.customer_demand_items, 0)::NUMERIC / NULLIF(COALESCE(s.seller_supply_items, 0), 0)),
        2
    ) AS demand_to_supply_ratio
FROM demand_by_state d
FULL OUTER JOIN supply_by_state s
    ON d.state_code = s.state_code
ORDER BY net_demand_surplus_items DESC;