WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'campaign_desc') }}

),

renamed AS (

    SELECT
        DESCRIPTION AS description,
        CAMPAIGN AS campaign,
        START_DAY AS start_day,
        END_DAY AS end_day
    FROM source

)

SELECT *
FROM renamed