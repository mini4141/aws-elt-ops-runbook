{{ config(materialized='incremental', unique_key='order_id', incremental_strategy='delete+insert') }}

select
    order_id,
    customer_id,
    country,
    amount,
    status,
    updated_at
from {{ ref('int_orders_enriched') }}
{% if is_incremental() %}
{#- A backfill run reprocesses from the start of its interval; a normal run continues from the newest row. -#}
where updated_at >= coalesce(nullif('{{ env_var("BACKFILL_FROM", "") }}', '')::timestamp, (select max(updated_at) from {{ this }}))
{% endif %}
