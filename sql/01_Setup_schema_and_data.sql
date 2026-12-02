-- PROJECT - Customer Cohorts, Retention & RFM segments
-- Problem Statement - The business wants to know whether customers come back after their first purchase, 
-- and which customers are the most valuable, which are slipping away, and which are loyal, so marketing can target them.

DROP SCHEMA IF EXISTS retail CASCADE;
CREATE SCHEMA retail;
SET search_path = retail;

CREATE TABLE customers (
    customer_id  INT PRIMARY KEY,
    name         TEXT NOT NULL,
    city         TEXT,
    signup_date  DATE
);
CREATE TABLE products (
    product_id    INT PRIMARY KEY,
    product_name  TEXT NOT NULL,
    category      TEXT,
    unit_price    NUMERIC(10,2)
);
CREATE TABLE orders (
    order_id     INT PRIMARY KEY,
    customer_id  INT REFERENCES customers(customer_id),
    order_date   DATE NOT NULL,
    status       TEXT NOT NULL            -- 'completed' / 'cancelled'
);
CREATE TABLE order_items (
    order_item_id SERIAL PRIMARY KEY,
    order_id      INT REFERENCES orders(order_id),
    product_id    INT REFERENCES products(product_id),
    quantity      INT NOT NULL,
    unit_price    NUMERIC(10,2) NOT NULL
);

INSERT INTO customers
SELECT i, 'Customer ' || i,
       (ARRAY['Delhi','Mumbai','Bengaluru','Dubai','Riyadh'])[1 + (i % 5)],
       DATE '2024-10-01' + (i * 5)
FROM generate_series(1, 50) AS i;                 -- customers 46-50 never order

INSERT INTO products
SELECT i, 'Product ' || i,
       (ARRAY['Electronics','Apparel','Home','Sports'])[1 + (i % 4)],
       200 + ((i * 137) % 1800)
FROM generate_series(1, 20) AS i;

INSERT INTO orders
SELECT i, 1 + ((i * 37) % 45), DATE '2025-01-01' + ((i * 13) % 540),
       CASE WHEN i % 25 = 0 THEN 'cancelled' ELSE 'completed' END
FROM generate_series(1, 400) AS i;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.order_id, p.product_id, 1 + ((o.order_id + k) % 4), p.unit_price
FROM orders o
CROSS JOIN LATERAL generate_series(1, 1 + (o.order_id % 3)) AS k
JOIN products p ON p.product_id = 1 + ((o.order_id * k * 11) % 20);


-- Monthly Cohort Retention

With first_order AS (
	SELECT cust_id,
		CAST(DATE_TRUNC('month',MIN(order_date))AS DATE) AS cohort_month
	FROM retail.orders
	WHERE status = 'completed'
	GROUP BY cust_id
),

activity AS (
	SELECT DISTINCT cust_id,
		CAST(DATE_TRUNC('month', order_date)AS DATE) AS active_month
	FROM retail.orders
	WHERE status = 'completed'
),
cohort_data AS (
	SELECT f.cohort_month,
	CAST((EXTRACT(YEAR FROM a.active_month) - EXTRACT(YEAR FROM f.cohort_month)) * 12
	+ (EXTRACT(MONTH FROM a.active_month) - EXTRACT(MONTH FROM f.cohort_month))AS INT) AS month_number,
	COUNT(DISTINCT a.cust_id) AS active_customers
	FROM first_order f
	JOIN activity a USING(cust_id)
	GROUP BY 1,2
)
SELECT cohort_month, month_number, active_customers,
	ROUND(100.0 * active_customers/
		 FIRST_VALUE(active_customers) OVER (PARTITION BY cohort_month ORDER BY month_number),2)
		 AS retention_pct
FROM cohort_data
ORDER BY cohort_month, month_number;

-- RFM Scoring and Segments

CREATE OR REPLACE VIEW vw_rfm AS
WITH base AS(
	SELECT o.cust_id,
		MAX(o.order_date) AS last_order,
		COUNT(DISTINCT o.order_id) AS frequency,
		SUM(oi.quantity * oi.unit_price) AS monetary
	FROM orders o JOIN order_items oi USING(order_id)
	WHERE o.status = 'completed'
	GROUP BY o.cust_id
),

scored AS (
	SELECT *,
		NTILE(5) OVER (ORDER BY last_order) AS r,
		NTILE(5) OVER (ORDER BY frequency) AS f,
		NTILE(5) OVER (ORDER BY monetary) AS m
	FROM base
)

SELECT cust_id, last_order, frequency, monetary, r,f,m,
	CASE WHEN r >= 4 AND f>=4  THEN 'Champions'
		 WHEN r >=4 THEN 'Recent customers'
		 WHEN f >=4 THEN 'loyal'
		 WHEN r <= 2  AND m >=4 THEN 'At risk - High value'
		 WHEN r <= 2 THEN 'Lapsing'
		 ELSE 'Regular' END AS segment
FROM scored;

-- Segment summary
SELECT segment, COUNT(*) AS customers,
	ROUND(AVG(monetary),2) AS avg_spend,
	ROUND(100.0 * SUM(monetary)/SUM(SUM(monetary))OVER(), 2) AS pct_of_revenue
FROM vw_rfm
GROUP BY segment
ORDER BY pct_of_revenue DESC;

-- Repeat purchase_rate
SELECT ROUND(100.0 *COUNT(*)FILTER(WHERE orders_cnt > 1)/count(*),2) AS repeat_rate_pct
FROM (SELECT cust_id, COUNT(*) AS orders_cnt
	FROM orders WHERE status = 'completed' GROUP BY cust_id) t;