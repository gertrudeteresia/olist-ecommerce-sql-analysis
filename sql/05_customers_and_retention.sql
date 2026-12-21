-- Q8-Q10: repeat purchase behaviour, RFM segments and monthly cohort retention
-- A "customer" is customer_unique_id. customer_id is regenerated on every order.

-- name: repeat_purchase_rate
WITH cust AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT o.order_id) AS orders
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
)
SELECT
    CASE WHEN orders >= 3 THEN '3+' ELSE CAST(orders AS TEXT) END AS orders_placed,
    COUNT(*)                                                       AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)             AS pct_of_customers
FROM cust
GROUP BY orders_placed
ORDER BY orders_placed;

-- name: time_to_second_order
-- For customers who bought again: how long did it take?
WITH numbered AS (
    SELECT
        c.customer_unique_id,
        o.order_purchase_timestamp AS ts,
        ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                           ORDER BY o.order_purchase_timestamp, o.order_id) AS rn
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
gaps AS (
    SELECT a.customer_unique_id, julianday(b.ts) - julianday(a.ts) AS days_to_second
    FROM numbered a
    JOIN numbered b ON b.customer_unique_id = a.customer_unique_id AND a.rn = 1 AND b.rn = 2
)
SELECT
    CASE
        WHEN days_to_second < 1    THEN '1) same day'
        WHEN days_to_second <= 30  THEN '2) 1-30 days'
        WHEN days_to_second <= 90  THEN '3) 31-90 days'
        WHEN days_to_second <= 180 THEN '4) 91-180 days'
        ELSE                            '5) over 180 days'
    END AS time_to_second_order,
    COUNT(*)                                           AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_repeat_customers
FROM gaps
GROUP BY time_to_second_order
ORDER BY time_to_second_order;

-- name: rfm_segment_summary
-- Segment logic in v_rfm
SELECT
    segment,
    COUNT(*)                                                    AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)          AS pct_of_customers,
    ROUND(SUM(monetary), 0)                                     AS revenue,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS pct_revenue,
    ROUND(AVG(monetary), 2)                                     AS avg_spend,
    ROUND(AVG(frequency), 2)                                    AS avg_orders,
    ROUND(AVG(recency_days), 0)                                 AS avg_days_since_last_order
FROM v_rfm
GROUP BY segment
ORDER BY revenue DESC;

-- name: at_risk_high_value_top100
-- A win-back list: highest one-time spending customers
SELECT
    customer_unique_id,
    frequency,
    ROUND(monetary, 2) AS total_spend,
    recency_days,
    r_score,
    m_score
FROM v_rfm
WHERE segment = 'At-risk high-value'
ORDER BY monetary DESC
LIMIT 100;

-- name: cohort_retention
-- Monthly cohorts by first purchase month. month_index 0 is the cohort month.
-- retention = share of the cohort that placed at least one order in that calendar month.
-- 2016 cohorts are tiny and excluded. Recent cohorts have fewer months of history (right-censored).
WITH customer_months AS (
    SELECT DISTINCT
        c.customer_unique_id,
        strftime('%Y-%m', o.order_purchase_timestamp) AS order_month
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
firsts AS (
    SELECT customer_unique_id, MIN(order_month) AS cohort_month
    FROM customer_months
    GROUP BY customer_unique_id
),
activity AS (
    SELECT
        f.cohort_month,
        (CAST(SUBSTR(cm.order_month, 1, 4) AS INTEGER) - CAST(SUBSTR(f.cohort_month, 1, 4) AS INTEGER)) * 12
            + CAST(SUBSTR(cm.order_month, 6, 2) AS INTEGER) - CAST(SUBSTR(f.cohort_month, 6, 2) AS INTEGER)
            AS month_index,
        COUNT(DISTINCT cm.customer_unique_id) AS active_customers
    FROM customer_months cm
    JOIN firsts f ON f.customer_unique_id = cm.customer_unique_id
    GROUP BY f.cohort_month, month_index
),
sizes AS (
    SELECT cohort_month, active_customers AS cohort_size
    FROM activity
    WHERE month_index = 0
)
SELECT
    a.cohort_month,
    a.month_index,
    a.active_customers,
    s.cohort_size,
    ROUND(100.0 * a.active_customers / s.cohort_size, 2) AS retention_pct
FROM activity a
JOIN sizes s ON s.cohort_month = a.cohort_month
WHERE a.cohort_month >= '2017-01'
  AND a.month_index BETWEEN 0 AND 12
ORDER BY a.cohort_month, a.month_index;

-- name: repeat_rate_by_first_order_category
-- Does the category of a customer's first purchase predict a second purchase?
WITH ranked AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                           ORDER BY o.order_purchase_timestamp, o.order_id) AS rn
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
totals AS (
    SELECT customer_unique_id, MAX(rn) AS total_orders
    FROM ranked
    GROUP BY customer_unique_id
),
first_cat AS (
    SELECT r.customer_unique_id, i.category
    FROM ranked r
    JOIN v_items_enriched i ON i.order_id = r.order_id AND i.order_item_id = 1
    WHERE r.rn = 1
)
SELECT
    fc.category,
    COUNT(*) AS customers,
    ROUND(100.0 * AVG(CASE WHEN t.total_orders >= 2 THEN 1.0 ELSE 0 END), 2) AS repeat_rate_pct
FROM first_cat fc
JOIN totals t ON t.customer_unique_id = fc.customer_unique_id
GROUP BY fc.category
HAVING COUNT(*) >= 300
ORDER BY repeat_rate_pct DESC;

-- name: repeat_rate_by_first_order_review
-- Does a bad first experience reduce the chance of coming back?
WITH ranked AS (
    SELECT
        c.customer_unique_id,
        o.order_id,
        ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                           ORDER BY o.order_purchase_timestamp, o.order_id) AS rn
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
totals AS (
    SELECT customer_unique_id, MAX(rn) AS total_orders
    FROM ranked
    GROUP BY customer_unique_id
)
SELECT
    r.review_score AS first_order_review_score,
    COUNT(*)       AS customers,
    ROUND(100.0 * AVG(CASE WHEN t.total_orders >= 2 THEN 1.0 ELSE 0 END), 2) AS repeat_rate_pct
FROM ranked k
JOIN v_order_reviews_dedup r ON r.order_id = k.order_id
JOIN totals t ON t.customer_unique_id = k.customer_unique_id
WHERE k.rn = 1
GROUP BY r.review_score
ORDER BY r.review_score;