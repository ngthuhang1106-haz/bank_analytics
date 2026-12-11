{{ config(severity = 'warn') }}

select
      payment_id
    , amount_paid
    , principal_component
    , interest_component
    , amount_paid - (principal_component + interest_component) as difference
from {{ ref('stg_loan_payments') }}
where abs(amount_paid - (principal_component + interest_component)) > 0.01