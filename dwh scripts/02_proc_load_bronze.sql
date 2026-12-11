/*
===============================================================================
Stored Procedure: Load Bronze Layer (Source -> Bronze)  -- BigQuery
===============================================================================
Script Purpose:
    Loads the six source CSV files into the 'bronze' tables.
    - SQL Server used TRUNCATE + BULK INSERT from a local disk path.
    - BigQuery cannot read files from your computer inside SQL, so the CSVs must
      first be uploaded to a Cloud Storage bucket (see README.md).
    - LOAD DATA OVERWRITE replaces the table contents, so it does the job of
      TRUNCATE + BULK INSERT in a single statement.

Before running:
    Replace every  gs://YOUR_BUCKET  below with your own bucket path
    (README.md has a one-line command that does it).

Parameters:
    None.

Usage Example:
    CALL bronze.load_bronze();
===============================================================================
*/

CREATE OR REPLACE PROCEDURE bronze.load_bronze()
BEGIN
    DECLARE batch_start_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP();
    DECLARE start_time TIMESTAMP;
    DECLARE run_log ARRAY<STRING> DEFAULT ['Loading Bronze Layer'];

    BEGIN
        -- ------------------------------------------------------------------
        -- CRM tables
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        LOAD DATA OVERWRITE bronze.crm_cust_info (
            cst_id              INT64,
            cst_key             STRING,
            cst_firstname       STRING,
            cst_lastname        STRING,
            cst_marital_status  STRING,
            cst_gndr            STRING,
            cst_create_date     DATE
        )
        FROM FILES (
            format = 'CSV',
            uris = ['gs://YOUR_BUCKET/datasets/source_crm/cust_info.csv'],
            skip_leading_rows = 1,
            encoding = 'UTF-8'
        );
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> bronze.crm_cust_info loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        SET start_time = CURRENT_TIMESTAMP();
        LOAD DATA OVERWRITE bronze.crm_prd_info (
            prd_id       INT64,
            prd_key      STRING,
            prd_nm       STRING,
            prd_cost     INT64,
            prd_line     STRING,
            prd_start_dt DATE,
            prd_end_dt   DATE
        )
        FROM FILES (
            format = 'CSV',
            uris = ['gs://YOUR_BUCKET/datasets/source_crm/prd_info.csv'],
            skip_leading_rows = 1
        );
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> bronze.crm_prd_info loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        SET start_time = CURRENT_TIMESTAMP();
        LOAD DATA OVERWRITE bronze.crm_sales_details (
            sls_ord_num  STRING,
            sls_prd_key  STRING,
            sls_cust_id  INT64,
            sls_order_dt INT64,
            sls_ship_dt  INT64,
            sls_due_dt   INT64,
            sls_sales    INT64,
            sls_quantity INT64,
            sls_price    INT64
        )
        FROM FILES (
            format = 'CSV',
            uris = ['gs://YOUR_BUCKET/datasets/source_crm/sales_details.csv'],
            skip_leading_rows = 1
        );
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> bronze.crm_sales_details loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        -- ------------------------------------------------------------------
        -- ERP tables
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        LOAD DATA OVERWRITE bronze.erp_loc_a101 (
            cid    STRING,
            cntry  STRING
        )
        FROM FILES (
            format = 'CSV',
            uris = ['gs://YOUR_BUCKET/datasets/source_erp/LOC_A101.csv'],
            skip_leading_rows = 1
        );
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> bronze.erp_loc_a101 loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        SET start_time = CURRENT_TIMESTAMP();
        LOAD DATA OVERWRITE bronze.erp_cust_az12 (
            cid    STRING,
            bdate  DATE,
            gen    STRING
        )
        FROM FILES (
            format = 'CSV',
            uris = ['gs://YOUR_BUCKET/datasets/source_erp/CUST_AZ12.csv'],
            skip_leading_rows = 1
        );
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> bronze.erp_cust_az12 loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        SET start_time = CURRENT_TIMESTAMP();
        LOAD DATA OVERWRITE bronze.erp_px_cat_g1v2 (
            id           STRING,
            cat          STRING,
            subcat       STRING,
            maintenance  STRING
        )
        FROM FILES (
            format = 'CSV',
            uris = ['gs://YOUR_BUCKET/datasets/source_erp/PX_CAT_G1V2.csv'],
            skip_leading_rows = 1
        );
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> bronze.erp_px_cat_g1v2 loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('Loading Bronze Layer is Completed - Total Load Duration: %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), batch_start_time, SECOND))]);
        SELECT message FROM UNNEST(run_log) AS message WITH OFFSET pos ORDER BY pos;

    EXCEPTION WHEN ERROR THEN
        SELECT message FROM UNNEST(ARRAY_CONCAT(run_log, [
            'ERROR OCCURED DURING LOADING BRONZE LAYER',
            CONCAT('Error Message: ', @@error.message),
            CONCAT('Failed Statement: ', @@error.statement_text)
        ])) AS message WITH OFFSET pos ORDER BY pos;
        RAISE USING MESSAGE = @@error.message;
    END;
END;
