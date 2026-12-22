# Olist E-commerce: SQL Business Analysis

**An SQL-first analysis of ~100k Brazilian marketplace orders: revenue drivers, delivery performance, customer retention and seller risk.**

Every number in this project comes from a query in [`/sql`](sql/). Python is used only to load the data, run the queries and draw charts.

## Project summary

This project analyses about 100,000 orders from Olist, a Brazilian online marketplace, to find out where revenue comes from, how well deliveries perform, whether customers come back, and how dependent the platform is on a few sellers.

I loaded the eight source tables into SQLite and audited the data quality. I then built reusable views that fix the metric definitions and answered 12 business questions in SQL, using CTEs, window functions, RFM scoring and cohort retention. Python is used only to load the data, run the queries and draw the charts.

**Headline result:** late deliveries are rare (6.8% of orders) but cut the average review score from 4.3 to 2.3 stars. Only 3% of customers ever order twice, and the top 10% of sellers earn 67.5% of revenue.

| | |
|---|---|
| **Data** | Olist Brazilian e-commerce dataset (Kaggle), Sep 2016 to Oct 2018, 8 tables |
| **Database** | SQLite |
| **Tools** | SQL, Python (pandas, matplotlib, seaborn), Jupyter |
| **Scope** | 12 questions across data quality, revenue, delivery, customers and sellers |
| **Deliverables** | Query files, reusable views, charts, ERD, data quality report, findings write-up |

## Data model

![Entity relationship diagram](docs/erd.png)

The diagram shows how the eight tables connect. `order_items` links orders, products and sellers.
Relationships are logical joins; foreign keys are not enforced because the source data contains a few orphan rows.
A customer is identified by `customer_unique_id`, since `customer_id` changes with every order.

Diagram source: [`docs/erd.dbml`](docs/erd.dbml). Paste it into [dbdiagram.io](https://dbdiagram.io) to view or edit it.

## Business problem

Olist connects small sellers to large online storefronts. As an analyst on the operations and growth team, I set out to answer four questions:

1. **Growth:** Where does revenue come from, and how is it trending?
2. **Delivery:** Are late deliveries hurting customer satisfaction, and where do they happen?
3. **Retention:** Do customers come back, and which customers are worth keeping?
4. **Sellers:** Is revenue too concentrated, and which sellers need attention?

## Business questions (each maps to a SQL file)

| ID | Question | File |
|----|----------|------|
| Q1 | Is the dataset trustworthy? (nulls, duplicates, orphan keys, impossible timestamps) | `02_data_quality.sql` |
| Q2 | How do revenue, orders and average order value trend month to month and year over year? | `03_revenue_and_categories.sql` |
| Q3 | Which categories drive revenue? Is it a Pareto distribution? How do category ranks change over time? | `03_revenue_and_categories.sql` |
| Q4 | Which states and payment methods matter most? When do customers order? | `03_revenue_and_categories.sql` |
| Q5 | How often are orders late and how late, overall and by month/state? | `04_delivery_and_reviews.sql` |
| Q6 | Does lateness hurt review scores, and by how much? | `04_delivery_and_reviews.sql` |
| Q7 | Which categories get the worst reviews? Does cross-state shipping slow delivery? | `04_delivery_and_reviews.sql` |
| Q8 | What share of customers buy again, and how quickly? | `05_customers_and_retention.sql` |
| Q9 | Which RFM segments hold the most revenue? Who is at risk? | `05_customers_and_retention.sql` |
| Q10 | What do monthly cohort retention curves look like? Does first category or first review predict a repeat purchase? | `05_customers_and_retention.sql` |
| Q11 | How concentrated is seller revenue? Which sellers are on a watchlist? | `06_sellers.sql` |
| Q12 | How does supply (seller state) compare with demand (customer state)? Which categories carry heavy freight? | `06_sellers.sql` |


## Key findings

Full evidence, file references and recommendations are in [`docs/findings.md`](docs/findings.md).

1. **Growth was volume-driven and stalled in 2018.** Jan-Aug 2018 revenue was 7.34M BRL, up 138% on Jan-Aug 2017 (3.08M). But monthly revenue plateaued between 0.84M and 0.99M BRL from January to May 2018, then Jun-Aug averaged 12.7% below Mar-May. Average order value stayed in a narrow 125-149 BRL band, so the growth came from more orders, not bigger baskets.
2. **Revenue is spread across categories, not concentrated.** No category holds more than 9.3% of revenue (health_beauty), and the top 5 together make up 39.8%. `watches_gifts` earns 8.9% from fewer orders than `bed_bath_table`, thanks to a 200.70 BRL average item price.
3. **Late delivery is rare but costly.** 6.77% of orders arrive late, and those average 2.27 stars against 4.29 for on-time orders. 53.8% of late orders get a 1-star review vs 6.6% otherwise. Scores fall further the later the order arrives: 3.29 for 1-3 days late, 1.70 for 8+ days late.
4. **Lateness is a regional problem.** Alagoas (21.4%), Maranhão (17.4%) and Sergipe (15.2%) have the highest late rates, versus 4.5% in São Paulo. Rio de Janeiro is notable for volume: 12.1% late across 12,350 orders. Estimates look padded overall: on-time orders arrive 13.5 days early on average.
5. **Customers rarely come back.** Only 3.0% of customers (2,887 of 94,983) ordered more than once, and month-1 cohort retention averages just 0.48%. Repeat rates differ by first category: 9.0% for `home_appliances` and 5.9% for `fashion_bags_accessories`, against 2.8% for `health_beauty`.
6. **Most revenue sits with one-time, high-spend customers.** Customers in the top two spend quintiles who bought once are 37.7% of customers but 71.2% of revenue. The "at-risk high-value" group alone is 21,073 customers and 42.0% of revenue, a clear win-back test audience.
7. **Seller revenue is highly concentrated.** The top 10% of sellers (306) generate 67.5% of revenue and the top 20% generate 82.6%. Only 27 of 634 sellers with 30+ orders breach the quality watchlist thresholds (average review below 3.5 or over 20% late).

![Monthly revenue](outputs/figures/01_monthly_revenue.png)

![Review score by lateness](outputs/figures/03_review_score_by_lateness.png)

![Late rate by state](outputs/figures/04_late_rate_by_state.png)

![Cohort retention](outputs/figures/05_cohort_retention.png)

![RFM segments](outputs/figures/06_rfm_segments.png)

## Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) on Kaggle (orders, items, payments, reviews, customers, sellers, products; 2016-2018).
The geolocation file is part of the download but is not used in this analysis.

## SQL techniques demonstrated

| Technique | Where |
|-----------|-------|
| Multi-table joins (6+ tables) and fan-out control | `01_views.sql`, `04_delivery_and_reviews.sql` |
| CTEs, including chained CTEs | all analysis files |
| Window functions: `LAG`, `ROW_NUMBER`, `DENSE_RANK`, `NTILE`, running and rolling `SUM`/`AVG` | `03`, `04`, `05`, `06` |
| Deduplication with `ROW_NUMBER() OVER (PARTITION BY ...)` | `v_order_reviews_dedup` |
| Median without a `MEDIAN()` function | `04_delivery_and_reviews.sql` |
| RFM scoring and customer segmentation | `v_rfm`, `05_customers_and_retention.sql` |
| Cohort retention analysis | `05_customers_and_retention.sql` |
| Pareto / concentration analysis | `03`, `06` |
| Data quality audit (nulls, orphans, impossible dates) | `02_data_quality.sql` |
| Reusable views encoding metric definitions | `01_views.sql` |

## Project structure

```
olist-ecommerce-sql-analysis/
├── data/
│   ├── raw/
│   │   ├── .gitkeep
│   │   └── 9 Kaggle CSVs          customers, geolocation, order_items, order_payments,
│   │                              order_reviews, orders, products, sellers,
│   │                              product_category_name_translation
│   └── olist.db                   created by load_data.ipynb

│
├── docs/
│   ├── data_quality.md
│   ├── erd.dbml
│   ├── erd.png
│   └── findings.md
│
├── notebooks/
│   ├── load_data.ipynb
│   ├── make_charts.ipynb
│   └──run_queries.ipynb 
│
├── outputs/
│   ├── figures/
│   │   ├── .gitkeep      
│   │   ├── 01_monthly_revenue.png
│   │   ├── 02_category_revenue_share.png
│   │   ├── 03_review_score_by_lateness.png
│   │   ├── 04_late_rate_by_state.png
│   │   ├── 05_cohort_retention.png
│   │   ├── 06_rfm_segments.png
│   │   └── 07_seller_revenue_deciles.png
│   └── query_results/            
│       ├── 02_data_quality/
│       ├── 03_revenue_and_categories/
│       ├── 04_delivery_and_reviews/
│       ├── 05_customers_and_retention/
│       └── 06_sellers/
│
├── sql/
│   ├── 00_schema.sql
│   ├── 01_views.sql
│   ├── 02_data_quality.sql
│   ├── 03_revenue_and_categories.sql
│   ├── 04_delivery_and_reviews.sql
│   ├── 05_customers_and_retention.sql
│   └── 06_sellers.sql
│
├── .gitignore
├── README.md
└── requirements.txt
```

## How to reproduce

```bash
git clone https://github.com/gertrudeteresia/olist-ecommerce-sql-analysis.git
cd olist-ecommerce-sql-analysis
python -m venv .venv && source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt

# download the 9 CSVs from Kaggle into data/raw/, then:
jupyter nbconvert --to notebook --execute --inplace notebooks/load_data.ipynb     # builds data/olist.db
jupyter nbconvert --to notebook --execute --inplace notebooks/run_queries.ipynb   # builds views, writes outputs/query_results/
jupyter nbconvert --to notebook --execute --inplace notebooks/make_charts.ipynb   # writes outputs/figures/
```

You can also open `data/olist.db` in DB Browser for SQLite and run any file in `/sql` by hand.

## Methodology notes

- **Customer** means `customer_unique_id`; `customer_id` changes with every order.
- **Revenue** is item price (freight excluded) on orders that are not canceled or unavailable. This includes orders still in progress, such as shipped or invoiced ones.
- **Late** means the delivery date is after the estimated date, compared at day level.
- Orders can have several reviews; the latest is kept so each order counts once.
- Joining items to payments directly would multiply rows, so both are aggregated to one row per order first.

## Limitations

- Reviews are voluntary, so satisfaction results carry self-selection bias.
- Lateness and low scores are correlated, which does not prove lateness caused them.
- 2016 is sparse and the last months of 2018 are incomplete; year-over-year comparisons use Jan-Aug only.
- Retention for recent cohorts is cut short because there is less time to observe a second purchase.
- Amounts are in BRL with no inflation adjustment. SQL is written for SQLite.

## Author

**Gertrude Teresia**

[![GitHub](https://img.shields.io/badge/GitHub-gertrudeteresia-181717?logo=github&logoColor=white)](https://github.com/gertrudeteresia)[![LinkedIn](https://img.shields.io/badge/LinkedIn-Gertrude%20Teresia-0A66C2?logo=linkedin&logoColor=white)](https://linkedin.com/in/gertrude-teresia-52b431237)