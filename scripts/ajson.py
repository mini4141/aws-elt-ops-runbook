"""Read Airflow CLI output on stdin (log lines before the JSON) and print only the JSON document."""
import json
import re
import sys

text = sys.stdin.read()
m = re.search(r"\[\s*(\{|\])", text)
doc, _ = json.JSONDecoder().raw_decode(text[m.start():])
print(json.dumps(doc))
