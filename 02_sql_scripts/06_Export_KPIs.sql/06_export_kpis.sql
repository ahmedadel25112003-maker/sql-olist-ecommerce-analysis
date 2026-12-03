/* ============================================================================
   FILE: 06_export_kpis.sql
   PROJECT: Brazilian E-Commerce (Olist) - PostgreSQL Analysis
   PURPOSE: Create clean, BI-ready KPI views for all 7 strategic axes so each
            can be exported directly to CSV inside outputs/kpis/.
============================================================================ */

-- 1. KPI View: Customer Retention & First-Order Experience
CREATE OR REPLACE VIEW kpi_01_customer_retention AS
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

-- 2. KPI View: Logistics Bottlenecks & CSAT
CREATE OR REPLACE VIEW kpi_02_logistics_csat AS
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

-- 3. KPI View: Category Revenue Mix & Freight Friction (All categories >= 50 items)
CREATE OR REPLACE VIEW kpi_03_category_revenue_freight AS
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
ORDER BY product_revenue DESC;

-- 4. KPI View: Seller Risk & Performance Segmentation
CREATE OR REPLACE VIEW kpi_04_seller_risk_segments AS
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

-- 5. KPI View: Payments & Installments Impact
CREATE OR REPLACE VIEW kpi_05_payments_installments AS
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

-- 6. KPI View: Monthly Growth & Seasonality Pressure
CREATE OR REPLACE VIEW kpi_06_monthly_growth_seasonality AS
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

-- 7. KPI View: Geographic Supply-Demand Gap by State
CREATE OR REPLACE VIEW kpi_07_geo_supply_demand AS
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

