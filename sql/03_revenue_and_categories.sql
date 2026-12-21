-- 03_revenue_and_categories.sql
-- Q2-Q4: revenue trend, category mix, geography, payment methods, ordering patterns.
-- "Revenue" = sum of item price on valid orders (see docs/project_plan.md).
-- Note: 2016 is sparse and the final months of 2018 are incomplete.

-- name:  monthly_revenue_growth
WITH monthly AS (
    SELECT
        purchase_month,
        COUNT(DISTINCT order_id) AS orders,
        SUM(price) AS product_revenue,
        SUM(price + freight_value) AS gmv_incl_freight
    FROM v_items_enriched
    GROUP BY purchase_month
)
SELECT
    purchase_month,
    ROUND(product_revenue, 2) AS product_revenue,
    ROUND(gmv_incl_freight, 2) AS gmv_incl_freight,
    ROUND(product_revenue / orders, 2) AS avg_order_value,
    ROUND(100.0 * (product_revenue - LAG(product_revenue) OVER(ORDER BY purchase_month))
        / LAG(product_revenue) OVER(ORDER BY purchase_month), 1) AS mom_growth_pct,
    ROUND(AVG(product_revenue) OVER(
        ORDER BY purchase_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS rolling_3m_avg
FROM monthly 
ORDER BY purchase_month;


-- name: yoy_growth_2018_vs_2017
-- full months only (data stops in Aug 2018; Sept has 1 order)
-- the comparison is limited to Jan-Aug

WITH m AS (
    SELECT
        purchase_year AS yr,
        SUBSTR(purchase_month, 6, 2) AS mm,
        SUM(price) AS revenue
    FROM v_items_enriched
    WHERE purchase_year IN ('2017', '2018')
    GROUP BY purchase_year, SUBSTR(purchase_month, 6, 2)
)
SELECT
    a.mm AS month,
    ROUND(b.revenue, 2) AS revenue_2017,
    ROUND(a.revenue, 2) AS revenue_2018,
    ROUND(100.0 * (a.revenue - b.revenue) / b.revenue, 1) AS yoy_growth_pct
FROM m a
JOIN m b ON a.mm = b.mm AND a.yr = '2018' AND b.yr = '2017'
WHERE a.mm <= '08'
ORDER BY a.mm;


-- name: category_revenue_pareto
-- Which categories make up the bulk of revenue?
WITH cat AS (
    SELECT
        category,
        COUNT(DISTINCT order_id) AS orders,
        COUNT(*) AS items_sold,
        SUM(price) AS revenue
    FROM v_items_enriched
    GROUP BY category
)
SELECT
    category,
    orders,
    items_sold,
    ROUND(revenue, 2) AS revenue,
    ROUND(revenue / items_sold, 2) AS avg_item_price,
    ROUND(100.0 * revenue / SUM(revenue) OVER (), 2) AS revenue_share_pct,
    ROUND(100.0 * SUM(revenue) OVER (ORDER BY revenue DESC
                                     ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
          / SUM(revenue) OVER (), 2) AS cumulative_share_pct
FROM cat
ORDER BY revenue DESC;

-- name: category_rank_change_2017_vs_2018
-- Top categories by revenue rank in each year(2018 data is partial ,therefore compare ranks not totals)

WITH yearly AS (
    SELECT purchase_year, category, SUM(price) AS revenue
    FROM v_items_enriched
    WHERE purchase_year IN ('2017','2018')
    GROUP BY purchase_year, category

),
ranked AS (
    SELECT *, DENSE_RANK() OVER(PARTITION BY purchase_year ORDER BY revenue DESC) AS revenue_rank
    FROM yearly
)
SELECT
    category,
    MAX(CASE WHEN purchase_year = '2017' THEN revenue_rank END)         AS rank_2017,
    MAX(CASE WHEN purchase_year ='2018' THEN revenue_rank END)          AS rank_2018,
    ROUND(MAX(CASE WHEN purchase_year  = '2017' THEN revenue END), 0)   AS revenue_2017,
    ROUND(MAX(CASE WHEN purchase_year = '2018' THEN revenue END), 0)    AS revenue_2018
FROM ranked
GROUP BY category
HAVING MIN(revenue_rank) <= 10
ORDER BY COALESCE(rank_2018, 999), rank_2017;

-- name: payment_methods

SELECT
    p.payment_type,    
    COUNT(DISTINCT p.order_id)     AS orders,                    
    ROUND(SUM(p.payment_value),2)  AS total_payment_value,
    ROUND(100.0 * SUM(p.payment_value) / SUM(SUM(p.payment_value)) OVER() , 2) AS pct_of_value,
    ROUND(AVG(p.payment_value), 2)     AS avg_payment,
    ROUND(AVG(p.payment_installments), 2)      AS avg_installments
FROM payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.order_status NOT IN ('canceled','unavailable')
GROUP BY p.payment_type
ORDER BY total_payment_value DESC;

-- name: revenue_by_customer_state
SELECT 
    c.customer_state,
    COUNT(DISTINCT i.order_id) AS orders,
    COUNT(DISTINCT c.customer_unique_id)    AS customers,
    ROUND(SUM(i.price), 2)      AS revenue,
    ROUND(100.0 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 2)      AS revenue_share_pct,
    ROUND(SUM(i.price) / COUNT(DISTINCT i.order_id), 2)     AS avg_order_value,
    ROUND(100.0 * SUM(i.freight_value) / SUM(i.price), 1)   AS freight_pct_of_price
FROM v_items_enriched i
JOIN customers c ON c.customer_id = i.customer_id
GROUP BY c.customer_state
ORDER BY revenue DESC;

-- name: orders_by_weekday_and_hour
SELECT
    CAST(strftime('%w', o.order_purchase_timestamp) AS INTEGER) AS weekday_num, -- 0 = Sun
    CASE strftime('%w', o.order_purchase_timestamp)
        WHEN '0' THEN 'Sun' WHEN '1' THEN 'Mon' WHEN '2' THEN 'Tue'
        WHEN '3' THEN 'Wed' WHEN '4' THEN 'Thu' WHEN '5' THEN 'Fri' ELSE 'Sat'
    END AS weekday,
    CAST(strftime('%H', o.order_purchase_timestamp) AS INTEGER) AS hour_of_day,
    COUNT(*) AS orders
FROM orders o
WHERE o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY weekday_num, weekday, hour_of_day;
