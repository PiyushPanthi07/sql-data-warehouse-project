/*
===============================================================================
DDL Script: Create Bronze Tables (BigQuery)
===============================================================================
Script Purpose:
    Creates the raw tables in the 'bronze' dataset, replacing them if they
    already exist. Run this script to re-define the structure of the bronze tables.

Type mapping from SQL Server:
    INT / BIGINT      -> INT64
    NVARCHAR(50)      -> STRING
    DATE              -> DATE
    DATETIME          -> DATE for prd_start_dt / prd_end_dt (the CSV holds
                         plain YYYY-MM-DD values and silver casts them to DATE anyway)
===============================================================================
*/

CREATE OR REPLACE TABLE bronze.crm_cust_info (
    cst_id              INT64,
    cst_key             STRING,
    cst_firstname       STRING,
    cst_lastname        STRING,
    cst_marital_status  STRING,
    cst_gndr            STRING,
    cst_create_date     DATE
);

CREATE OR REPLACE TABLE bronze.crm_prd_info (
    prd_id       INT64,
    prd_key      STRING,
    prd_nm       STRING,
    prd_cost     INT64,
    prd_line     STRING,
    prd_start_dt DATE,
    prd_end_dt   DATE
);

CREATE OR REPLACE TABLE bronze.crm_sales_details (
    sls_ord_num  STRING,
    sls_prd_key  STRING,
    sls_cust_id  INT64,
    sls_order_dt INT64,
    sls_ship_dt  INT64,
    sls_due_dt   INT64,
    sls_sales    INT64,
    sls_quantity INT64,
    sls_price    INT64
);

CREATE OR REPLACE TABLE bronze.erp_loc_a101 (
    cid    STRING,
    cntry  STRING
);

CREATE OR REPLACE TABLE bronze.erp_cust_az12 (
    cid    STRING,
    bdate  DATE,
    gen    STRING
);

CREATE OR REPLACE TABLE bronze.erp_px_cat_g1v2 (
    id           STRING,
    cat          STRING,
    subcat       STRING,
    maintenance  STRING
);
