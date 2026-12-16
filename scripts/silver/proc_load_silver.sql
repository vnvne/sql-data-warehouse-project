
/*
===============================================================================
Stored Procedure: Load Silver Layer (Bronze -> Silver)
===============================================================================
Script Purpose:
    This stored procedure performs the ETL (Extract, Transform, Load) process
    to populate the Silver layer tables using data from the Bronze layer.

    The Silver layer applies data cleansing, standardization, transformation,
    and business rules to prepare data for analytical consumption.

Actions Performed:
    - Truncates existing Silver tables before loading.
    - Removes duplicate customer records.
    - Cleans and standardizes customer attributes.
    - Transforms product keys and product categories.
    - Standardizes CRM category code CO_PE to ERP category code CO_PD.
    - Calculates product validity end dates using LEAD().
    - Converts integer date values into DATE values.
    - Applies sales and pricing business rules.
    - Standardizes ERP customer and location attributes.
    - Loads ERP product category data.
    - Displays execution duration and loading progress.

Parameters:
    None.

Usage Example:
    EXEC silver.load_silver;

Important Notes:
    - This procedure performs a full refresh of Silver tables.
    - Existing Silver data is truncated before each table is loaded.
    - If an error occurs, the procedure reports the error and re-throws it.
    - The procedure does not currently use a transaction across all tables.

===============================================================================
*/

USE DataWarehouse;
GO

CREATE OR ALTER PROCEDURE silver.load_silver
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @start_time DATETIME,
        @end_time DATETIME,
        @batch_start_time DATETIME,
        @batch_end_time DATETIME;

    BEGIN TRY

        -- ================================================================
        -- INITIALIZE BATCH EXECUTION
        -- ================================================================

        SET @batch_start_time = GETDATE();

        PRINT '================================================';
        PRINT '              LOADING SILVER LAYER';
        PRINT '================================================';
        PRINT 'Source      : Bronze Layer';
        PRINT 'Destination : Silver Layer';
        PRINT 'Load Type   : Full Refresh';
        PRINT '================================================';


        -- ================================================================
        -- LOAD CRM TABLES
        -- ================================================================

        PRINT '';
        PRINT '------------------------------------------------';
        PRINT '              LOADING CRM TABLES';
        PRINT '------------------------------------------------';


        -- ------------------------------------------------
        -- 1. Load silver.crm_cust_info
        -- ------------------------------------------------

        SET @start_time = GETDATE();

        PRINT '';
        PRINT '>> Starting: silver.crm_cust_info';
        PRINT '>> Step 1: Truncating existing Silver customer data';

        TRUNCATE TABLE silver.crm_cust_info;

        PRINT '>> Step 2: Inserting cleansed customer data from Bronze';
        PRINT '>> Applying transformations:';
        PRINT '   - Removing unwanted spaces from names';
        PRINT '   - Standardizing marital status';
        PRINT '   - Standardizing gender';
        PRINT '   - Removing duplicate customer records';
        PRINT '   - Retaining the latest record for each customer';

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
            TRIM(cst_lastname) AS cst_lastname,

            CASE
                WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
                WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
                ELSE 'n/a'
            END AS cst_marital_status,

            CASE
                WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
                WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
                ELSE 'n/a'
            END AS cst_gndr,

            cst_create_date

        FROM (
            SELECT
                *,
                ROW_NUMBER() OVER (
                    PARTITION BY cst_id
                    ORDER BY cst_create_date DESC
                ) AS flag_last
            FROM bronze.crm_cust_info
            WHERE cst_id IS NOT NULL
        ) t
        WHERE flag_last = 1;

        SET @end_time = GETDATE();

        PRINT '>> Completed: silver.crm_cust_info';
        PRINT '>> Load Duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20))
            + ' seconds';
        PRINT '>> ----------------------------------------------';


        -- ------------------------------------------------
        -- 2. Load silver.crm_prd_info
        -- ------------------------------------------------

        SET @start_time = GETDATE();

        PRINT '';
        PRINT '>> Starting: silver.crm_prd_info';
        PRINT '>> Step 1: Truncating existing Silver product data';

        TRUNCATE TABLE silver.crm_prd_info;

        PRINT '>> Step 2: Inserting transformed product data from Bronze';
        PRINT '>> Applying transformations:';
        PRINT '   - Extracting category ID from product key';
        PRINT '   - Mapping CRM category code CO_PE to ERP category code CO_PD';
        PRINT '   - Extracting product business key';
        PRINT '   - Replacing NULL product costs with zero';
        PRINT '   - Standardizing product line descriptions';
        PRINT '   - Converting product start dates';
        PRINT '   - Calculating product end dates using LEAD()';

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
            prd_id,

            -- Cross-system standardization: CRM uses CO_PE; the ERP master
            -- identifies the matching Components / Pedals category as CO_PD.
            CASE
                WHEN REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') = 'CO_PE'
                    THEN 'CO_PD'
                ELSE REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_')
            END AS cat_id,

            SUBSTRING(prd_key, 7, LEN(prd_key)) AS prd_key,

            prd_nm,

            ISNULL(prd_cost, 0) AS prd_cost,

            CASE
                WHEN UPPER(TRIM(prd_line)) = 'M' THEN 'Mountain'
                WHEN UPPER(TRIM(prd_line)) = 'R' THEN 'Road'
                WHEN UPPER(TRIM(prd_line)) = 'S' THEN 'Other Sales'
                WHEN UPPER(TRIM(prd_line)) = 'T' THEN 'Touring'
                ELSE 'n/a'
            END AS prd_line,

            CAST(prd_start_dt AS DATE) AS prd_start_dt,

            CAST(
                LEAD(prd_start_dt) OVER (
                    PARTITION BY prd_key
                    ORDER BY prd_start_dt
                ) - 1
                AS DATE
            ) AS prd_end_dt

        FROM bronze.crm_prd_info;

        SET @end_time = GETDATE();

        PRINT '>> Completed: silver.crm_prd_info';
        PRINT '>> Load Duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20))
            + ' seconds';
        PRINT '>> ----------------------------------------------';


        -- ------------------------------------------------
        -- 3. Load silver.crm_sales_details
        -- ------------------------------------------------

        SET @start_time = GETDATE();

        PRINT '';
        PRINT '>> Starting: silver.crm_sales_details';
        PRINT '>> Step 1: Truncating existing Silver sales data';

        TRUNCATE TABLE silver.crm_sales_details;

        PRINT '>> Step 2: Inserting transformed sales data from Bronze';
        PRINT '>> Applying transformations:';
        PRINT '   - Converting integer date values into DATE values';
        PRINT '   - Handling invalid or missing date values';
        PRINT '   - Recalculating invalid sales amounts';
        PRINT '   - Correcting invalid or missing product prices';
        PRINT '   - Applying sales = quantity * price business rule';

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
                WHEN sls_order_dt = 0 OR LEN(sls_order_dt) != 8
                    THEN NULL
                ELSE CAST(CAST(sls_order_dt AS VARCHAR) AS DATE)
            END AS sls_order_dt,

            CASE
                WHEN sls_ship_dt = 0 OR LEN(sls_ship_dt) != 8
                    THEN NULL
                ELSE CAST(CAST(sls_ship_dt AS VARCHAR) AS DATE)
            END AS sls_ship_dt,

            CASE
                WHEN sls_due_dt = 0 OR LEN(sls_due_dt) != 8
                    THEN NULL
                ELSE CAST(CAST(sls_due_dt AS VARCHAR) AS DATE)
            END AS sls_due_dt,

            CASE
                WHEN sls_sales IS NULL
                  OR sls_sales <= 0
                  OR sls_sales != sls_quantity * ABS(sls_price)
                    THEN sls_quantity * ABS(sls_price)
                ELSE sls_sales
            END AS sls_sales,

            sls_quantity,

            CASE
                WHEN sls_price IS NULL OR sls_price <= 0
                    THEN sls_sales / NULLIF(sls_quantity, 0)
                ELSE sls_price
            END AS sls_price

        FROM bronze.crm_sales_details;

        SET @end_time = GETDATE();

        PRINT '>> Completed: silver.crm_sales_details';
        PRINT '>> Load Duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20))
            + ' seconds';
        PRINT '>> ----------------------------------------------';


        -- ================================================================
        -- LOAD ERP TABLES
        -- ================================================================

        PRINT '';
        PRINT '------------------------------------------------';
        PRINT '              LOADING ERP TABLES';
        PRINT '------------------------------------------------';


        -- ------------------------------------------------
        -- 4. Load silver.erp_cust_az12
        -- ------------------------------------------------

        SET @start_time = GETDATE();

        PRINT '';
        PRINT '>> Starting: silver.erp_cust_az12';
        PRINT '>> Step 1: Truncating existing Silver ERP customer data';

        TRUNCATE TABLE silver.erp_cust_az12;

        PRINT '>> Step 2: Inserting transformed ERP customer data';
        PRINT '>> Applying transformations:';
        PRINT '   - Removing NAS prefix from customer IDs';
        PRINT '   - Replacing future birth dates with NULL';
        PRINT '   - Standardizing gender values';
        PRINT '   - Handling missing or unknown gender values';

        INSERT INTO silver.erp_cust_az12 (
            cid,
            bdate,
            gen
        )
        SELECT
            CASE
                WHEN cid LIKE 'NAS%'
                    THEN SUBSTRING(cid, 4, LEN(cid))
                ELSE cid
            END AS cid,

            CASE
                WHEN bdate > GETDATE() THEN NULL
                ELSE bdate
            END AS bdate,

            CASE
                WHEN UPPER(TRIM(gen)) IN ('F', 'FEMALE') THEN 'Female'
                WHEN UPPER(TRIM(gen)) IN ('M', 'MALE') THEN 'Male'
                ELSE 'n/a'
            END AS gen

        FROM bronze.erp_cust_az12;

        SET @end_time = GETDATE();

        PRINT '>> Completed: silver.erp_cust_az12';
        PRINT '>> Load Duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20))
            + ' seconds';
        PRINT '>> ----------------------------------------------';


        -- ------------------------------------------------
        -- 5. Load silver.erp_loc_a101
        -- ------------------------------------------------

        SET @start_time = GETDATE();

        PRINT '';
        PRINT '>> Starting: silver.erp_loc_a101';
        PRINT '>> Step 1: Truncating existing Silver ERP location data';

        TRUNCATE TABLE silver.erp_loc_a101;

        PRINT '>> Step 2: Inserting transformed ERP location data';
        PRINT '>> Applying transformations:';
        PRINT '   - Removing hyphens from customer IDs';
        PRINT '   - Standardizing country codes';
        PRINT '   - Mapping DE to Germany';
        PRINT '   - Mapping US and USA to United States';
        PRINT '   - Handling NULL and blank country values';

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
            END AS cntry

        FROM bronze.erp_loc_a101;

        SET @end_time = GETDATE();

        PRINT '>> Completed: silver.erp_loc_a101';
        PRINT '>> Load Duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20))
            + ' seconds';
        PRINT '>> ----------------------------------------------';


        -- ------------------------------------------------
        -- 6. Load silver.erp_px_cat_g1v2
        -- ------------------------------------------------

        SET @start_time = GETDATE();

        PRINT '';
        PRINT '>> Starting: silver.erp_px_cat_g1v2';
        PRINT '>> Step 1: Truncating existing Silver ERP product category data';

        TRUNCATE TABLE silver.erp_px_cat_g1v2;

        PRINT '>> Step 2: Inserting ERP product category data from Bronze';
        PRINT '>> Source attributes are copied into Silver without additional transformations';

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

        SET @end_time = GETDATE();

        PRINT '>> Completed: silver.erp_px_cat_g1v2';
        PRINT '>> Load Duration: '
            + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS NVARCHAR(20))
            + ' seconds';
        PRINT '>> ----------------------------------------------';


        -- ================================================================
        -- BATCH COMPLETION SUMMARY
        -- ================================================================

        SET @batch_end_time = GETDATE();

        PRINT '';
        PRINT '================================================';
        PRINT '         SILVER LAYER LOAD COMPLETED';
        PRINT '================================================';
        PRINT 'All six Silver tables have been processed.';
        PRINT 'Total Load Duration: '
            + CAST(
                DATEDIFF(SECOND, @batch_start_time, @batch_end_time)
                AS NVARCHAR(20)
            )
            + ' seconds';
        PRINT '================================================';

    END TRY

    BEGIN CATCH

        -- ================================================================
        -- ERROR HANDLING
        -- ================================================================

        PRINT '';
        PRINT '================================================';
        PRINT '       ERROR OCCURRED DURING SILVER LOAD';
        PRINT '================================================';
        PRINT 'Error Message : ' + ERROR_MESSAGE();
        PRINT 'Error Number  : ' + CAST(ERROR_NUMBER() AS NVARCHAR(20));
        PRINT 'Error State   : ' + CAST(ERROR_STATE() AS NVARCHAR(20));
        PRINT 'Error Line    : ' + CAST(ERROR_LINE() AS NVARCHAR(20));
        PRINT '================================================';

        -- Re-throw the error so the calling process recognises the failure.
        THROW;

    END CATCH;

END;
GO

-- Execute the Silver layer loading procedure
EXEC silver.load_silver;
GO



/*
===============================================================================
POST-LOAD VALIDATION: SILVER LAYER
===============================================================================
Purpose:
    Performs basic validation after the Silver layer loading procedure
    has completed.

Validation Checks:
    1. Displays row counts for all six Silver tables.
    2. Compares Bronze and Silver row counts.
    3. Displays sample records from each Silver table.

Note:
    Row counts may differ between Bronze and Silver because of data
    cleansing and deduplication transformations.
===============================================================================
*/

USE DataWarehouse;
GO


-- ================================================================
-- 1. ROW COUNT VALIDATION: BRONZE VS SILVER
-- ================================================================

PRINT '================================================';
PRINT '       SILVER LAYER ROW COUNT VALIDATION';
PRINT '================================================';

SELECT
    'crm_cust_info' AS table_name,
    (SELECT COUNT_BIG(*) FROM bronze.crm_cust_info) AS bronze_count,
    (SELECT COUNT_BIG(*) FROM silver.crm_cust_info) AS silver_count,
    (SELECT COUNT_BIG(*) FROM bronze.crm_cust_info)
        - (SELECT COUNT_BIG(*) FROM silver.crm_cust_info) AS record_difference

UNION ALL

SELECT
    'crm_prd_info',
    (SELECT COUNT_BIG(*) FROM bronze.crm_prd_info),
    (SELECT COUNT_BIG(*) FROM silver.crm_prd_info),
    (SELECT COUNT_BIG(*) FROM bronze.crm_prd_info)
        - (SELECT COUNT_BIG(*) FROM silver.crm_prd_info)

UNION ALL

SELECT
    'crm_sales_details',
    (SELECT COUNT_BIG(*) FROM bronze.crm_sales_details),
    (SELECT COUNT_BIG(*) FROM silver.crm_sales_details),
    (SELECT COUNT_BIG(*) FROM bronze.crm_sales_details)
        - (SELECT COUNT_BIG(*) FROM silver.crm_sales_details)

UNION ALL

SELECT
    'erp_loc_a101',
    (SELECT COUNT_BIG(*) FROM bronze.erp_loc_a101),
    (SELECT COUNT_BIG(*) FROM silver.erp_loc_a101),
    (SELECT COUNT_BIG(*) FROM bronze.erp_loc_a101)
        - (SELECT COUNT_BIG(*) FROM silver.erp_loc_a101)

UNION ALL

SELECT
    'erp_cust_az12',
    (SELECT COUNT_BIG(*) FROM bronze.erp_cust_az12),
    (SELECT COUNT_BIG(*) FROM silver.erp_cust_az12),
    (SELECT COUNT_BIG(*) FROM bronze.erp_cust_az12)
        - (SELECT COUNT_BIG(*) FROM silver.erp_cust_az12)

UNION ALL

SELECT
    'erp_px_cat_g1v2',
    (SELECT COUNT_BIG(*) FROM bronze.erp_px_cat_g1v2),
    (SELECT COUNT_BIG(*) FROM silver.erp_px_cat_g1v2),
    (SELECT COUNT_BIG(*) FROM bronze.erp_px_cat_g1v2)
        - (SELECT COUNT_BIG(*) FROM silver.erp_px_cat_g1v2);


-- ================================================================
-- 2. SAMPLE DATA INSPECTION: SILVER TABLES
-- ================================================================

PRINT '';
PRINT '================================================';
PRINT '       SILVER LAYER SAMPLE DATA INSPECTION';
PRINT '================================================';

-- CRM customer data
PRINT '>> Sample Records: silver.crm_cust_info';

SELECT TOP 10 *
FROM silver.crm_cust_info;


-- CRM product data
PRINT '>> Sample Records: silver.crm_prd_info';

SELECT TOP 10 *
FROM silver.crm_prd_info;


-- CRM sales data
PRINT '>> Sample Records: silver.crm_sales_details';

SELECT TOP 10 *
FROM silver.crm_sales_details;


-- ERP location data
PRINT '>> Sample Records: silver.erp_loc_a101';

SELECT TOP 10 *
FROM silver.erp_loc_a101;


-- ERP customer data
PRINT '>> Sample Records: silver.erp_cust_az12';

SELECT TOP 10 *
FROM silver.erp_cust_az12;


-- ERP product category data
PRINT '>> Sample Records: silver.erp_px_cat_g1v2';

SELECT TOP 10 *
FROM silver.erp_px_cat_g1v2;


PRINT '';
PRINT '================================================';
PRINT '    SILVER LAYER VALIDATION COMPLETED';
PRINT '================================================';
GO
