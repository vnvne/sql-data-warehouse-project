# SQL Data Warehouse Project

A hands-on SQL Server data warehouse project that builds a layered analytical data platform using **Bronze, Silver, and Gold** schemas. The project ingests CRM and ERP source data, cleans and standardises it, integrates related entities, and exposes a **Star Schema** through Gold views for analytics and reporting.

The repository focuses on practical data engineering concepts: bulk ingestion, data quality checks, SQL transformations, relational joins, window functions, dimensional modelling, fact-table grain, surrogate keys, and data lineage.

> **Project status:** Bronze and Silver ingestion/transformation workflows have been implemented. Gold customer and product dimensions and the sales fact view have been created and validated against the current sample dataset. A small number of source-date anomalies are documented and intentionally remain unresolved. Power BI reporting is a planned next step, not part of the completed SQL implementation.

---

## Contents

- [Project objectives](#project-objectives)
- [Technology stack](#technology-stack)
- [Architecture overview](#architecture-overview)
- [Data lineage](#data-lineage)
- [Source systems and tables](#source-systems-and-tables)
- [Repository structure](#repository-structure)
- [Database setup and execution](#database-setup-and-execution)
- [Layer implementation](#layer-implementation)
- [Gold dimensional model](#gold-dimensional-model)
- [Data quality and validation](#data-quality-and-validation)
- [Known data quality issues](#known-data-quality-issues)
- [Design decisions and limitations](#design-decisions-and-limitations)
- [How to extend the project](#how-to-extend-the-project)
- [Learning outcomes](#learning-outcomes)
- [Acknowledgements](#acknowledgements)

---

## Project objectives

1. Load source CSV data from CRM and ERP systems into SQL Server.
2. Preserve the original source records in a Bronze layer.
3. Clean, standardise, validate, and integrate data in a Silver layer.
4. Build business-oriented dimensions and a sales fact view in a Gold layer.
5. Validate record counts, key uniqueness, dimension lookups, fact-table grain, and measure calculations.
6. Document lineage and design decisions so that another developer can understand and reproduce the workflow.

## Technology stack

| Area | Technology |
|---|---|
| Database | Microsoft SQL Server |
| SQL environment | T-SQL |
| Development tool | SQL Server Management Studio (SSMS) |
| Ingestion | `BULK INSERT` and stored procedures |
| Modelling | Dimensional modelling, Star Schema |
| Version control | Git and GitHub |
| Planned reporting layer | Power BI |

---

## Architecture overview

The warehouse uses a three-layer architecture. Each layer has a distinct responsibility.

| Layer | Schema | Responsibility | Data characteristics |
|---|---|---|---|
| Bronze | `bronze` | Ingest source files | Source-oriented, minimally transformed |
| Silver | `silver` | Clean, standardise, validate, and integrate | Consistent types and business keys, quality issues handled explicitly |
| Gold | `gold` | Present analytics-ready dimensions and facts | Business-oriented Star Schema |

### High-level architecture

```mermaid
flowchart TD
    CRM[CRM CSV files]
    ERP[ERP CSV files]

    subgraph B[Bronze layer]
        B1[bronze.crm_cust_info]
        B2[bronze.crm_prd_info]
        B3[bronze.crm_sales_details]
        B4[bronze.erp_cust_az12]
        B5[bronze.erp_loc_a101]
        B6[bronze.erp_px_cat_g1v2]
    end

    subgraph S[Silver layer]
        S1[silver.crm_cust_info]
        S2[silver.crm_prd_info]
        S3[silver.crm_sales_details]
        S4[silver.erp_cust_az12]
        S5[silver.erp_loc_a101]
        S6[silver.erp_px_cat_g1v2]
    end

    subgraph G[Gold layer]
        G1[gold.dim_customers]
        G2[gold.dim_products]
        G3[gold.fact_sales]
    end

    CRM --> B1
    CRM --> B2
    CRM --> B3
    ERP --> B4
    ERP --> B5
    ERP --> B6

    B1 --> S1
    B2 --> S2
    B3 --> S3
    B4 --> S4
    B5 --> S5
    B6 --> S6

    S1 --> G1
    S4 --> G1
    S5 --> G1
    S2 --> G2
    S6 --> G2
    S3 --> G3
    G1 --> G3
    G2 --> G3
```

### Layer responsibilities

**Bronze** stores the ingested CRM and ERP records. It is the reference point for tracing source values and investigating ingestion or source-data issues.

**Silver** applies data-quality and standardisation rules. Examples include trimming text, standardising gender and country values, converting date integers to SQL `DATE`, removing invalid dates from calculations by representing them as `NULL`, deriving product validity periods, and deduplicating CRM customer records.

**Gold** combines the cleansed data into two dimensions and one fact view. The fact view uses dimension surrogate keys so that analytical queries can group sales by customer and product attributes.

---

## Data lineage

The following table shows how source entities flow through the warehouse.

| Source entity | Bronze table | Silver table | Gold destination | Main purpose |
|---|---|---|---|---|
| CRM customer information | `bronze.crm_cust_info` | `silver.crm_cust_info` | `gold.dim_customers` | Customer identity and CRM attributes |
| CRM product information | `bronze.crm_prd_info` | `silver.crm_prd_info` | `gold.dim_products` | Product identity, attributes, and version dates |
| CRM sales details | `bronze.crm_sales_details` | `silver.crm_sales_details` | `gold.fact_sales` | Sales transactions and measures |
| ERP customer demographics | `bronze.erp_cust_az12` | `silver.erp_cust_az12` | `gold.dim_customers` | Customer birthdate and ERP gender fallback |
| ERP customer location | `bronze.erp_loc_a101` | `silver.erp_loc_a101` | `gold.dim_customers` | Customer country |
| ERP product category master | `bronze.erp_px_cat_g1v2` | `silver.erp_px_cat_g1v2` | `gold.dim_products` | Product category, subcategory, and maintenance attributes |

### Gold view dependencies

```mermaid
flowchart LR
    C[Silver CRM customers] --> DC[gold.dim_customers]
    E1[Silver ERP customer demographics] --> DC
    E2[Silver ERP customer location] --> DC

    P[Silver CRM products] --> DP[gold.dim_products]
    E3[Silver ERP product categories] --> DP

    SD[Silver CRM sales details] --> F[gold.fact_sales]
    DC --> F
    DP --> F
```

---

## Source systems and tables

The project uses six CSV datasets from two logical source systems.

### CRM

| Source file | Bronze table | Description |
|---|---|---|
| `cust_info.csv` | `bronze.crm_cust_info` | Customer master data |
| `prd_info.csv` | `bronze.crm_prd_info` | Product master and product-version information |
| `sales_details.csv` | `bronze.crm_sales_details` | Sales order-line information |

### ERP

| Source file | Bronze table | Description |
|---|---|---|
| `CUST_AZ12.csv` | `bronze.erp_cust_az12` | Customer demographic information |
| `LOC_A101.csv` | `bronze.erp_loc_a101` | Customer location information |
| `PX_CAT_G1V2.csv` | `bronze.erp_px_cat_g1v2` | Product category information |

The CRM and ERP systems use different identifiers and structures. The Silver and Gold layers integrate related records using the corresponding business keys.

---

## Repository structure

The following is the recommended repository layout for the SQL scripts and validation queries. Keep the actual filenames in the repository consistent with the names used in your project.

```text
sql-data-warehouse-project/
│
├── datasets/                         # Source CSV files, if permitted to publish
│   ├── source_crm/
│   └── source_erp/
│
├── scripts/
│   ├── init_database.sql             # Creates database and schemas
│   │
│   ├── bronze/
│   │   ├── load_bronze.sql           # Bronze tables and load procedure
│   │   └── inspect_bronze.sql        # Bronze inspection queries
│   │
│   ├── silver/
│   │   ├── load_silver.sql           # Silver transformations and load procedure
│   │   ├── silver_crm_cust_info.sql
│   │   ├── silver_crm_prd_info.sql
│   │   ├── silver_crm_sales_details.sql
│   │   ├── silver_erp_cust_az12.sql
│   │   ├── silver_erp_loc_a101.sql
│   │   └── silver_erp_px_cat_g1v2.sql
│   │
│   └── gold/
│       └── create_gold_views.sql     # Gold dimensions and fact view
│
├── tests/
│   ├── bronze/
│   │   └── validate_bronze.sql
│   ├── silver/
│   │   ├── quality_checks_crm_prd_info.sql
│   │   └── quality_checks_crm_sales_details.sql
│   └── gold/
│       └── validate_gold.sql
│
├── docs/                             # Optional architecture and project notes
│
└── README.md
```

> The tree is a suggested organisation, not a claim that every listed file or folder already exists. Adjust it to match the scripts committed to the repository.

---

## Database setup and execution

### Prerequisites

- A running Microsoft SQL Server instance.
- SQL Server Management Studio (SSMS), or another SQL client that supports T-SQL.
- The six source CSV files.
- A Windows folder location accessible to the SQL Server Database Engine service account for `BULK INSERT`.

### 1. Configure the source file paths

The Bronze loading procedure uses file paths on the machine hosting the SQL Server service. The paths used during development were:

```text
D:\sql\01_datasets\source_crm\cust_info.csv
D:\sql\01_datasets\source_crm\prd_info.csv
D:\sql\01_datasets\source_crm\sales_details.csv
D:\sql\01_datasets\source_erp\loc_a101.csv
D:\sql\01_datasets\source_erp\cust_az12.csv
D:\sql\01_datasets\source_erp\px_cat_g1v2.csv
```

Update the paths in `load_bronze.sql` to match your environment. The SQL Server Database Engine service account must have read access to the files. Access from SSMS under your Windows login does not automatically mean the SQL Server service can read the same path.

### 2. Initialise the database

Run:

```sql
-- scripts/init_database.sql
USE master;
GO

CREATE DATABASE DataWarehouse;
GO

USE DataWarehouse;
GO

CREATE SCHEMA bronze;
GO
CREATE SCHEMA silver;
GO
CREATE SCHEMA gold;
GO
```

**Important:** The development version of the initialisation script may contain logic that drops and recreates `DataWarehouse`. That is destructive and deletes the existing database and its data. Do not rerun a drop/recreate script merely to restart the project. For an existing database, verify the database and schemas first.

### 3. Load the Bronze layer

Run the Bronze table definitions and stored procedure script, then execute:

```sql
USE DataWarehouse;
GO

EXEC bronze.load_bronze;
GO
```

The procedure truncates and reloads the Bronze tables from the configured CSV files. Re-running it replaces the current Bronze contents with the contents of those files.

### 4. Load the Silver layer

After Bronze ingestion succeeds, run the Silver table definitions and transformation procedure script, then execute:

```sql
USE DataWarehouse;
GO

EXEC silver.load_silver;
GO
```

### 5. Create the Gold views

Run the Gold DDL script after Bronze and Silver have been created and loaded. The views depend on the Silver tables and are created in this order:

1. `gold.dim_customers`
2. `gold.dim_products`
3. `gold.fact_sales`

### 6. Run validation queries

Run the checks in the `tests` directory after each layer load and after creating the Gold views. The validation results documented below reflect the current sample dataset and the queries executed during development.

> `GO` is a batch separator recognised by SSMS and SQLCMD tools. It is not a T-SQL statement and may need special handling in clients that do not recognise it.

---

## Layer implementation

## Bronze layer

**Purpose:** Load source data into SQL Server tables while retaining the source structure and values for traceability.

### Implementation

- Created six Bronze tables, three for CRM and three for ERP.
- Used `BULK INSERT` to load CSV files.
- Encapsulated the load process in `bronze.load_bronze`.
- The procedure truncates the target tables before reloading them.
- Added progress output and used sample queries and row-count checks to inspect the loaded tables.

### Key engineering considerations

- File paths must be valid from the SQL Server Database Engine's point of view.
- CSV delimiters, quoting, text qualifiers, headers, and encoding must match the actual files and `BULK INSERT` options.
- A failed load should be surfaced clearly. Production ingestion should use robust error propagation, transaction strategy, and load logging rather than relying only on printed messages.
- A truncate-and-reload process is simple for a learning project, but it is not a substitute for incremental or recoverable ingestion in a production platform.

## Silver layer

**Purpose:** Convert raw source data into consistent, quality-checked, analysis-ready entities.

### CRM customer: `silver.crm_cust_info`

Transformations include:

- Trimming customer first and last names.
- Standardising marital-status and gender codes.
- Filtering records with NULL customer IDs.
- Removing duplicate customer IDs using `ROW_NUMBER()` partitioned by `cst_id` and ordered by `cst_create_date` descending, retaining the latest selected record.

Concepts used: `TRIM`, `CASE`, `ROW_NUMBER`, `PARTITION BY`, and `ORDER BY` within a window function.

### CRM product: `silver.crm_prd_info`

Transformations include:

- Deriving the category identifier from `prd_key` and standardising its separator.
- Deriving the product business key from `prd_key`.
- Replacing NULL product costs with zero as implemented in the transformation.
- Mapping product-line codes to readable descriptions.
- Converting product start dates to SQL `DATE` values.
- Using `LEAD()` over each product business key to derive the previous version's end date as one day before the next version starts.

Concepts used: `SUBSTRING`, `REPLACE`, `ISNULL`, `CASE`, `LEAD`, and window partitioning.

Product business keys can repeat across historical versions. The product version identifier and the product business key therefore serve different purposes.

### CRM sales: `silver.crm_sales_details`

Transformations include:

- Converting integer date fields to SQL `DATE` values.
- Invalid or zero date values are represented as NULL rather than being treated as valid dates.
- Applying the project rule `sales = quantity * price` when correcting inconsistent sales values.
- Applying the implemented price correction logic for NULL or non-positive prices, using sales and quantity where possible.

Concepts used: `CASE`, date conversion, `ABS`, and `NULLIF` to avoid division by zero.

**Business-rule caveat:** The use of `ABS(price)` assumes a negative price is a sign error. In a real business dataset, negative values can represent returns, credits, or adjustments. That assumption must be confirmed against source-system and business rules before reusing the logic elsewhere.

### ERP customer demographics: `silver.erp_cust_az12`

Transformations include:

- Removing the `NAS` prefix from the customer identifier where present.
- Setting future birthdates to NULL.
- Standardising gender values such as `F`/`FEMALE` and `M`/`MALE` into readable values.
- Retaining unknown values as `n/a` where the transformation uses that convention.

### ERP customer location: `silver.erp_loc_a101`

Transformations include:

- Removing hyphens from the customer identifier.
- Standardising country codes, including `DE` to `Germany` and `US`/`USA` to `United States`.
- Converting NULL or blank country values to `n/a`.
- Trimming remaining country text.

### ERP product categories: `silver.erp_px_cat_g1v2`

The category master is copied into Silver with no major transformation applied in the current implementation. It is used to enrich product records with category, subcategory, and maintenance attributes.

---

## Gold dimensional model

The Gold layer exposes three views:

- `gold.dim_customers`
- `gold.dim_products`
- `gold.fact_sales`

### Star Schema diagram

```mermaid
erDiagram
    DIM_CUSTOMERS ||--o{ FACT_SALES : "customer_key"
    DIM_PRODUCTS  ||--o{ FACT_SALES : "product_key"

    DIM_CUSTOMERS {
        bigint customer_key PK
        int customer_id
        string customer_number
        string first_name
        string last_name
        string country
        string marital_status
        string gender
        date birthdate
        date create_date
    }

    DIM_PRODUCTS {
        bigint product_key PK
        string product_id
        string product_number
        string product_name
        string category_id
        string category
        string subcategory
        string maintenance
        decimal cost
        string product_line
        date start_date
    }

    FACT_SALES {
        string order_number
        bigint product_key FK
        bigint customer_key FK
        date order_date
        date shipping_date
        date due_date
        decimal sales_amount
        int quantity
        decimal price
    }
```

The diagram represents the intended logical relationships. The actual SQL view output types depend on the source column definitions and SQL Server's type inference.

### `gold.dim_customers`

**Purpose:** Provide one analytical customer record enriched with CRM and ERP attributes.

| Gold column | Source or derivation |
|---|---|
| `customer_key` | `ROW_NUMBER()` ordered by CRM `cst_id`, used as a surrogate key |
| `customer_id` | CRM `cst_id` |
| `customer_number` | CRM `cst_key` |
| `first_name`, `last_name` | CRM customer attributes |
| `country` | ERP location `cntry` |
| `marital_status` | CRM marital status |
| `gender` | CRM gender is preferred; ERP gender is used as fallback when CRM is `n/a` |
| `birthdate` | ERP customer birthdate |
| `create_date` | CRM customer creation date |

**Join logic:** CRM customer is the anchor. ERP demographics and location are left-joined using the corresponding customer business key. This preserves CRM customers even when an ERP attribute is unavailable.

### `gold.dim_products`

**Purpose:** Provide one current product record enriched with ERP category attributes.

| Gold column | Source or derivation |
|---|---|
| `product_key` | `ROW_NUMBER()` ordered by product start date and product business key, used as a surrogate key |
| `product_id` | CRM product version ID (`prd_id`) |
| `product_number` | CRM product business key (`prd_key`) |
| `product_name` | CRM product name |
| `category_id` | CRM product category ID |
| `category`, `subcategory`, `maintenance` | ERP product category master |
| `cost`, `product_line`, `start_date` | CRM product attributes |

**Join and filter logic:** CRM products are left-joined to the ERP category master using `cat_id = id`. The condition `prd_end_dt IS NULL` keeps the current/open-ended product version and excludes historical versions from this dimension view.

### `gold.fact_sales`

**Purpose:** Provide the measurable sales events and their links to customer and product dimensions.

| Gold column | Source or derivation |
|---|---|
| `order_number` | CRM sales order number |
| `product_key` | Looked up from `gold.dim_products` using sales product business key |
| `customer_key` | Looked up from `gold.dim_customers` using sales customer ID |
| `order_date` | Sales order date |
| `shipping_date` | Sales shipping date |
| `due_date` | Sales due date |
| `sales_amount` | Sales amount |
| `quantity` | Sales quantity |
| `price` | Sales price |

**Join logic:** The Silver sales table is the anchor. It is left-joined to both Gold dimensions, preserving fact records even if a dimension lookup is unavailable. Current validation found no unmatched customer or product records.

### Fact table grain

The validated grain for the current dataset is:

> **One row represents one product sales line within an order.**

The current dataset has 60,398 fact rows and 27,659 distinct order numbers. The `(order_number, product_key)` combination returned no duplicates in the validation query, supporting the proposed grain for this dataset.

`order_number` is retained in the fact table as a **degenerate dimension**: an operational identifier useful for filtering and drilling into orders, without requiring a separate order dimension in the current design.

### Measures

- `sales_amount`: additive sales measure for summing sales across products, customers, and time, subject to the business definition of sales.
- `quantity`: additive unit measure.
- `price`: unit price. It is generally not meaningful to sum prices across fact rows; use an appropriate average or weighted calculation for reporting.

---

## Data quality and validation

Validation was performed at Bronze, Silver, and Gold stages. The results below are the outputs observed on the current development dataset, not guarantees about future loads.

### Gold structural and referential checks

| Check | Observed result | Interpretation |
|---|---:|---|
| Duplicate `customer_id` in `gold.dim_customers` | 0 duplicate groups | Customer business identifier is unique in the current dimension output |
| Duplicate `product_number` in `gold.dim_products` | 0 duplicate groups | Current product business identifier is unique in the current dimension output |
| Sales records without a product match | 0 | All current sales product keys matched |
| Sales records without a customer match | 0 | All current sales customer IDs matched |
| Silver sales records | 60,398 | Source count for reconciliation |
| Gold fact records | 60,398 | Same row count as Silver sales |
| Duplicate `(order_number, product_key)` combinations | 0 duplicate groups | Supports the current fact grain |
| Sales calculation mismatches | 0 | `sales_amount = quantity * price` for all checked rows |

### Gold fact table profile

| Metric | Observed value |
|---|---:|
| Total fact records | 60,398 |
| Distinct orders | 27,659 |
| Distinct customers referenced | 18,484 |
| Distinct products referenced | 130 |
| Total quantity | 60,423 |
| Total sales amount | 29,356,250 |
| NULL order dates | 19 |
| NULL shipping dates | 0 |
| NULL due dates | 0 |
| NULL or non-positive quantities | 0 |
| NULL or non-positive prices | 0 |
| NULL or non-positive sales amounts | 0 |

The sales amount is shown in the source dataset's currency context. A currency symbol is not assigned because a confirmed currency definition has not been documented in the project.

### Example Gold validation SQL

**Check dimension business-key uniqueness**

```sql
SELECT customer_id, COUNT(*) AS occurrence_count
FROM gold.dim_customers
GROUP BY customer_id
HAVING COUNT(*) > 1;

SELECT product_number, COUNT(*) AS occurrence_count
FROM gold.dim_products
GROUP BY product_number
HAVING COUNT(*) > 1;
```

**Check unmatched dimension lookups**

```sql
SELECT sd.sls_prd_key, COUNT_BIG(*) AS unmatched_sales_records
FROM silver.crm_sales_details AS sd
LEFT JOIN gold.dim_products AS pr
    ON sd.sls_prd_key = pr.product_number
WHERE pr.product_key IS NULL
GROUP BY sd.sls_prd_key;

SELECT sd.sls_cust_id, COUNT_BIG(*) AS unmatched_sales_records
FROM silver.crm_sales_details AS sd
LEFT JOIN gold.dim_customers AS cu
    ON sd.sls_cust_id = cu.customer_id
WHERE cu.customer_key IS NULL
GROUP BY sd.sls_cust_id;
```

**Check fact row preservation**

```sql
SELECT
    (SELECT COUNT_BIG(*) FROM silver.crm_sales_details) AS silver_sales_count,
    (SELECT COUNT_BIG(*) FROM gold.fact_sales) AS gold_fact_count;
```

**Check fact grain and sales calculation**

```sql
SELECT
    order_number,
    product_key,
    COUNT(*) AS occurrence_count
FROM gold.fact_sales
GROUP BY order_number, product_key
HAVING COUNT(*) > 1;

SELECT
    COUNT(*) AS total_records,
    SUM(CASE
            WHEN sales_amount <> quantity * price THEN 1
            ELSE 0
        END) AS calculation_mismatches
FROM gold.fact_sales;
```

---

## Known data quality issues

### 1. Nineteen missing or invalid order dates

The Gold fact validation found 19 NULL `order_date` values. These were traced back to the Bronze source data.

| Source anomaly | Bronze value | Number of records | Silver result |
|---|---:|---:|---|
| Zero placeholder | `0` | 17 | NULL date |
| Malformed integer date | `5489` | 1 | NULL date |
| Malformed integer date | `32154` | 1 | NULL date |
| **Total** | | **19** | **19 NULL dates** |

The two malformed values, `5489` and `32154`, occur on separate product lines for order `SO69215`. Other lines for that order contain `20131026`, but this does not prove that the malformed values should be replaced with that date.

**Decision:** The records remain NULL. No dates are inferred from shipping dates, due dates, or other lines in the same order. The original Bronze values are retained for traceability.

### 2. Product category identifier mismatch

A mismatch was observed between CRM product category IDs and the ERP category master:

- CRM product data contains `CO_PE` for a category described as Pedals.
- The ERP category master contains `CO_PD` for Pedals.

Because Gold joins CRM category IDs to the ERP master, records with an unmatched identifier can have NULL category attributes. The mismatch has not been silently corrected. It requires source-owner confirmation or a documented mapping rule.

### 3. Gender source precedence

The customer dimension uses CRM gender as the primary value and ERP gender as a fallback when CRM contains `n/a`. This is a source-precedence rule selected for the project. A production implementation should confirm this rule with the business or data owner and document how conflicting values are resolved.

---

## Design decisions and limitations

The current implementation is appropriate for demonstrating a SQL Server warehouse workflow. The following limitations should be understood before using the design as a production template.

1. **Surrogate keys are generated in views with `ROW_NUMBER()`.** These keys are calculated when the view is queried. They are not persisted and are not guaranteed to remain stable if source rows are added, removed, or the ordering changes. Production dimensions commonly use persisted surrogate keys and controlled key assignment.
2. **Gold objects are views, not persisted tables.** Their results are calculated when queried. This keeps the tutorial implementation simple but can have performance implications as data volume and transformation complexity grow.
3. **The customer gender precedence is a project assumption.** It should be approved by a business data owner before production use.
4. **The negative-price correction assumes sign errors.** Real sales systems may use negative values for returns or credits. The rule must be validated against business semantics.
5. **Date anomalies remain unresolved.** NULL order dates are retained rather than replaced with inferred dates.
6. **The CRM/ERP product category mismatch remains unresolved.** Unmatched category attributes should be monitored until an authoritative mapping is available.
7. **The current model does not include a dedicated date dimension.** A `dim_date` can be added when reporting requirements call for calendar attributes, fiscal periods, holidays, or role-playing date relationships.
8. **Automated orchestration and monitoring are not implemented.** The current workflow is executed through SQL scripts and stored procedures.
9. **Data lineage and load audit tables are documented, not implemented as a full metadata framework.** A production pipeline should persist load timestamps, batch identifiers, row counts, errors, and data-quality outcomes.

---

## How to extend the project

Potential next steps, in priority order:

1. Add a reusable Gold validation script that fails or reports clearly when uniqueness, reconciliation, or referential-integrity checks do not pass.
2. Resolve the CRM/ERP category identifier mismatch through an approved mapping rather than an undocumented hard-coded correction.
3. Add a persisted surrogate-key strategy if dimensions need stable keys across changing loads.
4. Add a date dimension and connect it to order, shipping, and due dates as separate role-playing relationships.
5. Add load logging, batch identifiers, row-count reconciliation, and error handling to ingestion procedures.
6. Connect the Gold Star Schema to Power BI and build measures and reports using the fact and dimension tables.
7. Add automated execution and testing through a SQL deployment or orchestration workflow.

---

## Learning outcomes

This project provides practical experience with:

- SQL Server databases, schemas, tables, and stored procedures.
- CSV ingestion using `BULK INSERT`.
- Bronze/Silver/Gold data architecture.
- Data cleansing and standardisation using `TRIM`, `CASE`, `ISNULL`, and date conversion.
- Deduplication using `ROW_NUMBER()`.
- Window functions such as `LEAD()`.
- Joining and integrating CRM and ERP source entities.
- Data quality checks for NULLs, invalid values, duplicates, and unmatched keys.
- Dimensional modelling and Star Schema design.
- Fact-table grain, measures, surrogate keys, business keys, and degenerate dimensions.
- Data lineage, reproducibility, and documenting engineering trade-offs.

---

## Acknowledgements

This project follows the learning approach and dataset structure of the **Data Warehouse from Scratch** tutorial by Data With Baraa:

- Video: [SQL Data Warehouse from Scratch](https://youtu.be/9GVqKuTVANE)

The SQL implementation, validation work, project notes, and documented decisions in this repository reflect the development work carried out as part of this project.

---

## License and dataset note

Add a repository license before presenting this project as open source. Confirm that the source dataset may be redistributed before committing the CSV files. If redistribution rights are unclear, keep the raw files out of the repository and document how a reviewer can obtain them from the original source.
