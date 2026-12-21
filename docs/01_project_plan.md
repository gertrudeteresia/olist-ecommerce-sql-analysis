# Project Plan: Olist E-commerce SQL Analysis

## 1. Context
Olist is a Brazilian marketplace that connects small sellers to large online storefronts. The public dataset
covers ~100k orders placed between 2016 and 2018 across 9 relational tables (orders, items, payments,
reviews, customers, sellers, products, geolocation, category translation).

The analysis is written **SQL-first**: every number in the findings comes from a query in `/sql`.
Python is used only to load the CSVs into SQLite, run the queries, and draw charts.

## 2. Objective

1. Where does the money come from, and how is it growing?
2. Are late deliveries hurting customer satisfaction, and where do they happen?
3. Do customers come back, and which customers are worth keeping?
4. Is revenue too concentrated in a few sellers, and which sellers need attention?

## 3. Business questions (each maps to a SQL file)

| ID | Question | File |
|----|----------|------|
| Q1 | Is the dataset trustworthy? (nulls, duplicates, orphan keys, impossible timestamps) | `02_data_quality.sql` |
| Q2 | How do revenue, orders and average order value trend month to month and year over year? | `03_revenue_and_categories.sql` |
| Q3 | Which categories drive revenue? Is it a Pareto distribution? How do category ranks change over time? | `03_revenue_and_categories.sql` |
| Q4 | Which states and payment methods matter most? When do customers order? | `03_revenue_and_categories.sql` |
| Q5 | How often are orders late and how late, overall and by month/state? | `04_delivery_and_reviews.sql` |
| Q6 | Does lateness hurt review scores, and by how much? | `04_delivery_and_reviews.sql` |
| Q7 | Which categories get the worst reviews? Does cross-state shipping slow delivery? | `04_delivery_and_reviews.sql` |
| Q8 | What share of customers buy again, and how quickly? | `05_customers_rfm_cohorts.sql` |
| Q9 | Which RFM segments hold the most revenue? Who is at risk? | `05_customers_rfm_cohorts.sql` |
| Q10 | What do monthly cohort retention curves look like? Does first category or first review predict a repeat purchase? | `05_customers_rfm_cohorts.sql` |
| Q11 | How concentrated is seller revenue? Which sellers are on a watchlist? | `06_sellers_and_geography.sql` |
| Q12 | How does supply (seller state) compare with demand (customer state)? Which categories carry heavy freight? | `06_sellers_and_geography.sql` |

## 4. Metric definitions (keep consistent everywhere)

- **Valid order**: `order_status` not in (`canceled`, `unavailable`).
- **Product revenue**: sum of item `price` on valid orders (excludes freight).
- **GMV incl. freight**: `price + freight_value`.
- **Average order value (AOV)**: product revenue / distinct valid orders.
- **Delivered order**: status `delivered`, with a delivery timestamp not earlier than the purchase timestamp.
- **Late order**: delivery *date* is after the estimated delivery *date* (compared at day level, because the estimate has no time component).
- **Customer**: `customer_unique_id` (`customer_id` changes with every order, so it cannot be used to find repeat buyers).
- **One review per order**: some orders have several reviews, the latest by answer timestamp is kept.
- **RFM snapshot date**: last purchase date in the data + 1 day. Frequency is almost always 1, so the F score is "1 / 2+ orders" rather than quintiles.

## 5. Deliverables

- [ ] `sql/` with 7 documented SQL files (schema, views, data quality, 4 analysis files)
- [ ] `scripts/` for loading, running queries and charting (reproducible in 3 commands)
- [ ] `outputs/query_results/` CSVs and `outputs/figures/` charts
- [ ] `docs/findings.md`: findings and recommendations, each with numbers
- [ ] `README.md`: pitch, question list, how to run, key findings, limitations
- [ ] Pushed to GitHub with a clear commit history

## 6. Schedule for today (about 8 hours)

| Block | Time | Work | Done when |
|-------|------|------|-----------|
| 1 | 1h | Download data, create venv, run `load_data.py`, run Q1 data quality | Row counts match, data quality notes written |
| 2 | 1h | Run Q2-Q4, sanity-check totals | Monthly revenue and category Pareto look right |
| 3 | 1.5h | Run Q5-Q7 | Lateness vs review score table complete |
| 4 | 1.5h | Run Q8-Q10 | RFM segments and cohort table complete |
| 5 | 45m | Run Q11-Q12 | Seller watchlist complete |
| 6 | 1.5h | Generate charts, write `docs/findings.md` | 5+ findings, each with a number and a recommendation |
| 7 | 45m | Polish README, add figures, push | Repo public and README renders correctly |

## 7. Assumptions and limitations

- Data covers 2016-09 to 2018-10. 2016 is sparse and the last months are incomplete, so year-over-year comparisons use Jan-Aug only.
- Reviews are voluntary, so review analysis carries self-selection bias.
- Correlation between lateness and review score is not proof of causation (late orders may also be larger or more complex).
- SQL is written for **SQLite**. Porting to PostgreSQL needs `strftime`/`julianday` replaced with `TO_CHAR`/date subtraction.
- Prices are in Brazilian reais (BRL), with no inflation or currency adjustment.

## 8. Definition of done

A recruiter can open the README, understand the business problem in 30 seconds, see 5+ numbered findings with
charts, and reproduce every result in three commands.
