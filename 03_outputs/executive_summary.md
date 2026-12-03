EXECUTIVE SUMMARY & DECISION RECOMMENDATIONS
Project: Brazilian E-Commerce (Olist) End-to-End SQL Analytics (olist_ecommerce)
Coverage: September 2016 – October 2018 (99,441 Orders | 96,096 Unique Customers | 9 Tables)

1.Customer Retention & First-Order Experience

Finding: 97.00% of delivered-order customers (90,557) are one-time buyers, while only 3.00% (2,801) are repeat buyers. First-order late delivery is 8.19% for one-time buyers vs. 6.85% for repeat buyers, and average first-order review score is 4.15 vs. 4.23.

Business Diagnosis: Low repeat purchase rate is not driven solely by first-order delivery failures; category purchase cycles and lack of post-purchase retention loops play a major role.

Actionable Recommendations:

Launch targeted post-delivery incentives (time-bound vouchers or category cross-sell prompts) right after a 4–5 star delivered order.

Segment repeat-prone categories (e.g., health_beauty, bed_bath_table, pet_shop) for lifecycle retention campaigns rather than spending uniform remarketing budget on long-cycle durable items.

2.Logistics Bottlenecks & Customer Satisfaction (CSAT)

Finding: 91.89% (88,650) of delivered orders arrive on time or early with an average review score of 4.30 and only 9.15% low ratings (1–2 stars). For severely late orders (>7 days, 3,341 orders / 3.46%), average review score collapses to 1.73 and low ratings jump to 78.43%.

Root Cause: In severely late orders, average seller preparation rises to 6.14 days (vs. 2.63 days on-time), while carrier transit surges to 35.81 days (vs. 7.91 days)—showing that carrier transit is the primary bottleneck compounded by seller dispatch delays.

Actionable Recommendations:

Audit carrier SLAs and transit routes where carrier_transit_days diverges sharply from estimates, and dynamically adjust promised delivery windows (order_estimated_delivery_date) for long-haul routes.

Enforce automated dispatch alerts when seller_prep_days approaches SLA limits.

3.Revenue Mix & Freight-to-Price Friction

Finding: Top categories lead revenue (health_beauty at 1,255,695, watches_gifts at 1,198,185, bed_bath_table at 1,035,964, sports_leisure at 979,740.90), with the top 20 categories accounting for roughly 82.86% of cumulative product revenue. Meanwhile, telephony (0.5063) and housewares (0.4018) carry heavy average freight-to-price ratios.

Business Diagnosis: High freight-to-price ratios erode checkout conversion and price competitiveness on lower-priced or bulky/fragile items.

Actionable Recommendations:

Introduce multi-item cart bundling or minimum order thresholds on high-freight-ratio categories (telephony, housewares) to dilute per-item shipping cost.

Prioritize merchandising and co-marketing on high-revenue, healthier-margin categories (watches_gifts at 0.1703 freight ratio, health_beauty, sports_leisure).

4.Seller Risk & Performance Segmentation

Finding: Among sellers with >= 20 delivered orders, 152 sellers fall into High Operational Risk (12,309 orders, 1,550,669.21 sales value), averaging 14.51% late deliveries and a 3.68 review score, compared to 273 Top Performers (3.51% late rate, 4.42 score) and 379 Needs Monitoring sellers (6,168,030.84 sales value).

Business Diagnosis: A concentrated subset of sellers generates material GMV while degrading marketplace trust and CSAT.

Actionable Recommendations:

Place high-risk sellers on structured improvement plans with temporary order caps or mandatory carrier/prep SLAs.

Promote Top Performers with badge visibility and preferred placement while coaching Needs Monitoring sellers before they slip into high risk.

5.Payments & Installments Impact

Finding: Credit card installments strongly lift Average Order Value (AOV): from 100.04 (1 Installment) to 154.14 (2–6 Installments), 331.87 (7–12 Installments), and 413.76 (13+ Installments), while cancellation/unavailability rates stay low (1.08%–1.27%). voucher shows the highest cancellation/unavailability rate at 3.62% (111.63 AOV).

Business Diagnosis: Installment flexibility unlocks higher-ticket baskets without triggering elevated order cancellation risk.

Actionable Recommendations:

Highlight 7–12 and 13+ installment options on higher-ticket product pages to raise AOV.

Investigate voucher order cancellations/unavailability (3.62%) to fix stock reservation or voucher redemption friction.

6.Growth Trajectory & Peak Seasonality Pressure

Finding: Order volume surged in November 2017 (Black Friday peak) to 7,544 orders (1,179,143.77 GMV), with late deliveries rising to 14.31% and review score dipping to 3.91 (vs. October 2017: 4,631 orders, 5.29% late, 4.13 score). Another operational spike occurred in February–March 2018 (15.99% and 21.36% late rates; 3.83 and 3.75 review scores), followed by stabilization in April–August 2018 (6,167–6,939 monthly orders). Late tail months (2018-09 and 2018-10) contain minimal orders (16 and 4) with low scores (1.78 and 1.33) reflecting dataset cutoff/incomplete late records.

Business Diagnosis: Rapid volume spikes stress fulfillment and carrier capacity, causing temporary CSAT drops.

Actionable Recommendations:

Pre-allocate carrier capacity, seller inventory buffers, and realistic delivery estimates ahead of November peaks and Q1 seasonal surges.

Exclude sparse tail cutoffs (2018-09 / 2018-10) when reporting ongoing monthly operational trends.

7.Geographic Supply-Demand Gap & Interstate Friction

Finding: Supply is heavily concentrated in SP (80,342 supply items vs. 47,449 demand items; net surplus -32,893; demand-to-supply ratio 0.59) and PR (8,671 supply vs. 5,740 demand; ratio 0.66). Large demand surpluses appear in RJ (+9,761 net demand, ratio 3.03), MG (+4,302, ratio 1.49), RS (+4,036, ratio 2.84), BA (+3,156, ratio 5.91), and high-ratio/low-supply states such as PA (135.00), AM (55.00), PI (45.17), SE (38.50), alongside zero-supply states (AL, TO, AP, RR).

Business Diagnosis: Heavy reliance on shipments originating outside high-demand states increases transit time and shipping friction.

Actionable Recommendations:

Recruit local sellers in high-demand deficit states (RJ, MG, RS, BA) and evaluate regional fulfillment/hub strategies for distant/high-ratio markets.