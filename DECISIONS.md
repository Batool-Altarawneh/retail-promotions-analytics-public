# Retail Promotions Analytics - Project Decisions and Notes

**Public methods edition | Phase 1 in progress | Through Day 13 (December 23, 2026)**

This decision log documents how I am building a retail promotions analytics pipeline using dunnhumby's *The Complete Journey* dataset. It records engineering choices, business definitions, validation strategies, trade-offs and known limitations. It is intentionally focused on methodology rather than empirical findings. Source records, private profiling outputs, and aggregate analytical results are not included.

## Key engineering decisions

- **Validate CSV header order:** I check the actual header before reading with an explicit Spark schema because positional field assignment can silently swap same-type columns.
- **Preserve discount signs:** I retain original signed adjustments and reverse signs for discount amounts rather than using `ABS()`, which could hide meaningful exceptions.
- **Test business definitions:** I identified the apparent reversal of the guide's shelf and loyalty price labels and protected the corrected definitions with regression tests.
- **Distinguish three promotion states:** I separate recorded, inferred no-record and unknown cases so missing coverage is not mistaken for no promotion.
- **Prevent join fanout:** I define grain first and summarize coupon redemptions and promotion records before joining.
- **Choose test severity deliberately:** I use errors for critical rules and bounded warnings for documented exceptions so unexpected violations cannot pass unnoticed.
- **Reconcile across transformations:** I compare row counts when grain is preserved and reconcile additive source counts when aggregation changes grain.

## 1. Data source, publication and architecture

### Source and publication policy

I use the original CSV files obtained from dunnhumby's official source rather than an independently hosted copy. This is a personal portfolio and research project.

I contacted dunnhumby to clarify whether the applicable terms permit publication of derived analytical results. Pending clarification, the public edition is restricted to the intended methods and code, with no source records or private analytical outputs. The complete working decision log remains private. This publication approach is not a claim that permission has been granted.

### Databricks organization

I use Databricks Free Edition with PySpark, Delta Lake and Unity Catalog. The existing `workspace` catalog is sufficient for this single-developer project.

| Layer | Location | Responsibility |
|---|---|---|
| Bronze | `workspace.bronze` | Managed Delta tables that preserve source records and column names |
| Silver | `workspace.silver` | dbt staging views and intermediate business transformations |
| Gold | `workspace.gold` | Planned reporting marts for Power BI |

The original files reside in the `workspace.bronze.raw_files` volume, separate from the Delta tables. Keeping an unchanged source makes ingestion reproducible and facilitates investigation of discrepancies. Ingestion notebooks run privately in Databricks; output-free Python exports are planned for a later public update.

### dbt and authentication

I use dbt Core with the Databricks adapter. dbt runs locally and sends model queries to Databricks. I chose OAuth rather than embedding an access token in the project's connection profile.

Local profiles, environment files, credentials, virtual environments, source CSVs and generated build artifacts are excluded from version control. The exception to the CSV exclusion is the project's documented reference seeds.

## 2. Bronze ingestion and schema validation

### Reproducible ingestion

I read each CSV with an explicit schema and header option, validate the header against the actual field order, use `FAILFAST` parsing, and write managed Delta tables using overwrite mode for a repeatable full reload.

The key risk is positional schema assignment: a Spark CSV schema can appear valid while mapping values to the wrong fields if the schema order and actual file header differ. A particularly important case is adjacent columns that share a data type; a parser cannot necessarily detect their accidental reversal. I therefore validate the real header order independently instead of relying only on the user guide.

A row count alone is not sufficient to prove that all fields have been parsed correctly, because query optimization can avoid parsing unnecessary columns. I use the successful Delta write together with source-to-Bronze row count reconciliation as an ingestion validation point. This still does not establish complete business correctness.

### Column names and data types

- I preserve source field names in Bronze and standardize them in dbt staging.
- I use numeric identifiers where representation and formatting permit it.
- I store coupon UPCs as strings to preserve code identity and possible leading zeros.
- I use fixed-precision decimal types for monetary fields rather than floating-point approximations.
- I preserve demographic classification labels without inventing undocumented meanings or category boundaries.
- I keep explicitly unknown categorical values distinct from SQL NULL.

## 3. Source profiling, grain and integrity

I profiled the source tables before transforming them. The profiling methodology includes missing-key checks, candidate-key uniqueness, exact duplicate detection, referential integrity and source-to-target reconciliation.

### Choose grain before joining

| Source | Grain or candidate key |
|---|---|
| Transactions | One product line per basket: `basket_id, product_id` |
| Products | `product_id` |
| Campaign metadata | `campaign` |
| Household campaign assignments | `household_key, campaign` |
| Coupon mappings | `coupon_upc, product_id, campaign` |
| Coupon redemptions | `household_key, day_number, coupon_upc, campaign` |
| Household demographics | `household_key` (household-level demographic attributes) |
| Display and mailer records | `product_id, store_id, week_no, display, mailer` |

These are modeling assumptions and tested candidate keys, not guarantees about every future dataset version.

### Deduplication and fanout

I preserve the original data in Bronze. In staging, I use `SELECT DISTINCT` for confirmed exact duplicates of the coupon mapping grain. I do not collapse display and mailer records solely because their product-store-week keys repeat: differing promotion codes can represent distinct information.

A direct join from transactions to repeated product-store-week keys can multiply sales lines. Similarly, a direct join from coupon redemptions to coupon-product mappings can multiply redemptions. I resolve the intended grain before joining and reconcile row counts or additive measures afterward.

### Referential integrity

I check that transaction products exist in the product reference, coupon and redemption references are valid, and assigned campaigns exist in campaign metadata. A relationship test on a single identifier does not establish the validity of every composite relationship. I avoid imposing a demographic relationship requirement on all households because the demographic source does not provide full coverage.

When documentation and source records disagree, I use the actual source data as the basis for validation and retain a documented explanation rather than silently changing source records.

## 4. Pricing and discount logic

### Preserve source signs

The source convention represents discounts as negative amounts. I preserve signed values in staging instead of applying `ABS()`, because changing a positive adjustment to a negative discount would invent a business interpretation. Known exceptions to the loyalty discount sign rule are retained and flagged by a bounded data-quality test.

### Business definitions

- `sales_value`: amount received by the retailer, according to the guide's transaction definitions.
- `retail_disc`: loyalty card discount.
- `coupon_disc`: manufacturer coupon discount.
- `coupon_match_disc`: retailer's matching discount on a manufacturer coupon.

These fields identify discount types, not necessarily the ultimate economic funding source. Trade agreements and manufacturer contributions to other discount types are not observable in this dataset. I therefore avoid labeling discount totals as proven retailer-funded or manufacturer-funded expenditures or profit losses.

### Pricing formulas

```sql
customer_paid = sales_value + coupon_disc

shelf_total = sales_value - retail_disc - coupon_match_disc

shelf_price_per_unit =
    (sales_value - retail_disc - coupon_match_disc)
    / nullif(quantity, 0)

loyalty_price_per_unit =
    (sales_value - coupon_match_disc)
    / nullif(quantity, 0)
```

The shelf price represents the regular price before loyalty and coupon adjustments; the loyalty price includes the loyalty discount but excludes coupon treatment. A zero quantity makes a per-unit calculation undefined, so `NULLIF` allows NULL rather than manufacturing a zero price.

### Public guide example: clarify labels, not formulas

The formulas in dunnhumby's *The Complete Journey User Guide* appear to have their loyalty and non-loyalty labels reversed. In its publicly documented household 1431 example, the regular shelf price is **$1.67 per unit**, whereas the loyalty price is **$1.00 per unit**.

I retain the arithmetic and name the expressions for the business meaning they represent: `shelf_price_per_unit` and `loyalty_price_per_unit`. This example is from the published guide, not an aggregate result from my private analysis. A regression test protects the published worked examples against future changes to the pricing logic.

## 5. Households, campaigns and coupons

### Demographic limitations

Demographic coverage is incomplete and cannot be assumed representative of all transaction households. I will limit demographic reporting to the covered population, clearly label its denominator and consider selection bias. Differences in observed shopping history or activity can also influence comparisons.

I keep undocumented classification labels and explicit unknown categories as provided. I do not infer income bands, age ranges or other meanings without supporting documentation.

### Campaign timing and overlapping exposure

I preserve original campaign dates rather than modifying them to fit the transaction observation period. I derive a full-coverage flag and exclude or separately identify incomplete windows when a measure requires complete transaction history.

Overlapping campaign exposure complicates attribution. For later experimentation or quasi-experimental analysis, I will evaluate whether to exclude overlapping exposures, distinguish them in separate groups or adjust for them. A campaign assignment alone does not establish that subsequent behavior was caused by the campaign.

### Redemption metric design

Campaigns differ in audience size, duration and coupon distribution. The dataset does not consistently reveal exactly which coupons were assigned to each individual household for targeted campaigns. A coupon-level redemption denominator is therefore not comparable across all campaign types.

I chose a household-level rate within each campaign:

```text
household_redemption_rate =
    distinct assigned households with at least one recorded redemption
    / distinct households assigned to the campaign
```

This measures recorded redemption participation, not causal uplift, incremental sales, ROI or the proportion of distributed coupons redeemed. Small audiences can produce unstable percentages; a minimum audience reporting rule remains an open decision.

### Coupon-product relationships

A coupon may map to multiple eligible products. I preserve the many-to-many mapping and count distinct coupon identifiers where appropriate. The redemption source does not identify the exact purchased product, so a product-level attribution of a redemption requires additional evidence.

I validate that redemptions reference assigned households and occur within the inclusive campaign period. I validate these conditions at redemption-record grain, not only using a summarized first redemption date.

## 6. Display and mailer promotion modeling

### Code representation

Display and mailer codes contain numeric-looking and alphabetic categorical identifiers. I preserve them as strings; `'0'` is a code for absence of the corresponding promotion type, not a numeric measure.

Documented code descriptions are stored as dbt seeds and validated through relationships tests. I avoid inventing a ranking among promotion codes or discarding valid codes to force a single category.

### Coverage and interpretation

The causal source is not assumed to be a complete store-week-product inventory. I establish operational store and week coverage based on source profiling and document the boundary assumptions. The absence of a causal record is not proof that no promotion occurred.

When joining the consolidated promotional records to transactions, I will distinguish:

| State | Meaning |
|---|---|
| Recorded promotion | Matching causal record at product-store-week grain |
| No recorded promotion (inferred) | No matching record inside the observed store and week coverage |
| Unknown | No match outside the established coverage |

Only the first state is a directly recorded match. The second is an operational inference; the third represents insufficient observation. The coverage rule will be applied downstream in the planned sales fact model, not in the intermediate model that contains only observed causal combinations.

### Denominators and interpretation

For a measure of sales with recorded display or mailer activity, I will use sales within the stated coverage as its denominator when describing covered sales. I will not present the result as advertising-caused revenue, sales lift or a measure of monetary discounts.

Monetary discount measures and display/mailer activity answer different questions. A product can be displayed without a price reduction, and a discounted transaction may have no observed display or mailer record.

### Intermediate aggregation design

I consolidate the causal source to one row per `product_id, store_id, week_no`. I keep independent display and mailer flags, distinct nonzero promotion code lists and a count of contributing source records. A recorded promotion of one type must not inadvertently set the flag for the other type.

Arrays are useful in intermediate transformations; reporting marts may expose sorted delimited text or omit the arrays if not necessary for Power BI.

## 7. Day 10 - dbt foundation

### Project layout and materialization

I organize transformations under `models/staging`, `models/intermediate` and `models/marts`.

- Staging: views in Silver; lightweight renaming, standardization, validation and targeted deduplication without redundant physical storage.
- Intermediate: tables in Silver; persist reusable business calculations, preaggregations and joins to avoid repeated computation.
- Marts: planned tables in Gold; provide stable reporting-oriented datasets to Power BI.

For small intermediate tables, persistence is a consistency and refresh-versus-storage decision rather than a strict performance requirement. Tables consume storage and require rebuilding; views may execute their underlying transformations when queried. Power BI Import versus DirectQuery remains a separate design decision.

### Custom schema naming

By default, dbt combines the target schema and a configured custom schema. I override `generate_schema_name` so explicitly configured resources land directly in Silver or Gold; otherwise the macro returns `target.schema`.

This makes the medallion layout convenient for a single-developer portfolio project. The trade-off is reduced environment isolation. Sharing the same physical catalog, schemas, object names and write permissions across development and production could let one build overwrite another environment. A production implementation should use an environment-aware naming policy or separate catalogs and access controls, rather than copying the portfolio configuration without review.

### Sources and seeds

I define the original Bronze tables in `models/staging/sources.yml` under the source name `bronze`. I add descriptions and required-column tests while retaining grain-specific uniqueness tests after staging transformations.

The two reference seeds, `display_codes.csv` and `mailer_codes.csv`, contain `code` and `description`. Code descriptions are from dunnhumby's *The Complete Journey User Guide*. I use string types for codes, validate non-nullness and uniqueness, and locate seeds in Silver for consistent staging references. Their purpose is to avoid hard-coded promotion definitions across SQL models.

I use `dbt parse`, `dbt seed`, source and seed tests, and physical schema inspection to verify configuration. A source row count reconciliation verifies expected table resolution and completeness at the row-count level, not every value.

## 8. Day 11 - staging and automated data quality

Staging models use `stg_<source>__<entity>` names and provide consistent, thin views for downstream transformations. They preserve original business values, use lowercase snake_case and avoid analytical aggregations.

The project uses `dbt_utils` for reusable generic tests, including `unique_combination_of_columns`, `expression_is_true` and `equal_rowcount`. The project uses the nested `arguments` syntax for test arguments.

| Staging model | Engineering decision |
|---|---|
| `stg_dunnhumby__transactions` | Preserve basket-product grain; rename day to `day_number`; use LPAD to represent transaction time as four characters; preserve discounts |
| `stg_dunnhumby__coupons` | Deduplicate the complete coupon-product-campaign mapping using DISTINCT |
| `stg_dunnhumby__products` | Preserve product attributes; test required and unique product identifiers |
| `stg_dunnhumby__household_demographics` | Retain generic classifications and explicit unknown categories |
| `stg_dunnhumby__campaigns` | Preserve dates and type; check required attributes, identifier uniqueness, accepted types and start/end ordering |
| `stg_dunnhumby__household_campaigns` | Preserve assignment grain; test campaign relationships and composite uniqueness |
| `stg_dunnhumby__coupon_redemptions` | Preserve redemption grain; validate references without multiplying records through product mappings |
| `stg_dunnhumby__causal` | Preserve distinct display/mailer records, validate codes against seeds and test the complete source grain |

### General test severity policy

I use an error-level rule when downstream models depend on it and no documented exception justifies a violation. For known, intentionally retained exceptions, I use a warning with a defined escalation threshold. An error-level test failure during `dbt build` can prevent dependent resources from building on invalid data.

The known positive loyalty discount adjustments remain unchanged. The implemented tolerance is a bounded test configuration, not a reported business metric:

```yaml
severity: error
warn_if: "> 0"
error_if: "> 10"
```

This warns about tolerated failures and escalates breaches of the configured limit. I will review the tolerance when source data or business definitions change.

### Additional business and structural tests

- Coupon and coupon-match discounts must satisfy their non-positive sign rules.
- Transaction times must be valid HHMM representations, with hours from 00 through 23 and minutes from 00 through 59.
- I validate the dataset's day-to-week mapping using `week_no = FLOOR((day_number + 1) / 7) + 1` to protect weekly joins.
- I validate composite uniqueness across product, store, week, display and mailer in causal staging. Product-store-week uniqueness belongs in the intermediate aggregation.
- I use non-null, uniqueness, accepted-value, relationship and expression tests as complementary checks.

I reconcile source and staging row counts. Coupon deduplication is the intentional grain-preserving removal of exact duplicate rows; unexpected differences in other staging models require investigation. I run the staging build and evaluate warnings separately from errors. A successful test run is evidence about the checked rules only, not universal data correctness.

## 9. Day 12 - intermediate transaction pricing

### Model design

- Model: `int_transactions_priced`.
- Materialization: table in `workspace.silver`.
- Input: `ref('stg_dunnhumby__transactions')`.
- Grain: unchanged basket-product transaction line.

This model adds pricing and discount calculations without filtering, joining or aggregating the source rows.

### Preserve meaning in calculated fields

I name the price calculations as described in Section 4, use `NULLIF(quantity, 0)` for per-unit fields and derive discount amounts by reversing the sign rather than taking the absolute value:

```sql
loyalty_discount_amount     = -1 * retail_disc
coupon_match_amount         = -1 * coupon_match_disc
manufacturer_coupon_amount = -1 * coupon_disc
```

The resulting amounts represent signed discount adjustments under the chosen convention. They are not guaranteed to be positive for every source row. The loyalty discount, coupon match and manufacturer coupon categories remain separate instead of asserting an unsupported funding split.

I define four Boolean flags:

```sql
has_loyalty_discount = retail_disc < 0
has_coupon           = coupon_disc < 0
has_coupon_match     = coupon_match_disc < 0
is_on_discount       = (
    retail_disc < 0 or coupon_disc < 0 or coupon_match_disc < 0
)
```

A positive loyalty adjustment is not a discount under these flag definitions. The term "discount" is deliberate; it does not imply recorded display or mailer activity.

### Validation and reconciliation

- An `equal_rowcount` test protects the original transaction grain.
- Required calculated columns receive non-null tests.
- Per-unit price fields are intentionally exempt from non-null tests because zero quantities produce legitimate NULL values.
- An expression test checks `customer_paid <= sales_value` under the documented coupon sign convention.
- `assert_guide_price_examples.sql` validates publicly documented examples, expected record presence and key pricing expressions. Checking the expected records also prevents a vacuous pass when a join or filter returns no records.

I reconcile transaction counts and discount aggregates before and after the naming and classification refinement. The aggregate values are retained privately, not reported here.

For the current development stage, `SELECT *` carries through staging columns. Explicit column selection is a future option to protect downstream models from unintended schema evolution.

## 10. Day 13 - Part A: household campaign intermediate model

### Model and grain

- Model: `int_household_campaigns`.
- Materialization: table in Silver.
- Grain: one row per household-campaign assignment.
- Composite key: `household_key, campaign`.

I start from the household campaign assignments so redeemers and non-redeemers both remain represented. I left join campaign metadata and derive the campaign type from that reference. I aggregate redemptions by both key columns before joining; this prevents one-to-many fanout and inflated assignment metrics.

I use `COALESCE` to represent the absence of recorded redemptions as a zero count. I keep `first_redemption_day` as NULL when a household has no recorded redemption, because no first date exists.

### Inclusive duration and transaction coverage

```sql
campaign_length_days = end_day - start_day + 1
```

Full transaction coverage requires the campaign start and end dates to fall inside the transaction observation boundaries. I use a project-level `last_transaction_day` variable instead of a model-specific magic number or a repeated MAX query against the large transaction model. This is suitable for the current fixed historical dataset and must be revisited if the dataset changes.

The singular guardrail `assert_last_transaction_day.sql` checks the configured boundary against `MAX(day_number)` in staging and fails if there is no valid day. This moves the data scan into a deliberate validation step rather than adding it to every campaign transformation.

### Validation strategy

I protect composite uniqueness and assignment row counts, required fields, and consistency between redemption counts and indicators. I intentionally exempt `first_redemption_day` from a non-null requirement. I use `assert_household_campaign_redemption_total.sql` to reconcile the sum of model redemption counts to the expected redemption-source count.

### Metric interpretation and future comparisons

The overall assignment-level redemption rate is:

```text
assignments with at least one recorded redemption / all household-campaign assignments
```

It differs from a distinct-household rate across multiple campaigns, an individual campaign's rate, and a rate of distributed coupons redeemed. I keep these measures separately named and use their correct denominators.

Households without campaign assignments may be candidates for a later comparison group; their comparability and selection bias must be evaluated before causal inference. The optional overlapping-campaign indicator is not yet implemented.

## 11. Day 13 - Part B: product-week promotion intermediate model

### Model and grain

- Model: `int_product_week_promo`.
- Materialization: table in Silver.
- Grain: one row per observed product-store-week combination.
- Composite key: `product_id, store_id, week_no`.

### Consolidation rules

| Technique | Rationale |
|---|---|
| GROUP BY on the composite grain | Consolidate repeated product-store-week observations without multiplying downstream transactions |
| MAX over promotion presence indicators | Identify whether any source record represents each promotion type |
| COLLECT_SET | Preserve distinct promotion codes without repeated values |
| Convert the absence code to NULL before collection | Exclude the absence marker from recorded promotion code lists |
| ARRAY_SORT | Produce consistently ordered code arrays |
| COUNT(*) as source_record_count | Reconcile how many source records are represented after aggregation |

A single record can indicate one promotion type without the other. I keep separate display and mailer flags and avoid using MAX/MIN to select an arbitrary supposedly preferred code from multiple valid codes.

I prototype on a limited week window before processing the full source. I check flags against code lists, absence-code exclusion, group uniqueness, source record accounting and the preservation of multiple distinct codes. A full-data validation is necessary because the prototype may not exhibit every edge case.

### Tests

I validate composite uniqueness, presence and non-nullness of promotion flags, and reconciliation via `assert_product_week_promo_source_total.sql`.

A simple equal-row-count test against the source is inappropriate because this model deliberately changes grain. Instead, I reconcile the sum of `source_record_count` with the expected source record count.

The model contains only observed causal combinations. I will apply the three-state coverage logic from Section 6 when joining to transactions in the planned `fct_sales` model; I will not treat every missing match as an unpromoted product.

## 12. Day 13 - Part C: cross-model business-rule tests

### Campaign date validity

`assert_coupon_redemptions_within_campaign_window.sql`

I join individual staging redemption records to campaign metadata on the campaign identifier and return records outside the inclusive campaign dates. Testing at original redemption grain makes it possible to detect invalid dates beyond the first redemption. Missing campaign references and missing attributes require separate relationship and non-null tests.

### Household campaign eligibility

`assert_coupon_redemptions_assigned_households.sql`

I use a LEFT ANTI JOIN between redemption records and household campaign assignments, matching both `household_key` and `campaign`, and return redemption records that have no corresponding assignment. The composite relationship matters: separately checking a household's existence and a campaign's existence would not prove that the household was assigned to that campaign.

### Testing philosophy

I use generic tests for standard integrity rules and singular SQL tests for domain-specific constraints and reconciliation. Both are required to protect analytical correctness. A singular dbt test should return violating rows, rather than report an aggregate alone without defining its failure condition.

## 13. Current state and open decisions

Phase 1 is still in progress. The dbt project has one staging model for each Bronze source and three intermediate models covering pricing, household campaign assignments and product-week promotion aggregation. Gold marts and Power BI reporting are next steps, not completed results.

My next design and publication tasks are:

- Build reporting facts and dimensions with explicitly documented grain and relationship cardinality.
- Apply store-week coverage and promotion status logic in the sales fact model.
- Validate that joining promotions to transactions preserves transaction grain.
- Finalize a minimum audience reporting rule for redemption rates.
- Evaluate Power BI Import versus DirectQuery.
- Investigate comparison group suitability and overlapping campaign exposures before estimating causal effects.
- Avoid attributing a coupon redemption to a specific purchased product without evidence.
- Export ingestion notebooks as output-free Python scripts for a future reviewed update.
- Review source attribution and applicable dataset terms before publishing additional materials or analytical findings.

The private working log retains source profiling outputs, validation results and analytical aggregates. This public methods edition intentionally does not reproduce those results.
