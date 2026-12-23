WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'hh_demographic') }}

),

renamed AS (

    SELECT
        household_key,
        classification_1,
        classification_2,
        classification_3,
        HOMEOWNER_DESC AS homeowner_desc,
        classification_5,
        classification_4,
        KID_CATEGORY_DESC AS kid_category_desc
    FROM source

)

SELECT *
FROM renamed