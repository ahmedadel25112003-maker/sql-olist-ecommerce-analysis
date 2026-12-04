# Olist Brazilian E-Commerce: End-to-End SQL Analytics (PostgreSQL)

An end-to-end analysis of the Olist Brazilian E-Commerce dataset in PostgreSQL: **99,441 orders, 96,096 unique customers, 9 tables, September 2016 to October 2018.**
The project goes from raw tables to business recommendations across **7 strategic axes**, using non-destructive cleaning views and BI-ready KPI views.

## Key Takeaways

| Axis | Finding |
|---|---|
| Retention | 97.00% of customers with delivered orders (90,557) bought only once; 3.00% (2,801) came back. |
| Logistics & CSAT | Orders delivered more than 7 days late (3.46% of delivered orders) average **1.73 stars**, and 78.43% of them get 1-2 stars. Carrier transit time is the main driver: 35.81 days vs 7.91 for on-time orders. |
| Revenue & Freight | Top revenue categories: health_beauty, watches_gifts, bed_bath_table, sports_leisure. Highest freight-to-price ratios: telephony (0.5063), housewares (0.4018). |
| Sellers | 152 high-risk sellers (12,309 orders, 1,550,669.21 in sales) average 14.51% late deliveries and a 3.68 review score. |
| Payments | Credit card AOV grows from 100.04 (1 installment) to 331.87 (7-12) and 413.76 (13+). Voucher orders show a 3.62% cancellation/unavailability rate. |
| Seasonality | November 2017 peaked at 7,544 orders (1,179,143.77 GMV) with 14.31% late deliveries and a 3.91 review score. Late-delivery strain continued in Feb-Mar 2018. |
| Geography | Supply is concentrated in SP (80,342 supply items vs 47,449 demand items, ratio 0.59) and PR (0.66). RJ (+9,761), MG (+4,302), RS (+4,036) and BA (+3,156) have net demand surpluses. |

## Visual Highlights

### Data model
![ERD](03_outputs/Images/01_erd.png)
The 9 source tables and their relationships.

### Late delivery vs review score
![Late delivery vs review score](03_outputs/Images/02_delivery_vs_reviews.png)
Reviews collapse once an order is more than 7 days late.

### Seller risk segmentation
![Seller segments](03_outputs/Images/03_seller_segments.png)
High-risk sellers average 14.51% late deliveries and a 3.68 review score.

### Monthly growth and seasonality
![Monthly trend](03_outputs/Images/04_monthly_trend.png)
November 2017 peaked at 7,544 orders with 14.31% late deliveries.
## The 7 Business Axes

1. **Customer Retention & First-Order Experience:** repeat purchase rate, and how first-order delay and review score differ between one-time and repeat buyers.
2. **Logistics Bottlenecks & CSAT:** how delay affects reviews, separating seller preparation time from carrier transit time.
3. **Revenue Mix & Freight-to-Price Friction:** category revenue contribution and categories where shipping is heavy relative to item price.
4. **Seller Risk & Performance:** sellers segmented by order volume, late-delivery rate and review score.
5. **Payments & Installments:** effect of payment method and installment tier on AOV and cancellation/unavailability.
6. **Growth & Peak Seasonality:** monthly orders and GMV alongside delays and review scores in peak periods.
7. **Geographic Supply-Demand Gap:** demand vs seller supply by state, and intra-state vs interstate shipping.

## Project Structure

```
olist-sql-analytics/
├── 01_explore.sql        # row counts, date range, unique entities, payment methods
├── 02_profiling.sql      # missing timestamps, chronological anomalies, duplicate review IDs, untranslated categories, outliers
├── 03_cleaning.sql       # non-destructive clean_* views (raw tables stay untouched)
├── 04_shaping.sql        # mart_orders_enriched, mart_order_items_enriched (lead times, freight ratio, installment tiers, geography)
├── 05_analysis.sql       # queries for the 7 axes
├── 06_export_kpis.sql    # kpi_01_* to kpi_07_* views for CSV export
├── outputs/
│   ├── executive_summary.md
│   ├── kpis/             # exported KPI CSVs
│   └── screenshots/
└── README.md
```

## Design Decisions

- **Non-destructive cleaning:** anomalies are handled in `clean_*` views, so the raw tables can always be re-checked.
- **Two layers of views:** cleaning views first, then analytical marts, so each analysis query stays short.
- **Dedicated KPI views:** each axis has a `kpi_*` view that exports directly to CSV for BI tools.

## How to Reproduce

1. Create a PostgreSQL database named `olist_ecommerce` and load the 9 raw Olist tables (respect foreign-key order).
2. Run the scripts in order: `01_explore.sql` to `06_export_kpis.sql`.
3. Export `kpi_01` to `kpi_07` to `outputs/kpis/`.
4. Read `outputs/executive_summary.md` for the full recommendations.

Data Source

Olist Brazilian E-Commerce Public Dataset on Kaggle: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce

