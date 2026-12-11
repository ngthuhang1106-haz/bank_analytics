select
      cast(transaction_id as integer)     as transaction_id
    , cast(account_id as integer)         as account_id
    , cast(txn_date as date)              as txn_date
    , txn_type
    , cast(amount as decimal(14,2))       as amount
    , channel
    , merchant_category
from {{ source('raw', 'transactions') }}