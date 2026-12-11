select
      branch_id
    , branch_name
    , city as branch_city
    , state as branch_state
    , cast(opened_date as date) as opened_date
    , cast(ifsc_code as varchar) as ifsc_code
from {{ source('raw', 'branches') }}