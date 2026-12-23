WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'campaign_table') }}

),

renamed AS (

    SELECT
        household_key,
        CAMPAIGN AS campaign,
        DESCRIPTION AS description
    FROM source

)

SELECT *
FROM renamed