select 
      employee_id
    , name as employee_name
    , role as employee_role
    , branch_id
    , cast(hire_date as date) as hire_date
    , salary
from {{ source('raw', 'employees') }}