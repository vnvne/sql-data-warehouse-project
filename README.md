# SQL Data Warehouse Project

A SQL Server data warehouse and analytics project built using a **Bronze, Silver, and Gold** architecture. The project ingests six CRM and ERP source datasets, applies data cleansing and transformation rules, integrates customer and product information, creates an analytics-ready Star Schema, and uses SQL-based exploratory and advanced analytics to investigate business performance.

The project demonstrates practical data engineering and analytics engineering concepts, including CSV ingestion, stored procedures, data quality checks, SQL transformations, dimensional modelling, fact-table grain, surrogate keys, data lineage, exploratory data analysis, window functions, time-series analysis, cumulative measures, performance comparisons, segmentation, and customer-level reporting.

> **Project status:** The Bronze and Silver table structures and load procedures are implemented. The three core Gold views, customer dimension, product dimension, and sales fact, are implemented. Six CRM and ERP source CSV datasets are included in the repository. Six EDA scripts and six Advanced Analytics scripts are organised into separate folders, with their findings documented. The customer report view definition is included in `scripts/advanced-analytics/12_report_customers.sql`, and its creation was confirmed in the working SQL Server environment. Full report-output validation remains outstanding because of slow execution. A product report view is not included in the current committed scripts. The latest Gold validation run recorded **15 PASS, 1 WARN, and 0 FAIL**. The seven Pedals products now map successfully to the ERP category master through a Silver-layer standardisation rule (`CO_PE` → `CO_PD`). Nineteen invalid source order-date values remain represented as `NULL` in Silver and Gold. Power BI dashboards are a planned future step.

---

## Contents

- [Project overview](#project-overview)
- [Technology stack](#technology-stack)
- [Architecture](#architecture)
- [Data lineage](#data-lineage)
- [Source systems and datasets](#source-systems-and-datasets)
- [Repository structure](#repository-structure)
- [Setup and execution](#setup-and-execution)
- [Bronze layer](#bronze-layer)
- [Silver layer](#silver-layer)
- [Gold layer and Star Schema](#gold-layer-and-star-schema)
- [Exploratory Data Analysis](#exploratory-data-analysis)
- [Advanced Data Analytics](#advanced-data-analytics)
- [Validation results](#validation-results)
- [Known data quality issues](#known-data-quality-issues)
- [Implementation decisions and limitations](#implementation-decisions-and-limitations)
- [Recommended next steps](#recommended-next-steps)
- [Learning outcomes](#learning-outcomes)
- [Acknowledgements](#acknowledgements)
- [License and dataset note](#license-and-dataset-note)

---

## Project overview

### Objectives

1. Load CRM and ERP source data from CSV files into Microsoft SQL Server.
2. Preserve source-oriented records in the Bronze layer.
3. Clean, standardise, validate, and transform the data in the Silver layer.
4. Integrate related CRM and ERP entities using business identifiers.
5. Create customer and product dimensions and a sales fact view in the Gold layer.
6. Validate key uniqueness, dimension lookups, row preservation, fact-table grain, date quality, and measure calculations.
7. Document the architecture, data lineage, transformation rules, validation evidence, and known limitations.
8. Perform six stages of Exploratory Data Analysis using the Gold views.
9. Perform six stages of Advanced Data Analytics using SQL analytical techniques.
10. Define a reusable customer reporting view and document its calculation logic and limitations.

### Current implementation at a glance

| Component | Implementation |
|---|---|
| Database | `DataWarehouse` |
| Schemas | `bronze`, `silver`, `gold` |
| Source systems | CRM and ERP |
| Source datasets | 6 CSV files |
| Bronze ingestion | `BULK INSERT` through `bronze.load_bronze` |
| Silver processing | Full-refresh transformations through `silver.load_silver` |
| Core Gold objects | 2 dimensions and 1 fact view |
| EDA | 6 analytical stages |
| Advanced Analytics | 6 analytical stages |
| Customer report | View definition included; creation confirmed, full output validation pending |
| BI visualisation | Power BI planned, not implemented in this repository |

---

## Technology stack

| Area | Technology |
|---|---|
| Database engine | Microsoft SQL Server |
| Query language | T-SQL |
| SQL development environment | SQL Server Management Studio (SSMS) |
| Source ingestion | `BULK INSERT` |
| Transformation | SQL tables, views, and stored procedures |
| Data architecture | Bronze, Silver, Gold |
| Data modelling | Dimensional modelling and Star Schema |
| Analytical SQL | CTEs, window functions, aggregations, date functions |
| Version control | Git and GitHub |
| Planned reporting | Power BI |

---

## Architecture

The warehouse separates ingestion, transformation, and analytical presentation into three layers.

| Layer | Schema | Responsibility | Output |
|---|---|---|---|
| Bronze | `bronze` | Load source CSV data with minimal transformation | Six source-aligned tables |
| Silver | `silver` | Clean, standardise, validate, and enrich source data | Six transformed tables |
| Gold | `gold` | Integrate data into analytical dimensions and facts | `dim_customers`, `dim_products`, `fact_sales` views |

### End-to-end architecture

```mermaid
flowchart TD
    CRM[CRM CSV files]
    ERP[ERP CSV files]

    subgraph BRONZE[Bronze layer: source-aligned tables]
        BC[crm_cust_info]
        BP[crm_prd_info]
        BS[crm_sales_details]
        BE1[erp_cust_az12]
        BE2[erp_loc_a101]
        BE3[erp_px_cat_g1v2]
    end

    subgraph SILVER[Silver layer: cleansed tables]
        SC[crm_cust_info]
        SP[crm_prd_info]
        SS[crm_sales_details]
        SE1[erp_cust_az12]
        SE2[erp_loc_a101]
        SE3[erp_px_cat_g1v2]
    end

    subgraph GOLD[Gold layer: analytical views]
        DC[dim_customers]
        DP[dim_products]
        FS[fact_sales]
    end

    CRM --> BC
    CRM --> BP
    CRM --> BS

    ERP --> BE1
    ERP --> BE2
    ERP --> BE3

    BC --> SC
    BP --> SP
    BS --> SS
    BE1 --> SE1
    BE2 --> SE2
    BE3 --> SE3

    SC --> DC
    SE1 --> DC
    SE2 --> DC
    SP --> DP
    SE3 --> DP
    SS --> FS
    DC --> FS
    DP --> FS
```

### Layer responsibilities

**Bronze layer**

The Bronze layer is the source landing layer. It provides a place to inspect ingested source values and trace data quality issues back to the original CSV records.

**Silver layer**

The Silver layer applies cleansing and business transformation rules. It standardises identifiers and descriptions, converts date fields, removes duplicate CRM customer records, derives product validity periods, and corrects selected sales and price values.

**Gold layer**

The Gold layer combines the cleansed Silver tables into two descriptive dimensions and one sales fact view. The fact view uses the generated dimension keys to connect each sales record to its customer and product.

---

## Data lineage

### Source-to-Gold lineage

| Source file | Bronze table | Silver table | Gold destination | Data supplied |
|---|---|---|---|---|
| `cust_info.csv` | `bronze.crm_cust_info` | `silver.crm_cust_info` | `gold.dim_customers` | Customer ID, business key, name, marital status, gender, creation date |
| `prd_info.csv` | `bronze.crm_prd_info` | `silver.crm_prd_info` | `gold.dim_products` | Product ID, product business key, name, category ID, cost, line, validity dates |
| `sales_details.csv` | `bronze.crm_sales_details` | `silver.crm_sales_details` | `gold.fact_sales` | Order number, customer/product identifiers, dates, sales, quantity, price |
| `cust_az12.csv` | `bronze.erp_cust_az12` | `silver.erp_cust_az12` | `gold.dim_customers` | Customer identifier, birthdate, gender |
| `loc_a101.csv` | `bronze.erp_loc_a101` | `silver.erp_loc_a101` | `gold.dim_customers` | Customer identifier and country |
| `px_cat_g1v2.csv` | `bronze.erp_px_cat_g1v2` | `silver.erp_px_cat_g1v2` | `gold.dim_products` | Category, subcategory, maintenance attribute |

### Gold view dependencies

```mermaid
flowchart LR
    CRM_C[Silver CRM customers] --> DIM_C[gold.dim_customers]
    ERP_C[Silver ERP customer demographics] --> DIM_C
    ERP_L[Silver ERP customer location] --> DIM_C

    CRM_P[Silver CRM products] --> DIM_P[gold.dim_products]
    ERP_P[Silver ERP product categories] --> DIM_P

    CRM_S[Silver CRM sales details] --> FACT[gold.fact_sales]
    DIM_C --> FACT
    DIM_P --> FACT
```

### Join keys used in Gold

| Gold view | Left/source entity | Joined entity | Join condition |
|---|---|---|---|
| `gold.dim_customers` | `silver.crm_cust_info` | `silver.erp_cust_az12` | `cst_key = cid` |
| `gold.dim_customers` | `silver.crm_cust_info` | `silver.erp_loc_a101` | `cst_key = cid` |
| `gold.dim_products` | `silver.crm_prd_info` | `silver.erp_px_cat_g1v2` | `cat_id = id` |
| `gold.fact_sales` | `silver.crm_sales_details` | `gold.dim_products` | `sls_prd_key = product_number` |
| `gold.fact_sales` | `silver.crm_sales_details` | `gold.dim_customers` | `sls_cust_id = customer_id` |

The Gold joins use `LEFT JOIN`. This preserves rows from the primary CRM or sales source if an enrichment record is missing. The current validation found no unmatched fact-to-dimension lookups in the sample dataset.

---

## Source systems and datasets

The project uses six CSV datasets, grouped into two logical systems.

### CRM datasets

| CSV file | Bronze table | Description |
|---|---|---|
| `cust_info.csv` | `bronze.crm_cust_info` | Customer master and descriptive attributes |
| `prd_info.csv` | `bronze.crm_prd_info` | Product master and product-version information |
| `sales_details.csv` | `bronze.crm_sales_details` | Sales order-line records and measures |

### ERP datasets

| CSV file | Bronze table | Description |
|---|---|---|
| `cust_az12.csv` | `bronze.erp_cust_az12` | Customer demographics, including birthdate and gender |
| `loc_a101.csv` | `bronze.erp_loc_a101` | Customer location and country |
| `px_cat_g1v2.csv` | `bronze.erp_px_cat_g1v2` | Product category reference data |

### Dataset organisation

The six CSV files are committed to the GitHub repository in the following locations:

```text
datasets/
│
├── source_crm/
│   ├── cust_info.csv
│   ├── prd_info.csv
│   └── sales_details.csv
│
└── source_erp/
    ├── loc_a101.csv
    ├── cust_az12.csv
    └── px_cat_g1v2.csv
```

The CRM and ERP sources store related entities using different identifier formats. The Silver transformations standardise the relevant customer and product identifiers before the Gold joins are performed.

---

## Repository structure

The repository is organised into source datasets, ingestion, transformation, analytical SQL, validation, and documentation.

```text
sql-data-warehouse-project-main/
│
├── datasets/
│   ├── source_crm/
│   │   ├── cust_info.csv
│   │   ├── prd_info.csv
│   │   └── sales_details.csv
│   │
│   └── source_erp/
│       ├── loc_a101.csv
│       ├── cust_az12.csv
│       └── px_cat_g1v2.csv
│
├── docs/
│   ├── data_catalog.md
│   ├── eda_findings.md
│   └── advanced_analytics.md
│
├── scripts/
│   ├── bronze/
│   │   ├── ddl_bronze.sql
│   │   └── proc_load_bronze.sql
│   │
│   ├── silver/
│   │   ├── ddl_silver.sql
│   │   └── proc_load_silver.sql
│   │
│   ├── gold/
│   │   └── ddl_gold.sql
│   │
│   ├── eda/
│   │   ├── 01_database_exploration.sql
│   │   ├── 02_dimensions_exploration.sql
│   │   ├── 03_date_range_exploration.sql
│   │   ├── 04_measures_exploration.sql
│   │   ├── 05_magnitude_analysis.sql
│   │   └── 06_ranking_analysis.sql
│   │
│   ├── advanced-analytics/
│   │   ├── 07_change_over_time_analysis.sql
│   │   ├── 08_cumulative_analysis.sql
│   │   ├── 09_performance_analysis.sql
│   │   ├── 10_part_to_whole_analysis.sql
│   │   ├── 11_data_segmentation.sql
│   │   └── 12_report_customers.sql
│   │
│   └── init_database.sql
│
├── tests/
│   ├── gold/
│   │   └── validate_gold.sql
│   └── silver/
│       └── quality_checks_silver.sql
│
├── LICENSE
└── README.md
```

**Repository organisation:**

- `datasets/` contains the six CRM and ERP source CSV files.
- `docs/` contains the data catalog and analytical findings.
- `scripts/bronze/` contains the Bronze table definitions and ingestion procedure.
- `scripts/silver/` contains the Silver table definitions and transformation procedure.
- `scripts/gold/` contains the Gold dimension and fact view definitions.
- `scripts/eda/` contains the six exploratory analysis scripts.
- `scripts/advanced-analytics/` contains the six advanced analytics scripts.
- `tests/` contains the Silver quality checks and Gold validation script.

---

## Setup and execution

### Prerequisites

- Microsoft SQL Server instance with permission to create databases, schemas, tables, and stored procedures.
- SQL Server Management Studio (SSMS), or another client capable of executing T-SQL and recognising `GO` batch separators.
- The six source CSV files from the repository.
- Read access for the SQL Server Database Engine service account to the CSV file paths used by `BULK INSERT`.

### 1. Prepare the source CSV files

The CSV files are available in the repository under:

```text
datasets/source_crm/
datasets/source_erp/
```

Download the six CSV files from GitHub to your local system.

The current `scripts/bronze/proc_load_bronze.sql` contains these hard-coded paths:

```text
D:\sql\01_datasets\source_crm\cust_info.csv
D:\sql\01_datasets\source_crm\prd_info.csv
D:\sql\01_datasets\source_crm\sales_details.csv
D:\sql\01_datasets\source_erp\loc_a101.csv
D:\sql\01_datasets\source_erp\cust_az12.csv
D:\sql\01_datasets\source_erp\px_cat_g1v2.csv
```

For the current procedure to run without changing its executable paths, organise the downloaded files locally using the following structure:

```text
D:\
└── sql/
    └── 01_datasets/
        ├── source_crm/
        │   ├── cust_info.csv
        │   ├── prd_info.csv
        │   └── sales_details.csv
        │
        └── source_erp/
            ├── loc_a101.csv
            ├── cust_az12.csv
            └── px_cat_g1v2.csv
```

Alternatively, edit the six `FROM` paths in `proc_load_bronze.sql` to match the local file locations.

> **Important:** `BULK INSERT` file access is performed by the SQL Server Database Engine service, not by the SSMS application. A file being visible to the Windows account running SSMS does not guarantee that the SQL Server service account can read it. Grant the service account the required filesystem permissions.

The comment at the top of the current Bronze procedure may refer to an older dataset location. The executable `BULK INSERT` statements determine where SQL Server looks for the files.

### 2. Initialise the database

Run:

```text
scripts/init_database.sql
```

This script:

1. switches to `master`;
2. checks whether `DataWarehouse` exists;
3. sets an existing database to `SINGLE_USER` with immediate rollback and drops it;
4. creates `DataWarehouse` again;
5. creates the `bronze`, `silver`, and `gold` schemas.

> [!CAUTION]
> **This is destructive.** Running `init_database.sql` when `DataWarehouse` already exists permanently removes that database and its data. Use it only when intentionally creating or rebuilding the development database. Do not rerun it just to resume work on an existing warehouse.

### 3. Create the Bronze tables

Set the active database to `DataWarehouse` in SSMS, then run:

```text
scripts/bronze/ddl_bronze.sql
```

The script drops and recreates the six Bronze tables if they already exist. Run it before loading data, and do not rerun it after loading unless you intend to recreate those tables.

### 4. Create and execute the Bronze load procedure

With `DataWarehouse` as the active database, run:

```text
scripts/bronze/proc_load_bronze.sql
```

The script creates or alters `bronze.load_bronze`, then contains an `EXEC bronze.load_bronze;` statement. Therefore, running the script also executes the load.

The procedure truncates and reloads the six Bronze tables from the configured CSV paths, prints per-table and batch durations, then the script runs row-count and sample-data queries.

The load uses `FIRSTROW = 2`, `FIELDTERMINATOR = ','`, and `TABLOCK`. The source files are expected to have a header row and a compatible comma-delimited layout.

### 5. Create the Silver tables

With `DataWarehouse` active, run:

```text
scripts/silver/ddl_silver.sql
```

This script drops and recreates the six Silver tables. It must be run before the Silver load procedure. Re-running it removes the existing Silver table data.

### 6. Create and execute the Silver load procedure

Run:

```text
scripts/silver/proc_load_silver.sql
```

This script explicitly switches to `DataWarehouse`, creates or alters `silver.load_silver`, executes it, and then runs post-load row-count reconciliation and sample-data queries.

The procedure truncates and fully reloads each Silver table. It prints progress and duration details. It catches errors, prints diagnostic information, and rethrows the error with `THROW`. The procedure does not currently wrap all six table refreshes in one transaction.

### 7. Create the Gold views

Ensure `DataWarehouse` is the active database, then run:

```text
scripts/gold/ddl_gold.sql
```

The script creates or recreates:

1. `gold.dim_customers`
2. `gold.dim_products`
3. `gold.fact_sales`

The Gold script does not include its own `USE DataWarehouse` statement. Confirm the database context before executing it.

### 8. Run the committed quality-check scripts

After the relevant layer is loaded and the Gold views are created, execute:

```text
tests/silver/quality_checks_silver.sql
tests/gold/validate_gold.sql
```

Both files contain T-SQL and should be opened and executed in a query window connected to `DataWarehouse`. The Gold validation script includes its own `USE DataWarehouse` statement.

The Silver checks cover selected key, whitespace, standardisation, cost, product-date, sales, birthdate, country, and category checks. The Gold script produces a scorecard with `PASS`, `FAIL`, and `WARN` statuses, a fact-table profile, and detail queries for duplicate keys, unmatched dimensions, duplicate fact grain, calculation errors, invalid measures, missing dates, category lookup gaps, and malformed Bronze order dates.

The Gold script is a repeatable, manually executed SQL validation script. It is not currently connected to a CI pipeline or a test orchestration framework. In the latest run, the 19 known NULL order dates are reported as a warning. The product category lookup check now passes after the Silver-layer `CO_PE` to `CO_PD` standardisation.

### Execution order summary

```mermaid
flowchart TD
    A[Download and prepare source CSV files] --> B[init_database.sql]
    B --> C[bronze/ddl_bronze.sql]
    C --> D[bronze/proc_load_bronze.sql]
    D --> E[silver/ddl_silver.sql]
    E --> F[silver/proc_load_silver.sql]
    F --> G[gold/ddl_gold.sql]
    G --> H[Run Silver and Gold quality checks]
    H --> I[Run six EDA scripts]
    I --> J[Run six Advanced Analytics scripts]
    J --> K[Review customer report view]
```

`GO` is a batch separator understood by SSMS and SQLCMD. It is not a T-SQL statement. If another SQL client is used, confirm that it supports `GO` or split batches appropriately.

---

## Bronze layer

**Purpose:** Load the original CRM and ERP datasets into SQL Server tables with minimal transformation.

### Tables created

| Bronze table | Main source attributes |
|---|---|
| `bronze.crm_cust_info` | Customer ID, key, names, marital status, gender, creation date |
| `bronze.crm_prd_info` | Product ID, product key, product name, cost, product line, start/end dates |
| `bronze.crm_sales_details` | Order number, product key, customer ID, integer dates, sales, quantity, price |
| `bronze.erp_cust_az12` | ERP customer ID, birthdate, gender |
| `bronze.erp_loc_a101` | ERP customer ID, country |
| `bronze.erp_px_cat_g1v2` | Category ID, category, subcategory, maintenance |

### Ingestion implementation

- `scripts/bronze/ddl_bronze.sql` defines the six Bronze tables.
- `scripts/bronze/proc_load_bronze.sql` defines `bronze.load_bronze`.
- Each table is truncated before its CSV is loaded.
- `BULK INSERT` skips the first row and uses a comma field terminator.
- Progress and duration are printed for each table and the overall batch.
- The script runs the procedure and then displays row counts and sample records.

### Operational considerations

- The procedure is a full refresh, not an incremental load.
- The procedure does not currently use one transaction across all six table loads. A failure partway through can leave a partially refreshed Bronze layer.
- Its `CATCH` block prints error details but does not rethrow them. A calling process may therefore not receive the failure in the same way it would from the Silver procedure. Inspect the load output and row counts after execution.
- The procedure uses hard-coded local file paths. These must be configured for the SQL Server host and service account.
- The `FIELDTERMINATOR = ','` configuration assumes the source CSV layout is compatible with the load options. More complex CSV quoting or embedded delimiters may require a CSV-aware import configuration.

---

## Silver layer

**Purpose:** Clean, standardise, and transform Bronze data into consistent entities suitable for integration and analytics.

The six Silver tables are created in `scripts/silver/ddl_silver.sql`. The `silver.load_silver` procedure in `scripts/silver/proc_load_silver.sql` truncates and reloads all six tables.

Each Silver table also has a `dwh_create_date DATETIME2 DEFAULT GETDATE()` column. The load procedure does not supply this column in its `INSERT` statements, so SQL Server populates the default timestamp when each row is inserted. This is a basic warehouse-load timestamp, not a full batch audit or lineage framework.

### 1. CRM customers: `silver.crm_cust_info`

Source: `bronze.crm_cust_info`

Transformations:

- Excludes records where `cst_id` is NULL.
- Removes leading and trailing spaces from first and last names using `TRIM`.
- Standardises marital status: `S` becomes `Single`, `M` becomes `Married`, and other values become `n/a`.
- Standardises gender: `F` becomes `Female`, `M` becomes `Male`, and other values become `n/a`.
- Uses `ROW_NUMBER()` partitioned by `cst_id`, ordered by `cst_create_date DESC`, and keeps `flag_last = 1` to select the most recent record per customer ID.

Concepts demonstrated: `TRIM`, `UPPER`, `CASE`, `ROW_NUMBER()`, `PARTITION BY`, and deduplication.

**Limitation:** If two records for the same customer share the same `cst_create_date`, the ordering does not include a further tie-breaker. The selected row may not be deterministic in that situation.

### 2. CRM products: `silver.crm_prd_info`

Source: `bronze.crm_prd_info`

Transformations:

- Derives `cat_id` from the first five characters of `prd_key`, replacing `-` with `_`.
- Derives the product business key from `prd_key`, starting at character 7.
- Replaces NULL `prd_cost` values with `0` using `ISNULL`.
- Maps product-line codes: `M` to `Mountain`, `R` to `Road`, `S` to `Other Sales`, `T` to `Touring`, and other values to `n/a`.
- Casts product start dates to `DATE`.
- Uses `LEAD(prd_start_dt)` partitioned by the original `prd_key` and ordered by start date. The end date for a version is calculated as one day before the next version's start date.
- The final version for a product key has a NULL `prd_end_dt`.

Concepts demonstrated: `SUBSTRING`, `REPLACE`, `LEN`, `ISNULL`, `CASE`, `LEAD()`, and effective-dated product versions.

A product business key can appear in multiple historical versions. `prd_id` identifies a product record/version, while `prd_key` identifies the product business entity.

**Limitation:** The window ordering uses the product start date without an additional tie-breaker. Duplicate start dates for a product business key would need investigation to guarantee deterministic version boundaries.

### 3. CRM sales: `silver.crm_sales_details`

Source: `bronze.crm_sales_details`

Transformations:

- Converts integer order, shipping, and due dates to SQL `DATE` values.
- Converts a date value of `0` or a value whose length is not eight characters to NULL.
- Recalculates `sls_sales` when it is NULL, non-positive, or differs from `sls_quantity * ABS(sls_price)`.
- Recalculates `sls_price` when it is NULL or non-positive, using `sls_sales / NULLIF(sls_quantity, 0)`.
- Retains `sls_quantity` from Bronze.

Implemented business rule:

```text
sales = quantity * price
```

Concepts demonstrated: `CASE`, date conversion, `ABS()`, and `NULLIF()` to avoid division by zero.

**Business-rule caveats:**

- `ABS(sls_price)` assumes a negative price is an invalid sign and should be treated as a positive price. In a real sales system, negative values can represent returns, credits, or adjustments. Confirm the intended meaning before reusing this rule.
- The sales and price correction expressions both read the original Bronze values. If multiple source fields are invalid at the same time, the result should be reviewed rather than assuming one corrected expression feeds the other.
- The Silver sales and price columns are defined as `INT`. Division used to derive price can therefore produce integer arithmetic and may truncate fractional values.
- The date conversion checks for zero and string length, then casts the string to `DATE`. It does not explicitly use `TRY_CONVERT` to safely handle every possible invalid eight-character calendar date.

### 4. ERP customer demographics: `silver.erp_cust_az12`

Source: `bronze.erp_cust_az12`

Transformations:

- Removes the `NAS` prefix from `cid` where present.
- Replaces future birthdates with NULL.
- Standardises `F`/`FEMALE` to `Female` and `M`/`MALE` to `Male`.
- Maps remaining gender values to `n/a`.

Concepts demonstrated: `LIKE`, `SUBSTRING`, `LEN`, `GETDATE()`, `TRIM`, `UPPER`, and `CASE`.

### 5. ERP customer location: `silver.erp_loc_a101`

Source: `bronze.erp_loc_a101`

Transformations:

- Removes hyphens from `cid` using `REPLACE`.
- Maps `DE` to `Germany`.
- Maps `US` and `USA` to `United States`.
- Maps NULL or blank country values to `n/a`.
- Trims remaining country text.

### 6. ERP product categories: `silver.erp_px_cat_g1v2`

Source: `bronze.erp_px_cat_g1v2`

The current procedure copies `id`, `cat`, `subcat`, and `maintenance` directly from Bronze into Silver without additional transformation.

This reference table enriches product records in `gold.dim_products`.

---

## Gold layer and Star Schema

The Gold implementation in `scripts/gold/ddl_gold.sql` creates three **views**, not physical dimension or fact tables:

- `gold.dim_customers`
- `gold.dim_products`
- `gold.fact_sales`

The views read from Silver and are evaluated when queried.

### Star Schema

```mermaid
erDiagram
    DIM_CUSTOMERS ||--o{ FACT_SALES : customer_key
    DIM_PRODUCTS ||--o{ FACT_SALES : product_key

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
        int product_id
        string product_number
        string product_name
        string category_id
        string category
        string subcategory
        string maintenance
        int cost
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
        int sales_amount
        int quantity
        int price
    }
```

The diagram represents the logical model and key relationships. Because these are views, the current DDL does not create physical foreign-key constraints. `customer_key` and `product_key` are calculated in the dimension views and referenced by the fact view.

### 1. Customer dimension: `gold.dim_customers`

Sources:

- `silver.crm_cust_info` as the primary customer entity.
- `silver.erp_cust_az12` for birthdate and fallback gender.
- `silver.erp_loc_a101` for country.

Key logic:

- Generates `customer_key` using `ROW_NUMBER() OVER (ORDER BY cst_id)`.
- Exposes `cst_id` as `customer_id` and `cst_key` as `customer_number`.
- Uses CRM gender as the primary source. When CRM gender is `n/a`, the view uses ERP gender through `COALESCE(ca.gen, 'n/a')`.
- Uses `LEFT JOIN`s so CRM customer rows remain present when ERP attributes are unavailable.

Output attributes include customer key, customer ID, customer number, first name, last name, country, marital status, gender, birthdate, and creation date.

**Source-precedence decision:** CRM gender takes priority over ERP gender. This is the rule implemented in the current SQL. It is a project-level decision and should be confirmed with a business or data owner before production use.

### 2. Product dimension: `gold.dim_products`

Sources:

- `silver.crm_prd_info` for product identity, name, cost, line, and start date.
- `silver.erp_px_cat_g1v2` for category, subcategory, and maintenance attributes.

Key logic:

- Generates `product_key` using `ROW_NUMBER() OVER (ORDER BY prd_start_dt, prd_key)`.
- Exposes `prd_id` as `product_id` and `prd_key` as `product_number`.
- Joins the ERP category master using `cat_id = id`.
- Filters to rows where `prd_end_dt IS NULL`, retaining the current/open-ended product version and excluding historical versions from this dimension view.

### 3. Sales fact: `gold.fact_sales`

Sources:

- `silver.crm_sales_details` as the sales record source.
- `gold.dim_products` to retrieve `product_key`.
- `gold.dim_customers` to retrieve `customer_key`.

Join logic:

- `sls_prd_key = product_number`
- `sls_cust_id = customer_id`

The fact view exposes:

| Column | Meaning | Role |
|---|---|---|
| `order_number` | Sales order identifier | Degenerate dimension / transaction identifier |
| `product_key` | Product dimension surrogate key | Dimension reference |
| `customer_key` | Customer dimension surrogate key | Dimension reference |
| `order_date` | Order date | Date attribute |
| `shipping_date` | Shipping date | Date attribute |
| `due_date` | Due date | Date attribute |
| `sales_amount` | Sales amount | Measure |
| `quantity` | Quantity sold | Measure |
| `price` | Unit price | Measure / numeric attribute |

### Fact-table grain

The working grain is **one product sales record within an order**. The current sample data was checked for duplicate `(order_number, product_key)` combinations, and no duplicate combinations were returned. An order can therefore appear on multiple fact rows when it contains multiple products.

This is a finding about the current dataset, not a universal guarantee for future source loads. Re-run the grain check after new data is loaded.

### Measures and aggregation

- `sales_amount` is the sales value used for revenue-style aggregation, subject to the source system's business definition.
- `quantity` represents units and is additive across the validated grain.
- `price` is a per-unit value. Summing unit prices across fact rows is generally not a meaningful business measure; use an appropriate average or weighted calculation for reporting.

No currency is specified in this README because the source data's currency definition has not been confirmed in the repository.

---

## Exploratory Data Analysis

The EDA module contains six stages that use the existing Gold views. It does not reload data or rebuild the warehouse.

| Stage | Analysis | Main questions |
|---:|---|---|
| 1 | Database exploration | Which schemas, views, tables and columns are available? |
| 2 | Dimensions exploration | Which customer and product categories are represented? |
| 3 | Date range exploration | What date range does the dataset cover? |
| 4 | Measures exploration | What are the headline sales, order, quantity, product and customer measures? |
| 5 | Magnitude analysis | How do revenue, quantity and entity counts vary by dimension? |
| 6 | Ranking analysis | Which products and customers are top or bottom performers? |

### Key EDA findings

The analysis recorded the following headline metrics:

| Metric | Observed value |
|---|---:|
| Total fact rows | 60,398 |
| Total sales | 29,356,250 |
| Total quantity | 60,423 |
| Distinct orders | 27,659 |
| Distinct customers | 18,484 |
| Products in catalogue | 295 |
| Distinct products sold | 130 |

The dataset contains four product categories:

| Category | Catalogue products |
|---|---:|
| Components | 134 |
| Bikes | 97 |
| Clothing | 35 |
| Accessories | 29 |

Revenue distribution in the current dataset:

| Category | Sales amount |
|---|---:|
| Bikes | 28,316,272 |
| Accessories | 700,262 |
| Clothing | 339,716 |
| **Total** | **29,356,250** |

Components are present in the product catalogue, but no Components revenue row appeared in the current fact analysis.

The SQL scripts are in [`scripts/eda/`](scripts/eda/), and the detailed observed findings and interpretation notes are in [`docs/eda_findings.md`](docs/eda_findings.md).

---

## Advanced Data Analytics

The Advanced Analytics module builds on EDA and develops reusable analytical patterns.

| Stage | Analysis | Main SQL techniques |
|---:|---|---|
| 7 | Change-over-time analysis | `YEAR`, `MONTH`, `DATETRUNC`, date grouping |
| 8 | Cumulative analysis | `SUM() OVER`, running totals, `PARTITION BY`, window frames |
| 9 | Performance analysis | `AVG() OVER`, `LAG`, `CASE` |
| 10 | Part-to-whole analysis | Window aggregates and percentage contribution |
| 11 | Data segmentation | `CASE WHEN`, ranges, customer/product grouping |
| 12 | Customer reporting | Customer-level reporting view definition |

### Key Advanced Analytics findings

**Change-over-time analysis**

Annual sales in the current dataset:

| Year | Sales amount |
|---:|---:|
| 2010 | 43,419 |
| 2011 | 7,075,088 |
| 2012 | 5,842,231 |
| 2013 | 16,344,878 |
| 2014 | 45,642 |

The 2010 and 2014 values represent partial years in the available dataset. They should not be compared as complete-year results.

**Cumulative analysis**

The cumulative sales amount across records with valid order dates ends at **29,351,258**. This is lower than total fact sales because the 19 fact rows with NULL order dates contribute another 4,992.

**Performance analysis**

The product performance analysis compares annual product sales with product-level average sales and the previous available year. The `LAG()` function compares the previous available row, which is not necessarily the previous calendar year when a product has missing years.

**Part-to-whole analysis**

| Category | Sales amount | Contribution |
|---|---:|---:|
| Bikes | 28,316,272 | 96.46% |
| Accessories | 700,262 | 2.39% |
| Clothing | 339,716 | 1.16% |

The rounded percentages add to 100.01%.

**Data segmentation**

Product cost ranges:

| Cost range | Product count |
|---|---:|
| Below 100 | 110 |
| 100 to 500 | 101 |
| 500 to 1,000 | 45 |
| Above 1,000 | 39 |
| **Total** | **295** |

Customer segments from the implemented tutorial logic:

| Segment | Customer count |
|---|---:|
| New | 14,631 |
| Regular | 2,198 |
| VIP | 1,655 |
| **Total** | **18,484** |

The customer segment definitions use purchase lifespan and total spending. The exact definitions and boundary conditions are documented in the Advanced Analytics findings file.

### Customer reporting

The customer report definition is included in `scripts/advanced-analytics/12_report_customers.sql`.

The view was successfully created in the working SQL Server environment. Full result validation remains outstanding because the query had slow execution. Its current logic excludes the 19 records with NULL order dates, and some derived metrics use `GETDATE()`, `DATEDIFF(MONTH, ...)`, and integer division. These limitations should be considered before using the report for business decisions.

The SQL scripts are in [`scripts/advanced-analytics/`](scripts/advanced-analytics/), and detailed findings, definitions, and caveats are documented in [`docs/advanced_analytics.md`](docs/advanced_analytics.md).

---

## Validation results

The following results were observed while validating the current development dataset. They are snapshot results, not guarantees for subsequent source loads.

### Gold model and fact validation

| Validation | Observed result | Interpretation |
|---|---:|---|
| Duplicate `customer_id` groups in `gold.dim_customers` | 0 | Customer business identifier unique in current output |
| Duplicate `product_number` groups in `gold.dim_products` | 0 | Current product business identifier unique |
| Sales rows without a product match | 0 | Every current sales product identifier matched |
| Sales rows without a customer match | 0 | Every current sales customer identifier matched |
| Silver sales records | 60,398 | Source fact row count |
| Gold fact records | 60,398 | Same row count as Silver sales |
| Duplicate `(order_number, product_key)` groups | 0 | Supports the observed fact grain |
| Sales calculation mismatches | 0 | Every checked row satisfies `sales_amount = quantity * price` |
| Product category lookup gaps | 0 | All seven Pedals products matched the ERP category master after the Silver mapping `CO_PE` → `CO_PD` |
| Gold validation scorecard | 15 PASS, 1 WARN, 0 FAIL | The only warning is the 19 NULL order dates |

### Gold fact profile

| Metric | Observed value |
|---|---:|
| Total fact rows | 60,398 |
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

The sales total is shown as a numeric amount only. No currency label is assigned because the data currency is not documented in the repository.

### Repeatable SQL checks versus automated test execution

The repository currently contains these validation scripts:

- `tests/silver/quality_checks_silver.sql`
- `tests/gold/validate_gold.sql`

The Gold script consolidates the checks performed during development, including surrogate-key and business-key uniqueness, fact-to-dimension lookups, Silver-to-Gold row-count reconciliation, order/product grain, sales arithmetic, measure quality, date quality, and category lookup diagnostics.

These checks are repeatable, but they still require a person to execute the SQL script and review its result sets in SSMS. No CI pipeline, scheduled test runner, or automated pass/fail deployment gate is configured.

The latest scorecard contains 15 `PASS`, 1 `WARN`, and 0 `FAIL` results. The remaining warning is the 19 known NULL order dates. Product category lookup completeness now passes after the Silver-layer category standardisation.

### Example queries used during development

**Business-key uniqueness in dimensions**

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

**Unmatched sales-to-dimension lookups**

```sql
SELECT
    sd.sls_prd_key,
    COUNT_BIG(*) AS unmatched_sales_records
FROM silver.crm_sales_details AS sd
LEFT JOIN gold.dim_products AS pr
    ON sd.sls_prd_key = pr.product_number
WHERE pr.product_key IS NULL
GROUP BY sd.sls_prd_key;

SELECT
    sd.sls_cust_id,
    COUNT_BIG(*) AS unmatched_sales_records
FROM silver.crm_sales_details AS sd
LEFT JOIN gold.dim_customers AS cu
    ON sd.sls_cust_id = cu.customer_id
WHERE cu.customer_key IS NULL
GROUP BY sd.sls_cust_id;
```

**Silver-to-Gold fact row-count reconciliation**

```sql
SELECT
    (SELECT COUNT_BIG(*) FROM silver.crm_sales_details) AS silver_sales_count,
    (SELECT COUNT_BIG(*) FROM gold.fact_sales) AS gold_fact_count;
```

**Fact grain check**

```sql
SELECT
    order_number,
    product_key,
    COUNT(*) AS occurrence_count
FROM gold.fact_sales
GROUP BY order_number, product_key
HAVING COUNT(*) > 1;
```

**Sales calculation check**

```sql
SELECT
    COUNT(*) AS total_records,
    SUM(
        CASE
            WHEN sales_amount <> quantity * price THEN 1
            ELSE 0
        END
    ) AS calculation_mismatches
FROM gold.fact_sales;
```

**Date and measure quality check**

```sql
SELECT
    COUNT(*) AS total_records,
    SUM(CASE WHEN order_date IS NULL THEN 1 ELSE 0 END) AS null_order_dates,
    SUM(CASE WHEN shipping_date IS NULL THEN 1 ELSE 0 END) AS null_shipping_dates,
    SUM(CASE WHEN due_date IS NULL THEN 1 ELSE 0 END) AS null_due_dates,
    SUM(CASE WHEN quantity IS NULL OR quantity <= 0 THEN 1 ELSE 0 END) AS invalid_quantities,
    SUM(CASE WHEN price IS NULL OR price <= 0 THEN 1 ELSE 0 END) AS invalid_prices,
    SUM(CASE WHEN sales_amount IS NULL OR sales_amount <= 0 THEN 1 ELSE 0 END) AS invalid_sales_amounts
FROM gold.fact_sales;
```

---

## Known data quality issues

### 1. Nineteen invalid source order dates

The current Gold fact validation identified 19 NULL `order_date` values. These values were traced back to `bronze.crm_sales_details`.

| Source anomaly | Bronze `sls_order_dt` | Record count | Silver result |
|---|---:|---:|---|
| Zero placeholder | `0` | 17 | NULL |
| Malformed short integer | `5489` | 1 | NULL |
| Malformed short integer | `32154` | 1 | NULL |
| **Total** | | **19** | **19 NULL order dates** |

The two malformed values occur on separate product records for order `SO69215`. Other product records for the same order contain `20131026`, but that does not prove the malformed values should be replaced with that date.

**Handling decision:** The Silver transformation retains these as NULL. No replacement dates are inferred from shipping dates, due dates, or other product records in the same order. The Bronze values remain available for traceability.

### 2. Resolved CRM and ERP product-category code mismatch

The source systems use different category identifiers for Pedals:

- The original CRM product key yields category ID `CO_PE` in Bronze-derived data.
- The ERP category master contains `CO_PD`, with category `Components` and subcategory `Pedals`.

The Silver product transformation now standardises the CRM-derived `CO_PE` value to `CO_PD` before Gold enrichment. Bronze remains unchanged, preserving the original source value. The mapping was checked against the ERP category master, and all seven affected pedal products now return `Components / Pedals` in the product dimension.

The latest Gold validation reports **0 unmatched product category rows**.

**Implementation note:** This is an explicit project-level cross-system mapping based on the ERP reference record and product descriptions. Obtain source-system or business-owner confirmation before treating it as an authoritative production mapping.

### 3. Gender source precedence

The customer dimension treats CRM gender as the primary value and ERP gender as a fallback when the CRM value is `n/a`.

**Handling decision:** This precedence is implemented in SQL but is still a project-level assumption. A production model should obtain confirmation from the relevant business or data owner.

---

## Implementation decisions and limitations

The current implementation is suitable as a learning project and a demonstration of a layered SQL Server warehouse. It should not be treated as production-ready without addressing the following items.

1. **Database initialisation is destructive.** `init_database.sql` drops and recreates the entire `DataWarehouse` database if it already exists.
2. **DDL scripts drop existing tables.** Both Bronze and Silver DDL files drop and recreate their respective tables. Re-running them removes the data in those tables.
3. **Bronze ingestion has limited failure propagation.** The Bronze procedure prints errors in its `CATCH` block but does not rethrow them. It also has no transaction across the six table loads.
4. **Silver refresh is not atomic across all tables.** The Silver procedure rethrows errors but does not wrap the complete six-table refresh in a transaction. A failure may occur after some tables have been truncated and reloaded.
5. **CSV parsing assumptions are basic.** The Bronze procedure uses a comma field terminator and does not explicitly configure a more robust CSV quoting format. Confirm compatibility with the actual source files.
6. **Source paths are hard-coded.** The six local paths must be changed for another environment, and the SQL Server service account must be able to read them.
7. **Surrogate keys are generated in views.** `ROW_NUMBER()` produces query-time keys; they are not stored or guaranteed to remain stable when source data changes or sort order changes. A production dimension commonly uses persisted surrogate keys and controlled key assignment.
8. **Gold views are not materialised tables.** Their results are calculated at query time. This keeps the project straightforward but may affect performance at larger scale.
9. **No physical foreign-key constraints are created in Gold.** The view joins represent logical dimension relationships only.
10. **The product dimension filters out historical versions.** It keeps rows where `prd_end_dt IS NULL`. The current Gold view therefore represents the open-ended product version, not full product history.
11. **No dedicated date dimension is implemented.** A `dim_date` could support calendar and fiscal reporting and role-playing order, shipping, and due dates.
12. **Date validation could be more robust.** The Silver conversion checks for zero and eight-character length, but a safe conversion approach such as `TRY_CONVERT` would better handle invalid calendar dates.
13. **Sales correction rules need business confirmation.** Treating negative prices with `ABS()` may be wrong if negatives represent returns, refunds, or credit transactions. The derived price is also stored as an integer.
14. **Validation is not yet integrated into an automated test runner.** The Gold validation script consolidates the core dimensional-model and fact-quality checks, but it must still be executed manually in SSMS.
15. **No orchestration, monitoring, or load audit framework is implemented.** The process is run manually through SQL scripts and stored procedures. Persistent batch logging, row-count audit, error logging, and automated scheduling are future improvements.
16. **The datasets are included in this repository.** Anyone reproducing the project must still download or clone the CSV files to a local location accessible to their SQL Server Database Engine service and configure the paths used by `BULK INSERT`.
17. **Dataset redistribution rights should be respected.** The repository's MIT license does not automatically grant rights to redistribute third-party datasets. Confirm the source dataset's redistribution terms before making the repository public.

---

## Recommended next steps

Suggested improvements, prioritised by practical value:

1. Extend Silver date quality checks to inspect order, shipping, and due dates, and to identify invalid calendar dates safely.
2. Replace the Bronze procedure's print-only error handling with error propagation and add a transaction or a controlled recovery strategy.
3. Add a configurable source path strategy instead of hard-coded developer-specific paths.
4. Obtain source-system or business-owner confirmation for the implemented `CO_PE` → `CO_PD` category standardisation before production use, and maintain the mapping as an explicit, governed rule.
5. Confirm the CRM-versus-ERP gender precedence rule.
6. Use persisted dimension tables and stable surrogate-key assignment if source data will be refreshed over time.
7. Add a date dimension and connect the three fact date columns as role-playing date relationships when reporting requirements are defined.
8. Connect the Gold views to Power BI and document the semantic model, measures, and report pages.
9. Add automated execution of the validation scripts through CI or a repeatable orchestration process.
10. Improve the customer report view's calculation precision, date logic, and query performance, then validate its output.

---

## Learning outcomes

This project provides hands-on practice with:

- SQL Server databases, schemas, tables, views, and stored procedures.
- CSV ingestion using `BULK INSERT`.
- Bronze, Silver, and Gold data architecture.
- Data cleansing and standardisation with `TRIM`, `CASE`, `ISNULL`, `REPLACE`, and `SUBSTRING`.
- Deduplication with `ROW_NUMBER()`.
- Product versioning with `LEAD()` and effective-date boundaries.
- Date parsing and invalid source-value handling.
- CRM and ERP data integration using business identifiers.
- Quality checks for duplicates, NULLs, inconsistent values, and unmatched dimension records.
- Dimensional modelling, Star Schema, fact grain, measures, surrogate keys, and degenerate dimensions.
- Data lineage, reproducibility, and documenting engineering trade-offs.
- Exploratory analysis across dimensions, dates, measures, magnitude, and ranking.
- Time-series, cumulative, year-over-year, part-to-whole, and segmentation analysis.
- Customer reporting with a reusable SQL view and derived KPIs.

---

## Acknowledgements

This project follows the learning approach and dataset structure of Data With Baraa's **Data Warehouse from Scratch** tutorial:

- [SQL Data Warehouse from Scratch](https://youtu.be/9GVqKuTVANE)

The repository contains the SQL implementation and validation work developed while following and extending the learning project. The README distinguishes implemented features, observed validation results, and proposed future improvements.

---

## License and dataset note

This repository includes an [MIT License](LICENSE) for the project code.

The six source CSV files are included in the `datasets/` directory for project reproducibility. The MIT license applies to the repository code, not automatically to third-party source datasets. Confirm the original dataset's redistribution terms before sharing the repository publicly.
