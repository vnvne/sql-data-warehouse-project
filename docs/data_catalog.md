
# Data Catalog

This document describes the datasets, tables, columns, transformations, keys, and relationships implemented in the SQL Server data warehouse. It is the detailed reference for the data model; the repository [README](../README.md) provides the project overview and setup summary.

> **Scope and accuracy:** Table and column names and SQL data types below are taken from the repository's `CREATE TABLE` statements and Gold view definitions. Transformation descriptions are taken from the loading procedures. Column business meanings are interpreted from the source names and implemented logic; they should be confirmed against authoritative CRM/ERP source-system documentation if that documentation becomes available. Validation figures are a snapshot from the current project run, not permanent guarantees for future loads.

---

## 1. Catalog at a glance

| Layer | Object type | Objects | Purpose |
|---|---|---:|---|
| Bronze | Tables | 6 | Source-aligned landing tables loaded from CSV files. |
| Silver | Tables | 6 | Cleansed and standardised tables, with load metadata. |
| Gold | Views | 3 | Two dimensions and one sales fact view for analytics. |

### Naming convention

- `bronze`, `silver`, and `gold` are database schemas in `DataWarehouse`.
- `crm_` identifies records from the CRM source datasets.
- `erp_` identifies records from the ERP source datasets.
- Gold objects use dimensional-modelling names: `dim_` for dimensions and `fact_` for facts.
- The DDL does not declare formal primary-key or foreign-key constraints. Keys described in this catalog are logical/business keys or view-generated surrogate keys unless explicitly stated otherwise.

## 2. Architecture and lineage

```mermaid
flowchart TD
    subgraph Sources[Source CSV files]
        C1[cust_info.csv]
        C2[prd_info.csv]
        C3[sales_details.csv]
        E1[CUST_AZ12.csv]
        E2[LOC_A101.csv]
        E3[PX_CAT_G1V2.csv]
    end

    subgraph Bronze[Bronze tables]
        B1[bronze.crm_cust_info]
        B2[bronze.crm_prd_info]
        B3[bronze.crm_sales_details]
        B4[bronze.erp_cust_az12]
        B5[bronze.erp_loc_a101]
        B6[bronze.erp_px_cat_g1v2]
    end

    subgraph Silver[Silver tables]
        S1[silver.crm_cust_info]
        S2[silver.crm_prd_info]
        S3[silver.crm_sales_details]
        S4[silver.erp_cust_az12]
        S5[silver.erp_loc_a101]
        S6[silver.erp_px_cat_g1v2]
    end

    subgraph Gold[Gold views]
        G1[gold.dim_customers]
        G2[gold.dim_products]
        G3[gold.fact_sales]
    end

    C1 --> B1 --> S1 --> G1
    E1 --> B4 --> S4 --> G1
    E2 --> B5 --> S5 --> G1
    C2 --> B2 --> S2 --> G2
    E3 --> B6 --> S6 --> G2
    C3 --> B3 --> S3 --> G3
    G1 --> G3
    G2 --> G3
```

### Source-to-Gold lineage

| Source file | Bronze table | Silver table | Gold destination | Attributes contributed to Gold |
|---|---|---|---|---|
| `cust_info.csv` | `bronze.crm_cust_info` | `silver.crm_cust_info` | `gold.dim_customers` | Customer identifiers, name, marital status, CRM gender, customer creation date |
| `prd_info.csv` | `bronze.crm_prd_info` | `silver.crm_prd_info` | `gold.dim_products` | Product identifiers, name, category key, cost, product line, current product start date |
| `sales_details.csv` | `bronze.crm_sales_details` | `silver.crm_sales_details` | `gold.fact_sales` | Order number, customer/product identifiers, order/shipping/due dates, sales, quantity, price |
| `CUST_AZ12.csv` | `bronze.erp_cust_az12` | `silver.erp_cust_az12` | `gold.dim_customers` | Customer identifier, birthdate, ERP gender |
| `LOC_A101.csv` | `bronze.erp_loc_a101` | `silver.erp_loc_a101` | `gold.dim_customers` | Customer identifier and country |
| `PX_CAT_G1V2.csv` | `bronze.erp_px_cat_g1v2` | `silver.erp_px_cat_g1v2` | `gold.dim_products` | Product category, subcategory, maintenance attribute |

## 3. Source datasets

The project uses six CSV datasets: three CRM datasets and three ERP datasets. The CSV files are not included in the repository; the `datasets/` directory currently contains a placeholder. The Bronze loading procedure expects the files at local paths configured in `scripts/bronze/proc_load_bronze.sql`.

| Source system | CSV file | Entity represented | Bronze destination |
|---|---|---|---|
| CRM | `cust_info.csv` | Customer master information | `bronze.crm_cust_info` |
| CRM | `prd_info.csv` | Product master and product-version information | `bronze.crm_prd_info` |
| CRM | `sales_details.csv` | Sales order line information | `bronze.crm_sales_details` |
| ERP | `CUST_AZ12.csv` | Customer birthdate and gender attributes | `bronze.erp_cust_az12` |
| ERP | `LOC_A101.csv` | Customer location/country attributes | `bronze.erp_loc_a101` |
| ERP | `PX_CAT_G1V2.csv` | Product category attributes | `bronze.erp_px_cat_g1v2` |

---

## 4. CRM customer data

### 4.1 Bronze: `bronze.crm_cust_info`

**Source:** `cust_info.csv`  
**Purpose:** Landing table for CRM customer master records.  
**Row meaning:** One source customer record. The load preserves incoming rows; deduplication occurs in Silver.

| Column | SQL data type | Description |
|---|---|---|
| `cst_id` | `INT` | CRM customer identifier. Used as the customer-level identifier in the Gold dimension. |
| `cst_key` | `NVARCHAR(50)` | Customer business key used to match CRM customer records to ERP customer/location records. |
| `cst_firstname` | `NVARCHAR(50)` | Customer first name. |
| `cst_lastname` | `NVARCHAR(50)` | Customer last name. |
| `cst_marital_status` | `NVARCHAR(50)` | Source marital-status code or value. |
| `cst_gndr` | `NVARCHAR(50)` | Source gender code or value. |
| `cst_create_date` | `DATE` | Date the customer record was created in the CRM source. |

### 4.2 Silver: `silver.crm_cust_info`

**Source:** `bronze.crm_cust_info`  
**Purpose:** Cleansed CRM customer master table.  
**Row meaning:** One retained record per non-NULL `cst_id`, based on the latest `cst_create_date` selected by the load procedure.

| Column | SQL data type | Description |
|---|---|---|
| `cst_id` | `INT` | CRM customer identifier. |
| `cst_key` | `NVARCHAR(50)` | Customer business key used for CRM-to-ERP matching. |
| `cst_firstname` | `NVARCHAR(50)` | Trimmed first name. |
| `cst_lastname` | `NVARCHAR(50)` | Trimmed last name. |
| `cst_marital_status` | `NVARCHAR(50)` | Standardised marital status: `Single`, `Married`, or `n/a`. |
| `cst_gndr` | `NVARCHAR(50)` | Standardised CRM gender: `Female`, `Male`, or `n/a`. |
| `cst_create_date` | `DATE` | Customer creation date retained from CRM. |
| `dwh_create_date` | `DATETIME2` | Silver row load timestamp. Defaults to `GETDATE()` when an insert omits this column. |

**Implemented transformations**

- Filters out rows where `cst_id IS NULL`.
- Uses `ROW_NUMBER()` partitioned by `cst_id`, ordered by `cst_create_date DESC`, and retains `flag_last = 1`.
- Applies `TRIM()` to first and last names.
- Maps marital status `S` to `Single` and `M` to `Married`; other values become `n/a`.
- Maps gender `F` to `Female` and `M` to `Male`; other values become `n/a`.
- Populates `dwh_create_date` using the table default.

**Logical identifier:** `cst_id` is treated as the customer identifier. The DDL does not declare it as a primary key.

---

## 5. CRM product data

### 5.1 Bronze: `bronze.crm_prd_info`

**Source:** `prd_info.csv`  
**Purpose:** Landing table for CRM product master and product-version records.  
**Row meaning:** One source product record/version. A `prd_key` can recur across historical versions.

| Column | SQL data type | Description |
|---|---|---|
| `prd_id` | `INT` | CRM product record/version identifier. |
| `prd_key` | `NVARCHAR(50)` | Composite source product key from which Silver derives category and product business keys. |
| `prd_nm` | `NVARCHAR(50)` | Product name. |
| `prd_cost` | `INT` | Product cost value supplied by CRM. |
| `prd_line` | `NVARCHAR(50)` | Source product-line code or value. |
| `prd_start_dt` | `DATETIME` | Start date for this product record/version. |
| `prd_end_dt` | `DATETIME` | Source end date for this product record/version. |

### 5.2 Silver: `silver.crm_prd_info`

**Source:** `bronze.crm_prd_info`  
**Purpose:** Standardised product records with category keys and derived validity periods.  
**Row meaning:** One CRM product record/version. Historical versions remain in Silver.

| Column | SQL data type | Description |
|---|---|---|
| `prd_id` | `INT` | CRM product record/version identifier. |
| `cat_id` | `NVARCHAR(50)` | Category identifier derived from the first five characters of the source `prd_key`, with `-` replaced by `_`; the CRM-derived value `CO_PE` is standardised to the ERP category ID `CO_PD` in Silver. |
| `prd_key` | `NVARCHAR(50)` | Product business key derived from the source `prd_key` beginning at character position 7. |
| `prd_nm` | `NVARCHAR(50)` | Product name retained from CRM. |
| `prd_cost` | `INT` | Product cost; NULL source costs are replaced with `0`. |
| `prd_line` | `NVARCHAR(50)` | Standardised product line: `Mountain`, `Road`, `Other Sales`, `Touring`, or `n/a`. |
| `prd_start_dt` | `DATE` | Product version start date converted from `DATETIME` to `DATE`. |
| `prd_end_dt` | `DATE` | Derived end date: one day before the next `prd_start_dt` for the same source `prd_key`; the latest version has NULL. |
| `dwh_create_date` | `DATETIME2` | Silver row load timestamp, defaulted with `GETDATE()`. |

**Implemented transformations**

- Derives the initial `cat_id` using `REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_')`.
- Applies a cross-system category standardisation rule: `CO_PE` → `CO_PD`. The ERP category master identifies `CO_PD` as `Components / Pedals`; the seven affected CRM products are validated against this record. Bronze retains the original CRM source value.
- Derives the product business key using `SUBSTRING(prd_key, 7, LEN(prd_key))`.
- Replaces NULL `prd_cost` with `0` using `ISNULL()`.
- Standardises product-line codes: `M` → `Mountain`, `R` → `Road`, `S` → `Other Sales`, `T` → `Touring`; other values → `n/a`.
- Converts `prd_start_dt` to `DATE`.
- Uses `LEAD(prd_start_dt)` partitioned by the original `prd_key` and ordered by `prd_start_dt`; subtracts one day to derive `prd_end_dt`.
- Retains all product versions in Silver. Gold filters to records where `prd_end_dt IS NULL`.

**Logical identifiers:** `prd_id` identifies the CRM product record/version. `prd_key` is the product business key used to match sales records to the current Gold product dimension. Neither is declared as a database primary key in the DDL.

---

## 6. CRM sales data

### 6.1 Bronze: `bronze.crm_sales_details`

**Source:** `sales_details.csv`  
**Purpose:** Landing table for sales order line records.  
**Row meaning:** One source sales line record, containing an order, product, customer, dates, quantity, price, and sales amount.

| Column | SQL data type | Description |
|---|---|---|
| `sls_ord_num` | `NVARCHAR(50)` | Sales order number. Multiple rows can share an order number. |
| `sls_prd_key` | `NVARCHAR(50)` | Product business key associated with the sales line. |
| `sls_cust_id` | `INT` | CRM customer identifier associated with the sales line. |
| `sls_order_dt` | `INT` | Source order date represented as an integer in `YYYYMMDD` form when valid. |
| `sls_ship_dt` | `INT` | Source shipping date represented as an integer in `YYYYMMDD` form when valid. |
| `sls_due_dt` | `INT` | Source due date represented as an integer in `YYYYMMDD` form when valid. |
| `sls_sales` | `INT` | Sales amount supplied by the source. |
| `sls_quantity` | `INT` | Quantity recorded for the sales line. |
| `sls_price` | `INT` | Unit price recorded for the sales line. |

### 6.2 Silver: `silver.crm_sales_details`

**Source:** `bronze.crm_sales_details`  
**Purpose:** Sales records with converted dates and applied sales/price rules.  
**Row meaning:** One source sales line record. The load does not aggregate rows.

| Column | SQL data type | Description |
|---|---|---|
| `sls_ord_num` | `NVARCHAR(50)` | Sales order number. |
| `sls_prd_key` | `NVARCHAR(50)` | Product business key used to look up `gold.dim_products`. |
| `sls_cust_id` | `INT` | CRM customer identifier used to look up `gold.dim_customers`. |
| `sls_order_dt` | `DATE` | Converted order date; invalid or zero values become NULL under the implemented checks. |
| `sls_ship_dt` | `DATE` | Converted shipping date; invalid or zero values become NULL under the implemented checks. |
| `sls_due_dt` | `DATE` | Converted due date; invalid or zero values become NULL under the implemented checks. |
| `sls_sales` | `INT` | Sales amount after the implemented correction rule. |
| `sls_quantity` | `INT` | Quantity retained from the source. |
| `sls_price` | `INT` | Price retained or derived by the implemented correction rule. |
| `dwh_create_date` | `DATETIME2` | Silver row load timestamp, defaulted with `GETDATE()`. |

**Implemented transformations**

- Converts integer dates to `DATE` after checking for `0` or a value whose string length is not 8. The procedure uses `CAST(CAST(date_value AS VARCHAR) AS DATE)` for the conversion.
- Sets order, shipping, or due date to NULL when the integer value is `0` or its string length is not 8.
- Recalculates `sls_sales` as `sls_quantity * ABS(sls_price)` when source sales is NULL, non-positive, or does not equal `sls_quantity * ABS(sls_price)`.
- Recalculates `sls_price` as `sls_sales / NULLIF(sls_quantity, 0)` when source price is NULL or non-positive.
- Retains `sls_quantity` from Bronze.
- Populates `dwh_create_date` using the table default.

**Business-rule caution:** The use of `ABS(sls_price)` assumes a negative source price is a sign issue. Whether this is appropriate for returns, credits, or reversals requires confirmation from the business/source definitions. The `sls_price` calculation uses integer columns; integer division can truncate fractional results. These are current implementation choices, not universally valid sales-accounting rules.

**Logical grain:** The current dataset was validated with no duplicate `(order_number, product_key)` combinations in `gold.fact_sales`. The observed grain is therefore one product line per order for this dataset. This is a validated property of the current sample, not a declared constraint or guarantee for future source loads.

---

## 7. ERP customer profile data

### 7.1 Bronze: `bronze.erp_cust_az12`

**Source:** `CUST_AZ12.csv`  
**Purpose:** Landing table for additional customer attributes from ERP.  
**Row meaning:** One ERP customer-profile record.

| Column | SQL data type | Description |
|---|---|---|
| `cid` | `NVARCHAR(50)` | ERP customer identifier. |
| `bdate` | `DATE` | Customer birthdate. |
| `gen` | `NVARCHAR(50)` | Source gender value or code. |

### 7.2 Silver: `silver.erp_cust_az12`

**Source:** `bronze.erp_cust_az12`  
**Purpose:** Standardised ERP customer profile attributes used to enrich the customer dimension.  
**Row meaning:** One ERP customer-profile record; the load does not deduplicate this table.

| Column | SQL data type | Description |
|---|---|---|
| `cid` | `NVARCHAR(50)` | Customer identifier after removal of a leading `NAS` prefix when present. |
| `bdate` | `DATE` | Birthdate; future dates are converted to NULL. |
| `gen` | `NVARCHAR(50)` | Standardised gender: `Female`, `Male`, or `n/a`. |
| `dwh_create_date` | `DATETIME2` | Silver row load timestamp, defaulted with `GETDATE()`. |

**Implemented transformations**

- Removes a leading `NAS` prefix from `cid` using `SUBSTRING(cid, 4, LEN(cid))` when `cid LIKE 'NAS%'`.
- Replaces future `bdate` values with NULL.
- Maps `F`/`FEMALE` to `Female` and `M`/`MALE` to `Male`, after trimming and uppercasing.
- Maps all other gender values, including NULL/blank, to `n/a`.

**Gold source-priority rule:** CRM gender is preferred when it is not `n/a`; otherwise Gold uses ERP gender through `COALESCE(ca.gen, 'n/a')`. This is the rule implemented in `ddl_gold.sql`. It is a project-level source-priority decision and should be confirmed with the data owner for production use.

---

## 8. ERP customer location data

### 8.1 Bronze: `bronze.erp_loc_a101`

**Source:** `LOC_A101.csv`  
**Purpose:** Landing table for customer location/country attributes.  
**Row meaning:** One ERP customer-location record.

| Column | SQL data type | Description |
|---|---|---|
| `cid` | `NVARCHAR(50)` | ERP customer identifier. |
| `cntry` | `NVARCHAR(50)` | Source country name or country code. |

### 8.2 Silver: `silver.erp_loc_a101`

**Source:** `bronze.erp_loc_a101`  
**Purpose:** Standardised customer location attributes used to enrich the customer dimension.  
**Row meaning:** One ERP customer-location record; the load does not deduplicate this table.

| Column | SQL data type | Description |
|---|---|---|
| `cid` | `NVARCHAR(50)` | Customer identifier with hyphens removed. |
| `cntry` | `NVARCHAR(50)` | Standardised country: `DE` → `Germany`, `US`/`USA` → `United States`; NULL/blank → `n/a`; other values are trimmed and retained. |
| `dwh_create_date` | `DATETIME2` | Silver row load timestamp, defaulted with `GETDATE()`. |

**Implemented transformations**

- Removes hyphens from `cid` using `REPLACE(cid, '-', '')`.
- Maps `DE` to `Germany`.
- Maps `US` and `USA` to `United States`.
- Maps NULL or blank country values to `n/a`.
- Trims other country values without applying a broader country-code mapping.

---

## 9. ERP product category data

### 9.1 Bronze: `bronze.erp_px_cat_g1v2`

**Source:** `PX_CAT_G1V2.csv`  
**Purpose:** Landing table for ERP product category reference data.  
**Row meaning:** One ERP category/subcategory record.

| Column | SQL data type | Description |
|---|---|---|
| `id` | `NVARCHAR(50)` | ERP category identifier used to join to the derived CRM product `cat_id`. |
| `cat` | `NVARCHAR(50)` | Category name or label. |
| `subcat` | `NVARCHAR(50)` | Subcategory name or label. |
| `maintenance` | `NVARCHAR(50)` | Maintenance-related category attribute. |

### 9.2 Silver: `silver.erp_px_cat_g1v2`

**Source:** `bronze.erp_px_cat_g1v2`  
**Purpose:** ERP category reference table used to enrich the Gold product dimension.  
**Row meaning:** One ERP category/subcategory record.

| Column | SQL data type | Description |
|---|---|---|
| `id` | `NVARCHAR(50)` | Category identifier. |
| `cat` | `NVARCHAR(50)` | Category name or label, copied from Bronze. |
| `subcat` | `NVARCHAR(50)` | Subcategory name or label, copied from Bronze. |
| `maintenance` | `NVARCHAR(50)` | Maintenance-related attribute, copied from Bronze. |
| `dwh_create_date` | `DATETIME2` | Silver row load timestamp, defaulted with `GETDATE()`. |

**Implemented transformations:** The current Silver procedure truncates the table and copies `id`, `cat`, `subcat`, and `maintenance` from Bronze without additional field-level transformation.

---

## 10. Gold analytical model

Gold objects are **views**, not persisted dimension/fact tables. They read from Silver tables and expose a dimensional structure for reporting. The view definitions do not declare physical primary-key or foreign-key constraints.

### Star Schema

```mermaid
erDiagram
    DIM_CUSTOMERS ||--o{ FACT_SALES : customer_key
    DIM_PRODUCTS  ||--o{ FACT_SALES : product_key

    DIM_CUSTOMERS {
        bigint customer_key PK "View-generated surrogate key"
        int customer_id "CRM customer identifier"
        nvarchar customer_number "CRM customer business key"
        nvarchar first_name
        nvarchar last_name
        nvarchar country
        nvarchar marital_status
        nvarchar gender
        date birthdate
        date create_date
    }

    DIM_PRODUCTS {
        bigint product_key PK "View-generated surrogate key"
        int product_id "CRM product record identifier"
        nvarchar product_number "Product business key"
        nvarchar product_name
        nvarchar category_id
        nvarchar category
        nvarchar subcategory
        nvarchar maintenance
        int cost
        nvarchar product_line
        date start_date
    }

    FACT_SALES {
        nvarchar order_number "Order identifier; degenerate dimension"
        bigint product_key FK "Logical relationship to DIM_PRODUCTS"
        bigint customer_key FK "Logical relationship to DIM_CUSTOMERS"
        date order_date
        date shipping_date
        date due_date
        int sales_amount "Measure"
        int quantity "Measure"
        int price "Measure"
    }
```

> Mermaid ER notation labels the logical relationships as PK/FK for readability. The SQL DDL creates views and does not enforce these constraints in SQL Server.

### 10.1 `gold.dim_customers`

**Object type:** View  
**Sources:** `silver.crm_cust_info`, `silver.erp_cust_az12`, `silver.erp_loc_a101`  
**Row meaning:** One CRM customer row enriched with ERP customer profile and location attributes. Current validation found unique `customer_id` values in the view.

| Output column | SQL result type | Source/expression | Description |
|---|---|---|---|
| `customer_key` | `BIGINT` | `ROW_NUMBER() OVER (ORDER BY cst_id)` | View-generated surrogate customer key. Recomputed when the view is queried. |
| `customer_id` | `INT` | `ci.cst_id` | CRM customer identifier. |
| `customer_number` | `NVARCHAR(50)` | `ci.cst_key` | CRM customer business key. |
| `first_name` | `NVARCHAR(50)` | `ci.cst_firstname` | Customer first name. |
| `last_name` | `NVARCHAR(50)` | `ci.cst_lastname` | Customer last name. |
| `country` | `NVARCHAR(50)` | `la.cntry` | Standardised country from ERP location data. |
| `marital_status` | `NVARCHAR(50)` | `ci.cst_marital_status` | Standardised CRM marital status. |
| `gender` | `NVARCHAR(50)` | CRM-first `CASE`, ERP fallback | CRM gender is used unless CRM value is `n/a`; then ERP gender is used, with `n/a` as fallback. |
| `birthdate` | `DATE` | `ca.bdate` | ERP customer birthdate. |
| `create_date` | `DATE` | `ci.cst_create_date` | CRM customer creation date. |

**Join logic**

- `silver.crm_cust_info ci` is the anchor table.
- `LEFT JOIN silver.erp_cust_az12 ca ON ci.cst_key = ca.cid` adds birthdate and ERP gender.
- `LEFT JOIN silver.erp_loc_a101 la ON ci.cst_key = la.cid` adds country.
- The `LEFT JOIN`s preserve CRM customer records when an ERP match is absent.

**Key behaviour and limitation**

`customer_key` is generated using `ROW_NUMBER()` ordered by `cst_id`. It is not a persisted key and is not guaranteed to remain stable if source rows change or are added. A production dimensional warehouse would normally persist surrogate keys in a dimension table or use another stable key-management strategy.

### 10.2 `gold.dim_products`

**Object type:** View  
**Sources:** `silver.crm_prd_info`, `silver.erp_px_cat_g1v2`  
**Row meaning:** One current/open-ended CRM product version enriched with ERP category attributes.

| Output column | SQL result type | Source/expression | Description |
|---|---|---|---|
| `product_key` | `BIGINT` | `ROW_NUMBER() OVER (ORDER BY pn.prd_start_dt, pn.prd_key)` | View-generated surrogate product key. Recomputed when the view is queried. |
| `product_id` | `INT` | `pn.prd_id` | CRM product record/version identifier. |
| `product_number` | `NVARCHAR(50)` | `pn.prd_key` | Product business key. |
| `product_name` | `NVARCHAR(50)` | `pn.prd_nm` | Product name. |
| `category_id` | `NVARCHAR(50)` | `pn.cat_id` | Derived category identifier. |
| `category` | `NVARCHAR(50)` | `pc.cat` | ERP category label. |
| `subcategory` | `NVARCHAR(50)` | `pc.subcat` | ERP subcategory label. |
| `maintenance` | `NVARCHAR(50)` | `pc.maintenance` | ERP maintenance attribute. |
| `cost` | `INT` | `pn.prd_cost` | Product cost. |
| `product_line` | `NVARCHAR(50)` | `pn.prd_line` | Standardised product line. |
| `start_date` | `DATE` | `pn.prd_start_dt` | Start date of the current product version. |

**Join and filter logic**

- `silver.crm_prd_info pn` is the anchor table.
- `LEFT JOIN silver.erp_px_cat_g1v2 pc ON pn.cat_id = pc.id` adds category attributes.
- `WHERE pn.prd_end_dt IS NULL` retains current/open-ended product versions and excludes historical versions.

**Key behaviour and limitation**

`product_key` is generated with `ROW_NUMBER()` ordered by `prd_start_dt` and `prd_key`. It is not persisted and is not guaranteed to remain stable when product data changes. The ordering columns should also be unique enough to provide deterministic ordering for the intended data; the current view does not add a further tie-breaker.

### 10.3 `gold.fact_sales`

**Object type:** View  
**Sources:** `silver.crm_sales_details`, `gold.dim_products`, `gold.dim_customers`  
**Row meaning:** One sales source line enriched with the corresponding Gold product and customer surrogate keys. The current dataset passed a uniqueness check on `(order_number, product_key)`.

| Output column | SQL result type | Source/expression | Description |
|---|---|---|---|
| `order_number` | `NVARCHAR(50)` | `sd.sls_ord_num` | Sales order number. Kept in the fact view as a degenerate dimension. |
| `product_key` | `BIGINT` | `pr.product_key` | Logical relationship to `gold.dim_products`. |
| `customer_key` | `BIGINT` | `cu.customer_key` | Logical relationship to `gold.dim_customers`. |
| `order_date` | `DATE` | `sd.sls_order_dt` | Order date. |
| `shipping_date` | `DATE` | `sd.sls_ship_dt` | Shipping date. |
| `due_date` | `DATE` | `sd.sls_due_dt` | Due date. |
| `sales_amount` | `INT` | `sd.sls_sales` | Sales amount measure. |
| `quantity` | `INT` | `sd.sls_quantity` | Quantity measure. |
| `price` | `INT` | `sd.sls_price` | Unit price measure. |

**Join logic**

- Starts with `silver.crm_sales_details sd`.
- `LEFT JOIN gold.dim_products pr ON sd.sls_prd_key = pr.product_number` supplies `product_key`.
- `LEFT JOIN gold.dim_customers cu ON sd.sls_cust_id = cu.customer_id` supplies `customer_key`.
- `LEFT JOIN` preserves sales rows if a dimension lookup is missing; the corresponding surrogate key would be NULL. Current validation found no unmatched lookups.

**Measures and aggregation**

- `sales_amount`: additive sales value under the current source definition.
- `quantity`: additive quantity under the current source definition.
- `price`: unit price; generally should not be summed across fact rows. Use an explicitly defined weighted or unweighted average when analysis requires an average price.

**Date limitation:** `order_date` can be NULL for invalid or missing source values. See [Known data quality issues](#11-known-data-quality-issues).

---

## 11. Known data quality issues and current findings

The figures below reflect the dataset and validation run reviewed during project development. They may change when different source files are loaded.

### 11.1 Invalid order dates

The Gold fact view contains 19 rows with NULL `order_date`. These values were traced to Bronze source values:

| Source condition | Records | Treatment in Silver |
|---|---:|---|
| `sls_order_dt = 0` | 17 | Converted to NULL |
| Malformed value `5489` | 1 | Converted to NULL because its string length is not 8 |
| Malformed value `32154` | 1 | Converted to NULL because its string length is not 8 |
| **Total** | **19** | **NULL order date** |

The two malformed values occur on order `SO69215`. Other product lines for that order have `20131026`, but this is not sufficient evidence to populate the missing dates automatically. No replacement dates were generated. Bronze preserves the original values; Silver and Gold retain NULLs.

### 11.2 Resolved CRM/ERP product-category code mismatch

The original CRM-derived category identifier for seven pedal products was `CO_PE`, while the ERP category master contains `CO_PD` for `Components / Pedals`. Before standardisation, this caused seven product rows to have NULL category attributes in the Gold product dimension.

**Implemented handling:** `silver.crm_prd_info` now standardises `CO_PE` to `CO_PD`. Bronze remains unchanged and preserves the original source value. After the Silver reload, all seven affected products joined to `silver.erp_px_cat_g1v2` and returned category `Components` and subcategory `Pedals`. The latest Gold validation returned zero products without a category description.

**Governance note:** This is an explicit project-level cross-system mapping supported by the ERP category master and product descriptions. Confirm it with the source-system or business data owner before production use.

### 11.3 Source and table design limitations

- The source CSV datasets are not committed in this repository; only a placeholder is present under `datasets/`.
- Bronze ingestion uses hard-coded local file paths in `scripts/bronze/proc_load_bronze.sql`; the paths must be changed for another environment.
- The Bronze procedure catches and prints errors but does not `THROW` them again. A calling process may therefore not receive a normal propagated SQL error.
- The Silver procedure rethrows errors but does not wrap the six table refreshes in one transaction. A failure after some tables load can leave a partially refreshed Silver layer.
- Date conversion checks zero and string length, then uses `CAST`; they do not use `TRY_CONVERT` to protect against every possible eight-character but invalid calendar date.
- The sales correction applies `ABS()` to source price and uses integer columns. Confirm the negative-price rule and fractional-price behaviour with the data owner before production use.
- The product category lookup and customer enrichment depend on business-key uniqueness in the ERP tables. The DDL does not enforce uniqueness constraints on these keys.
- Gold surrogate keys are calculated dynamically using `ROW_NUMBER()` in views. They are not stable persisted keys for incremental loading or historical fact-key retention.
- The Gold fact/dimension relationships are view joins, not declared SQL Server foreign-key constraints.
- `scripts/init_database.sql` drops and recreates `DataWarehouse` if it already exists. Running it deletes the existing database and its data.

---

## 12. Validation catalogue

### 12.1 Validation scripts in the repository

| File | Scope | Checks implemented |
|---|---|---|
| `tests/quality_checks_silver` | Silver | CRM customer duplicate/NULL identifier check and name whitespace; product duplicate/NULL ID, product-name whitespace, invalid costs, product-line values and date order; sales date and measure consistency checks; ERP customer birthdate/gender checks; ERP location country inspection; ERP category whitespace and maintenance-value inspection. |
| `tests/gold/validate_gold.sql` | Gold | Dimension surrogate-key and business-key uniqueness; fact-to-dimension lookups; Silver-to-Gold row-count reconciliation; order/product grain; sales calculation; measure and date quality; product category lookup diagnostics; Bronze source-date diagnostics; fact profile. |

The Gold validation script provides a repeatable scorecard and exception-detail queries. It must currently be executed manually in SSMS; no CI pipeline or automated SQL test runner is configured. In the latest run, the 19 NULL order dates are reported as a warning. Product category lookup completeness passes after the Silver-layer `CO_PE` → `CO_PD` mapping. The observed validation figures below are a snapshot from the current development database.

### 12.2 Observed validation snapshot

| Check | Observed result | Interpretation |
|---|---:|---|
| `gold.fact_sales` row count | 60,398 | Current Gold fact row count. |
| Distinct order numbers | 27,659 | Orders represented in the fact view. |
| Distinct customer keys | 18,484 | Customers represented in the fact view. |
| Distinct product keys | 130 | Products represented in the fact view. |
| Total quantity | 60,423 | Sum of fact quantity. |
| Total sales amount | 29,356,250 | Sum of fact sales amount in source currency units; currency was not specified in the repository. |
| Duplicate `customer_id` in `gold.dim_customers` | 0 returned | No duplicate customer business identifiers found in the run. |
| Duplicate `product_number` in `gold.dim_products` | 0 returned | No duplicate current product business identifiers found in the run. |
| Unmatched sales product identifiers | 0 returned | All fact product lookups matched in the run. |
| Unmatched sales customer identifiers | 0 returned | All fact customer lookups matched in the run. |
| Silver sales rows vs Gold fact rows | 60,398 vs 60,398 | Row count preserved in the run. |
| Duplicate `(order_number, product_key)` combinations | 0 returned | Combination unique in the current dataset. |
| Sales calculation mismatches | 0 across 60,398 rows | `sales_amount = quantity * price` for the tested records. |
| Invalid quantity, price, or sales amount | 0 | No NULL or non-positive values found by the executed test. |
| NULL order dates | 19 | Source anomalies described above. |
| NULL shipping dates | 0 | No missing shipping dates in the run. |
| NULL due dates | 0 | No missing due dates in the run. |
| Product category lookup gaps | 0 | All seven pedal products matched `CO_PD` (`Components / Pedals`) after Silver standardisation. |
| Gold validation scorecard | 15 PASS, 1 WARN, 0 FAIL | The only warning is the 19 NULL order dates. |

### 12.3 Validation interpretation

- Matching Silver and Gold fact row counts, together with zero unmatched dimension keys, supports the conclusion that the current fact joins neither dropped nor multiplied sales rows.
- A unique `(order_number, product_key)` pair supports the observed order-line grain for the current dataset; it is not a database-enforced uniqueness constraint.
- A zero sales-calculation mismatch count validates the tested formula for this dataset. It does not independently prove that the source's sales accounting definition is correct.
- The 19 NULL order dates remain known exceptions, not passed date-quality records.
- The prior seven-row category lookup gap is resolved in the current Silver transformation by mapping `CO_PE` to `CO_PD`; the latest Gold check returned zero unmatched category descriptions.

---

## 13. Load and refresh behaviour

| Procedure/script | Behaviour | Important note |
|---|---|---|
| `scripts/bronze/ddl_bronze.sql` | Drops and recreates the six Bronze tables. | Destructive to existing Bronze tables. |
| `bronze.load_bronze` in `scripts/bronze/proc_load_bronze.sql` | Truncates each Bronze table and bulk loads its CSV file. | Update the six hard-coded file paths; the SQL Server service account must be able to access the files. |
| `scripts/silver/ddl_silver.sql` | Drops and recreates the six Silver tables. | Destructive to existing Silver tables. |
| `silver.load_silver` in `scripts/silver/proc_load_silver.sql` | Full-refresh load: truncates and repopulates each Silver table from Bronze. | No transaction spans all six table loads. |
| `scripts/gold/ddl_gold.sql` | Drops and recreates the three Gold views. | Views query Silver tables and are not persisted result tables. |

### Execution order

For a fresh environment, the dependency order is:

1. `scripts/init_database.sql` — **destructive**: creates the database and schemas, dropping an existing `DataWarehouse` database first.
2. `scripts/bronze/ddl_bronze.sql` — creates Bronze tables.
3. `scripts/bronze/proc_load_bronze.sql` — creates and executes the Bronze load procedure and includes row-count/sample inspection queries.
4. `scripts/silver/ddl_silver.sql` — creates Silver tables.
5. `scripts/silver/proc_load_silver.sql` — creates and executes the Silver load procedure and includes row-count/sample inspection queries.
6. `scripts/gold/ddl_gold.sql` — creates the Gold views.
7. `tests/quality_checks_silver` and `tests/gold/validate_gold.sql` — run the layer-specific quality checks after Silver and Gold are available. The Gold script also inspects Bronze source-date anomalies, so run it after the full pipeline has loaded.

The SQL files contain `USE DataWarehouse` in the Silver/Gold scripts and/or statements that assume the database and schemas already exist. Execute them in SSMS or a compatible SQL Server client, in the order above. Review the scripts before executing them in any database containing data you need to preserve.

---

## 14. Repository references

| Path | Purpose |
|---|---|
| `scripts/init_database.sql` | Database and schema initialization. |
| `scripts/bronze/ddl_bronze.sql` | Bronze table definitions. |
| `scripts/bronze/proc_load_bronze.sql` | Bronze CSV ingestion procedure and post-load inspection queries. |
| `scripts/silver/ddl_silver.sql` | Silver table definitions. |
| `scripts/silver/proc_load_silver.sql` | Silver transformation procedure and post-load checks. |
| `scripts/gold/ddl_gold.sql` | Gold dimension and fact view definitions. |
| `tests/quality_checks_silver` | Silver layer quality checks. |
| `tests/gold/validate_gold.sql` | Gold layer scorecard, exception details, and fact profile. |
| `README.md` | Project overview, architecture, setup notes and summary. |

---

## 15. Recommended future improvements

These are recommendations, not features currently implemented in the repository:

1. Replace `ROW_NUMBER()`-generated view keys with persistent surrogate keys if the model moves to incremental or production use.
2. Add explicit uniqueness and referential-integrity validation for ERP customer IDs, ERP location IDs, and ERP category IDs before joining them to CRM records.
3. Obtain source-system or business-owner confirmation for the implemented `CO_PE` → `CO_PD` category mapping before production use, and maintain the rule as governed reference-data standardisation.
4. Add a reject/quarantine path and an auditable rule for invalid source dates rather than silently relying only on NULL conversion.
5. Use `TRY_CONVERT` with an explicit date style for safe date parsing and record invalid source values for investigation.
6. Confirm whether negative prices represent data errors, returns, or credits; avoid applying `ABS()` without an approved business rule.
7. Use suitable decimal data types if unit prices can contain fractional values.
8. Add transaction and failure-handling strategy for multi-table Silver refreshes; make the Bronze procedure propagate errors with `THROW`.
9. Parameterise or externalise CSV paths and document SQL Server service-account file access requirements.
10. Extend the validation coverage for remaining Silver checks and integrate the SQL validation scripts into a repeatable CI or orchestration process.
11. Add a date dimension and define date roles (order, shipping, due) if required by reporting use cases.
12. Add source file/version metadata, load batch identifiers, and row-level audit fields if lineage and replay requirements grow.

---

## 16. Glossary

| Term | Meaning in this project |
|---|---|
| Business key | Identifier originating from a source/business system, such as `cst_key` or `prd_key`. |
| Surrogate key | Warehouse-generated identifier used by a dimension, currently produced by `ROW_NUMBER()` in the Gold views. |
| Grain | The business meaning represented by one row in a fact table. Current observed grain: one product sales line per order. |
| Dimension | Descriptive entity used to filter, group, and label facts, such as customer or product. |
| Fact | Event/transaction record containing dimension references and measurable values. |
| Degenerate dimension | A dimension-like identifier stored directly in a fact table without a separate dimension table; `order_number` serves this role. |
| Full refresh | Replacing the contents of a target table by truncating and reloading it. |
| Data lineage | Traceability from source files through Bronze and Silver to Gold outputs. |
| `n/a` | Standardised placeholder used by this project for some unknown, missing, or unrecognised text attributes. It is a string value, not SQL NULL. |

---

*This catalog documents the implementation currently present in the repository at the time of writing. Update it whenever table definitions, transformation logic, source files, Gold views, or validation rules change.*
