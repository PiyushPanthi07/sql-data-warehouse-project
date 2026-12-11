/*
===============================================================================
Database Exploration (BigQuery)
===============================================================================
Purpose:
    - To explore the structure of the database, including the list of tables and their schemas.
    - To inspect the columns and metadata for specific tables.

Table Used:
    - gold.INFORMATION_SCHEMA.TABLES
    - gold.INFORMATION_SCHEMA.COLUMNS

T-SQL -> BigQuery changes:
    - INFORMATION_SCHEMA is scoped to a dataset (or a region) in BigQuery.
    - CHARACTER_MAXIMUM_LENGTH does not exist: BigQuery STRING has no length limit.
===============================================================================
*/

-- Retrieve a list of all tables and views in the gold dataset
SELECT
    table_catalog,
    table_schema,
    table_name,
    table_type
FROM gold.INFORMATION_SCHEMA.TABLES;

-- All datasets in the project (region 'US'; change if your data lives elsewhere)
-- SELECT schema_name FROM `region-us`.INFORMATION_SCHEMA.SCHEMATA;

-- Retrieve all columns for a specific table (dim_customers)
SELECT
    column_name,
    data_type,
    is_nullable
FROM gold.INFORMATION_SCHEMA.COLUMNS
WHERE table_name = 'dim_customers'
ORDER BY ordinal_position;
