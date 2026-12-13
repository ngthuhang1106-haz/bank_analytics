-- Net flows must always equal inflows minus outflows.

select *
from {{ ref('mart_monthly_flows') }}
where abs(net_flows - (inflows - outflows)) > 0.01