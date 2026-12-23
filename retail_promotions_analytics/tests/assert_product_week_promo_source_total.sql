-- Reconcile aggregated source record counts
-- against the known causal dataset row count.

with source_total as (

    select
        coalesce(sum(source_record_count), 0) as actual_total

    from {{ ref('int_product_week_promo') }}

)

select
    actual_total,
    36786524 as expected_total

from source_total

where actual_total <> 36786524