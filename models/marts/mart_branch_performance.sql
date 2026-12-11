-- One row per branch: how much money it looks after (FUA),
-- how many advisers it has, and how productive and efficient it is.

with branch_fua as (
    -- Ingredient 1: FUA and clients per branch (open accounts only)
    select
          branch_id
        , sum(balance)                  as total_fua
        , count(distinct customer_id)   as clients
    from {{ ref('stg_accounts') }}
    where account_status in ('Active', 'Dormant')
    group by branch_id
),

branch_staff as (
    -- Ingredient 2: advisers (Relationship Managers), headcount and staff cost per branch
    select
          branch_id
        , count(case when employee_role = 'Relationship Manager' then 1 end)  as advisers
        , count(*)                                                    as total_staff
        , sum(salary)                                                 as staff_cost
    from {{ ref('stg_employees') }}
    group by branch_id
),

joined as (
    -- Ingredient 3: put branch details, FUA and staff side by side
    select
          b.branch_id
        , b.branch_name
        , b.branch_city
        , b.branch_state
        , f.total_fua
        , f.clients
        , coalesce(s.advisers, 0)                     as advisers
        , coalesce(s.total_staff, 0)                  as total_staff
        , s.staff_cost
        , f.total_fua / nullif(s.advisers, 0)         as fua_per_adviser
        , f.clients   / nullif(s.advisers, 0)         as clients_per_adviser
        , 10000 * s.staff_cost / f.total_fua          as cost_to_fua_bps
    from {{ ref('stg_branches') }}  as b
    left join branch_fua            as f on b.branch_id = f.branch_id
    left join branch_staff          as s on b.branch_id = s.branch_id
)

-- Final: add rankings with window functions
select
      *
    , rank() over (order by fua_per_adviser desc nulls last)   as adviser_productivity_rank
    , rank() over (order by total_fua desc)                    as fua_rank
    , round(100 * total_fua / sum(total_fua) over (), 2)       as pct_of_total_fua
from joined