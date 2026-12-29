# RetailRocket Funnel, Retention Analysis & A/B Test Design

## Project Overview

An end to end product analytics case study on real e-commerce clickstream data from the RetailRocket dataset examining online shopper behavior, conversion drop off, weekly cohort retention, and first session drivers of returning visitors.

The project uses **SQL** for data cleaning, sessionization, and cohort building, **Python** for statistical testing, logistic regression, and **A/B test** sizing, and **Tableau** Public for dashboard visualization. 

The main objectice is to pinpoint where visitors leave without buying, identify early behaviors tied to returning within 7 days, and recommend one concrete, properly sized experiment to test next.

## Business Questions

**Main question:** *Where do visitors drop off most sharply, which early behaviors are linked to returning within 7 days, and what change should the product team test next?*

**Supporting questions:**
* What are the core visitor conversion rates from Product View to Add to Cart to Purchase?
* Does viewing more distinct products before adding to cart link to a higher Add to Cart rate?
* How does weekly visitor retention change over time?
* Which first session actions are most strongly linked to returning on Days 1 to 7?
* How large an A/B test is needed to validate the main product recommendation?


## Methodology

#### 1. EDA & Data Cleaning
Removed 460 exact duplicate rows and excluded 117 high volume outlier visitors (more than 100 product views per day or more than 5 product views per second), leaving 2,669,506 events across 1,407,463 visitors.

#### 2. Sessionization
Grouped each visitor's events into 1,756,910 sessions using a 30 minute inactivity gap (a gap longer than 30 minutes starts a new session).

#### 3. Visitor Conversion Funnel
Built a unique visitor closed funnel across the 139 day window so each stage counts only visitors who completed every prior stage anywhere in the window, regardless of order or session (View, then View and Add to Cart, then all three). Measured View to Add to Cart, Add to Cart to Purchase, and View to Purchase conversion rates.

#### 4. Pre Cart Browse Depth
Counted distinct products viewed strictly before a visitor's first Add to Cart (or across all views if they never added to cart), grouped into four tiers (1, 2, 3-5, and 6+ items), and estimated Add to Cart rates with 95% Wilson confidence intervals.

#### 5. Retention & Weekly Cohort Analysis
Tracked personal Days 1 to 7 return for visitors with a full 7 day follow up window (first seen on or before 2015-09-10) alongside periodic Monday to Sunday UTC weekly cohorts for Weeks 0 to 4, counting any logged event as returning. Calculated weighted retention as Total Active Visitors divided by Total Eligible Cohort Visitors, leaving out incomplete follow up weeks and partial boundary weeks from averages.

#### 6. First Session Behavior vs. 7 Day Return
Compared visitors who added to cart in Session 1 against those who did not using a two proportion z test, then fit a multivariable logistic regression across the 1,342,742 eligible visitors who viewed at least 1 product in Session 1 to separate the links for browse depth, Add to Cart, and Purchase when evaluated together.

#### 7. A/B Test Design
Used the baseline View to Add to Cart conversion rate and average daily viewing traffic to size a 50/50 experiment for a 10% relative lift (5% significance, 80% power).


## Key Insights

Metric definitions live in Methodology above; full breakdowns, tests, and model results are in [docs/analysis_details.md](docs/analysis_details.md).

- **Almost all funnel drop-off happens before adding to cart:** **97.56%** of product viewers never add a product to their cart, while **29.59%** of those who view and add to cart complete a purchase. From Product View to Purchase across the full 139 day window, only **0.72%** (about 7 in 1,000 viewers) reach all three stages.
- **Viewing a second product correlates with nearly double the Add-to-Cart rate:** When counting *different* products viewed before a first Add-to-Cart (or all viewed if never added), the rate rose from **1.78%** (1 product) to **3.41%** (2 products). This is an observed link rather than proven cause.
- **Most visitors and returners are 1-product viewers:** About **80%** of viewers looked at just 1 product (before carting or leaving), and visitors who viewed only 1 in their first session make up about **75%** of all Days 1 to 7 returners, making them the widest group to reach.
- **Retention drops sharply after arrival:** Only **5.84%** of visitors observed for 7 full days logged any repeat activity on Days 1 to 7. In complete Monday to Sunday weekly cohorts, retention fell from **3.27%** (Week 1) to **1.61%** (Week 2) and **0.97%** (Week 4).
- **Week 1 retention declined over time:** That **3.27%** average (across 18 full weekly groups) hides three distinct periods: higher rates in early May (May 4 to 11, **4.27% to 4.78%**), steady rates in late May through June (May 18 to June 29, **3.33% to 3.48%**), and lower rates from July 6 to August 31 (**2.62% to 3.19%**), where no group reached the overall average. Without prior history, traffic sources, or site logs, the cause stays unknown.
- **First session actions link to returning:** Visitors who added to cart in their first session returned on Days 1 to 7 at **13.99%** versus **5.66%** without a cart add. Because viewing, adding to cart, and buying overlap, a logistic regression isolates the link for each action by holding the other two equal (e.g., same number of products viewed and no purchase, comparing cart vs. no cart). Ranked strongest to weakest by their link to returning: **(1)** viewing 3 or more products (vs. 1), **(2)** adding to cart (roughly double the odds of returning), **(3)** viewing 2 products (vs. 1), and **(4)** buying (vs. not buying).                                                                                                                          
## Business Recommendations

- **Test a related products module on product pages:** Run a 14 full day A/B test (131,366 viewing visitors, 50/50 split) targeting a 10% relative lift in View to Add-to-Cart conversion, while tracking Add-to-Cart to Purchase conversion and page load speed as guardrails.
- **Audit product page barriers before the cart:** Review pricing, shipping details, stock notices, and Add-to-Cart usability to uncover friction behind the 97.56% drop-off before the cart.
- **Explore early re-engagement after the first session:** Focus retention tests on the first week after arrival, when weekly retention falls most sharply (3.27% in Week 1 to 1.61% in Week 2), using relevant product reminders where contact permission exists.
- **Investigate the July and August retention drop:** Pair future event logs with traffic source, device type, promotion, and site release records to identify why weekly groups from July 6 onward stayed below 3.27% in Week 1.

These recommendations are testable hypotheses based on observed patterns rather than proven causal relationships. 

## Dashboard

The four view Tableau Public dashboard brings together the core funnel, pre cart browse depth, weekly cohort retention heatmap, and the first session return comparisons.

[Interactive Dashboard on Tableau](https://public.tableau.com/views/RetailRocketProductAnalytics/RetailRocketDashboard?:language=en-US&publish=yes&:sid=&:redirect=auth&:display_count=n&:origin=viz_share_link)

![Dashboard Overview](docs/dashboard_overview.png)


## Key Metrics

| Metric | Value | Scope / Notes |
| :--- | ---: | :--- |
| Product View Visitors | 1,404,062 | Closed funnel (139 day window) |
| Add to Cart Visitors | 34,311 | Closed funnel (139 day window) |
| Purchase Visitors | 10,152 | Closed funnel (139 day window) |
| View to Add to Cart Conversion Rate | 2.44% | 97.56% drop off |
| Add to Cart to Purchase Conversion Rate | 29.59% | 70.41% drop off |
| View to Purchase Conversion Rate | 0.72% | End to end closed funnel |
| Days 1 to 7 Return Rate | 5.84% | 78,630 of 1,346,360 eligible visitors |
| Week 1 Cohort Retention | 3.27% | 18 full Monday to Sunday cohorts |
| Week 4 Cohort Retention | 0.97% | 15 full Monday to Sunday cohorts |

## Dataset

This project uses the [RetailRocket recommender system](https://www.kaggle.com/datasets/retailrocket/ecommerce-dataset) from Kaggle, covering historical e-commerce interactions from **2015-05-03** to **2015-09-18** UTC (2,756,101 raw events across 1,407,580 anonymous visitors).

The analysis focuses on `events.csv` and three event types:
* **Product View:** Viewing a product page.
* **Add to Cart:** Adding a product to the shopping cart.
* **Purchase:** Completing a transaction.

## Tools & Technologies

* **SQL (DuckDB):** Data cleaning (deduplication and outlier filtering), 30 minute sessionization, funnel construction, browse depth counting, retention and weekly cohort tables, first session feature joins.
* **Python (`pandas`, `numpy`, `statsmodels`, `matplotlib`, `seaborn`):** Wilson confidence intervals, two proportion z test, multivariable logistic regression with sensitivity checks, statistical and cohort visuals (error bar charts, retention heatmap, odds ratio forest plot), and A/B test sample size calculations.
* **Tableau Public:** Dashboard and executive summary visualization.


## Documentation

Full metric definitions, cleaning audits, statistical tables, confidence intervals, edge case checks, and database table lineage are documented in [docs/analysis_details.md](docs/analysis_details.md).


## Limitations

- **Narrow scope:** One storefront over 4.5 months; results may not generalize elsewhere.
- **No revenue or context data:** Lacks prices, traffic channels, devices, and site logs, leaving retention shifts unexplained.
- **Anonymous IDs:** Tracks hashed visitor IDs (not verified people) with no history before May 3.
- **Associations, not causation:** Observed links do not prove cause; an A/B test is needed to confirm lift.

## Repository Structure

```text
├── data/
│   ├── raw/                          # events.csv
│   └── retailrocket.duckdb           # Local DuckDB database
├── sql/                              # Standalone copies of final SQL queries
│   ├── 00_load.sql
│   └── 08_dashboard_exports.sql
├── notebooks/
│   ├── 01_eda_data_cleaning.ipynb
│   ├── 02_sessionization.ipynb
│   ├── 03_conversion_funnel.ipynb
│   ├── 04_browse_depth.ipynb
│   ├── 05_retention_cohorts.ipynb
│   ├── 06_first_session_retention.ipynb
│   └── 07_ab_test_design.ipynb
├── exports/                          # Summary CSVs exported for Tableau Public
├── docs/
│   ├── analysis_details.md           # Full technical write up and table lineage
│   └── dashboard_overview.png        
├── requirements.txt                  # Python dependencies
└── README.md