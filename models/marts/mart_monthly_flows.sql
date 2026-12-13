-- One row per branch per month: client money in, money out, and net flows.
-- Net flows follow the platform definition: client-driven movements only.
-- Interest and fees are tracked separately because clients don't choose them.

with transactions as (
    select
          t.transaction_id
        , t.account_id
        , a.branch_id
        , cast(date_trunc('month', t.txn_date) as date)  as flow_month
        , t.txn_type
        , t.amount
    from {{ ref('stg_transactions') }}  as t
    join {{ ref('stg_accounts') }}      as a
        on t.account_id = a.account_id
),

monthly as (
    select
          branch_id
        , flow_month
        , sum(case when txn_type in ('Deposit', 'Transfer In')     then amount else 0 end) as inflows
        , sum(case when txn_type in ('Withdrawal', 'Transfer Out') then amount else 0 end) as outflows
        , sum(case when txn_type = 'Interest Credit'               then amount else 0 end) as interest_credited
        , sum(case when txn_type = 'Fee Debit'                     then amount else 0 end) as fees_charged
        , count(*)                                                                        as transactions
        , count(distinct account_id)                                                      as active_accounts
    from transactions
    group by branch_id, flow_month
),

with_net as (
    select
          m.*
        , inflows - outflows as net_flows
    from monthly as m
)

select
      w.flow_month
    , w.branch_id
    , b.branch_name
    , b.branch_state
    , w.inflows
    , w.outflows
    , w.net_flows
    , w.interest_credited
    , w.fees_charged
    , w.transactions
    , w.active_accounts

    -- Window functions, calculated separately for each branch (partition by)
    , lag(w.net_flows) over (partition by w.branch_id order by w.flow_month)          as prev_month_net_flows
    , sum(w.net_flows) over (partition by w.branch_id order by w.flow_month)          as cumulative_net_flows
    , avg(w.net_flows) over (
          partition by w.branch_id
          order by w.flow_month
          rows between 2 preceding and current row
      )                                                                               as rolling_3m_net_flows
from with_net as w
join {{ ref('stg_branches') }} as b
    on w.branch_id = b.branch_id