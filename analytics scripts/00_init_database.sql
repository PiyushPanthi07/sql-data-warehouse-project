/*
=============================================================
Create Dataset and Load Gold Tables (BigQuery)
=============================================================
Script Purpose:
    Creates the 'gold' dataset and loads the three exported gold CSV files
    (dim_customers, dim_products, fact_sales) into tables, so the analytics
    scripts 01-13 have data to query.

WHEN TO RUN THIS SCRIPT:
    - SKIP IT if you built the warehouse in BigQuery (../warehouse scripts) in the
      same project. The gold views already exist there and scripts 01-13 can
      query them directly. Running this script would fail anyway, because the
      names are already taken by those views.
    - RUN IT only if you want the analytics on their own, from CSV exports.

Before running:
    - Upload the CSVs to Cloud Storage and replace every gs://YOUR_BUCKET below
      (see README.md).

Differences from the SQL Server script:
    - SQL Server dropped and recreated the whole 'DataWarehouseAnalytics' database.
      Here the dataset is created only if missing, and CREATE OR REPLACE TABLE
      empties each table before it is loaded.
    - BULK INSERT from a local path -> LOAD DATA from Cloud Storage.
    - int / tinyint -> INT64, nvarchar -> STRING.
=============================================================
*/

CREATE SCHEMA IF NOT EXISTS gold OPTIONS (location = 'US');

CREATE OR REPLACE TABLE gold.dim_customers (
    customer_key    INT64,
    customer_id     INT64,
    customer_number STRING,
    first_name      STRING,
    last_name       STRING,
    country         STRING,
    marital_status  STRING,
    gender          STRING,
    birthdate       DATE,
    create_date     DATE
);

CREATE OR REPLACE TABLE gold.dim_products (
    product_key    INT64,
    product_id     INT64,
    product_number STRING,
    product_name   STRING,
    category_id    STRING,
    category       STRING,
    subcategory    STRING,
    maintenance    STRING,
    cost           INT64,
    product_line   STRING,
    start_date     DATE
);

CREATE OR REPLACE TABLE gold.fact_sales (
    order_number  STRING,
    product_key   INT64,
    customer_key  INT64,
    order_date    DATE,
    shipping_date DATE,
    due_date      DATE,
    sales_amount  INT64,
    quantity      INT64,
    price         INT64
);

LOAD DATA INTO gold.dim_customers
FROM FILES (
    format = 'CSV',
    uris = ['gs://YOUR_BUCKET/csv-files/gold.dim_customers.csv'],
    skip_leading_rows = 1
);

LOAD DATA INTO gold.dim_products
FROM FILES (
    format = 'CSV',
    uris = ['gs://YOUR_BUCKET/csv-files/gold.dim_products.csv'],
    skip_leading_rows = 1
);

LOAD DATA INTO gold.fact_sales
FROM FILES (
    format = 'CSV',
    uris = ['gs://YOUR_BUCKET/csv-files/gold.fact_sales.csv'],
    skip_leading_rows = 1
);
