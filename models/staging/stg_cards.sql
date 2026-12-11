select
      cast(card_id as integer)            as card_id
    , cast(customer_id as integer)        as customer_id
    , cast(account_id as integer)         as account_id
    , card_type
    , cast(issue_date as date)            as issue_date
    , cast(expiry_date as date)           as expiry_date
    , cast(credit_limit as decimal(14,2)) as credit_limit
    , status                              as card_status
from {{ source('raw', 'cards') }}