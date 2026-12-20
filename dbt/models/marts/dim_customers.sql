select
    c.customer_id,
    c.customer_name,
    c.country,
    count(o.order_id) as orders_count,
    coalesce(sum(case when o.status <> 'cancelled' then o.amount end), 0) as lifetime_value,
    max(o.updated_at) as last_order_at,
    {{ days_since('max(o.updated_at)') }} as days_since_last_order
from {{ ref('stg_customers') }} c
left join {{ ref('fct_orders') }} o using (customer_id)
group by 1, 2, 3
