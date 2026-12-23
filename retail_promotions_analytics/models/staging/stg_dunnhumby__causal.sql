WITH source AS (

    SELECT *
    FROM {{ source('bronze', 'causal_data') }}

),

renamed AS (

    SELECT
        PRODUCT_ID AS product_id,
        STORE_ID AS store_id,
        WEEK_NO AS week_no,
        display,
        mailer
    FROM source

)

SELECT *
FROM renamed