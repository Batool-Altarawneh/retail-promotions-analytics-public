-- Ensure that the configured transaction coverage boundary
-- remains consistent with the actual transaction data.

with transaction_boundary as (

    select
        max(day_number) as actual_last_day

    from {{ ref('stg_dunnhumby__transactions') }}

)

select
    actual_last_day,
    {{ var('last_transaction_day') }} as expected_last_day

from transaction_boundary

-- Fail if the configured boundary is outdated
-- or the transaction data has no valid day values.
where actual_last_day is null
    or actual_last_day <> {{ var('last_transaction_day') }}