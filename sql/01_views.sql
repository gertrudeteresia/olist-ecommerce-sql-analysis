DROP VIEW IF EXISTS v_orders_delivered;
DROP TABLE IF EXISTS t_orders_delivered;
DROP VIEW IF EXISTS v_items_enriched;
DROP VIEW IF EXISTS v_order_items_agg;
DROP VIEW IF EXISTS v_order_payments_agg;
DROP VIEW IF EXISTS v_order_reviews_dedup;
DROP VIEW IF EXISTS v_order_facts;
DROP VIEW IF EXISTS v_rfm;
DROP VIEW IF EXISTS v_seller_stats;

-- delivered orders with delivery timing metrics
-- lateness is measured by at day level: estimated delivery date has no time component

CREATE TABLE t_orders_delivered AS
SELECT
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    c.customer_state,
    c.customer_city,
    o.order_purchase_timestamp,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    strftime('%Y-%m', o.order_purchase_timestamp) AS purchase_month,
    julianday(o.order_delivered_customer_date) - julianday(o.order_purchase_timestamp) AS delivery_days,
    julianday(date(o.order_delivered_customer_date)) - julianday(date(o.order_estimated_delivery_date)) AS days_vs_estimate,
    CASE 
        WHEN date(o.order_delivered_customer_date) > date(o.order_estimated_delivery_date) 
        THEN 1 ELSE 0 END AS is_late

FROM orders o
JOIN customers c 
    ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_delivered_customer_date >= o.order_purchase_timestamp;
CREATE UNIQUE INDEX idx_t_delivered_order ON t_orders_delivered(order_id);
CREATE INDEX idx_t_delivered_month ON t_orders_delivered(purchase_month);

CREATE VIEW v_orders_delivered AS
SELECT * FROM t_orders_delivered;

-- Item-level rows on valid orders, with English category names.
-- Untranslated categories fall back to the Portuguese name; missing categories become 'unknown'.
CREATE VIEW v_items_enriched AS
SELECT
    oi.order_id,
    oi.order_item_id,
    oi.product_id,
    oi.seller_id,
    oi.price,
    oi.freight_value,
    o.order_status,
    o.customer_id,
    strftime('%Y-%m', o.order_purchase_timestamp) AS purchase_month,
    strftime('%Y',    o.order_purchase_timestamp) AS purchase_year,
    COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category
FROM order_items oi
JOIN orders o                  ON o.order_id = oi.order_id
LEFT JOIN products p           ON p.product_id = oi.product_id
LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
WHERE o.order_status NOT IN ('canceled', 'unavailable');

-- Distinct (order, category) pairs as an indexed table, so category-level review joins stay fast.
DROP TABLE IF EXISTS t_order_category;
CREATE TABLE t_order_category AS
SELECT DISTINCT order_id, category FROM v_items_enriched;
CREATE INDEX idx_t_order_category_order ON t_order_category(order_id);

-- One row per order: item totals.
CREATE VIEW v_order_items_agg AS
SELECT
    order_id,
    COUNT(*)                   AS n_items,
    COUNT(DISTINCT seller_id)  AS n_sellers,
    SUM(price)                 AS items_value,
    SUM(freight_value)         AS freight_value
FROM order_items
GROUP BY order_id;

-- One row per order: payment totals.
CREATE VIEW v_order_payments_agg AS
SELECT
    order_id,
    SUM(payment_value)             AS payment_value,
    COUNT(DISTINCT payment_type)   AS n_payment_types,
    MAX(payment_installments)      AS max_installments
FROM payments
GROUP BY order_id;

-- One review per order: keep the most recently answered review.
-- Stored as an indexed TABLE (not a plain view). A window-function view cannot be indexed, so SQLite
-- re-computes it for joins and queries that use it become very slow. The view below just points at the table.
DROP TABLE IF EXISTS t_order_reviews_dedup;
CREATE TABLE t_order_reviews_dedup AS
SELECT order_id, review_score, review_comment_message, review_creation_date
FROM (
    SELECT r.*,
           ROW_NUMBER() OVER (
               PARTITION BY r.order_id
               ORDER BY r.review_answer_timestamp DESC, r.review_id
           ) AS rn
    FROM reviews r
) ranked
WHERE rn = 1;
CREATE UNIQUE INDEX idx_t_reviews_dedup_order ON t_order_reviews_dedup(order_id);

CREATE VIEW v_order_reviews_dedup AS
SELECT order_id, review_score, review_comment_message, review_creation_date
FROM t_order_reviews_dedup;

-- One row per delivered order with items, payments and review attached.
CREATE VIEW v_order_facts AS
SELECT
    d.*,
    ia.n_items, ia.n_sellers, ia.items_value, ia.freight_value,
    pa.payment_value, pa.max_installments,
    r.review_score
FROM v_orders_delivered d
LEFT JOIN v_order_items_agg    ia ON ia.order_id = d.order_id
LEFT JOIN v_order_payments_agg pa ON pa.order_id = d.order_id
LEFT JOIN v_order_reviews_dedup r ON r.order_id  = d.order_id;

-- RFM scores per real customer (customer_unique_id).
-- Recency: NTILE(5), 5 = bought most recently. Monetary: NTILE(5), 5 = spent most.
-- Frequency is 1 for almost everyone, so it is used as-is rather than scored in quintiles.
CREATE VIEW v_rfm AS
WITH snapshot AS (
    SELECT date(MAX(order_purchase_timestamp), '+1 day') AS snapshot_date FROM orders
),
cust AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT i.order_id)            AS frequency,
        SUM(i.price)                          AS monetary,
        MAX(o.order_purchase_timestamp)       AS last_purchase
    FROM v_items_enriched i
    JOIN customers c ON c.customer_id = i.customer_id
    JOIN orders o    ON o.order_id    = i.order_id
    GROUP BY c.customer_unique_id
),
scored AS (
    SELECT
        cust.*,
        CAST(julianday((SELECT snapshot_date FROM snapshot)) - julianday(last_purchase) AS INTEGER) AS recency_days,
        NTILE(5) OVER (ORDER BY julianday(last_purchase)) AS r_score,
        NTILE(5) OVER (ORDER BY monetary)                 AS m_score
    FROM cust
)
SELECT
    scored.*,
    CASE
        WHEN frequency >= 2 AND r_score >= 3 THEN 'Loyal repeat'
        WHEN frequency >= 2                  THEN 'Lapsed repeat'
        WHEN r_score >= 4 AND m_score >= 4   THEN 'New high-value'
        WHEN r_score >= 4                    THEN 'New customer'
        WHEN m_score >= 4                    THEN 'At-risk high-value'
        WHEN r_score <= 2                    THEN 'Hibernating'
        ELSE 'Other one-time'
    END AS segment
FROM scored;

-- Seller scorecard: orders, revenue, review score, lateness (one row per seller).
CREATE VIEW v_seller_stats AS
WITH seller_orders AS (
    SELECT seller_id, order_id, SUM(price) AS revenue
    FROM v_items_enriched
    GROUP BY seller_id, order_id
)
SELECT
    so.seller_id,
    s.seller_state,
    s.seller_city,
    COUNT(*)                                   AS orders,
    ROUND(SUM(so.revenue), 2)                  AS revenue,
    ROUND(AVG(r.review_score), 2)              AS avg_review,
    ROUND(100.0 * AVG(d.is_late), 1)           AS late_pct,
    ROUND(AVG(d.delivery_days), 1)             AS avg_delivery_days
FROM seller_orders so
JOIN sellers s                    ON s.seller_id = so.seller_id
LEFT JOIN v_order_reviews_dedup r ON r.order_id  = so.order_id
LEFT JOIN v_orders_delivered d    ON d.order_id  = so.order_id
GROUP BY so.seller_id, s.seller_state, s.seller_city;

