-- Reconciliation control: total client funds must be identical whether we
-- add them up by branch or by client. If not, a join has dropped or duplicated money.

with by_branch as (
    select sum(total_fua) as fua from {{ ref('mart_branch_performance') }}
),

by_client as (
    select sum(total_fua) as fua from {{ ref('mart_clients') }}
)

select
      b.fua             as fua_by_branch
    , c.fua             as fua_by_client
    , b.fua - c.fua     as difference
from by_branch as b
cross join by_client as c
where abs(b.fua - c.fua) > 0.01