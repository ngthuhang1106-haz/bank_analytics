select
      cast(card_txn_id as integer)        as card_txn_id
    , cast(card_id as integer)            as card_id
    , cast(txn_date as date)              as txn_date
    , merchant_category
    , cast(amount as decimal(14,2))       as amount
    , cast(is_fraud as boolean)           as is_fraud
from {{ source('raw', 'card_transactions') }}