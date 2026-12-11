select
      cast(payment_id as integer)                 as payment_id
    , cast(loan_id as integer)                    as loan_id
    , cast(payment_date as date)                  as payment_date
    , cast(amount_paid as decimal(14,2))          as amount_paid
    , cast(principal_component as decimal(14,2))  as principal_component
    , cast(interest_component as decimal(14,2))   as interest_component
    , cast(late_payment_flag as boolean)          as is_late_payment
from {{ source('raw', 'loan_payments') }}