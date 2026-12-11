select
      cast(ticket_id as integer)          as ticket_id
    , cast(customer_id as integer)        as customer_id
    , issue_type
    , cast(date_opened as date)           as date_opened
    , cast(date_resolved as date)         as date_resolved
    , status                              as ticket_status
    , cast(satisfaction_score as integer) as satisfaction_score
from {{ source('raw', 'support_tickets') }}
