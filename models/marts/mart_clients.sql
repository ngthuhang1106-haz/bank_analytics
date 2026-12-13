-- One row per client: how much money they hold with us, how many products
-- they use, how recently they were active, and whether they are at risk of leaving.

with accounts as (
    -- Money and account status per client
    select
          customer_id
        , count(case when account_status in ('Active', 'Dormant') then 1 end)             as open_accounts
        , count(case when account_status = 'Dormant' then 1 end)                          as dormant_accounts
        , count(case when account_status = 'Closed' then 1 end)                           as closed_accounts
        , sum(case when account_status in ('Active', 'Dormant') then balance else 0 end)  as total_fua
        , sum(case when account_status = 'Dormant' then balance else 0 end)               as dormant_fua
    from {{ ref('stg_accounts') }}
    group by customer_id
),

cards as (
    select customer_id, count(*) as cards
    from {{ ref('stg_cards') }}
    group by customer_id
),

loans as (
    select customer_id, count(*) as loans
    from {{ ref('stg_loans') }}
    group by customer_id
),

last_activity as (
    -- Most recent transaction on any of the client's accounts
    select
          a.customer_id
        , max(t.txn_date) as last_txn_date
    from {{ ref('stg_transactions') }} as t
    join {{ ref('stg_accounts') }}     as a
        on t.account_id = a.account_id
    group by a.customer_id
),

as_of as (
    -- "Today" for this dataset = the last date we have transactions for
    select max(txn_date) as as_of_date from {{ ref('stg_transactions') }}
),

tickets as (
    select
          customer_id
        , count(*)                  as support_tickets
        , min(satisfaction_score)   as worst_satisfaction
    from {{ ref('stg_support_tickets') }}
    group by customer_id
),

combined as (
    select
          c.customer_id
        , c.occupation
        , c.state                                                       as customer_state
        , c.credit_score
        , c.annual_income
        , coalesce(a.open_accounts, 0)                                  as open_accounts
        , coalesce(a.dormant_accounts, 0)                               as dormant_accounts
        , coalesce(a.closed_accounts, 0)                                as closed_accounts
        , coalesce(a.total_fua, 0)                                      as total_fua
        , coalesce(a.dormant_fua, 0)                                    as dormant_fua
        , coalesce(k.cards, 0)                                          as cards
        , coalesce(l.loans, 0)                                          as loans
        , coalesce(a.open_accounts, 0) + coalesce(k.cards, 0)
              + coalesce(l.loans, 0)                                    as products_held
        , la.last_txn_date
        , date_diff('month', la.last_txn_date, o.as_of_date)            as months_since_last_txn
        , coalesce(t.support_tickets, 0)                                as support_tickets
        , t.worst_satisfaction
    from {{ ref('stg_customers') }}  as c
    left join accounts       as a  on c.customer_id = a.customer_id
    left join cards          as k  on c.customer_id = k.customer_id
    left join loans          as l  on c.customer_id = l.customer_id
    left join last_activity  as la on c.customer_id = la.customer_id
    left join tickets        as t  on c.customer_id = t.customer_id
    cross join as_of         as o
)

select
      *

    -- Retention status: the order of the WHEN lines matters (first match wins)
    , case
          when open_accounts = 0 and closed_accounts = 0    then 'No deposit account'
          when open_accounts = 0                            then 'Lost'
          when dormant_accounts = open_accounts             then 'At risk'
          when last_txn_date is null                        then 'At risk'
          when months_since_last_txn >= 12                  then 'At risk'
          else 'Active'
      end                                                                   as retention_status

    -- Value tier: rank clients by money held, split into 10 equal groups
    , ntile(10) over (order by total_fua desc)                               as fua_decile
    , case
          when ntile(10) over (order by total_fua desc) = 1        then '1. Top 10%'
          when ntile(10) over (order by total_fua desc) <= 5       then '2. Next 40%'
          else                                                          '3. Bottom 50%'
      end                                                                   as value_tier
from combined