{{ config(severity = 'warn') }}
select a.account_id, a.customer_id, a.open_date, c.join_date
from {{ ref('stg_accounts') }} as a 
join {{ ref('stg_customers') }} as c 
    on a.customer_id = c.customer_id 
where a.open_date < c.join_date