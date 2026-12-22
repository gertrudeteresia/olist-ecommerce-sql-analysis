# Data Quality Report

Before any business analysis, I checked whether the Olist data can be trusted. All checks are in [`sql/02_data_quality.sql`](sql/02_data_quality.sql) and run against `data/olist.db`.

**Bottom line:** the data is in good shape. Row counts match the published dataset, key relationships hold, and the problems found affect well under 1% of orders each. No rows were deleted. The few issues are handled by exclusions or de-duplication in the analysis views, listed below.

## 1. Scope

| Item | Result |
|---|---|
| Tables loaded | 8 (customers, orders, order_items, payments, reviews, products, sellers, category_translation) |
| Total orders | 99,441 |
| Order period | 4 Sep 2016 to 17 Oct 2018 |
| Months with orders | 25 of the 26 in that span (no orders in Nov 2016) |

Row counts match the published dataset for every table: customers 99,441, orders 99,441, order_items 112,650, payments 103,886, reviews 99,224, products 32,951, sellers 3,095 and category_translation 71.

## 2. Summary of checks

| Check | Result | Share | Impact |
|---|---|---|---|
| Orders not delivered (shipped, canceled, unavailable, invoiced, processing, created, approved) | 2,963 | 2.98% of orders | Medium: excluded from delivery metrics |
| Delivered orders with no delivery date | 8 | 0.01% of delivered | Low |
| Delivered orders with no approval date | 14 | 0.01% of delivered | Low |
| Delivered orders with no carrier date | 2 | under 0.01% | Low |
| Delivered to customer before handed to carrier | 23 | 0.02% of delivered | Low |
| Delivered or approved before purchase | 0 | | None |
| Estimated delivery before purchase | 0 | | None |
| Orders with more than one review | 547 | 0.55% of reviewed orders | Medium: double-counts on a naive join |
| Delivered orders with no review | 646 | 0.67% of delivered | Low |
| Orders with no items | 775 | 0.78% of orders | Low |
| Orders with no payment | 1 | under 0.01% | Low |
| Order items without a matching order | 0 | | None |
| Order items with an unknown product | 0 | | None |
| Products with no category | 610 | 1.9% of products | Low |
| Categories missing an English translation | 2 | | Low |
| Payment differs from items + freight by over 1 BRL | 249 | 0.25% of orders | Low |
| Non-positive prices | 0 | | None |
| Items with zero freight | 383 | 0.34% of items | Low |

## 3. Findings and how the analysis handles them

**Order status.** 97.02% of orders (96,478) are delivered. Orders in other statuses have empty delivery dates by design, for example all 1,107 shipped orders. They are not errors.
*Handling:* delivery metrics use `v_orders_delivered`, which also drops the 8 delivered orders with no delivery date (96,470 orders remain). Customer and retention queries exclude canceled and unavailable orders.

**Duplicate reviews.** 547 orders have two or three reviews (543 with two, 4 with three). A plain join from orders to reviews would count those orders more than once.
*Handling:* review analysis uses `v_order_reviews_dedup`, which keeps one review per order.

**Timeline errors.** No order was delivered or approved before it was purchased. 23 orders show customer delivery before carrier hand-off, most likely a recording error. It is too small to affect the results.
*Handling:* kept, and flagged here.

**Missing dates on delivered orders.** The 14 missing approval dates, 2 missing carrier dates and 8 missing delivery dates are isolated recording gaps.
*Handling:* the 8 orders with no delivery date are left out of delivery-time calculations. The rest don't affect any metric.

**Coverage gaps.** 775 orders have no item rows, so they contribute no revenue. 646 delivered orders were never reviewed, which means review averages describe reviewers and not every customer.
*Handling:* kept. Revenue comes from item prices, so orders without items add nothing, and review metrics filter on reviews that exist.

**Payments.** 99.75% of orders have a payment total within 1 BRL of items plus freight. The 249 that differ (232 paid more, 17 paid less) are consistent with instalment interest, vouchers and rounding.
*Handling:* revenue is calculated from item prices (`order_items`), not from payment values, so these differences do not affect it.

**Products and categories.** 610 products have no category and 2 categories have no English translation.
*Handling:* rows are kept. Products with no category are grouped under "unknown", and the 2 untranslated categories keep their Portuguese names.

**Prices.** There are no zero or negative prices. Prices range from 0.85 to 6,735.00 BRL, with an average of 120.65. The maximum is a high-value item and not an error. 383 items have zero freight, which is plausible for free-shipping offers.
*Handling:* kept, with no capping.

## 4. Limitations to keep in mind

- **Uneven time coverage.** There are no orders in Nov 2016, and 2016 and the last months of 2018 have very few orders. Trend charts therefore use Jan 2017 to Aug 2018.
- **Recent cohorts are incomplete.** Customers acquired late in the period have had less time to come back, so their retention is understated.
- **Repeat purchases are rare.** Most customers placed one order, so repeat-purchase and retention percentages rest on small groups.
- **No ground truth.** These checks find internal inconsistencies, but they can't confirm that the original data was recorded correctly.

## 5. How to reproduce

1. Run `notebooks/01_load_data.ipynb` to build `data/olist.db`.
2. Run `sql/01_views.sql` to create the views.
3. Run the queries in `sql/02_data_quality.sql`, or run `notebooks/run_queries.ipynb` to export every result to `outputs/query_results/`.