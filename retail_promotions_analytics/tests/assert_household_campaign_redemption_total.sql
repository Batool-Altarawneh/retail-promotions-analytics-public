-- Verify that the total number of coupon redemptions is
-- preserved after aggregation and household-campaign joins.

with redemption_total as (

    select
        coalesce(sum(redemption_count), 0) as actual_total

    from {{ ref('int_household_campaigns') }}

)

select
    actual_total,
    2318 as expected_total

from redemption_total

where actual_total <> 2318