select
      cast(account_id as integer)         as account_id
    , cast(customer_id as integer)        as customer_id
    , cast(branch_id as integer)          as branch_id
    , account_type
    , cast(balance as decimal(14,2))      as balance
    , cast(open_date as date)             as open_date
    , status                              as account_status
from {{ source('raw', 'accounts') }}