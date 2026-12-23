-- Grain: one row per household-campaign assignment.
-- Expected row count: 7,208.

with household_campaigns as (

    -- Base model containing all household-campaign assignments,
    -- regardless of coupon redemption activity.
    select *
    from {{ ref('stg_dunnhumby__household_campaigns') }}

),

campaigns as (

    -- Campaign metadata, including campaign type,
    -- start day, and end day.
    select *
    from {{ ref('stg_dunnhumby__campaigns') }}

),

coupon_redemptions as (

    -- Individual coupon redemption records.
    select *
    from {{ ref('stg_dunnhumby__coupon_redemptions') }}

),

redemption_summary as (

    -- Aggregate redemption records to the household-campaign grain
    -- before joining to prevent fan-out and inflated metrics.
    select
        household_key,
        campaign,

        -- Total number of recorded coupon redemptions.
        count(*) as redemption_count,

        -- Earliest recorded redemption day.
        min(day_number) as first_redemption_day

    from coupon_redemptions

    group by household_key, campaign

)

select
    -- Composite key defining the model grain.
    hc.household_key,
    hc.campaign,

    -- Campaign metadata.
    c.description as campaign_type,
    c.start_day,
    c.end_day,

    -- Assign zero when no matching redemption records exist.
    coalesce(rs.redemption_count, 0) as redemption_count,

    -- Preserve NULL when no redemption has been recorded.
    rs.first_redemption_day,

    -- Indicates whether at least one redemption was recorded.
    coalesce(rs.redemption_count, 0) > 0 as has_redeemed,

    -- Inclusive campaign duration, counting both start and end days.
    c.end_day - c.start_day + 1 as campaign_length_days,

    -- Full transaction coverage requires both campaign boundaries
    -- to fall within the observed transaction period.
    (
        c.start_day >= 1
        and c.end_day <= {{ var('last_transaction_day') }}
    ) as has_full_transaction_coverage

from household_campaigns as hc

-- Preserve all household-campaign assignments,
-- even if matching campaign metadata is unavailable.
left join campaigns as c
    on hc.campaign = c.campaign

-- Join pre-aggregated redemption metrics using the composite key
-- to preserve the intended grain and retain non-redeemers.
left join redemption_summary as rs
    on hc.household_key = rs.household_key
    and hc.campaign = rs.campaign