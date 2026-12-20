"""Extract watermark and column-map logic (no database needed)."""
from datetime import datetime
from decimal import Decimal

from elt import extract
from elt.settings import TABLES

ORDERS_MAP = {c: c for c in TABLES["orders"]["columns"]}


def test_query_uses_mapped_column_and_watermark_parameter():
    mapping = {**ORDERS_MAP, "amount": "total_amount"}
    sql = extract.build_query("orders", mapping)
    assert "[total_amount] AS [amount]" in sql
    assert "WHERE [updated_at] >= %s" in sql


def test_missing_columns_detects_a_rename():
    mapping = dict(ORDERS_MAP)
    present = {"id", "customer_id", "total_amount", "status", "updated_at"}
    assert extract.missing_columns("orders", present, mapping) == ["amount"]


def test_to_arrow_follows_the_declared_schema():
    rows = [(1, 7, Decimal("19.90"), "paid", datetime(2026, 1, 1, 12, 0))]
    table = extract.to_arrow("orders", rows)
    assert table.num_rows == 1
    assert table.schema.names == list(TABLES["orders"]["columns"])
