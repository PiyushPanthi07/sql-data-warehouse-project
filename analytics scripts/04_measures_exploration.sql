/*
===============================================================================
Measures Exploration (Key Metrics) (BigQuery)
===============================================================================
Purpose:
    - To calculate aggregated metrics (e.g., totals, averages) for quick insights.
    - To identify overall trends or spot anomalies.

SQL Functions Used:
    - COUNT(), SUM(), AVG()

T-SQL -> BigQuery changes:
    - Every statement now ends with ';' (BigQuery scripts require it).
    - SUM(CAST(x AS BIGINT)) -> SUM(x): BigQuery integers are already INT64, so the
      total of 2.29 billion cannot overflow.
    - AVG(price) returns FLOAT64 (SQL Server truncated AVG of an INT to an INT).
===============================================================================
*/

-- Find the Total Sales
SELECT SUM(sales_amount) AS total_sales FROM gold.fact_sales;

-- Find how many items are sold
SELECT SUM(quantity) AS total_quantity FROM gold.fact_sales;

-- Find the average selling price
SELECT AVG(price) AS avg_price FROM gold.fact_sales;

-- Find the Total number of Orders
SELECT COUNT(order_number) AS total_orders FROM gold.fact_sales;
SELECT COUNT(DISTINCT order_number) AS total_orders FROM gold.fact_sales;

-- Find the total number of products
SELECT COUNT(product_name) AS total_products FROM gold.dim_products;

-- Find the total number of customers
SELECT COUNT(customer_key) AS total_customers FROM gold.dim_customers;

-- Find the total number of customers that has placed an order
SELECT COUNT(DISTINCT customer_key) AS total_customers FROM gold.fact_sales;

-- Generate a Report that shows all key metrics of the business
-- (all branches are cast to FLOAT64 because UNION ALL needs one common type
--  and the average price is fractional)
SELECT 'Total Sales' AS measure_name, CAST(SUM(sales_amount) AS FLOAT64) AS measure_value FROM gold.fact_sales
UNION ALL
SELECT 'Total Quantity', CAST(SUM(quantity) AS FLOAT64) FROM gold.fact_sales
UNION ALL
SELECT 'Average Price', AVG(price) FROM gold.fact_sales
UNION ALL
SELECT 'Total Orders', CAST(COUNT(DISTINCT order_number) AS FLOAT64) FROM gold.fact_sales
UNION ALL
SELECT 'Total Products', CAST(COUNT(DISTINCT product_name) AS FLOAT64) FROM gold.dim_products
UNION ALL
SELECT 'Total Customers', CAST(COUNT(customer_key) AS FLOAT64) FROM gold.dim_customers;
