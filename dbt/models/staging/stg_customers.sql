select
    id as customer_id,
    name as customer_name,
    country,
    updated_at
from {{ source('raw', 'customers') }}
