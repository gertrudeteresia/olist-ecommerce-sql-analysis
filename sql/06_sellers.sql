-- Q11-Q12: seller concentration, seller watchlist, supply vs demand by state, freight burden
-- seller metrics from v_seller_stats

-- name: seller_revenue_deciles
-- sellers split into 10 equal groups by revenue. Decile 1 = top 10% of sellers
WITH d AS (
    SELECT seller_id, revenue, NTILE(10) OVER (ORDER BY revenue DESC) AS decile
    FROM v_seller_stats
)
SELECT
    decile,
    COUNT(*)                                                      AS sellers,
    ROUND(SUM(revenue), 0)                                        AS revenue,
    ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1)    AS pct_of_revenue
FROM d
GROUP BY decile
ORDER BY decile;

-- name: top_25_sellers
-- largest sellers with at least 30 orders, and how well they serve customers
SELECT
    seller_id,
    seller_state,
    orders,
    ROUND(revenue, 2) AS revenue,
    avg_review,
    late_pct,
    avg_delivery_days
FROM v_seller_stats
WHERE orders >= 30
ORDER BY revenue DESC
LIMIT 25;

-- name: seller_watchlist
-- sellers with at least 30 orders AND (average review below 3.5 OR over 20% late deliveries)
WITH flagged AS (
    SELECT *
    FROM v_seller_stats
    WHERE orders >= 30
      AND (avg_review < 3.5 OR late_pct > 20)
)
SELECT
    seller_id,
    seller_state,
    orders,
    ROUND(revenue, 2) AS revenue,
    avg_review,
    late_pct,
    avg_delivery_days,
    ROUND(100.0 * revenue / (SELECT SUM(revenue) FROM v_seller_stats), 2) AS pct_of_platform_revenue
FROM flagged
ORDER BY revenue DESC;

-- name: watchlist_summary
-- How big is the problem in total? (sellers with at least 30 orders)
SELECT
    COUNT(*)                                                                      AS sellers_with_30_plus_orders,
    SUM(CASE WHEN avg_review < 3.5 OR late_pct > 20 THEN 1 ELSE 0 END)            AS flagged_sellers,
    ROUND(SUM(CASE WHEN avg_review < 3.5 OR late_pct > 20 THEN revenue ELSE 0 END), 0) AS flagged_revenue,
    ROUND(100.0 * SUM(CASE WHEN avg_review < 3.5 OR late_pct > 20 THEN revenue ELSE 0 END)
          / SUM(revenue), 1)                                                      AS flagged_pct_of_their_group_revenue
FROM v_seller_stats
WHERE orders >= 30;

-- name: supply_vs_demand_by_state
-- where do sales originate (seller state) versus where do they land (customer state)?
WITH supply AS (
    SELECT s.seller_state AS state, SUM(i.price) AS revenue
    FROM v_items_enriched i
    JOIN sellers s ON s.seller_id = i.seller_id
    GROUP BY s.seller_state
),
demand AS (
    SELECT c.customer_state AS state, SUM(i.price) AS revenue
    FROM v_items_enriched i
    JOIN orders o    ON o.order_id = i.order_id
    JOIN customers c ON c.customer_id = o.customer_id
    GROUP BY c.customer_state
)
SELECT
    d.state,
    ROUND(100.0 * COALESCE(s.revenue, 0) / (SELECT SUM(revenue) FROM supply), 1) AS pct_of_sales_from_state,
    ROUND(100.0 * d.revenue / (SELECT SUM(revenue) FROM demand), 1)              AS pct_of_sales_to_state
FROM demand d
LEFT JOIN supply s ON s.state = d.state
ORDER BY pct_of_sales_to_state DESC;

-- name: freight_burden_by_category
-- categories where shipping costs weigh heavily on the price (min of 500 items sold)
SELECT
    category,
    COUNT(*)                                            AS items_sold,
    ROUND(AVG(price), 2)                                AS avg_price,
    ROUND(AVG(freight_value), 2)                        AS avg_freight,
    ROUND(100.0 * SUM(freight_value) / SUM(price), 1)   AS freight_pct_of_price
FROM v_items_enriched
GROUP BY category
HAVING COUNT(*) >= 500
ORDER BY freight_pct_of_price DESC;