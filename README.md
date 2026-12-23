# Retail Promotions Analytics

**An end-to-end retail analytics portfolio project | Phase 1 in progress | Updated December 23, 2026**

I am building a tested analytics pipeline from grocery loyalty data (PySpark → dbt → Power BI), designed to measure promotions without confusing association with causation. The pipeline distinguishes price reductions, recorded display and mailer activity, and household campaign engagement.

The project uses dunnhumby's *The Complete Journey* dataset and brings together data engineering, analytics engineering, business intelligence, experimentation, customer segmentation and an LLM-powered analytics assistant.

**Current status:** I have completed source ingestion, profiling, dbt staging and the first three intermediate models (through project Day 13). Gold reporting marts and the Power BI dashboard are still in development. This repository is a methods-only public edition; **no source data or private analytical results are included**.

## Business questions

- How do loyalty discounts, manufacturer coupons and coupon matches contribute to recorded price reductions?
- How should campaign participation and coupon redemption be measured across different audience sizes and campaign types?
- How can sales be associated with recorded displays and mailers without treating missing promotion coverage as proof of no promotion?
- How can a trustworthy analytical foundation support later experimentation and customer segmentation?

These are the questions guiding the project, not claims about completed findings.

## Architecture

```mermaid
flowchart LR
    A["Source CSVs<br/>Private"] --> B["PySpark + Delta Lake<br/>Bronze: ingestion"]
    B --> C["dbt staging views<br/>Silver: cleaning"]
    C --> D["dbt intermediate tables<br/>Silver: business logic"]
    D -.-> E["Gold facts, dimensions and marts<br/>Planned"]
    E -.-> F["Power BI<br/>Planned"]
```

I use a medallion architecture on Databricks Free Edition with Unity Catalog. Bronze preserves the source representation, Silver introduces standardized and tested transformations, and Gold will provide reporting-ready analytical models. The solid arrows represent the implemented data-processing stages; dashed arrows represent planned work.

## Technology stack

| Tool | Role |
|---|---|
| PySpark | Explicit schema ingestion, profiling and data-quality checks |
| Databricks / Unity Catalog | Compute, governance and organization of the Bronze, Silver and Gold layers |
| Delta Lake | Managed tables and repeatable ingestion |
| dbt Core / dbt-databricks | SQL transformations, dependencies, documentation and automated tests |
| dbt-utils | Shared generic tests including composite uniqueness and row count reconciliation |
| Git / GitHub | Version control and a curated public portfolio |
| Power BI | Planned business reporting and dashboard development |

Later phases will introduce pandas and statsmodels for experimentation, clustering for customer segmentation, and a read-only text-to-SQL assistant.

## Engineering decisions worth highlighting

- **Validate the CSV header before ingestion.** Spark can assign CSV fields by position when reading with an explicit schema. I check the real header order to avoid silent swaps.
- **Keep the original signs of monetary adjustments.** I avoid `ABS()` and preserve known exceptions rather than inventing their business meaning.
- **Validate formulas against documented examples.** I found an apparent reversal of shelf and loyalty price labels in the user guide. I use business-meaningful names and regression tests to protect the calculations.
- **Define grain before joining.** Aggregating redemption records and promotion records at the intended join key prevents fanout and inflated measures.
- **Distinguish recorded, inferred and unknown promotion states.** A missing causal-source match does not automatically mean a product was unpromoted.
- **Treat warnings and errors differently.** I fail critical rules and configure explicit tolerance limits for documented exceptions.

For the full rationale, trade-offs and limitations, see [the engineering decision log](DECISIONS.md).

## Implemented dbt models

The project contains eight staging models and three intermediate models. I explicitly document grain so downstream relationships can be designed without accidental record duplication.

### Staging - Silver views

| Model | Grain / responsibility |
|---|---|
| `stg_dunnhumby__transactions` | Basket-product transaction line; standardized columns and time fields |
| `stg_dunnhumby__products` | Product; standardized attributes |
| `stg_dunnhumby__household_demographics` | Household; original demographic codes and explicit unknown values |
| `stg_dunnhumby__campaigns` | Campaign; metadata and date window |
| `stg_dunnhumby__household_campaigns` | Household-campaign assignment |
| `stg_dunnhumby__coupons` | Coupon-product-campaign mapping; exact duplicate removal |
| `stg_dunnhumby__coupon_redemptions` | Household-campaign-coupon-day redemption record |
| `stg_dunnhumby__causal` | Product-store-week-display-mailer observation; reference-code validation |

### Intermediate - Silver tables

| Model | Grain | Purpose |
|---|---|---|
| `int_transactions_priced` | Basket-product transaction line | Reconstruct shelf and loyalty prices, customer-paid amounts and signed discount measures |
| `int_household_campaigns` | Household-campaign assignment | Combine assignment metadata and preaggregated redemptions; flag transaction-window coverage |
| `int_product_week_promo` | Product-store-week | Consolidate promotional observations into independent display and mailer flags, distinct codes and source record counts |

### Data quality

I use generic and singular dbt tests to protect the pipeline at multiple levels:

- Required fields, unique identifiers and composite keys.
- Referential integrity and accepted categorical values.
- Discount signs, valid HHMM transaction times and consistent day-to-week mapping.
- Source-to-model reconciliation and bounded handling of known exceptions.
- Pricing regression checks based on the dataset guide's worked examples.
- Redemption dates within a campaign window and household eligibility for the assigned campaign.

A row-count check is appropriate when a transformation preserves grain; an aggregated model instead reconciles the number of source records represented. Passing these checks does not prove that every business assumption is valid.

## Project roadmap

| Phase | Scope | Status |
|---|---|---|
| 1. Analytics | PySpark ingestion, dbt models, analytical marts and Power BI reporting | In progress - intermediate models implemented |
| 2. Experimentation | Difference-in-differences, comparison group validation and randomized experiment design | Planned |
| 3. Customer segmentation | Household features, clustering, stability checks and segment reporting | Planned |
| 4. LLM assistant | Schema-aware text-to-SQL with a read-only connection and evaluated query results | Planned |

The immediate next step is the Gold dimensional model, followed by sales and coupon-redemption facts, analytical marts and reporting.

## Repository structure

```text
.
├── README.md
├── DECISIONS.md
├── .gitignore
└── retail_promotions_analytics/
    ├── dbt_project.yml
    ├── packages.yml
    ├── package-lock.yml
    ├── macros/
    │   └── generate_schema_name.sql
    ├── models/
    │   ├── staging/
    │   └── intermediate/
    ├── seeds/
    │   ├── display_codes.csv
    │   ├── mailer_codes.csv
    │   └── seeds.yml
    └── tests/
```

The tree shows the primary public project files rather than every placeholder or configuration file. Ingestion currently runs in private Databricks notebooks. I plan to add reviewed, output-free Python exports of those notebooks later. Gold models, the dashboard and later-phase notebooks are not yet included.

## Data source and reproducibility

**Dataset:** dunnhumby, *The Complete Journey* - a grocery retail dataset representing household purchases, product attributes, direct marketing campaigns and promotion information.

- [Official dunnhumby Source Files page](https://www.dunnhumby.com/source-files/) - select **The Complete Journey** and obtain the data directly from the provider.
- Refer to *The Complete Journey User Guide* provided with the dataset. The display and mailer seed code descriptions are attributed to this guide; it also provides the worked price examples used by the regression checks.
- [dunnhumby Terms & Conditions - Legal Notice](https://www.dunnhumby.com/terms-and-conditions/)

### Running the current dbt project

The public dbt models assume that the Bronze tables have been prepared in a compatible Databricks workspace. The current edition is therefore not a one-command raw-data-to-dashboard deployment.

1. Obtain the dataset yourself from its official source after reviewing the applicable terms.
2. Create a Databricks workspace and the Bronze, Silver and Gold schemas. Load the source CSVs into the Bronze tables referenced in `models/staging/sources.yml`, preserving source field names and required types.
3. Install Python, dbt Core and the Databricks adapter in a local environment. Create your own local dbt profile compatible with `dbt_project.yml`; supply your own workspace settings and authentication without committing credentials.
4. From the repository's dbt project directory, resolve dependencies, check the connection and build the models:

```bash
cd retail_promotions_analytics
dbt deps
dbt debug
dbt seed
dbt build
```

The schema macro uses the explicitly configured Silver and Gold schema names. This matches my isolated portfolio workspace but requires an environment-safe naming and permissions strategy before use in a shared or production workspace.

One staging test warns for up to 10 known positive loyalty discount exceptions (`retail_disc`); more than 10 violations fail the build. The historical transaction boundary is configured as `last_transaction_day` in `dbt_project.yml` and checked against the maximum transaction day by a singular test. If you use a different source version, review both the configured boundary and the expected exceptions before building.

## Publication and data-use notice

This is a personal, non-commercial portfolio and research project. I have contacted dunnhumby for clarification about publication of derived analytical results, and the question remains open.

This public edition contains my analytical methods, transformations and validation logic, including attributed reference seeds. It does **not** include the original CSV data, notebook outputs, private validation summaries or aggregate analytical findings. I keep the full working decision log and private data-related results separately.

Reference-code attribution and use of a worked guide example are not a claim of permission or a license to redistribute the dataset or its documentation. Users should obtain the source independently and review its applicable terms. Any future publication of data-derived findings will depend on the outcome of the terms clarification.

## About this project

I am building this project to demonstrate how reliable analytics starts with reproducible ingestion, explicit grain, defensible business definitions and automated validation-not just a finished dashboard. The repository will evolve as the remaining phases are implemented and reviewed.

## Author

**Batool Altarawneh** · [LinkedIn](https://www.linkedin.com/in/batooltarawneh)

I am seeking Data Analyst, Business Analyst and Business Intelligence Analyst opportunities where I can turn reliable data into meaningful business insights.
