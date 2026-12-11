/*
===============================================================================
Stored Procedure: Load Silver Layer (Bronze -> Silver)  -- BigQuery
===============================================================================
Script Purpose:
    Runs the ETL that fills the 'silver' tables from the 'bronze' tables.
    Actions Performed:
        - Truncates Silver tables.
        - Inserts transformed and cleansed data from Bronze into Silver tables.

T-SQL -> BigQuery changes:
    LEN(x)                       -> LENGTH(CAST(x AS STRING))
    SUBSTRING(s, 7, LEN(s))      -> SUBSTR(s, 7)
    ISNULL(a, b)                 -> IFNULL(a, b)
    GETDATE()                    -> CURRENT_DATE()
    CAST(CAST(20160518 AS VARCHAR) AS DATE)
                                 -> SAFE.PARSE_DATE('%Y%m%d', CAST(20160518 AS STRING))
    LEAD(d) OVER (...) - 1       -> DATE_SUB(LEAD(d) OVER (...), INTERVAL 1 DAY)
    a / b  (integer division)    -> DIV(a, b)   ('/' returns FLOAT64 in BigQuery)
    PRINT                        -> messages collected and returned as one result
    TRY / CATCH                  -> BEGIN ... EXCEPTION WHEN ERROR THEN ... END
                                    (the error is re-raised so a failed load is not silent)

Parameters:
    None.

Usage Example:
    CALL silver.load_silver();
===============================================================================
*/

CREATE OR REPLACE PROCEDURE silver.load_silver()
BEGIN
    DECLARE batch_start_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP();
    DECLARE start_time TIMESTAMP;
    DECLARE run_log ARRAY<STRING> DEFAULT ['Loading Silver Layer'];

    BEGIN
        -- ------------------------------------------------------------------
        -- Loading silver.crm_cust_info
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        TRUNCATE TABLE silver.crm_cust_info;
        INSERT INTO silver.crm_cust_info (
            cst_id,
            cst_key,
            cst_firstname,
            cst_lastname,
            cst_marital_status,
            cst_gndr,
            cst_create_date
        )
        SELECT
            cst_id,
            cst_key,
            TRIM(cst_firstname) AS cst_firstname,
            TRIM(cst_lastname)  AS cst_lastname,
            CASE
                WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
                WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
                ELSE 'n/a'
            END AS cst_marital_status, -- Normalize marital status values to readable format
            CASE
                WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
                WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
                ELSE 'n/a'
            END AS cst_gndr, -- Normalize gender values to readable format
            cst_create_date
        FROM (
            SELECT
                *,
                ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY cst_create_date DESC) AS flag_last
            FROM bronze.crm_cust_info
            WHERE cst_id IS NOT NULL
        ) t
        WHERE flag_last = 1; -- Select the most recent record per customer
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> silver.crm_cust_info loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        -- ------------------------------------------------------------------
        -- Loading silver.crm_prd_info
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        TRUNCATE TABLE silver.crm_prd_info;
        INSERT INTO silver.crm_prd_info (
            prd_id,
            cat_id,
            prd_key,
            prd_nm,
            prd_cost,
            prd_line,
            prd_start_dt,
            prd_end_dt
        )
        SELECT
            b.prd_id,
            REPLACE(SUBSTR(b.prd_key, 1, 5), '-', '_') AS cat_id,  -- Extract category ID
            SUBSTR(b.prd_key, 7)                       AS prd_key, -- Extract product key
            b.prd_nm,
            IFNULL(b.prd_cost, 0) AS prd_cost,
            CASE
                WHEN UPPER(TRIM(b.prd_line)) = 'M' THEN 'Mountain'
                WHEN UPPER(TRIM(b.prd_line)) = 'R' THEN 'Road'
                WHEN UPPER(TRIM(b.prd_line)) = 'S' THEN 'Other Sales'
                WHEN UPPER(TRIM(b.prd_line)) = 'T' THEN 'Touring'
                ELSE 'n/a'
            END AS prd_line, -- Map product line codes to descriptive values
            b.prd_start_dt,
            DATE_SUB(
                LEAD(b.prd_start_dt) OVER (PARTITION BY b.prd_key ORDER BY b.prd_start_dt),
                INTERVAL 1 DAY
            ) AS prd_end_dt -- Calculate end date as one day before the next start date
        FROM bronze.crm_prd_info b;
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> silver.crm_prd_info loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        -- ------------------------------------------------------------------
        -- Loading silver.crm_sales_details
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        TRUNCATE TABLE silver.crm_sales_details;
        INSERT INTO silver.crm_sales_details (
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            sls_order_dt,
            sls_ship_dt,
            sls_due_dt,
            sls_sales,
            sls_quantity,
            sls_price
        )
        SELECT
            sls_ord_num,
            sls_prd_key,
            sls_cust_id,
            CASE
                WHEN sls_order_dt = 0 OR LENGTH(CAST(sls_order_dt AS STRING)) != 8 THEN NULL
                ELSE SAFE.PARSE_DATE('%Y%m%d', CAST(sls_order_dt AS STRING))
            END AS sls_order_dt,
            CASE
                WHEN sls_ship_dt = 0 OR LENGTH(CAST(sls_ship_dt AS STRING)) != 8 THEN NULL
                ELSE SAFE.PARSE_DATE('%Y%m%d', CAST(sls_ship_dt AS STRING))
            END AS sls_ship_dt,
            CASE
                WHEN sls_due_dt = 0 OR LENGTH(CAST(sls_due_dt AS STRING)) != 8 THEN NULL
                ELSE SAFE.PARSE_DATE('%Y%m%d', CAST(sls_due_dt AS STRING))
            END AS sls_due_dt,
            CASE
                WHEN sls_sales IS NULL OR sls_sales <= 0 OR sls_sales != sls_quantity * ABS(sls_price)
                    THEN sls_quantity * ABS(sls_price)
                ELSE sls_sales
            END AS sls_sales, -- Recalculate sales if original value is missing or incorrect
            sls_quantity,
            CASE
                WHEN sls_price IS NULL OR sls_price <= 0
                    THEN DIV(sls_sales, NULLIF(sls_quantity, 0))
                ELSE sls_price  -- Derive price if original value is invalid
            END AS sls_price
        FROM bronze.crm_sales_details;
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> silver.crm_sales_details loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        -- ------------------------------------------------------------------
        -- Loading silver.erp_cust_az12
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        TRUNCATE TABLE silver.erp_cust_az12;
        INSERT INTO silver.erp_cust_az12 (
            cid,
            bdate,
            gen
        )
        SELECT
            CASE
                WHEN cid LIKE 'NAS%' THEN SUBSTR(cid, 4) -- Remove 'NAS' prefix if present
                ELSE cid
            END AS cid,
            CASE
                WHEN bdate > CURRENT_DATE() THEN NULL
                ELSE bdate
            END AS bdate, -- Set future birthdates to NULL
            CASE
                WHEN UPPER(TRIM(gen)) IN ('F', 'FEMALE') THEN 'Female'
                WHEN UPPER(TRIM(gen)) IN ('M', 'MALE')   THEN 'Male'
                ELSE 'n/a'
            END AS gen -- Normalize gender values and handle unknown cases
        FROM bronze.erp_cust_az12;
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> silver.erp_cust_az12 loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        -- ------------------------------------------------------------------
        -- Loading silver.erp_loc_a101
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        TRUNCATE TABLE silver.erp_loc_a101;
        INSERT INTO silver.erp_loc_a101 (
            cid,
            cntry
        )
        SELECT
            REPLACE(cid, '-', '') AS cid,
            CASE
                WHEN TRIM(cntry) = 'DE' THEN 'Germany'
                WHEN TRIM(cntry) IN ('US', 'USA') THEN 'United States'
                WHEN TRIM(cntry) = '' OR cntry IS NULL THEN 'n/a'
                ELSE TRIM(cntry)
            END AS cntry -- Normalize and handle missing or blank country codes
        FROM bronze.erp_loc_a101;
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> silver.erp_loc_a101 loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        -- ------------------------------------------------------------------
        -- Loading silver.erp_px_cat_g1v2
        -- ------------------------------------------------------------------
        SET start_time = CURRENT_TIMESTAMP();
        TRUNCATE TABLE silver.erp_px_cat_g1v2;
        INSERT INTO silver.erp_px_cat_g1v2 (
            id,
            cat,
            subcat,
            maintenance
        )
        SELECT
            id,
            cat,
            subcat,
            maintenance
        FROM bronze.erp_px_cat_g1v2;
        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('>> silver.erp_px_cat_g1v2 loaded in %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), start_time, SECOND))]);

        SET run_log = ARRAY_CONCAT(run_log, [FORMAT('Loading Silver Layer is Completed - Total Load Duration: %d s',
            TIMESTAMP_DIFF(CURRENT_TIMESTAMP(), batch_start_time, SECOND))]);
        SELECT message FROM UNNEST(run_log) AS message WITH OFFSET pos ORDER BY pos;

    EXCEPTION WHEN ERROR THEN
        SELECT message FROM UNNEST(ARRAY_CONCAT(run_log, [
            'ERROR OCCURED DURING LOADING SILVER LAYER',
            CONCAT('Error Message: ', @@error.message),
            CONCAT('Failed Statement: ', @@error.statement_text)
        ])) AS message WITH OFFSET pos ORDER BY pos;
        RAISE USING MESSAGE = @@error.message;
    END;
END;
