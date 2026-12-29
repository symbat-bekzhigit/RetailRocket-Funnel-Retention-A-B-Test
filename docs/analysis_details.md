# RetailRocket Funnel, Retention & A/B Test Design: Technical Details

Detailed schema notes, metric definitions, step by step methodology, statistical outputs, and database table lineage for the RetailRocket case study. For the high level summary, key insights, dashboard link, and setup instructions, see [README.md](../README.md).

## Dataset & Source

**Source:** [RetailRocket recommender system](https://www.kaggle.com/datasets/retailrocket/ecommerce-dataset) dataset on Kaggle.

### Dataset Notes

The dataset contains 3 files: `events.csv`,  `item_properties.csv`,  and `category_tree.csv`. The main file we use for our analysis: `events.csv`.

**events.csv:**
    
| Field |	Meaning |
| --- | --- |
| timestamp |	Time when the event occurred, in milliseconds |
| visitorid | 	Unique identifier of the visitor |
| event |	View, addtocart, or transaction |
| itemid	| Unique identifier of the item |
| transactionid | Unique identifier of the transaction; available only for transaction event |

* **Coverage:** 2,756,101 raw events across 1,407,580 unique anonymous visitor IDs from 2015-05-03 to 2015-09-18 UTC (partial first and last days; 2015-09-17 is the last full UTC day because 2015-09-18 stops at 02:59 UTC).
* **Types of events**:
    * **view** — Product views
    * **addtocart** — Products added to the shopping cart
    * **transaction** — Completed purchase events


## Metric Definitions

* **Session (`sessions`):** A run of events from one `visitorid` where a gap longer than 30 minutes starts a new session. Because the raw log has no session ID, sessions are defined by this rule rather than directly recorded; a different gap cutoff would shift session counts.
* **Strict visitor funnel (`funnel_summary`):** Unique visitors reaching each stage across the full date window, where each stage counts only visitors who also completed all prior stages (`view`, then `view` and `addtocart`, then all three). It checks whether a visitor hit each flag anywhere in the window rather than strict step order or same session timing.
* **Pre cart browse depth (`visitor_depth`):** Number of distinct `itemid` values viewed strictly before a visitor's first `addtocart` (`event_ts < first_cart_ts`), or across all logged views if they never added to cart. Repeat views of the same item count once, and visitors without a view strictly earlier than their first cart are excluded to prevent post cart browsing from leaking in.
* **7 day return (`returned_7d`):** Equal to 1 if a visitor logged any event (`view`, `addtocart`, or `transaction`) on UTC calendar Days 1 to 7 after their `first_seen_date` (excluding Day 0). Calculated only for visitors first logged on or before **2015-09-10** (`eligible_7d = 1`) so everyone has 7 full follow up days before **2015-09-17**; later arrivals stay `NULL`. Because there are no user accounts, returning means the same hashed `visitorid` appeared again, and `first_seen_date` means first logged appearance in the file rather than confirmed first ever visit.
* **Weekly cohort retention (`weekly_cohorts`):** Share of a Monday to Sunday UTC entry cohort (`cohort_week`) logging any event during each subsequent calendar week (`week_num` 0 to 4). This is periodic retention (visitors can return in multiple weeks, not cumulative). Only completed follow up weeks are included, and partial boundary weeks (`2015-04-27` and `2015-09-14`) are flagged with `is_partial_cohort_week = 1` and omitted from averages.
* **First session link (`first_session_retention`):** Each visitor's first session (`session_num = 1`) paired with `returned_7d` for visitors with a full 7 day window. Logistic regression runs across browsing visitors (at least 1 logged `view` in Session 1) and compares `had_cart_s1`, `had_tx_s1`, and `s1_depth_bucket` together using odds ratios.
* **A/B test sizing (`07_ab_test_design.ipynb`):** Sample size for a two sided test comparing control and treatment at a **5%** false positive risk, **80%** power, and a **50/50** split, targeting a **10%** relative lift in `view` to `addtocart` conversion.


### 1. Data Cleaning & Preparation

* **Deduplication:** Removed 460 exact duplicates (identical `event_ts`, `visitorid`, `event`, `itemid`, and `transactionid`), reducing the dataset from 2,756,101 raw rows to 2,755,641 clean rows (`events_clean`). The raw `events` table remains untouched for auditability.
* **Missing Values:** No missing values in the four required event fields: `event_ts`, `visitorid`, `event`, and `itemid`. Missing transaction IDs remain `NULL`.
* **Event Categories:** Confirmed only three valid values exist (no typos or whitespace issues). `view`: 2,664,218 (down from 2,664,312; −94 duplicates), `addtocart`: 68,966 (down from 69,332; −366 duplicates), `transaction`: 22,457 (0 duplicates).
* **Date Coverage:** Spans 2015-05-03 to 2015-09-18 UTC (139 consecutive active days with zero missing days; partial first and last days).
* **High Volume Outliers:** Excluded 117 outlier visitors (0.008% of 1,407,580 visitors) who generated >100 `view` events/day or >5 `view` events/second, removing 86,135 events (3.126% of deduplicated rows). The rule targets `view` events only so legitimate multi item checkouts logging simultaneous `transaction` rows are preserved.
* **Final Analysis Table (`events_analysis`):** Contains 2,669,506 events across 1,407,463 visitors for all downstream analysis. Both `events_clean` (2,755,641 rows) and `flagged_visitors` remain intact for future sensitivity checks.
                                                                                                                                                                                                           
### 2. Sessionization                                                                                              
Constructed 1,756,910 sessions from `events_analysis` using a standard **30-minute inactivity timeout**. Verified zero event loss (2,669,506 events across 1,407,463 visitors; median 1.0 session/visitor, 90th percentile 2.0; median duration 0.0 min, 99th percentile 29.0 min) and hand-checked on sample visitor.
    

### 3. Visitor Level Conversion Funnel

To avoid skew from heavy browsers clicking repeatedly, conversion is measured at the **unique visitor level** across the full 139 day window (2015-05-03 to 2015-09-18 UTC) using a **strict (closed) funnel**. Each stage counts only visitors who also completed every prior stage.

| Stage | Visitors | Visitors Lost | Step Conversion | Step Drop Off | Cumulative (from View) |
| :--- | ---: | ---: | ---: | ---: | ---: |
| **1. View** | 1,404,062 | N/A | N/A | N/A | 100.00% |
| **2. Add to Cart** | 34,311 | 1,369,751 | 2.44% | 97.56% | 2.44% |
| **3. Transaction** | 10,152 | 24,159 | 29.59% | 70.41% | 0.72% |

* **Key Takeaway:** Moving visitors from `view` to `addtocart` is the primary bottleneck: **97.56%** of viewing visitors drop off before adding to cart, representing **98.27%** of all visitors lost between `view` and `transaction` (1,369,751 / 1,393,910). By contrast, visitors who do cart convert to purchase at **29.59%**.
* **Edge Case Audit:** **4,463** visitors (0.317%) skipped a prior logged stage, including **3,321** who added to cart without a logged view and **1,142** who bought without a logged cart (consistent with pre window activity, listing page quick add, or direct checkout). A strict funnel ensures every step's numerator is a true subset of the previous denominator; unordered visitor totals (**2.67%** carted, **0.83%** bought across all 1,407,463 visitors) tell the same story.
* **Methodological Note:** `visitor_summary` checks stage presence anywhere inside the 139 day window rather than chronological event order. Step 4 enforces strict timestamp ordering (`event_ts < first_cart_ts`) when measuring browse depth before first cart.

Tables: `visitor_summary`, `funnel_summary`.


### 4. Browse Depth vs. Add to Cart Rate

To diagnose Step 3's `view` to `addtocart` bottleneck across the 139 day window (2015-05-03 to 2015-09-18 UTC), pre cart browse depth counts **distinct items viewed strictly before each visitor's first `addtocart`** (`event_ts < first_cart_ts`), or across all logged views if they never carted, with **95% Wilson score confidence intervals** for each bucket.

| Depth Bucket (Distinct Items) | Visitors | % of Visitors | Carted | Add to Cart Rate | 95% Wilson CI | CI Width |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| **1** | 1,123,254 | 80.12% | 19,946 | 1.78% | 1.75% to 1.80% | 0.05 pp |
| **2** | 168,881 | 12.05% | 5,752 | 3.41% | 3.32% to 3.49% | 0.17 pp |
| **3-5** | 87,025 | 6.21% | 4,469 | 5.14% | 4.99% to 5.28% | 0.29 pp |
| **6+** | 22,775 | 1.62% | 2,017 | 8.86% | 8.49% to 9.23% | 0.74 pp |
| **All Eligible Viewers** | **1,401,935** | **100.00%** | **32,184** | **2.30%** | N/A | N/A |

* **Key Takeaway (Zero CI Overlap):** Observed add to cart rate climbs monotonically across every tier with at least a 1.50 pp gap between adjacent 95% Wilson intervals, nearly doubling from 1 to 2 items (1.78% to 3.41%, ~1.9×), reaching 5.14% at 3-5 (~2.9×), and 8.86% at 6+ (~5.0×). Only single item viewers sit below the 2.30% pooled baseline (32,184 / 1,401,935).
* **Rate vs. Volume:** Multi item viewers (2+ items) make up 19.88% of eligible traffic (278,681) yet generate 38.03% of cart adders (12,238; 4.39% pooled rate, ~2.5× single item viewers). Meanwhile, 6+ browsers convert ~5× higher but represent only 1.62% of traffic (6.27% of cart adders). Single item browsers still hold 80.12% of traffic and 61.97% of cart adders (19,946 / 32,184), making post view product discovery (1 to 2 items) the widest reach hypothesis for experimentation.
* **Leakage & Count Check:** Enforcing `event_ts < first_cart_ts` prevents post cart browsing from inflating higher depth buckets and excluded 2,127 out of order or same millisecond cart adders (0.15% of Step 3's 1,404,062 viewers; 6.20% of Step 3's 34,311 cart adders), leaving all 1,369,751 non carting viewers identical to Step 3 and shifting the pooled baseline from 2.44% to 2.30%.
* **Methodological Note & Caveats:** Depth uses `COUNT(DISTINCT itemid)` rather than raw clicks and is bucketed because of extreme right skew (min 1, median 1.0, p75 1.0, p90 2.0, p99 7.0, max 580). Higher conversion at higher depth shows **correlation, not causation**: pre existing purchase intent drives both browsing and carting, so nudging single item viewers toward a second item is framed as a testable experiment idea (not an assumed lift to 3.41%). Visitors arriving near the 2015-09-18 cutoff also face minor right censoring.

Tables: `visitor_depth`, `depth_summary`.


### 5. Visitor Retention & Weekly Cohorts
Retention is measured per unique visitor (`visitorid`) across two views: a personal **Days 1 to 7 return flag** (`returned_7d`, used in Step 6) and **calendar week cohorts** (Weeks 0 to 4, Monday to Sunday UTC). Any logged event counts as returning.

| Week | Full Cohorts | Eligible Visitors | Active Visitors | Retention Rate |
| :--- | ---: | ---: | ---: | ---: |
| Week 0 | 19 | 1,366,662 | 1,366,662 | 100.00% |
| Week 1 | 18 | 1,295,461 | 42,397 | 3.27% |
| Week 2 | 17 | 1,233,134 | 19,882 | 1.61% |
| Week 3 | 16 | 1,167,804 | 13,763 | 1.18% |
| Week 4 | 15 | 1,102,542 | 10,644 | 0.97% |

* **Key takeaway:** Only **5.84%** of eligible visitors return on Days 1 to 7 (**94.16%** do not). Calendar Week 1 (**3.27%**) runs lower because repeat visits in the same calendar week stay inside Week 0, and the steepest drop happens between Week 1 and Week 2 before flattening to **0.97%** by Week 4.
* **Shift over time (cause unconfirmed):** The **3.27%** Week 1 average hides a drop from early May highs, through a steady late May and June plateau, to lower rates from July 6 onward where no cohort reaches **3.27%**. Causes remain unconfirmed without prior history, channel data, or change logs.
* **Safeguards:** Incomplete observation windows are excluded (`NULL` for `returned_7d` after 2015-09-10; partial boundary weeks flagged and omitted from averages). Detailed counts, cohort heatmap, and range checks live in `notebooks/05_retention_cohorts.ipynb`.

### 6. First Session Behavior vs. 7 Day Return

To see which first session actions are linked to coming back within Days 1 to 7, Step 6 joins each visitor's first session (`sessions`) to their 7 day return outcome (`returned_7d` in `visitor_retention`, covering 1,346,360 eligible visitors with a **5.84%** overall return rate).

**Return rate gaps (one behavior at a time):**
* **Adding to cart:** Visitors who added to cart returned at **13.99%**, versus **5.66%** for those who did not (**8.33 percentage points** higher, or **2.47 times** the return rate; z test: z = 59.36, p < 0.001).
* **Browsing deeper:** Return rates climb from **5.08%** (1 item viewed) to **20.95%** (6 or more items), yet single item viewers still drive **75.08%** of all returners because they make up **86.33%** of visitors.

**When tested together (logistic regression):**
Because browsing, adding to cart, and buying often happen in the same visit, one model separates those three actions across the 1,342,742 visitors who viewed at least 1 item. It compares visitors who match on two of the actions while differing only on the third (for example, both viewed the same number of items and neither bought, where only one added to cart). An odds ratio above 1.00 means higher odds of returning (all results have p < 0.001):

| Session 1 Behavior (vs. Comparison Group) | Odds Ratio | 95% Confidence Interval |
| :--- | ---: | ---: |
| 6+ distinct items viewed (vs. 1 item) | 4.33 | 4.13 to 4.54 |
| 3-5 distinct items viewed (vs. 1 item) | 2.62 | 2.55 to 2.69 |
| Added to cart (vs. no cart) | 1.99 | 1.91 to 2.07 |
| 2 distinct items viewed (vs. 1 item) | 1.75 | 1.72 to 1.79 |
| Purchased (vs. no purchase) | 1.39 | 1.29 to 1.50 |

* **Key takeaway:** When we compare visitors who otherwise behaved the same way across those three actions, viewing 3 or more items is tied to the biggest jump in returning. Adding to cart comes next (roughly doubling the odds of returning), ahead of viewing a second item and ahead of the extra bump from completing a purchase. Because most visitors stop at 1 item, encouraging a second product view or an early cart add is the clearest idea to test in Step 7.
* **Limitations and edge cases:** With over 1.3 million visitors, we judge importance by effect sizes (return rate gaps and odds ratios) rather than p values alone. These are observed links in past logs rather than proof of cause (shoppers who already intend to buy may browse more, add to cart, and return), and odds ratios compare odds (returned divided by did not return) rather than raw percentages. 


### 7. Recommendation & A/B Test Design

Based on Steps 3 to 6, Step 7 turns the `view` to `addtocart` bottleneck into one testable product change and calculates the sample size and run time needed for a reliable A/B test (`notebooks/07_ab_test_design.ipynb`).

* **Proposed test:** Add a related products module on product pages to help single item browsers discover a second relevant item, splitting visitors evenly (`visitorid`) between the current page (control) and the new module (treatment).
* **Primary metric and sizing:** To detect a **10%** relative lift in `view` to `addtocart` conversion (from **2.44%** to **2.69%**) using standard test settings (two sided, **5%** false positive risk, **80%** power), the test needs **131,366** total viewing visitors (**65,683** per group). At **11,902** average daily viewing visitors across 138 complete UTC days, that takes **12 days** at minimum, rounded up to **14 full days** (two full weeks) to balance weekday and weekend traffic and give a buffer for repeat visitors across days.
* **Guardrails and decision rule:** Track `addtocart` to `transaction` conversion (baseline **29.59%**) and live page load speed to catch accidental clicks or performance issues. Ship only if `view` to `addtocart` conversion rises significantly after 14 full days without hurting either guardrail.
* **Limitations:** Past browsing patterns show observed links rather than proof of cause, so live results may be smaller than historical gaps. Repeat visitors appearing across multiple days can slightly slow unique visitor enrollment (partly offset by running 14 full days rather than 12).

### Database Tables Reference

| Table / View | Type | Source | Rows | Purpose |
| :--- | :--- | :--- | ---: | :--- |
| `events` | Raw Table | Kaggle `events.csv` | 2,756,101 | Original unmodified event log (1,407,580 visitors). |
| `events_clean` | Cleaned Table | `events` | 2,755,641 | Exact duplicates removed (460 rows dropped). Kept intact for sensitivity checks. |
| `flagged_visitors` | Audit Table | `events_clean` | 117 | High-volume outlier visitors (>100 views/day or >5 views/sec). |
| `events_analysis` | Analysis Table | `events_clean` − `flagged_visitors` | 2,669,506 | Primary input for all downstream steps (1,407,463 visitors). |
| `sessions` | Derived Table (Step 2)  | `events_analysis` | 1,756,910 | One row per `(visitorid, session_num)` using 30-min inactivity rule. |
| `visitor_summary` | Derived Table (Step 3) | `events_analysis` | 1,407,463 | One row per `visitorid` with binary stage flags and first/last timestamps. |
| `funnel_summary` | Derived Table (Step 3) | `visitor_summary` | 3 | Strict (closed) visitor funnel counts, drop-offs, and conversion rates. |
| `visitor_depth` | Derived Table (Step 4) | `events_analysis` | 1,401,935 | One row per eligible `visitorid` with distinct items viewed strictly before first `addtocart` (`event_ts < first_cart_ts`) and cart flag. |
| `depth_summary` | Derived Table (Step 4) | `visitor_depth` | 4 | Four pre-cart browse-depth buckets (1, 2, 3-5, 6+) with `bucket_order`, visitor counts, shares, cart-adders, and conversion rates. |
| `visitor_retention` | Derived Table (Step 5) | `visitor_summary`, `events_analysis` | 1,407,463 | First seen date, ISO cohort week, `eligible_7d`, and `returned_7d` (`NULL` if incomplete window). |
| `weekly_cohorts` | Derived Table (Step 5) | `visitor_retention`, `events_analysis` | 91 | Long format weekly cohort retention (Weeks 0 to 4) with partial week flag and complete week cutoffs. |
| `first_session_retention` | Derived Table (Step 6) | `sessions`, `visitor_retention` | 1,346,360 | One row per visitor with a full 7 day window (`eligible_7d = 1`), pairing Session 1 features and `crosses_midnight_utc` with `returned_7d`. |

                                                                                                                                                                        
### Limitations
* **Single site and short window:** The dataset covers one e-commerce storefront across roughly 4.5 months (2015-05-03 to 2015-09-18 UTC, with partial first and last days), so results may not generalize to other seasons or sites.
* **No prices, revenue, or site logs:** Without prices, traffic channels, device types, or site change records, impact is measured in conversion counts rather than revenue, and shifts such as lower July and August cohort retention remain unconfirmed hypotheses.
* **Hashed anonymous IDs and no pre May history:** Without user logins, one shopper using two devices counts as two visitors, shared devices merge people under one `visitorid`, and early May visitors may already have been repeat shoppers before 2015-05-03.
* **Associations, not causes:** Historical links between browsing depth, adding to cart, and returning cannot prove cause because existing purchase intent influences all three. A live A/B test is required to confirm actual lift.
* **UTC clock and midnight spillover:** Timestamps are in UTC rather than local time zones, and 1,528 first sessions (0.113% of eligible visitors) crossing midnight UTC into Day 1 are flagged and counted as `returned_7d = 1` (removing them lowers the 7 day return baseline from **5.84%** to **5.73%**).