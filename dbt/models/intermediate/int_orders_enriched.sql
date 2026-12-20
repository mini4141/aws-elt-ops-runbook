select
    o.order_id,
    o.customer_id,
    c.customer_name,
    c.country,
    o.amount,
    o.status,
    o.updated_at
from {{ ref('stg_orders') }} o
join {{ ref('stg_customers') }} c using (customer_id)
