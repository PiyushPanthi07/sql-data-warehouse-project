/*
===============================================================================
Date Range Exploration (BigQuery)
===============================================================================
Purpose:
    - To determine the temporal boundaries of key data points.
    - To understand the range of historical data.

SQL Functions Used:
    - MIN(), MAX(), DATE_DIFF()

T-SQL -> BigQuery changes:
    DATEDIFF(MONTH, start, end) -> DATE_DIFF(end, start, MONTH)   (argument order flips)
    GETDATE()                   -> CURRENT_DATE()
===============================================================================
*/

-- Determine the first and last order date and the total duration in months
SELECT
    MIN(order_date) AS first_order_date,
    MAX(order_date) AS last_order_date,
    DATE_DIFF(MAX(order_date), MIN(order_date), MONTH) AS order_range_months
FROM gold.fact_sales;

-- Find the youngest and oldest customer based on birthdate
SELECT
    MIN(birthdate) AS oldest_birthdate,
    DATE_DIFF(CURRENT_DATE(), MIN(birthdate), YEAR) AS oldest_age,
    MAX(birthdate) AS youngest_birthdate,
    DATE_DIFF(CURRENT_DATE(), MAX(birthdate), YEAR) AS youngest_age
FROM gold.dim_customers;
