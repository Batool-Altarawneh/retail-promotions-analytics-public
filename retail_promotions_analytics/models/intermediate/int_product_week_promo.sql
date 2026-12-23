-- Grain: one row per observed product-store-week combination.
-- Preserve promotion presence, distinct codes, and source counts.

with causal as (

    select *
    from {{ ref('stg_dunnhumby__causal') }}

)

select
    product_id,
    store_id,
    week_no,

    -- A promotion is present if at least one source record
    -- contains a non-zero code of the corresponding type.
    max(display <> '0') as on_any_display,

    max(mailer <> '0') as on_any_mailer,

    -- Retain all distinct promotion codes while excluding
    -- the no-promotion code and ensuring consistent ordering.
    array_sort(
        collect_set(
            case
                when display <> '0' then display
                else null
            end
        )
    ) as display_codes,

    array_sort(
        collect_set(
            case
                when mailer <> '0' then mailer
                else null
            end
        )
    ) as mailer_codes,

    -- Preserve source record counts for reconciliation
    -- after aggregation.
    count(*) as source_record_count

from causal

group by
    product_id,
    store_id,
    week_no