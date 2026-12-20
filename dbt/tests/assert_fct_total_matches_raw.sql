-- Singular test: the sum of fct_orders equals the sum of elt_raw.orders (both current-state).
select f.total as fct_total, r.total as raw_total
from (select sum(amount) as total from {{ ref('fct_orders') }}) f
cross join (select sum(amount) as total from {{ source('raw', 'orders') }}) r
where f.total <> r.total
