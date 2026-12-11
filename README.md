# SQL Data Warehouse & Analytics: Retail Sales (2.35M rows)

![BigQuery](https://img.shields.io/badge/Google_BigQuery-4285F4?style=flat&logo=googlebigquery&logoColor=white)
![SQL Server](https://img.shields.io/badge/SQL_Server-CC2927?style=flat&logo=microsoftsqlserver&logoColor=white)
![Architecture](https://img.shields.io/badge/Architecture-Medallion-orange)
![Model](https://img.shields.io/badge/Model-Star_Schema-8A2BE2)
![License](https://img.shields.io/badge/License-MIT-green)

An end-to-end data warehouse built in SQL. It takes raw CSV exports from two source systems (CRM and ERP), cleans them through a **Bronze → Silver → Gold** pipeline, models them into a **star schema**, and then runs 13 analysis scripts on top to answer questions about customers, products and sales trends.

The pipeline was written for SQL Server first and then ported to **Google BigQuery** (GoogleSQL). The BigQuery version is the one in this repo.

| | |
|---|---|
| **Sales lines** | 2,349,091 |
| **Orders** | 980,666 |
| **Customers** | 104,990 (86,908 with at least one order) |
| **Products** | 2,517 current products, 8 categories, 32 subcategories |
| **Countries** | 8 |
| **Date range** | 18 May 2016 – 31 Dec 2025 |
| **Revenue** | $2.30 billion |

> **About the data in this repo.** The full dataset is about 175 MB (`sales_details.csv` alone is 161 MB, over GitHub's 100 MB file limit), so the `datasets/` folder only holds a small sample to show the file format. All numbers in this README come from the full dataset. See [Dataset](#-dataset) for how to rebuild it.

---

## 📑 Contents

- [Architecture](#-architecture)
- [Dataset](#-dataset)
- [Data quality: what the Silver layer fixes](#-data-quality-what-the-silver-layer-fixes)
- [Gold layer: star schema](#-gold-layer-star-schema)
- [Analytics scripts](#-analytics-scripts)
- [Key insights](#-key-insights)
- [Repository structure](#-repository-structure)
- [How to run it](#-how-to-run-it)
- [Tech stack](#-tech-stack)

---

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph Sources
        CRM["CRM<br/>cust_info<br/>prd_info<br/>sales_details"]
        ERP["ERP<br/>CUST_AZ12<br/>LOC_A101<br/>PX_CAT_G1V2"]
    end
    subgraph Bronze["🥉 Bronze: raw"]
        B["6 tables<br/>loaded as-is"]
    end
    subgraph Silver["🥈 Silver: clean"]
        S["6 tables<br/>deduped, standardized,<br/>derived columns"]
    end
    subgraph Gold["🥇 Gold: business"]
        G["dim_customers<br/>dim_products<br/>fact_sales"]
    end
    CRM --> B
    ERP --> B
    B -->|"CALL bronze.load_bronze()"| S
    S -->|"CALL silver.load_silver()"| G
    G --> A["📊 Analytics<br/>13 SQL scripts<br/>+ 2 report views"]
```

| Layer | Object type | Load | What happens |
|---|---|---|---|
| **Bronze** | Tables | Full reload (`LOAD DATA OVERWRITE`) | Nothing. Data lands exactly as it is in the source files, so problems can be traced back. |
| **Silver** | Tables | Full reload (truncate + insert) | Cleaning: remove duplicates, trim text, decode codes, fix dates, recalculate bad sales values. No business logic. |
| **Gold** | Views | None (virtual) | Business model: join CRM + ERP, add surrogate keys, keep only current products, build the star schema. |

---

## 💾 Dataset

The data is a retail electronics business (computers, phones, TVs, cameras, appliances) generated with the [Contoso Data Generator V2](https://github.com/sql-bi/Contoso-Data-Generator-V2-Data) by SQLBI (MIT licence), `csv-1m` release. A Python converter reshapes Contoso's tables into the six CRM/ERP files the pipeline expects, and deliberately adds the kinds of data-quality problems a real export would have, so that every Silver rule has something to fix.

| Source | File | Rows | Contents |
|---|---|---:|---|
| CRM | `source_crm/cust_info.csv` | 106,023 | Customer name, marital status, gender, create date |
| CRM | `source_crm/prd_info.csv` | 4,078 | Products with version history, cost, product line |
| CRM | `source_crm/sales_details.csv` | 2,349,091 | Order lines: order/ship/due date, quantity, price, sales |
| ERP | `source_erp/CUST_AZ12.csv` | 104,990 | Birthdate and gender |
| ERP | `source_erp/LOC_A101.csv` | 104,990 | Customer country |
| ERP | `source_erp/PX_CAT_G1V2.csv` | 32 | Category, subcategory, maintenance flag |

All amounts are whole US dollars.

---

## 🧹 Data quality: what the Silver layer fixes

Counts are from the full dataset.

| Table | Problem in the raw data | Rows affected | Silver rule |
|---|---|---:|---|
| `crm_cust_info` | Customer appears more than once | 1,012 | Keep the latest record per `cst_id` (`ROW_NUMBER()`) |
| `crm_cust_info` | Missing `cst_id` | 21 | Dropped |
| `crm_cust_info` | Coded / padded values (`S`, `M`, `F`, spaces) | all | `TRIM` + decode to `Single`, `Married`, `Female`, `Male`, `n/a` |
| `crm_prd_info` | Several versions of the same product | 1,561 old versions | End date = next version's start date − 1 day; Gold keeps current versions only |
| `crm_prd_info` | Missing cost | 23 | Set to 0 |
| `crm_prd_info` | Combined key (`XX-YY-product`) | all | Split into `cat_id` and `prd_key` |
| `crm_sales_details` | Zero or malformed order dates | 4,700 | Set to `NULL` |
| `crm_sales_details` | Sales missing, negative, or ≠ quantity × price | 14,023 | Recalculated as quantity × \|price\| |
| `crm_sales_details` | Price missing or ≤ 0 | 9,320 | Derived as sales ÷ quantity |
| `erp_cust_az12` | `NAS` prefix on customer id | 52,622 | Prefix removed so it joins to CRM |
| `erp_cust_az12` | Birthdate in the future | 221 | Set to `NULL` |
| `erp_cust_az12` | Mixed gender values (`M`, `Male`, blank…) | all | Standardized to `Male`, `Female`, `n/a` |
| `erp_loc_a101` | Hyphen in customer id (`AW-000…`) | all | Hyphen removed |
| `erp_loc_a101` | Country as `DE`, `US`, `USA` or blank | 1,037 blank | Mapped to full names; blank → `n/a` |

After cleaning, **100% of sales lines join to a product and a customer** in the Gold layer (0 orphan keys). The checks are in [`test/`](test/).

---

## ⭐ Gold layer: star schema

```mermaid
erDiagram
    dim_customers ||--o{ fact_sales : "customer_key"
    dim_products  ||--o{ fact_sales : "product_key"

    dim_customers {
        int customer_key PK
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
    dim_products {
        int product_key PK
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
    fact_sales {
        string order_number
        int product_key FK
        int customer_key FK
        date order_date
        date shipping_date
        date due_date
        int sales_amount
        int quantity
        int price
    }
```

| View | Rows | Grain |
|---|---:|---|
| `gold.dim_customers` | 104,990 | One row per customer (CRM + ERP birthdate, gender, country) |
| `gold.dim_products` | 2,517 | One row per current product |
| `gold.fact_sales` | 2,349,091 | One row per order line |

Gender comes from CRM first and falls back to ERP when CRM has `n/a`.

---

## 📊 Analytics scripts

All in [`analytics scripts/`](analytics%20scripts/), written for BigQuery, and run against the Gold layer.

| # | Script | Question it answers |
|---|---|---|
| 01 | `database_exploration` | What tables and columns exist? |
| 02 | `dimensions_exploration` | Which countries, categories, subcategories? |
| 03 | `date_range_exploration` | First/last order, customer age range |
| 04 | `measures_exploration` | Total sales, orders, quantity, customers, average price |
| 05 | `magnitude_analysis` | Totals by country, gender, category |
| 06 | `ranking_analysis` | Top/bottom 5 products and top 10 customers |
| 07 | `change_over_time_analysis` | Sales by year and month |
| 08 | `cumulative_analysis` | Running total and moving average price |
| 09 | `performance_analysis` | Each product's yearly sales vs its average and vs last year |
| 10 | `data_segmentation` | Products by cost band; customers as VIP / Regular / New |
| 11 | `part_to_whole_analysis` | Each category's share of total sales |
| 12 | `report_customers` | View `gold.report_customers`: one row per customer with segment, age group, recency, AOV, monthly spend |
| 13 | `report_products` | View `gold.report_products`: one row per product with segment, recency, average order revenue, monthly revenue |

---

## 💡 Key insights

From the full 2.35M-row dataset. Revenue is `SUM(sales_amount)` after Silver cleaning.

### 1. Overall
- **$2.30B in revenue** from **980,666 orders**, **7.38M units** and **86,908 paying customers**.
- Average order value is **$2,344**. An order has 2.4 lines and 7.5 units on average.
- **18,082 customers (17.2%) are registered but have never ordered.** That's an easy target for a first-purchase campaign.

### 2. Sales over time

| Year | Revenue | YoY | Orders | Customers | Avg order value |
|---|---:|---:|---:|---:|---:|
| 2016* | $64.3M | – | 24,048 | 20,450 | $2,676 |
| 2017 | $119.1M | +85.0% | 40,977 | 31,315 | $2,905 |
| 2018 | $153.8M | +29.2% | 52,542 | 37,354 | $2,927 |
| 2019 | $265.4M | +72.6% | 96,701 | 53,357 | $2,745 |
| 2020 | $190.8M | −28.1% | 70,178 | 44,319 | $2,719 |
| 2021 | $171.1M | −10.3% | 71,856 | 44,366 | $2,381 |
| 2022 | $257.3M | +50.4% | 102,341 | 52,888 | $2,514 |
| **2023** | **$448.6M** | **+74.3%** | **196,092** | **65,552** | $2,287 |
| 2024 | $324.4M | −27.7% | 163,575 | 61,648 | $1,983 |
| 2025 | $299.4M | −7.7% | 161,694 | 60,098 | $1,851 |

<sub>*2016 starts on 18 May. 4,700 lines with invalid order dates are left out of this table.</sub>

- **2023 was the peak year** at $448.6M, about one-fifth of all revenue in the dataset.
- **Revenue fell 33% from 2023 to 2025, but orders fell only 18%.** Most of the decline is smaller baskets: average order value dropped from $2,927 (2018) to **$1,851 (2025)**, the lowest of any year.
- **2020 dropped 28%** after the 2019 high, and it took until 2022 to recover.
- **Seasonality:** February (11.1%) and December (10.8%) are the strongest months. **April is the weakest at 3.6%**, less than a third of February.

### 3. Products and categories

| Category | Revenue | Share | Units | Est. gross margin |
|---|---:|---:|---:|---:|
| Computers | $982.0M | **42.7%** | 1.72M | 69.5% |
| Cell phones | $379.4M | 16.5% | 1.60M | 62.8% |
| Home Appliances | $305.1M | 13.3% | 0.62M | 51.1% |
| TV and Video | $226.2M | 9.8% | 0.49M | 54.4% |
| Cameras and camcorders | $200.9M | 8.7% | 0.48M | 64.9% |
| Music, Movies and Audio Books | $126.0M | 5.5% | 1.21M | 61.1% |
| Audio | $60.5M | 2.6% | 0.54M | 49.1% |
| Games and Toys | $18.9M | 0.8% | 0.75M | 48.1% |

<sub>Margin = (sales − quantity × current product cost) ÷ sales.</sub>

- **Computers alone are 42.7% of revenue**, and the top 3 categories make up **72.5%**. The business depends heavily on one category.
- **Desktops are the biggest subcategory at $425.4M (18.5%)**, followed by Projectors & Screens ($215.3M) and Smart phones & PDAs ($188.5M).
- **Volume is not value:** Games and Toys sell 10% of all units but bring in under 1% of revenue. Music, Movies and Audio Books sell 16% of units for 5.5% of revenue.
- **Computers carry the best margin (69.5%)** and Games and Toys the worst (48.1%), so the mix toward computers also helps profit. Overall estimated margin is **62.9%**.
- **Top sellers:** the *Adventure Works Desktop PC2.33 XD233* in four colours holds the **top 4 product spots**, $76.9M combined.
- **Weakest products:** *SV USB Data Cable E600* variants, about $1,300 each over ten years. Fans, Boxed Games and Cell-phone Accessories are the smallest subcategories (each under $7.2M).
- **Category trend, 2025 vs 2023:** TV and Video **−54.5%** and Computers **−40.9%** drove the decline. **Audio (+16.1%)** and Cameras (+5.5%) were the only categories that grew.
- Product cost bands: 1,395 products under $100, 983 at $100–500, 125 at $500–1,000, and only 14 above $1,000.

### 4. Customers and geography

| Country | Revenue | Share | Buying customers | Revenue per customer |
|---|---:|---:|---:|---:|
| United States | $1,166.0M | **50.7%** | 37,579 | $31,029 |
| Germany | $252.5M | 11.0% | 8,266 | $30,548 |
| Canada | $244.1M | 10.6% | 8,393 | $29,082 |
| United Kingdom | $240.4M | 10.5% | 11,908 | $20,192 |
| Australia | $138.4M | 6.0% | 8,064 | $17,161 |
| Netherlands | $99.8M | 4.3% | 4,022 | $24,803 |
| France | $69.1M | 3.0% | 3,872 | $17,834 |
| Italy | $66.6M | 2.9% | 3,973 | $16,768 |
| *Unknown* | $22.0M | 1.0% | 831 | – |

- **The US is half the business.**
- **The UK has 44% more buying customers than Germany but spends less in total.** A UK customer is worth about $20K against $31K in the US and Germany, so the UK looks like the best place to grow basket size.
- **Customers skew older:** buyers aged **50+ are 62% of customers and 62% of revenue**. There are no customers under 20. *(Age as of Dec 2026.)*
- Revenue is spread fairly evenly: the **top 10% of customers bring in 25.4%** of revenue. No small group of whales.
- Customer base: 52,828 male, 51,704 female; 56,577 married, 46,257 single.

### 5. Segmentation: the thresholds need recalibrating

The segment rules in scripts 10, 12 and 13 come from the original small bike-shop dataset. On this data they barely separate anyone:

| Customer segment (rule) | Customers | Share | Revenue share |
|---|---:|---:|---:|
| VIP (≥ 12 months history, > $5,000 spent) | 73,590 | 84.7% | 98.2% |
| New (< 12 months history) | 7,867 | 9.1% | 1.2% |
| Regular (≥ 12 months, ≤ $5,000) | 5,447 | 6.3% | 0.7% |

- **85% of customers are "VIP"**, and 2,189 of 2,517 products (87%) are "High-Performers" (> $50K sales). A segment that holds almost everyone isn't useful.
- **Recommendation:** base the cut-offs on percentiles of this dataset instead of fixed amounts, for example VIP = top 10% by spend (which is 25.4% of revenue).

---

## 📂 Repository structure

```
sql-data-warehouse-project/
│
├── datasets/                         # Sample of the source files (full data is too large for GitHub)
│   ├── crm_data/
│   │   └── prd_info.csv              # CRM product file (sample)
│   └── erp/
│       └── PX_CAT_G1V2.csv           # ERP category file (sample)
│
├── dwh scripts/                      # Warehouse build: BigQuery (GoogleSQL)
│   ├── 00_init_datasets.sql          # Creates bronze, silver, gold datasets
│   ├── 01_ddl_bronze.sql             # Bronze tables
│   ├── 02_proc_load_bronze.sql       # bronze.load_bronze(): CSVs from Cloud Storage → Bronze
│   ├── 03_ddl_silver.sql             # Silver tables
│   ├── 04_proc_load_silver.sql       # silver.load_silver(): cleaning rules, Bronze → Silver
│   └── 05_ddl_gold.sql               # Gold views: dim_customers, dim_products, fact_sales
│
├── analytics scripts/                # Analysis on the Gold layer: BigQuery
│   ├── 00_init_database.sql          # Only for the standalone route (load Gold CSVs directly)
│   ├── 01_database_exploration.sql
│   ├── 02_dimensions_exploration.sql
│   ├── 03_date_range_exploration.sql
│   ├── 04_measures_exploration.sql
│   ├── 05_magnitude_analysis.sql
│   ├── 06_ranking_analysis.sql
│   ├── 07_change_over_time_analysis.sql
│   ├── 08_cumulative_analysis.sql
│   ├── 09_performance_analysis.sql
│   ├── 10_data_segmentation.sql
│   ├── 11_part_to_whole_analysis.sql
│   ├── 12_report_customers.sql       # Creates view gold.report_customers
│   └── 13_report_products.sql        # Creates view gold.report_products
│
├── scripts/
│   └── init_database.sql             # Original SQL Server version: creates DB + schemas
│
├── test/
│   ├── quality_checks_silver.sql     # Duplicates, NULLs, spaces, invalid dates, sales = qty × price
│   └── quality_checks_gold.sql       # Surrogate-key uniqueness, fact → dimension integrity
│
├── docs/                             # Documentation
├── LICENSE
└── README.md
```

---

## 🚀 How to run it

### Option A: BigQuery (recommended, free sandbox)

1. **Get the data.** Download `csv-1m.7z` from the [Contoso V2 release](https://github.com/sql-bi/Contoso-Data-Generator-V2-Data/releases/tag/ready-to-use-data) and convert it into the six CRM/ERP files, or use the sample files in `datasets/` for a quick test.
2. **Upload the CSVs to Cloud Storage** in the same location as your datasets (`US`):
   ```bash
   gcloud storage buckets create gs://YOUR_BUCKET --location=US
   ```
   ```bash
   gcloud storage cp -r datasets/source_crm datasets/source_erp gs://YOUR_BUCKET/datasets/
   ```
3. **Put your bucket name in the load script.** Replace `gs://YOUR_BUCKET` in `dwh scripts/02_proc_load_bronze.sql`.
4. **Build the warehouse.** Run `dwh scripts/00` → `05` in order in the BigQuery console, then:
   ```sql
   CALL bronze.load_bronze();
   CALL silver.load_silver();
   ```
5. **Check quality.** Run the queries in `test/`. Each should return no rows.
6. **Analyse.** Run `analytics scripts/01` → `13` (skip `00`, the Gold views already exist).

BigQuery's free tier (1 TB of queries a month) covers the full 2.35M-row dataset easily.

### Option B: SQL Server

`scripts/init_database.sql` creates the `DataWarehouse` database with `bronze`, `silver` and `gold` schemas. The T-SQL logic is the same as the BigQuery scripts; load with `BULK INSERT` and run the procedures with `EXEC bronze.load_bronze` / `EXEC silver.load_silver`.

---

## 🧰 Tech stack

| Area | Tool |
|---|---|
| Warehouse | Google BigQuery (GoogleSQL); originally Microsoft SQL Server (T-SQL) |
| Storage | Google Cloud Storage (source CSVs) |
| ETL | Stored procedures (`LOAD DATA`, `CREATE OR REPLACE`, window functions) |
| Data prep | Python 3 (Contoso → CRM/ERP converter) |
| Modelling | Star schema, surrogate keys, SCD-style product versioning |
| Data source | Contoso Data Generator V2 by SQLBI (MIT) |

---

## 🛡️ License

[MIT](LICENSE).

## 🙏 Acknowledgements

- Project structure and original SQL Server scripts based on the [Data With Baraa](https://www.youtube.com/@datawithbaraa) SQL Data Warehouse course.
- Dataset: [Contoso Data Generator V2](https://github.com/sql-bi/Contoso-Data-Generator-V2-Data) by SQLBI.
