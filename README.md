# E-Commerce Funnel Intelligence Engine

---

## What Problem I Was Solving

Companies like Segment and Klaviyo sell customer data pipeline tools that help 
e-commerce businesses answer three questions:
- Where are users dropping off in the purchase funnel?
- Which users should we target for re-engagement?
- What is the revenue impact of a cart recovery campaign?

These tools are expensive and treated as black boxes. I wanted to understand 
what actually happens inside them — and build the analytical layer myself 
using free tools and public data.

---

## What I Built

A 5-model dbt pipeline on Google BigQuery that goes from raw GA4 event data 
to a Looker Studio dashboard showing funnel drop-off, customer segments, 
and a simulated cart recovery campaign.

This is not a tutorial reproduction. Every model was written and debugged 
from scratch against real data.

---

## Data Sources

**Google GA4 Obfuscated Sample Dataset**
- Source: Google's own public BigQuery dataset
- Real GA4 event data from the Google Merchandise Store
- 4 event types used: session_start, page_view, add_to_cart, purchase
- 269,792 unique users

**UCI Online Retail II Dataset**
- Source: UCI Machine Learning Repository
- UK e-commerce transactions
- 1,067,371 raw rows → 805,549 after cleaning
- Uploaded to BigQuery using Python (pandas + google-cloud-bigquery)

---

## Tools Used

| Tool | What I used it for |
|------|-------------------|
| Google BigQuery | Data warehouse, running all SQL |
| dbt Core | Writing and organizing SQL models |
| Python (pandas) | Cleaning and uploading the UCI dataset |
| Google Cloud SDK | Authentication via ADC (no service key) |
| Looker Studio | Building the dashboard |

---

## The Pipeline

### Model 1 — `stg_ga4_events`
**What it does:** Flattens raw GA4 data into usable columns.

GA4 stores event parameters as nested key-value pairs in a REPEATED RECORD 
field called `event_params`. To extract anything useful you have to use UNNEST 
subqueries in BigQuery. This was the first thing I had to learn and it took 
the most time to get right.

Example: extracting session ID looks like this:
```sql
(SELECT value.int_value
 FROM UNNEST(event_params)
 WHERE key = 'ga_session_id') AS session_id
```

This pattern repeats for every parameter you want to extract.

### Model 2 — `fct_user_funnel`
**What it does:** Assigns every user to their deepest funnel stage.

Uses conditional aggregation to determine whether each user reached 
session, browse, cart, or purchase stage. Produces segment labels 
that map to what Klaviyo calls "lists."

### Model 3 — `fct_user_identity`
**What it does:** Joins GA4 and UCI data into one unified user profile.

This is the part that simulates what a CDP like Segment does — combining 
behavioral data (from GA4) with transaction history (from UCI) into a 
single record per user. In production systems this uses email or device 
matching. Here I used a hash bridge to simulate the join since the two 
datasets don't share a real common key.

I also learned here that the GA4 demo data is historical (2020-2021) which 
affected recency calculations — all users show as inactive because the data 
is old. I documented this as a known limitation rather than hiding it.

### Model 4 — `fct_funnel_summary`
**What it does:** Aggregates funnel metrics cleanly for Looker Studio.

Built specifically to fix a visualization issue — Looker Studio's funnel 
chart sorts by metric size not by funnel order. Solved it by prefixing 
stage labels with numbers (1. Viewed Product, 2. Added to Cart, 3. Purchased) 
so alphabetical sort matches funnel order.

### Model 5 — `fct_campaign_simulation`
**What it does:** Simulates a cart recovery A/B campaign.

Splits cart abandoners by date — users before Dec 15 2020 are the 
"campaign group", users after are the "control group." Applies industry 
benchmark recovery rates to each group to simulate what a Klaviyo cart 
abandonment campaign would produce.

**Important caveat:** The recovery rates (23% campaign, 8% control) are 
industry benchmarks, not measured outcomes. This is a simulation, not 
a real experiment. I'm transparent about this in the dashboard.

---

## What the Data Actually Showed

### Funnel drop-off
| Stage | Users | % of visitors |
|-------|-------|--------------|
| Viewed Product | 255,744 | 100% |
| Added to Cart | 9,630 | 3.77% |
| Purchased | 4,419 | 1.73% |

96% of users who viewed a product never added to cart.

### Customer segments
| Segment | Users | Revenue |
|---------|-------|---------|
| Browser | 255,744 | $0 |
| Cart Abandoner | 9,630 | $0 |
| Buyer | 3,402 | $143,264 |
| High Value Buyer | 1,017 | $218,901 |

1,017 users (0.4%) generated $218,901 — more than all standard buyers combined.

### Simulated campaign outcome
| Group | Users | Recovery Rate | Revenue |
|-------|-------|--------------|---------|
| Campaign group | 4,449 | 23% | $43,090 |
| Control group | 5,181 | 8% | $17,454 |
| Incremental | — | +15% | +$25,636 |

---

## What I Learned

**On GA4 and BigQuery:**
GA4's nested schema is genuinely different from standard SQL tables. 
The UNNEST pattern took time to understand but once it clicked it made 
sense why GA4 is structured that way — it's flexible for any event type 
without needing schema changes.

**On dbt:**
The ref() function and model dependencies were the most useful thing I 
learned. Being able to build models that reference each other and have 
dbt figure out the execution order is much cleaner than managing a pile 
of SQL scripts manually.

**On CDPs:**
Building the identity layer made it clear what Segment actually does — 
and also what's hard about it. Matching users across data sources without 
a shared key is a real engineering problem. My hash bridge is a simulation, 
not a real solution, but it helped me understand why identity resolution 
is the core value proposition of CDPs.

**On Looker Studio:**
It has real limitations with pre-aggregated data and auto-detected field 
types. I ran into several schema detection issues and had to work around 
them by changing column types in BigQuery and renaming fields.

---

## Known Limitations

- The GA4 and UCI datasets don't share real users — the identity join 
  is simulated, not real matching
- All GA4 data is from 2020-2021, so recency-based segments show 
  everyone as inactive
- Campaign recovery rates are industry benchmarks, not measured outcomes
- This is an analytical simulation, not a production pipeline

---

## Dashboard
[Looker Studio Dashboard](https://datastudio.google.com/reporting/0c2a2ec1-8858-4b92-adc1-422b4e13f989)

---
