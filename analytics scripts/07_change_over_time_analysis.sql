/*
===============================================================================
Change Over Time Analysis (BigQuery)
===============================================================================
Purpose:
    - To track trends, growth, and changes in key metrics over time.
    - For time-series analysis and identifying seasonality.
    - To measure growth or decline over specific periods.

SQL Functions Used:
    - Date Functions: EXTRACT(), DATE_TRUNC(), FORMAT_DATE()
    - Aggregate Functions: SUM(), COUNT(), AVG()

T-SQL -> BigQuery changes:
    YEAR(d) / MONTH(d)        -> EXTRACT(YEAR FROM d) / EXTRACT(MONTH FROM d)
    DATETRUNC(month, d)       -> DATE_TRUNC(d, MONTH)
    FORMAT(d, 'yyyy-MMM')     -> FORMAT_DATE('%Y-%b', d)
===============================================================================
*/

-- Analyse sales performance over time
-- Quick Date Functions
SELECT
    EXTRACT(YEAR FROM order_date)  AS order_year,
    EXTRACT(MONTH FROM order_date) AS order_month,
    SUM(sales_amount) AS total_sales,
    COUNT(DISTINCT customer_key) AS total_customers,
    SUM(quantity) AS total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY order_year, order_month
ORDER BY order_year, order_month;

-- DATE_TRUNC()
SELECT
    DATE_TRUNC(order_date, MONTH) AS order_date,
    SUM(sales_amount) AS total_sales,
    COUNT(DISTINCT customer_key) AS total_customers,
    SUM(quantity) AS total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY DATE_TRUNC(order_date, MONTH)
ORDER BY DATE_TRUNC(order_date, MONTH);

-- FORMAT_DATE()
-- Note: like the SQL Server version, this sorts the text label ('2016-Apr',
-- '2016-Aug', ...), not the calendar order.
SELECT
    FORMAT_DATE('%Y-%b', order_date) AS order_date,
    SUM(sales_amount) AS total_sales,
    COUNT(DISTINCT customer_key) AS total_customers,
    SUM(quantity) AS total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY FORMAT_DATE('%Y-%b', order_date)
ORDER BY FORMAT_DATE('%Y-%b', order_date);
