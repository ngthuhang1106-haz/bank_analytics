select
      cast(loan_id as integer)            as loan_id
    , cast(customer_id as integer)        as customer_id
    , cast(branch_id as integer)          as branch_id
    , loan_type
    , cast(loan_amount as decimal(14,2))  as loan_amount
    , cast(interest_rate as decimal(5,2)) as interest_rate
    , cast(term_months as integer)        as term_months
    , cast(start_date as date)            as start_date
    , status                              as loan_status
from {{ source('raw', 'loans') }}