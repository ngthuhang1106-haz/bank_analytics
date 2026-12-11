select
      cast(customer_id as integer) as customer_id
    , name as customer_name
    , gender
    , cast(date_of_birth as date) as date_of_birth
    , city
    , state
    , cast(phone as varchar) as phone_number
    , email
    , occupation
    , cast(annual_income as decimal(14,2)) as annual_income
    , cast (join_date as date) as join_date
    , cast(credit_score as integer) as credit_score
from {{ source('raw', 'customers') }}