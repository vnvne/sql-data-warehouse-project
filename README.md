## SQL analytics and reporting

After building and validating the Gold layer, the project extends into SQL-based exploratory and advanced analytics. These scripts use the warehouse's analytical model to investigate business performance, identify patterns, and derive customer and product insights.

### Exploratory Data Analysis (EDA)

The EDA scripts cover six areas:

| Script | Analysis |
|---|---|
| 01 | Database exploration |
| 02 | Dimension exploration |
| 03 | Date range exploration |
| 04 | Measures exploration |
| 05 | Magnitude analysis |
| 06 | Ranking analysis |

The analysis examines customer distribution, product categories, date coverage, key business measures, revenue distribution, and top and bottom performers.

**Scripts:** [`scripts/eda/`](scripts/eda/)

**Findings:** [`docs/eda_findings.md`](docs/eda_findings.md)

### Advanced Analytics

The advanced analytics scripts extend the initial exploration through six analytical techniques:

| Script | Analysis |
|---|---|
| 07 | Change-over-time analysis |
| 08 | Cumulative analysis |
| 09 | Performance analysis |
| 10 | Part-to-whole analysis |
| 11 | Data segmentation |
| 12 | Customer reporting |

These analyses cover revenue trends, running totals, product performance comparisons, category contribution, customer segmentation, and customer-level reporting.

**Scripts:** [`scripts/advanced-analytics/`](scripts/advanced-analytics/)

**Findings:** [`docs/advanced_analytics.md`](docs/advanced_analytics.md)

The analytical results are based on the current development dataset. They should be treated as observations from this dataset, not as general business conclusions or guarantees for future loads.

### BI reporting roadmap

Power BI dashboard development remains a planned extension. The current repository contains SQL-based analytical work and documentation, but does not yet include a published Power BI report.
