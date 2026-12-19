# Advanced Data Analytics

## 1. Overview

Advanced Data Analytics builds on the Exploratory Data Analysis (EDA) stage by applying analytical SQL techniques to identify trends, understand business performance, measure contributions, segment entities, and produce reusable analytical reports.

**Objective:** Apply advanced SQL concepts to analyse historical sales performance and derive meaningful customer and product insights.

**Data sources:**
- `gold.fact_sales`
- `gold.dim_customers`
- `gold.dim_products`

The analysis covers six topics, progressing from time-based analysis to customer and product reporting.

## 2. Change-Over-Time Analysis

**Objective:** Analyse how business measures evolve across different time periods to identify trends and changes in business performance.

**Business questions:**
- How does revenue change year over year?
- Which months generate the highest sales?
- How do customer activity and sales quantity evolve over time?

**SQL concepts used:**
- `YEAR()`
- `MONTH()`
- `DATETRUNC()`
- `FORMAT()`
- `GROUP BY`
- Date-based aggregation

### 2.1 Annual sales

| Year | Total sales |
|---|---:|
| 2010 | 43,419 |
| 2011 | 7,075,088 |
| 2012 | 5,842,231 |
| 2013 | 16,344,878 |
| 2014 | 45,642 |

**Observations:**
- Sales decreased by approximately 17.4% between 2011 and 2012.
- Sales increased by approximately 179.8% between 2012 and 2013.
- 2013 recorded the highest annual revenue.
- 2010 and 2014 represent partial calendar years and should not be compared directly with complete years.

### 2.2 Monthly sales analysis

Monthly revenue, distinct customers, and quantity sold were calculated using:
- `YEAR()` and `MONTH()`
- `DATETRUNC(month, order_date)`
- `FORMAT(order_date, 'yyyy-MMM')`

`DATETRUNC()` provided a chronological monthly date value and was preferred for time-series grouping and sorting.

**Key observations:**
- Monthly sales increased substantially during 2013.
- December 2013 recorded the highest monthly revenue at 1,874,128.
- January 2014 recorded only 45,642 in revenue because the available data ends on January 28, 2014.

**Technical learning:** Grouping by month number alone combines the same month across different years. Combining year and month preserves the chronological context.

## 3. Cumulative Analysis

**Objective:** Calculate progressive totals over time to understand accumulated business performance.

**Business questions:**
- How much revenue has the business generated cumulatively?
- How does accumulated revenue progress over time?
- Is cumulative revenue increasing over the reporting period?

**SQL concepts used:**
- `SUM() OVER()`
- `ORDER BY` inside window functions
- `PARTITION BY`
- `ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`

### 3.1 Monthly running total

Monthly sales were first aggregated and then used to calculate a cumulative revenue total.

The running total was calculated using:

`SUM(total_sales) OVER (ORDER BY order_date)`

**Key observations:**
- The running total increased progressively across the available months.
- The final cumulative revenue was 29,351,258.
- This reconciled with the sales total for records having valid order dates.

### 3.2 Window function behaviour

The analysis also explored the difference between:

- `ORDER BY`: Determines the sequence of accumulation.
- `PARTITION BY`: Creates separate calculation groups and resets accumulation for each group.

Partitioning by the exact monthly date resulted in a separate calculation group for every month, so the result was simply the monthly sales amount.

Partitioning by calendar year would instead calculate a running total that resets at the beginning of each year.

## 4. Performance Analysis

**Objective:** Evaluate product performance by comparing current-period sales with historical benchmarks.

**Business questions:**
- Is a product performing above or below its average annual sales?
- Did product revenue increase or decrease compared with the previous year?
- Which products demonstrate improving or declining trends?

**SQL concepts used:**
- Common Table Expressions (CTEs)
- `AVG() OVER()`
- `LAG()`
- `PARTITION BY`
- `ORDER BY`
- `CASE WHEN`

### 4.1 Product performance methodology

Sales were first aggregated by product and year.

Two comparisons were then performed:

**Comparison 1: Current year versus average annual sales**

`Current Sales - Average Annual Sales`

Products were classified as:
- Above Avg
- Below Avg
- Avg

**Comparison 2: Year-over-Year performance**

`Current Sales - Previous Year's Sales`

Products were classified as:
- Increase
- Decrease
- No Change

### 4.2 Example findings

**Road-250 Black-52**

| Year | Current sales | Average sales | Previous-year sales |
|---|---:|---:|---:|
| 2011 | 4,364 | 244,808 | NULL |
| 2012 | 378,269 | 244,808 | 4,364 |
| 2013 | 351,792 | 244,808 | 378,269 |

The product was above its historical average in 2012 and 2013. However, its 2013 sales decreased compared with 2012.

This demonstrates that a product can remain above its historical average while experiencing a year-over-year decline.

**Mountain-200 Black-38**

| Year | Current sales | Previous-year sales |
|---|---:|---:|
| 2011 | 4,098 | NULL |
| 2012 | 342,921 | 4,098 |
| 2013 | 945,540 | 342,921 |

This product recorded substantial revenue growth across the available periods.

### 4.3 Analytical considerations

- `LAG()` retrieves the previous available row, not automatically the previous calendar year.
- Missing product-year combinations are not automatically filled with zero sales.
- The first available year has no previous-year value and should not be classified as No Change.
- The 2010 and 2014 periods are incomplete, affecting year-over-year comparisons.

## 5. Part-to-Whole Analysis

**Objective:** Understand how individual categories contribute to an overall business measure.

**Business questions:**
- What percentage of total revenue comes from each product category?
- Which categories contribute the largest share of revenue?
- How concentrated is the business's revenue?

**SQL concepts used:**
- CTEs
- `SUM()`
- `SUM() OVER()`
- `CAST()`
- `ROUND()`

### 5.1 Revenue contribution by category

| Category | Total sales | Revenue contribution |
|---|---:|---:|
| Bikes | 28,316,272 | 96.46% |
| Accessories | 700,262 | 2.39% |
| Clothing | 339,716 | 1.16% |
| **Total** | **29,356,250** | **100.01%** |

Percentages are independently rounded to two decimal places, so the displayed values total 100.01%.

### 5.2 Key observations

- Bikes contribute approximately 96.46% of total revenue.
- Accessories and Clothing together contribute approximately 3.55%.
- Revenue is highly concentrated in the Bikes category.
- Components does not appear in the recorded category revenue results despite having 134 catalogue products.

**Business implication:** The business appears highly dependent on Bikes for recorded revenue. Further analysis of category profitability and sales opportunities would be needed before recommending business actions.

## 6. Data Segmentation

**Objective:** Classify products and customers into meaningful groups using business-defined conditions.

**Business questions:**
- How are products distributed across different cost ranges?
- How many customers are high-value, regular, or new?
- What proportion of customers belongs to each segment?

**SQL concepts used:**
- `CASE WHEN`
- `BETWEEN`
- CTEs
- `GROUP BY`
- `COUNT()`
- `DATEDIFF()`

### 6.1 Product segmentation by cost

Products were classified using their catalogue cost.

| Cost range | Products |
|---|---:|
| Below 100 | 110 |
| 100-500 | 101 |
| 500-1000 | 45 |
| Above 1000 | 39 |
| **Total** | **295** |

**Observations:**
- Products below 100 form the largest segment.
- Approximately 71.53% of catalogue products have costs below 500.
- The above-1000 segment contains 39 products.

### 6.2 Customer segmentation by spending and lifespan

Business rules:

| Segment | Purchase-history duration | Total spending |
|---|---|---|
| VIP | At least 12 months | More than 5,000 |
| Regular | At least 12 months | 5,000 or less |
| New | Less than 12 months | Any spending |

Results:

| Customer segment | Customers |
|---|---:|
| New | 14,631 |
| Regular | 2,198 |
| VIP | 1,655 |
| **Total** | **18,484** |

**Observations:**
- New customers form the largest segment.
- VIP customers account for approximately 8.95% of the customer population.
- The segmentation uses the period between first and last recorded purchases, not customer registration date.

### 6.3 Segmentation considerations

`DATEDIFF(month, first_order, last_order)` counts month boundaries rather than exact completed months.

The original segmentation exercise also used `CASE WHEN` to assign categories. Business thresholds and date definitions must be clearly documented when using such classifications.

## 7. Reporting

**Objective:** Consolidate detailed sales and dimension information into reusable customer-level and product-level analytical reports.

**SQL concepts used:**
- Common Table Expressions
- Joins
- Aggregations
- Window and date functions
- `CASE WHEN`
- SQL views

Two analytical reports were developed as the final reporting deliverables.

### 7.1 Customer Report

**Intended view:** `gold.report_customers`

**Report grain:** One row per customer.

The report consolidates customer attributes and purchasing metrics.

| Report area | Metrics |
|---|---|
| Customer details | Customer name and age |
| Segmentation | Age group, VIP, Regular, New |
| Purchasing behaviour | Total orders, total sales, quantity |
| Product activity | Number of distinct products |
| Purchase history | First and last order, lifespan |
| Customer KPIs | Recency, average order value, average monthly spend |

The tutorial implementation was successfully created in SQL Server.

**Known limitations:**
- The original report filters out the 19 fact rows with missing order dates, worth 4,992 in revenue.
- Age and recency use `GETDATE()`, although the dataset is historical.
- Integer division can lose decimal precision in AOV and average monthly spend.
- Lifespan based on `DATEDIFF(month)` counts month boundaries rather than necessarily completed months.
- Report execution was unusually slow in the local SQL Server environment. Performance optimization and output validation remain outstanding.

### 7.2 Product Report

**Intended view:** `gold.report_products`

**Report grain:** One row per product.

The tutorial's product report design consolidates product attributes and sales performance metrics.

| Report area | Metrics |
|---|---|
| Product details | Product name, category, subcategory and cost |
| Segmentation | High-Performer, Mid-Range, Low-Performer |
| Sales performance | Total orders, sales and quantity |
| Customer activity | Distinct customers |
| Sales history | Lifespan and last sale date |
| Product KPIs | Recency, average selling price, average order revenue, average monthly revenue |

**Product performance thresholds:**

| Total revenue | Segment |
|---|---|
| Above 50,000 | High-Performer |
| 10,000 to 50,000 | Mid-Range |
| Below 10,000 | Low-Performer |

The Product Report SQL implementation was developed from the tutorial. Its final creation and execution status should be confirmed separately.

## 8. Key SQL Concepts Learned

| Concept | Application |
|---|---|
| `DATETRUNC()` | Monthly and period-based analysis |
| `YEAR()` and `MONTH()` | Time-based grouping |
| `SUM() OVER()` | Cumulative and overall totals |
| `AVG() OVER()` | Average performance comparisons |
| `LAG()` | Previous-period comparisons |
| `PARTITION BY` | Independent window calculations |
| `CASE WHEN` | Business classifications |
| `COUNT(DISTINCT)` | Unique orders, customers and products |
| CTEs | Breaking analytical logic into stages |
| `ROUND()` and `CAST()` | Numeric precision and percentage calculations |
| `CREATE VIEW` | Reusable analytical report definitions |

## 9. Conclusion

The Advanced Analytics stage extends the warehouse from structured data storage and exploration into business-focused analysis.

The project demonstrates how SQL can be used to analyse historical trends, calculate cumulative performance, compare products across periods, measure category contributions, classify customers and products, and develop reusable analytical report definitions.

The customer and product reports provide a foundation for downstream BI reporting and further Analytics Engineering improvements.

## 10. SQL Scripts

Advanced Analytics scripts are maintained under:

`scripts/advanced-analytics/`

| Topic | SQL script |
|---|---|
| Change-Over-Time Analysis | `07_change_over_time_analysis.sql` |
| Cumulative Analysis | `08_cumulative_analysis.sql` |
| Performance Analysis | `09_performance_analysis.sql` |
| Part-to-Whole Analysis | `10_part_to_whole_analysis.sql` |
| Data Segmentation | `11_data_segmentation.sql` |
| Customer Report | `12_report_customers.sql` |

The Product Report script will be added as a separate reporting SQL file.

*Note: Numerical findings reflect the current dataset and may change when source data or transformations are updated.*
