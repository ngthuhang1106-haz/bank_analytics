# Banking Analytics Pipeline: Client Funds, Net Flows and Retention

A tested analytics pipeline built with **dbt + DuckDB** on a 10-table banking dataset (2.8M+ rows).
It measures the KPIs a wealth platform runs on (client funds, net flows, funds per adviser
and client retention), checks the data before trusting it, and turns the results into three
business recommendations.

**Stack:** SQL · dbt Core 1.12 · DuckDB · Python (matplotlib) · Git

---

## The business question

> *Where is the business growing, are advisers placed where the money is, and how much
> client money is at risk of leaving?*

These are the questions a platform business asks every quarter. This project uses a retail
bank dataset and maps it to those KPIs:

| Platform KPI | How it is measured here |
|---|---|
| Funds under administration (FUA) | Balances of open accounts (Active + Dormant) |
| Net flows | Deposits + transfers in − withdrawals − transfers out (interest and fees excluded) |
| Funds per adviser | FUA ÷ Relationship Managers at the branch |
| Client retention | Clients whose accounts are all dormant, or who haven't transacted in 12 months |

---

## Pipeline

![Lineage graph](images/lineage.png)

| Layer | What it does | Materialised as |
|---|---|---|
| **Sources** | 10 raw CSV files, read directly by DuckDB | – |
| **Staging** (10 models) | One model per table: explicit column lists, typed columns, consistent names (`account_status`, `is_late_payment`...) | Views |
| **Marts** (3 models) | `mart_branch_performance`, `mart_monthly_flows`, `mart_clients`, each answering one business question | Tables |

**52 automated data tests** run with every build:
- Primary key tests (`unique`, `not_null`) on every model
- Relationship tests on every link the analysis depends on
- Accepted-values tests on status fields
- Custom business-rule tests, including two **reconciliation controls**:
  - Loan payments must split exactly into principal + interest
  - Total client funds must match whether summed by branch or by client (catches joins that drop or duplicate money)

---

## Data quality findings

Before analysing, the tests checked whether the data could be trusted:

| Check | Result |
|---|---|
| Accounts opened **before** the customer joined the bank | ⚠️ **46,435 accounts (49%)**. `join_date` can't be relied on for tenure analysis |
| Duplicate branch names | ⚠️ 38 duplicates. All joins use `branch_id`, never the name |
| Loan payments reconcile (principal + interest = amount paid) | ✅ Reconciles to the cent across 600,000 payments |
| Every transaction, card and loan links to a real account or customer | ✅ No orphan records |

In a real setting, the `join_date` issue would go to the data owner. Possible causes are the
date being overwritten on KYC updates, or a system migration date stored as the join date.

---

## Finding 1: Adviser headcount doesn't drive branch funds

![Advisers vs funds](images/chart1_advisers.png)

Branches hold about ₹2.75 crore whether they have 0 or 6 advisers. The gap between groups
(about ₹0.6M) is small next to the normal spread between similar branches (about ₹6M). As a result,
**funds per adviser fall from ₹2.74 crore to ₹0.46 crore** as advisers are added. Meanwhile,
**28 branches (19%) have no adviser at all**, but still look after about ₹77 crore.

**Recommendation:** redeploy advisers from branches with 4–6 advisers to the 28 uncovered
branches. This raises funds per adviser without adding cost and covers unadvised clients.

---

## Finding 2: Net flows have been flat for eight years

![Net flows over time](images/chart2_net_flows.png)

Client inflows have held at about ₹57 crore a year since 2018 (year-on-year changes within ±1.3%),
and net flows were negative in 5 of 8 full years. The 12-month trend hit its weakest point in
2023–24 and has been slightly positive since 2025. A like-for-like January–June comparison
confirms 2026 is in line with prior years (+0.7%). The apparent 50% drop in 2026 is only
because the year has six months of data.

**So what:** with new money flat, the bigger lever is keeping existing clients' money.

---

## Finding 3: ₹19 crore sits with at-risk clients, mostly in the middle tier

![Funds at risk by client tier](images/chart3_at_risk.png)

**3,833 at-risk clients hold ₹19 crore (4.6% of client funds).** Funds are concentrated: the top
10% of clients hold 36% of all money and hold twice as many products as the bottom half
(4.6 vs 2.2).

**Recommendation: a tiered retention approach**
- **106 at-risk top-tier clients (₹2.5 crore):** personal adviser outreach, about ₹2.4 lakh protected per call
- **1,466 at-risk mid-tier clients (₹12.2 crore, 64% of at-risk funds):** automated re-engagement through the app and email
- **Cross-sell:** engaged clients hold more products, so offer single-product clients a second product

---

## How to run it

```bash
# 1. Set up the environment
python3 -m venv .venv
source .venv/bin/activate
pip install dbt-duckdb matplotlib

# 2. Point models/staging/_sources.yml at the folder holding the CSVs, then:
dbt build                         # builds all 13 models and runs all 52 tests
python analysis/make_charts.py    # regenerates the charts in images/
dbt docs generate && dbt docs serve   # browse the docs and lineage graph
```

## Project structure

```
models/
├── staging/          10 staging models + sources and tests (YAML)
└── marts/            3 business marts + descriptions and tests
tests/                custom business-rule and reconciliation tests
analysis/             Python script that builds the charts
images/               charts and lineage graph used in this README
```

## Further work

- **Card fraud analysis:** `stg_card_transactions` is staged and tested but not yet used in a mart
- **Acquisition:** new-client trends, once `join_date` reliability is confirmed with the data owner
- **Channel mix:** which channels (app, UPI, branch) bring money in versus out

---

*Synthetic banking dataset. Amounts in Indian rupees (1 crore = 10 million).*