-- PROJECT - Customer Cohorts, Retention & RFM segments
-- Problem Statement - The business wants to know whether customers come back after their first purchase, 
-- and which customers are the most valuable, which are slipping away, and which are loyal, so marketing can target them.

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