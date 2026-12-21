--02_data_quality.sql
-- Q1: Is the data trustworthy? Every check returns a small table

-- name: row_counts
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'payments', COUNT(*) FROM payments
UNION ALL SELECT 'reviews', COUNT(*) FROM reviews
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation;

-- name: date_range
SELECT
    MIN(order_purchase_timestamp) AS first_order,
    MAX(order_purchase_timestamp) AS last_order,
    COUNT(DISTINCT strftime('%Y-%m', order_purchase_timestamp)) AS months_covered
FROM orders;

-- name: order_status_distribution
SELECT
    order_status,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM orders
GROUP BY order_status
ORDER BY orders DESC;

-- name: missing_timestamps_by_status
-- Which statuses have missing dates?
-- Delivered orders with no delivery dates are date errors
SELECT
    order_status,
    COUNT(*) AS orders,
    SUM(CASE WHEN order_approved_at IS NULL THEN 1 ELSE 0 END) AS missing_approved,
    SUM(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 ELSE 0 END) AS missing_carrier_date,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS missing_delivery_date
FROM orders
GROUP BY order_status
ORDER BY orders DESC;


-- name: timeline_violations
-- Events that happen in an impossible order
SELECT 'delivered before purchase' AS check_name, COUNT(*) AS orders
FROM orders WHERE order_delivered_customer_date < order_purchase_timestamp
UNION ALL
SELECT 'approved before purchase', COUNT(*)
FROM orders WHERE order_approved_at < order_purchase_timestamp
UNION ALL
SELECT 'delivered to customer before handed to carrier', COUNT(*)
FROM orders WHERE order_delivered_customer_date < order_delivered_carrier_date
UNION ALL
SELECT 'estimated delivery before purchase', COUNT(*)
FROM orders WHERE order_estimated_delivery_date < order_purchase_timestamp;


-- name: duplicate_reviews
-- Some orders might have more than 1 review, which would double count orders on a naive join
SELECT
    reviews_per_order,
    COUNT(*) AS orders
FROM (
    SELECT order_id, COUNT(*) AS reviews_per_order
    FROM reviews
    GROUP BY order_id
) t
GROUP BY reviews_per_order
ORDER BY reviews_per_order;


-- name: orphan_and_coverage_checks
SELECT 'order_items without a matching order' AS check_name, COUNT(*) AS n
FROM order_items oi LEFT JOIN orders o ON o.order_id = oi.order_id WHERE o.order_id IS NULL
UNION ALL
SELECT 'orders without any item', COUNT(*)
FROM orders o LEFT JOIN order_items oi ON oi.order_id = o.order_id WHERE oi.order_id IS NULL
UNION ALL
SELECT 'orders without any payment', COUNT(*)
FROM orders o LEFT JOIN payments p ON p.order_id = o.order_id WHERE p.order_id IS NULL
UNION ALL
SELECT 'delivered orders without a review', COUNT(*)
FROM orders o LEFT JOIN reviews r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered' AND r.order_id IS NULL
UNION ALL
SELECT 'order_items with unknown product', COUNT(*)
FROM order_items oi LEFT JOIN products p ON p.product_id = oi.product_id WHERE p.product_id IS NULL
UNION ALL
SELECT 'products with no category', COUNT(*)
FROM products WHERE product_category_name IS NULL
UNION ALL
SELECT 'product categories missing an English translation', COUNT(DISTINCT p.product_category_name)
FROM products p LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
WHERE p.product_category_name IS NOT NULL AND t.product_category_name IS NULL;


-- name: payment_vs_item_value_mismatch
-- Does payment_value equal items + freight? Differences come from installment interest, vouchers and rounding.
WITH order_totals AS (
    SELECT ia.order_id,
           ia.items_value + ia.freight_value AS expected_value,
           pa.payment_value
    FROM v_order_items_agg ia
    JOIN v_order_payments_agg pa ON pa.order_id = ia.order_id
)
SELECT
    CASE
        WHEN ABS(payment_value - expected_value) <= 1 THEN 'matches (within 1 BRL)'
        WHEN payment_value > expected_value           THEN 'paid more than items + freight'
        ELSE                                               'paid less than items + freight'
    END AS payment_check,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM order_totals
GROUP BY payment_check
ORDER BY orders DESC;

-- name: price_outliers
-- Extreme prices and freight values worth a second look.
SELECT
    ROUND(MIN(price), 2) AS min_price,
    ROUND(AVG(price), 2) AS avg_price,
    ROUND(MAX(price), 2) AS max_price,
    SUM(CASE WHEN price <= 0 THEN 1 ELSE 0 END)        AS non_positive_prices,
    SUM(CASE WHEN freight_value = 0 THEN 1 ELSE 0 END) AS zero_freight_items,
    ROUND(MAX(freight_value), 2)                       AS max_freight
FROM order_items;

