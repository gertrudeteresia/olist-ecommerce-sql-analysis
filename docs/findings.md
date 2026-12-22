# Findings and Recommendations

Every number below comes from a query in `/sql`; the CSV that holds it is named in each **Evidence** line (all in `outputs/query_results/`).
Amounts are in Brazilian reais (BRL). Revenue means item price on non-canceled orders, excluding freight.
The data covers September 2016 to August 2018 (September 2018 has a single order), so year-over-year comparisons use January-August only.


## 1. Growth was volume-driven and stalled in 2018

- **Question:** Is the marketplace growing, and what is driving it?
- **Evidence:** `monthly_revenue_growth.csv`, `yoy_growth_2018_vs_2017.csv`
  - Jan-Aug 2018 revenue: **7.34M BRL** vs **3.08M BRL** in Jan-Aug 2017, a **+138%** increase.
  - Revenue peaked in November 2017 at **1.00M BRL** (+52% on October, 16.4% of 2017 revenue).
  - From January to May 2018, monthly revenue plateaued between 0.84M and 0.99M BRL (no clear upward trend). June-August 2018 averaged 0.86M BRL, **12.7% below** the March-May average.
  - Average order value stayed between **125 and 149 BRL** from February 2017 to August 2018.
- **So what:** Growth came from more orders, not from larger baskets, and it flattened after the November 2017 peak. Both June 2017 (-14.6%) and June 2018 (-13.1%) dipped, so part of the June drop may be seasonal. The difference is that revenue recovered in July and August 2017 (+14.5%, +15.4%) but not in 2018 (+1.7%, -3.3%). The November spike is consistent with Black Friday (24 November 2017), though the data cannot confirm the cause.
- **Recommendation:** Investigate the mid-2018 flattening before planning around it: compare new-customer acquisition against returning demand by month, and check whether seller supply or delivery performance changed over the same period.\

![01_monthly_revenue](../outputs/figures/01_monthly_revenue.png)


## 2. Revenue is spread across categories

- **Question:** Which categories drive revenue, and how concentrated is it?
- **Evidence:** `category_revenue_pareto.csv` (top 9 rows reviewed)
  - Top categories: `health_beauty` 9.31%, `watches_gifts` 8.88%, `bed_bath_table` 7.68%, `sports_leisure` 7.26%, `computers_accessories` 6.70%.
  - The top 5 account for **39.8%** of revenue; the top 9 account for **58.8%**.
  - `watches_gifts` earns 8.88% from 5,604 orders (average item price **200.70 BRL**), while `bed_bath_table` earns 7.68% from 9,399 orders (93.36 BRL).
- **So what:** No single category dominates, so revenue is far less concentrated by category than by seller (see finding 7). Ranking categories by orders and by revenue gives different answers, because price levels differ.
- **Recommendation:** Prioritise seller supply and stock in the top five categories, and track high-price categories such as `watches_gifts` on revenue per order rather than order count.

![02_category_revenue_share](../outputs/figures/02_category_revenue_share.png)

## 3. Late delivery is rare but damages reviews

- **Question:** Do late deliveries hurt customer satisfaction?
- **Evidence:** `delivery_kpis.csv`, `review_score_by_lateness.csv` (late vs on-time figures are order-weighted averages of that file's buckets)
  - **6.77%** of 96,470 delivered orders arrive late, and late orders are on average **10.6 days** past the estimate. On-time orders arrive **13.5 days early** on average.
  - Reviewed late orders (6,381) average **2.27 stars** vs **4.29** for on-time or early orders (89,443).
  - **53.8%** of late orders get a 1-star review, vs **6.6%** of on-time orders. 5-star share: 16.5% vs 62.2%.
  - Score falls with lateness: 4.03 on the estimated date, **3.29** for 1-3 days late, 2.10 for 4-7 days late, **1.70** for 8+ days late (69.8% 1-star).
  - About **74%** of reviewed orders arrive 8 or more days before the estimate.
- **So what:** Late orders are 6.7% of reviewed orders but about 37% of the 1-star reviews on delivered orders, and even a 1-3 day delay lands a full star below the on-time average (3.29 vs 4.29). Delivery estimates look conservative overall. Caveats: reviews are voluntary, and late orders may differ in other ways (distance, seller, product), so this shows a strong association, not proof of cause.
- **Recommendation:** Treat on-time performance as a review-score lever. Send proactive delay notices once an order is at risk of missing its estimate, and set estimates per state from observed delivery times, since a single padded estimate hides regional problems.

![03_review_score_by_lateness](../outputs/figures/03_review_score_by_lateness.png)

## 4. Lateness is concentrated in a few regions

- **Question:** Where do late deliveries happen?
- **Evidence:** `late_rate_by_customer_state.csv` (states with 100+ delivered orders)
  - Highest late rates: Alagoas **21.4%** (24.5 average days), Maranhão **17.4%**, Sergipe **15.2%**, Piauí 13.9%, Ceará 13.8%, Bahia 12.2%.
  - Rio de Janeiro: **12.1%** late across **12,350** orders, roughly 1,500 late orders, second only to São Paulo in absolute volume.
  - São Paulo: **4.5%** late, 8.8 average delivery days, 40,494 orders.
  - Some distant states, such as Amazonas (26.4 average days, 2.8% late), have long delivery times but few late orders, which suggests their estimates already allow for distance.
- **So what:** The Northeast has both slow deliveries and the highest late rates, so its estimates are not calibrated. Rio de Janeiro is a different case: a high-volume state with a high late rate.
- **Recommendation:** Start with Rio de Janeiro for volume impact (carrier and last-mile review) and with Alagoas, Maranhão and Sergipe for estimate calibration.

![04_late_rate_by_customer_state](../outputs/figures/04_late_rate_by_state.png)

## 5. Customers rarely come back

- **Question:** What share of customers buy again?
- **Evidence:** `rfm_segment_summary.csv`, `cohort_retention.csv`, `repeat_rate_by_first_order_category.csv`
  - **2,887 of 94,983** customers (**3.0%**) ordered more than once (the Loyal repeat and Lapsed repeat segments).
  - Month-1 retention averages **0.48%** across 19 cohorts (range 0.22-0.71%); month 3 averages **0.26%**.
  - The November 2017 cohort is the largest at 7,190 customers.
  - Repeat rate by first-purchase category (average 3.05%): `home_appliances` **9.01%** (688 customers), `fashion_bags_accessories` **5.91%** (1,726), `bed_bath_table` 4.49%, `health_beauty` 2.82%, `watches_gifts` 2.12%, `electronics` 1.65%.
- **So what:** The marketplace is an acquisition business: almost all customers buy once. Revenue-leading categories such as `health_beauty` and `watches_gifts` have below-average repeat rates, while smaller categories lead. `home_appliances` rests on a small sample (688 customers), so treat it as a lead to test, not a conclusion.
- **Recommendation:** Test a post-purchase follow-up (recommendations, reminders, vouchers) for first-time buyers, starting with the categories that already repeat more (`fashion_bags_accessories`, `home_appliances`, `furniture_decor`).

![05_cohort_retention](../outputs/figures/05_cohort_retention.png)

## 6. Most revenue sits with one-time, high-spend customers

- **Question:** Which customer segments matter most, and who is worth winning back?
- **Evidence:** `rfm_segment_summary.csv` (94,983 customers, 13.49M BRL)

  | Segment | Customers | % customers | % revenue | Avg spend (BRL) | Avg days since last order |
  |---|---|---|---|---|---|
  | At-risk high-value | 21,073 | 22.2% | **42.0%** | 268.75 | 386 |
  | New high-value | 14,726 | 15.5% | **29.2%** | 267.92 | 141 |
  | Hibernating | 22,950 | 24.2% | 9.5% | 55.81 | 445 |
  | New customer | 22,027 | 23.2% | 9.1% | 55.64 | 139 |
  | Other one-time | 11,320 | 11.9% | 4.7% | 55.54 | 269 |
  | Loyal repeat | 1,857 | 2.0% | 3.7% | 266.56 | 181 |
  | Lapsed repeat | 1,030 | 1.1% | 1.9% | 248.02 | 432 |

  - The two high-value one-time segments are **37.7%** of customers and **71.2%** of revenue.
  - Low-value one-time segments (Hibernating, New customer, Other one-time) are 59.3% of customers and 23.3% of revenue.
- **So what:** Revenue depends on customers who spend about five times as much per order (about 268 vs 56 BRL) but mostly never return. "At-risk" is generous: these customers last ordered about a year ago on average, and retention is very low (finding 5), so expect modest win-back rates.
- **Recommendation:** Run a win-back test on the at-risk high-value group with a holdout group, starting with the top spenders (`at_risk_high_value_top100.csv`). For scale: each 1% reactivated is about 211 customers, or roughly 57,000 BRL at the segment's average spend (a single order each). That is arithmetic for sizing the test, not a forecast.

![06_rfm_segments](../outputs/figures/06_rfm_segments.png)

## 7. Seller revenue is highly concentrated

- **Question:** How dependent is the marketplace on a few sellers, and which sellers need attention?
- **Evidence:** `seller_revenue_deciles.csv`, `watchlist_summary.csv`
  - 3,053 sellers made sales. The **top 10% (306 sellers) generate 67.5%** of revenue, the top 20% generate **82.6%**, and the bottom 50% together generate **3.3%**.
  - Of **634** sellers with 30+ orders, **27 (4.3%)** are on the watchlist (average review below 3.5 **or** more than 20% late). They account for **4.8%** of that group's revenue.
- **So what:** Losing a handful of top sellers would hurt far more than any category change, so seller concentration is a larger risk than category concentration. The watchlist is small, so quality problems among established sellers are limited. The thresholds (3.5 stars, 20% late, 30 orders) are judgement calls and can be tightened.
- **Recommendation:** Set up account management for the top-decile sellers, and review the 27 watchlist sellers individually (`seller_watchlist.csv`), prioritising those with the most revenue.

![07_seller_revenue_deciles](../outputs/figures/07_seller_revenue_deciles.png)
---

## Limitations

- Reviews are voluntary, so satisfaction results carry self-selection bias.
- Lateness and low scores are associated, which does not prove lateness caused them.
- Only the two years from 2017 to mid-2018 are covered, so seasonality cannot be separated from growth with confidence.
- Retention for recent cohorts is cut short, because there is less time to observe a second purchase.
- The dataset has no costs, so everything is revenue, not profit.

## Next steps

- Add product cost data to move from revenue to margin.
- Test whether faster or more accurately estimated delivery improves review scores (needs an experiment or a better design).
- Look at time-to-second-order (`time_to_second_order.csv`) to time follow-up messages.