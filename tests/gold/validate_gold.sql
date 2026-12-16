
/*
===============================================================================
Gold Layer Validation: Dimensions and Fact Table
===============================================================================
Purpose:
    Run repeatable validation checks against the Gold dimensional model.

Objects covered:
    - gold.dim_customers
    - gold.dim_products
    - gold.fact_sales

Checks included:
    1. Surrogate-key and business-key uniqueness in dimensions.
    2. Fact-to-dimension lookup completeness.
    3. Silver-to-Gold sales row-count reconciliation.
    4. Fact-table grain uniqueness (order_number + product_key).
    5. Sales calculation consistency.
    6. Date and measure quality.
    7. Product category lookup completeness.
    8. Source-level diagnostics for invalid order dates.

Usage:
    - Execute after Bronze and Silver have been loaded and scripts/gold/ddl_gold.sql
      has created the Gold views.
    - Run while connected to the DataWarehouse database. This script also issues
      USE DataWarehouse for convenience.
    - Review the validation scorecard first. PASS means no issue was detected.
      FAIL means the check did not meet its expectation. WARN identifies a known
      or potentially explainable data-quality exception that still needs review.
    - Detail queries at the end return the records behind detected issues.

Important:
    - This is a repeatable, manually executed T-SQL validation script. It is not
      currently wired to a CI pipeline or an automated test runner.
    - The current dataset has 19 NULL order dates, traced to 17 zero values and
      two malformed values in the Bronze source. These are reported as WARN,
      not silently treated as passing data.
    - The Silver transformation standardises CRM category code CO_PE to ERP
      category code CO_PD. The latest run matched all seven Pedals products;
      any future unmatched product category rows are reported as WARN.
===============================================================================
*/

USE DataWarehouse;
GO

SET NOCOUNT ON;
GO

-- =============================================================================
-- 1. GOLD VALIDATION SCORECARD
--    Expected: zero issues for PASS checks.
--    WARN checks expose known or explainable exceptions for review.
-- =============================================================================

;WITH
customer_surrogate_key_duplicates AS
(
    SELECT customer_key
    FROM gold.dim_customers
    GROUP BY customer_key
    HAVING COUNT_BIG(*) > 1
),
customer_business_key_duplicates AS
(
    SELECT customer_id
    FROM gold.dim_customers
    GROUP BY customer_id
    HAVING COUNT_BIG(*) > 1
),
product_surrogate_key_duplicates AS
(
    SELECT product_key
    FROM gold.dim_products
    GROUP BY product_key
    HAVING COUNT_BIG(*) > 1
),
product_business_key_duplicates AS
(
    SELECT product_number
    FROM gold.dim_products
    GROUP BY product_number
    HAVING COUNT_BIG(*) > 1
),
unmatched_customer_lookups AS
(
    SELECT f.order_number, f.customer_key
    FROM gold.fact_sales AS f
    LEFT JOIN gold.dim_customers AS c
        ON f.customer_key = c.customer_key
    WHERE f.customer_key IS NULL
       OR c.customer_key IS NULL
),
unmatched_product_lookups AS
(
    SELECT f.order_number, f.product_key
    FROM gold.fact_sales AS f
    LEFT JOIN gold.dim_products AS p
        ON f.product_key = p.product_key
    WHERE f.product_key IS NULL
       OR p.product_key IS NULL
),
duplicate_fact_grain AS
(
    SELECT order_number, product_key
    FROM gold.fact_sales
    GROUP BY order_number, product_key
    HAVING COUNT_BIG(*) > 1
),
sales_calculation_issues AS
(
    SELECT order_number, product_key, sales_amount, quantity, price
    FROM gold.fact_sales
    WHERE sales_amount IS NULL
       OR quantity IS NULL
       OR price IS NULL
       OR CONVERT(BIGINT, sales_amount)
          <> CONVERT(BIGINT, quantity) * CONVERT(BIGINT, price)
),
invalid_quantities AS
(
    SELECT order_number, product_key, quantity
    FROM gold.fact_sales
    WHERE quantity IS NULL OR quantity <= 0
),
invalid_prices AS
(
    SELECT order_number, product_key, price
    FROM gold.fact_sales
    WHERE price IS NULL OR price <= 0
),
invalid_sales_amounts AS
(
    SELECT order_number, product_key, sales_amount
    FROM gold.fact_sales
    WHERE sales_amount IS NULL OR sales_amount <= 0
),
null_shipping_dates AS
(
    SELECT order_number, product_key
    FROM gold.fact_sales
    WHERE shipping_date IS NULL
),
null_due_dates AS
(
    SELECT order_number, product_key
    FROM gold.fact_sales
    WHERE due_date IS NULL
),
null_order_dates AS
(
    SELECT order_number, product_key
    FROM gold.fact_sales
    WHERE order_date IS NULL
),
products_without_category_match AS
(
    SELECT product_number, category_id
    FROM gold.dim_products
    WHERE category IS NULL
),
validation_checks AS
(
    SELECT
        CAST(N'Customer surrogate-key uniqueness' AS NVARCHAR(120)) AS check_name,
        COUNT_BIG(*) AS observed_issue_count,
        CAST(N'0 duplicate groups' AS NVARCHAR(120)) AS expected_result,
        CAST(CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS VARCHAR(10)) AS status
    FROM customer_surrogate_key_duplicates

    UNION ALL

    SELECT
        N'Customer business-key uniqueness', COUNT_BIG(*),
        N'0 duplicate groups',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM customer_business_key_duplicates

    UNION ALL

    SELECT
        N'Product surrogate-key uniqueness', COUNT_BIG(*),
        N'0 duplicate groups',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM product_surrogate_key_duplicates

    UNION ALL

    SELECT
        N'Product business-key uniqueness', COUNT_BIG(*),
        N'0 duplicate groups',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM product_business_key_duplicates

    UNION ALL

    SELECT
        N'Fact-to-customer dimension lookup', COUNT_BIG(*),
        N'0 unmatched fact records',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM unmatched_customer_lookups

    UNION ALL

    SELECT
        N'Fact-to-product dimension lookup', COUNT_BIG(*),
        N'0 unmatched fact records',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM unmatched_product_lookups

    UNION ALL

    SELECT
        N'Silver-to-Gold sales row-count difference',
        CASE
            WHEN s.row_count = g.row_count THEN CONVERT(BIGINT, 0)
            ELSE ABS(s.row_count - g.row_count)
        END,
        N'0 row-count difference',
        CASE WHEN s.row_count = g.row_count THEN 'PASS' ELSE 'FAIL' END
    FROM
        (SELECT COUNT_BIG(*) AS row_count FROM silver.crm_sales_details) AS s
    CROSS JOIN
        (SELECT COUNT_BIG(*) AS row_count FROM gold.fact_sales) AS g

    UNION ALL

    SELECT
        N'Fact grain uniqueness (order + product)', COUNT_BIG(*),
        N'0 duplicate combinations',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM duplicate_fact_grain

    UNION ALL

    SELECT
        N'Sales calculation consistency', COUNT_BIG(*),
        N'0 NULL or mismatched calculations',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM sales_calculation_issues

    UNION ALL

    SELECT
        N'Positive, non-NULL quantities', COUNT_BIG(*),
        N'0 invalid records',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM invalid_quantities

    UNION ALL

    SELECT
        N'Positive, non-NULL prices', COUNT_BIG(*),
        N'0 invalid records',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM invalid_prices

    UNION ALL

    SELECT
        N'Positive, non-NULL sales amounts', COUNT_BIG(*),
        N'0 invalid records',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM invalid_sales_amounts

    UNION ALL

    SELECT
        N'Non-NULL shipping dates', COUNT_BIG(*),
        N'0 NULL dates',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM null_shipping_dates

    UNION ALL

    SELECT
        N'Non-NULL due dates', COUNT_BIG(*),
        N'0 NULL dates',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'FAIL' END
    FROM null_due_dates

    UNION ALL

    SELECT
        N'NULL order dates (known source anomaly)', COUNT_BIG(*),
        N'0 preferred; current snapshot contains 19 known exceptions',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'WARN' END
    FROM null_order_dates

    UNION ALL

    SELECT
        N'Product category lookup completeness', COUNT_BIG(*),
        N'0 unmatched products; CO_PE is standardised to CO_PD in Silver',
        CASE WHEN COUNT_BIG(*) = 0 THEN 'PASS' ELSE 'WARN' END
    FROM products_without_category_match
)
SELECT
    check_name,
    observed_issue_count,
    expected_result,
    status
FROM validation_checks
ORDER BY
    CASE status WHEN 'FAIL' THEN 1 WHEN 'WARN' THEN 2 ELSE 3 END,
    check_name;
GO

-- =============================================================================
-- 2. ROW-COUNT RECONCILIATION AND FACT TABLE PROFILE
--    The first query shows both counts and their difference. The second query
--    provides descriptive fact metrics for comparison between project runs.
-- =============================================================================

SELECT
    s.silver_sales_count,
    g.gold_fact_count,
    CASE
        WHEN s.silver_sales_count = g.gold_fact_count THEN CONVERT(BIGINT, 0)
        ELSE ABS(s.silver_sales_count - g.gold_fact_count)
    END AS row_count_difference
FROM
    (SELECT COUNT_BIG(*) AS silver_sales_count FROM silver.crm_sales_details) AS s
CROSS JOIN
    (SELECT COUNT_BIG(*) AS gold_fact_count FROM gold.fact_sales) AS g;
GO

SELECT
    COUNT_BIG(*) AS total_records,
    COUNT(DISTINCT order_number) AS distinct_orders,
    COUNT(DISTINCT customer_key) AS distinct_customers,
    COUNT(DISTINCT product_key) AS distinct_products,
    SUM(CONVERT(BIGINT, quantity)) AS total_quantity,
    SUM(CONVERT(BIGINT, sales_amount)) AS total_sales
FROM gold.fact_sales;
GO

-- =============================================================================
-- 3. DETAIL QUERIES
--    These queries return exception records. Empty results are expected unless
--    the scorecard reports a FAIL or a WARN that requires investigation.
-- =============================================================================

-- 3.1 Duplicate customer surrogate keys. Expectation: no rows.
SELECT
    customer_key,
    COUNT_BIG(*) AS occurrence_count
FROM gold.dim_customers
GROUP BY customer_key
HAVING COUNT_BIG(*) > 1;
GO

-- 3.2 Duplicate customer business identifiers. Expectation: no rows.
SELECT
    customer_id,
    COUNT_BIG(*) AS occurrence_count
FROM gold.dim_customers
GROUP BY customer_id
HAVING COUNT_BIG(*) > 1;
GO

-- 3.3 Duplicate product surrogate keys. Expectation: no rows.
SELECT
    product_key,
    COUNT_BIG(*) AS occurrence_count
FROM gold.dim_products
GROUP BY product_key
HAVING COUNT_BIG(*) > 1;
GO

-- 3.4 Duplicate product business identifiers. Expectation: no rows.
SELECT
    product_number,
    COUNT_BIG(*) AS occurrence_count
FROM gold.dim_products
GROUP BY product_number
HAVING COUNT_BIG(*) > 1;
GO

-- 3.5 Fact records with missing customer or product dimension lookups.
--     Expectation: no rows.
SELECT
    f.order_number,
    f.product_key,
    f.customer_key,
    'Missing product dimension lookup' AS lookup_issue
FROM gold.fact_sales AS f
LEFT JOIN gold.dim_products AS p
    ON f.product_key = p.product_key
WHERE f.product_key IS NULL
   OR p.product_key IS NULL

UNION ALL

SELECT
    f.order_number,
    f.product_key,
    f.customer_key,
    'Missing customer dimension lookup' AS lookup_issue
FROM gold.fact_sales AS f
LEFT JOIN gold.dim_customers AS c
    ON f.customer_key = c.customer_key
WHERE f.customer_key IS NULL
   OR c.customer_key IS NULL;
GO

-- 3.6 Duplicate order/product combinations. Expectation: no rows.
SELECT
    order_number,
    product_key,
    COUNT_BIG(*) AS occurrence_count
FROM gold.fact_sales
GROUP BY order_number, product_key
HAVING COUNT_BIG(*) > 1
ORDER BY occurrence_count DESC;
GO

-- 3.7 Sales calculation mismatches or NULL inputs. Expectation: no rows.
SELECT
    order_number,
    product_key,
    sales_amount,
    quantity,
    price,
    CONVERT(BIGINT, quantity) * CONVERT(BIGINT, price) AS calculated_sales
FROM gold.fact_sales
WHERE sales_amount IS NULL
   OR quantity IS NULL
   OR price IS NULL
   OR CONVERT(BIGINT, sales_amount)
      <> CONVERT(BIGINT, quantity) * CONVERT(BIGINT, price);
GO

-- 3.8 Invalid or missing measure values. Expectation: no rows.
SELECT
    order_number,
    product_key,
    quantity,
    price,
    sales_amount
FROM gold.fact_sales
WHERE quantity IS NULL OR quantity <= 0
   OR price IS NULL OR price <= 0
   OR sales_amount IS NULL OR sales_amount <= 0;
GO

-- 3.9 Missing date values. Current snapshot: 19 NULL order dates; no NULL
--     shipping or due dates. Order-date records are a known source exception.
SELECT
    order_number,
    product_key,
    customer_key,
    order_date,
    shipping_date,
    due_date
FROM gold.fact_sales
WHERE order_date IS NULL
   OR shipping_date IS NULL
   OR due_date IS NULL
ORDER BY order_number, product_key;
GO

-- 3.10 Product rows without a category description. Expectation: no rows
--      after Silver category standardisation. Investigate any new unmatched codes.
SELECT
    product_number,
    product_name,
    category_id,
    category,
    subcategory
FROM gold.dim_products
WHERE category IS NULL
ORDER BY category_id, product_number;
GO

-- 3.11 Trace malformed CRM source order dates in Bronze.
--      Current snapshot: 17 zero values and 2 malformed values.
--      The length check enforces the expected eight-digit YYYYMMDD format;
--      TRY_CONVERT also catches impossible calendar dates.
SELECT
    sls_ord_num,
    sls_prd_key,
    sls_cust_id,
    sls_order_dt,
    CASE
        WHEN sls_order_dt IS NULL THEN 'NULL source value'
        WHEN LEN(CONVERT(VARCHAR(20), sls_order_dt)) <> 8 THEN 'Invalid YYYYMMDD length or zero value'
        WHEN TRY_CONVERT(DATE, CONVERT(VARCHAR(20), sls_order_dt), 112) IS NULL
            THEN 'Invalid calendar date'
    END AS source_date_issue
FROM bronze.crm_sales_details
WHERE sls_order_dt IS NULL
   OR LEN(CONVERT(VARCHAR(20), sls_order_dt)) <> 8
   OR TRY_CONVERT(DATE, CONVERT(VARCHAR(20), sls_order_dt), 112) IS NULL
ORDER BY sls_ord_num, sls_prd_key;
GO
