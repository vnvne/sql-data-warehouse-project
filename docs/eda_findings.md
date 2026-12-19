# Exploratory Data Analysis (EDA)

## 1. Overview

Exploratory Data Analysis was performed on the SQL Server Data Warehouse to understand its structure, dimensions, measures, data distribution, and business performance.

**Objective:** Explore the Gold layer, identify meaningful patterns, investigate data characteristics, and answer business questions using SQL Server.

**Data sources:**
- `gold.dim_customers`
- `gold.dim_products`
- `gold.fact_sales`

The analysis follows six stages, progressing from database exploration to ranking analysis.

## 2. Database Exploration

**Objective:** Understand the database structure, available schemas, tables, views, and column metadata.

**SQL concepts:**
- `INFORMATION_SCHEMA.TABLES`
- `INFORMATION_SCHEMA.COLUMNS`

**Exploration performed:**
- Inspected database objects across Bronze, Silver, and Gold schemas.
- Identified available tables and views.
- Examined Gold customer dimension columns and data types.

**Key Gold analytical objects:**

| Object | Purpose |
|---|---|
| `gold.dim_customers` | Customer attributes and demographics |
| `gold.dim_products` | Product attributes and hierarchy |
| `gold.fact_sales` | Sales transactions and measures |

## 3. Dimensions Exploration

**Objective:** Identify unique dimension values and understand the available customer and product segmentation attributes.

**SQL concepts:** `DISTINCT`, `ORDER BY`.

### 3.1 Customer distribution by country

| Country | Customers |
|---|---:|
| United States | 7,482 |
| Australia | 3,591 |
| United Kingdom | 1,913 |
| France | 1,810 |
| Germany | 1,780 |
| Canada | 1,571 |
| n/a | 337 |
| **Total** | **18,484** |

The United States has the largest customer population, followed by Australia.

### 3.2 Customer distribution by gender

| Gender | Customers |
|---|---:|
| Male | 9,341 |
| Female | 9,128 |
| n/a | 15 |
| **Total** | **18,484** |

The customer distribution is relatively balanced between male and female records.

### 3.3 Product hierarchy

The product dimension was explored using:
- Category
- Subcategory
- Product name

The exploration identified:
- 4 product categories
- 37 category/subcategory combinations
- 295 category/subcategory/product combinations

This hierarchy supports analysis at different levels of product detail.

## 4. Date Exploration

**Objective:** Understand the historical sales period and customer birthdate distribution.

**SQL concepts:** `MIN()`, `MAX()`, `DATEDIFF()`, `YEAR()`, `GETDATE()`.

### 4.1 Sales date range

| Metric | Result |
|---|---|
| First valid order date | 2010-12-29 |
| Last valid order date | 2014-01-28 |
| Calendar-year boundaries crossed | 4 |

The dataset covers approximately three years and one month of elapsed time.

`DATEDIFF(year, ...)` counts calendar-year boundaries, not complete elapsed years.

### 4.2 Customer birthdate range

| Metric | Result |
|---|---|
| Earliest birthdate | 1916-02-10 |
| Latest birthdate | 1986-06-25 |

Age calculation was explored using date functions. The analysis highlighted the importance of accounting for whether a customer's birthday has occurred in the reference year.

## 5. Measures Exploration

**Objective:** Calculate high-level business metrics and understand the measures available for analysis.

**SQL concepts:** `SUM()`, `AVG()`, `COUNT()`, `COUNT(DISTINCT)`.

### 5.1 Key business metrics

| Metric | Result |
|---|---:|
| Total sales | 29,356,250 |
| Total quantity sold | 60,423 |
| Average line-level price | 486 |
| Distinct orders | 27,659 |
| Catalogue products | 295 |
| Customers | 18,484 |
| Distinct products sold | 130 |
| Sales fact rows | 60,398 |

**Important grain consideration:**

The fact table represents one product sales line within an order. Therefore:

- `COUNT(*)` counts sales lines.
- `COUNT(DISTINCT order_number)` counts unique orders.
- `COUNT(DISTINCT product_key)` counts unique products.

The arithmetic average of line-level prices is not the same as a quantity-weighted average selling price.

## 6. Magnitude Analysis

**Objective:** Understand how business measures are distributed across dimensions.

**SQL concepts:** `GROUP BY`, `SUM()`, `COUNT()`, `AVG()`, joins, `ORDER BY`.

### 6.1 Revenue by product category

| Category | Revenue |
|---|---:|
| Bikes | 28,316,272 |
| Accessories | 700,262 |
| Clothing | 339,716 |
| **Total** | **29,356,250** |

Bikes generated approximately 96.46% of total recorded revenue.

No Components category appeared in the revenue results, despite Components having the largest catalogue population. This indicates that no Components products were represented in the analysed sales fact records.

### 6.2 Quantity sold by country

| Country | Quantity sold |
|---|---:|
| United States | 20,481 |
| Australia | 13,346 |
| Canada | 7,630 |
| United Kingdom | 6,910 |
| Germany | 5,626 |
| France | 5,559 |
| n/a | 871 |
| **Total** | **60,423** |

The United States recorded the highest quantity sold, followed by Australia.

Canada recorded more units sold than the United Kingdom despite having fewer customers.

### 6.3 Product distribution by category

| Category | Catalogue products |
|---|---:|
| Components | 134 |
| Bikes | 97 |
| Clothing | 35 |
| Accessories | 29 |
| **Total** | **295** |

Components represents the largest share of the catalogue, but does not appear in the recorded category revenue results.

### 6.4 Average product cost by category

| Category | Average product cost |
|---|---:|
| Bikes | 949 |
| Components | 252 |
| Clothing | 24 |
| Accessories | 13 |

These figures represent average catalogue product cost, not average selling price or profitability.

## 7. Ranking Analysis

**Objective:** Identify the highest and lowest performers using business measures.

**SQL concepts:**
- `TOP`
- `ORDER BY`
- `ROW_NUMBER()`
- `RANK()`
- `DENSE_RANK()`
- `COUNT(DISTINCT)`

### 7.1 Top five products by revenue

| Product | Revenue |
|---|---:|
| Mountain-200 Black-46 | 1,373,454 |
| Mountain-200 Black-42 | 1,363,128 |
| Mountain-200 Silver-38 | 1,339,394 |
| Mountain-200 Silver-46 | 1,301,029 |
| Mountain-200 Black-38 | 1,294,854 |

### 7.2 Bottom five products by revenue

| Product | Revenue |
|---|---:|
| Racing Socks - L | 2,430 |
| Racing Socks - M | 2,682 |
| Patch Kit/8 Patches | 6,382 |
| Bike Wash - Dissolver | 7,272 |
| Touring Tire Tube | 7,440 |

### 7.3 Top ten customers by revenue

| Customer | Revenue |
|---|---:|
| Kaitlyn Henderson | 13,294 |
| Nichole Nara | 13,294 |
| Margaret He | 13,268 |
| Randall Dominguez | 13,265 |
| Adriana Gonzalez | 13,242 |
| Rosa Hu | 13,215 |
| Brandi Gill | 13,195 |
| Brad She | 13,172 |
| Francisco Sara | 13,164 |
| Maurice Shan | 12,914 |

The first two customers have identical revenue, illustrating why ranking functions that handle tied values differently are important.

## 8. Data Quality Observations and Limitations

### 8.1 Missing order dates

The Gold fact table contains 19 records with NULL order dates.

| Metric | Result |
|---|---:|
| Total fact rows | 60,398 |
| Rows without order dates | 19 |
| Revenue associated with missing dates | 4,992 |
| Total fact sales | 29,356,250 |

Time-series queries using `WHERE order_date IS NOT NULL` exclude these records.

The resulting time-series revenue is 29,351,258.

The difference reconciles:

`29,351,258 + 4,992 = 29,356,250`

The undated records cannot be allocated to a particular year or month, but their sales remain part of overall business revenue.

### 8.2 Other analytical considerations

- 2010 and 2014 are partial years. They should not be compared directly with complete calendar years.
- Catalogue products and products sold are different measures.
- Revenue does not represent profit or profitability.
- Monthly distinct customer counts are period-specific and cannot be added to obtain unique customers across the entire dataset.
- Age calculations depend on the selected reference date.
- Ranking by revenue alone does not measure product profitability.

## 9. Conclusion

The EDA established a foundation for understanding the warehouse and its business data.

The analysis identified customer distribution patterns, the product catalogue hierarchy, sales performance by category and country, and the highest and lowest revenue-generating products and customers.

It also identified the effect of missing order dates on time-series reporting and reinforced the importance of understanding fact-table grain when calculating business metrics.

These findings provide the foundation for the subsequent Advanced Analytics stage.

## 10. SQL Scripts

The EDA SQL scripts are maintained under:

`scripts/eda/`

| Stage | SQL script |
|---|---|
| Database Exploration | `01_database_exploration.sql` |
| Dimensions Exploration | `02_dimensions_exploration.sql` |
| Date Exploration | `03_date_range_exploration.sql` |
| Measures Exploration | `04_measures_exploration.sql` |
| Magnitude Analysis | `05_magnitude_analysis.sql` |
| Ranking Analysis | `06_ranking_analysis.sql` |

*Note: Numerical results are snapshots from the current project dataset. They may change if the underlying source data or transformations are updated.*
