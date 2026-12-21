-- delivery_and_reviews
-- Q5-Q7: delivery performance and its link to customer satisfaction
-- Uses v_orders_delivered (delivered orders only) and v_order_reviews_dedup (1 review per order)

-- name: delivery_kpis
SELECT
    COUNT(*)                                                         AS delivered_orders,
    ROUND(AVG(delivery_days), 1)                                     AS avg_delivery_days,
    ROUND(100.0 * AVG(is_late), 2)                                   AS late_pct,
    ROUND(AVG(CASE WHEN is_late = 1 THEN days_vs_estimate END), 1)   AS avg_days_late_when_late,
    ROUND(AVG(CASE WHEN is_late = 0 THEN -days_vs_estimate END), 1)  AS avg_days_early_when_on_time
FROM v_orders_delivered;

-- name: median_delivery_days
-- built with ROW_NUMBER and COUNT
WITH ranked AS (
    SELECT delivery_days,
           ROW_NUMBER() OVER (ORDER BY delivery_days) AS rn,
           COUNT(*) OVER ()                           AS cnt
    FROM v_orders_delivered
)
SELECT ROUND(AVG(delivery_days), 1) AS median_delivery_days
FROM ranked
WHERE rn IN ((cnt + 1) / 2, (cnt + 2) / 2);

-- name: late_rate_by_month
SELECT
    purchase_month,
    COUNT(*)                        AS delivered_orders,
    ROUND(AVG(delivery_days), 1)    AS avg_delivery_days,
    ROUND(100.0 * AVG(is_late), 1)  AS late_pct
FROM v_orders_delivered
GROUP BY purchase_month
ORDER BY purchase_month;

-- name: late_rate_by_customer_state
-- States with at least 100 delivered orders, worst first
SELECT
    customer_state,
    COUNT(*)                        AS delivered_orders,
    ROUND(AVG(delivery_days), 1)    AS avg_delivery_days,
    ROUND(100.0 * AVG(is_late), 1)  AS late_pct
FROM v_orders_delivered
GROUP BY customer_state
HAVING COUNT(*) >= 100
ORDER BY late_pct DESC;

-- name: review_score_distribution
SELECT
    review_score,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_reviews
FROM v_order_reviews_dedup
GROUP BY review_score
ORDER BY review_score;

-- name: review_score_late_vs_on_time
SELECT
    CASE WHEN is_late = 1 THEN 'late' ELSE 'on time or early' END AS delivery_status,
    COUNT(*)                                                       AS reviewed_orders,
    ROUND(AVG(review_score), 2)                                    AS avg_review_score,
    ROUND(100.0 * AVG(CASE WHEN review_score = 1 THEN 1.0 ELSE 0 END), 1) AS pct_1_star,
    ROUND(100.0 * AVG(CASE WHEN review_score = 5 THEN 1.0 ELSE 0 END), 1) AS pct_5_star
FROM v_order_facts
WHERE review_score IS NOT NULL
GROUP BY is_late
ORDER BY is_late;

-- name: review_score_by_lateness
-- does the score keep falling the later the order arrives?
WITH bucketed AS (
    SELECT
        review_score,
        CASE
            WHEN days_vs_estimate <= -8 THEN '1) 8+ days early'
            WHEN days_vs_estimate <= -1 THEN '2) 1-7 days early'
            WHEN days_vs_estimate = 0   THEN '3) on estimated date'
            WHEN days_vs_estimate <= 3  THEN '4) 1-3 days late'
            WHEN days_vs_estimate <= 7  THEN '5) 4-7 days late'
            ELSE                             '6) 8+ days late'
        END AS delivery_vs_estimate
    FROM v_order_facts
    WHERE review_score IS NOT NULL
)
SELECT
    delivery_vs_estimate,
    COUNT(*)                                                              AS reviewed_orders,
    ROUND(AVG(review_score), 2)                                           AS avg_review_score,
    ROUND(100.0 * AVG(CASE WHEN review_score = 1 THEN 1.0 ELSE 0 END), 1) AS pct_1_star,
    ROUND(100.0 * AVG(CASE WHEN review_score = 5 THEN 1.0 ELSE 0 END), 1) AS pct_5_star
FROM bucketed
GROUP BY delivery_vs_estimate
ORDER BY delivery_vs_estimate;

-- name: review_score_by_delivery_time
-- raw speed (not lateness) versus score, to separate 'slow' from 'later than promised'
WITH bucketed AS (
    SELECT
        review_score,
        CASE
            WHEN delivery_days <= 7  THEN '1) up to 7 days'
            WHEN delivery_days <= 14 THEN '2) 8-14 days'
            WHEN delivery_days <= 21 THEN '3) 15-21 days'
            WHEN delivery_days <= 30 THEN '4) 22-30 days'
            ELSE                          '5) over 30 days'
        END AS delivery_time_bucket,
        is_late
    FROM v_order_facts
    WHERE review_score IS NOT NULL
)
SELECT
    delivery_time_bucket,
    COUNT(*)                        AS reviewed_orders,
    ROUND(AVG(review_score), 2)     AS avg_review_score,
    ROUND(100.0 * AVG(is_late), 1)  AS late_pct
FROM bucketed
GROUP BY delivery_time_bucket
ORDER BY delivery_time_bucket;

-- name: worst_rated_categories
-- categories with at least 200 reviewed orders, lowest average score first
-- t_order_category holds one row per (order, category),
-- so no order is counted twice when it holds several items of one category
SELECT
    oc.category,
    COUNT(*)                                                                 AS reviewed_orders,
    ROUND(AVG(r.review_score), 2)                                            AS avg_review_score,
    ROUND(100.0 * AVG(CASE WHEN r.review_score = 1 THEN 1.0 ELSE 0 END), 1)  AS pct_1_star,
    ROUND(100.0 * AVG(d.is_late), 1)                                         AS late_pct
FROM t_order_category oc
JOIN v_order_reviews_dedup r ON r.order_id = oc.order_id
LEFT JOIN v_orders_delivered d ON d.order_id = oc.order_id
GROUP BY oc.category
HAVING COUNT(*) >= 200
ORDER BY avg_review_score ASC;

-- name: same_state_vs_cross_state_delivery
-- Only orders whose sellers are all in one state, so the route is unambiguous
WITH order_seller_state AS (
    SELECT oi.order_id, MIN(s.seller_state) AS seller_state
    FROM order_items oi
    JOIN sellers s ON s.seller_id = oi.seller_id
    GROUP BY oi.order_id
    HAVING COUNT(DISTINCT s.seller_state) = 1
)
SELECT
    CASE WHEN oss.seller_state = d.customer_state THEN 'same state' ELSE 'cross-state' END AS route,
    COUNT(*)                          AS delivered_orders,
    ROUND(AVG(d.delivery_days), 1)    AS avg_delivery_days,
    ROUND(100.0 * AVG(d.is_late), 1)  AS late_pct,
    ROUND(AVG(r.review_score), 2)     AS avg_review_score
FROM v_orders_delivered d
JOIN order_seller_state oss ON oss.order_id = d.order_id
LEFT JOIN v_order_reviews_dedup r ON r.order_id = d.order_id
GROUP BY route
ORDER BY route;