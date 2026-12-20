select
    id as order_id,
    customer_id,
    cast(amount as decimal(12, 2)) as amount,
    status,
    updated_at
from {{ source('raw', 'orders') }}
