// Headless screenshots for the proof folder. Usage: node capture.mjs <outdir> <file.png:shot>...
// Env: AIRFLOW_URL GRAFANA_URL DOCS_URL ADMIN_USER AIRFLOW_PASSWORD GRAFANA_PASSWORD CHROME_PATH
import { chromium } from "playwright-core";
import fs from "node:fs";

const [outdir, ...shots] = process.argv.slice(2);
fs.mkdirSync(outdir, { recursive: true });
const e = process.env;
const browser = await chromium.launch({ executablePath: e.CHROME_PATH, headless: true });
const page = await (await browser.newContext({ viewport: { width: 1500, height: 900 } })).newPage();
let file = "";
const out = () => `${outdir}/${file}`;

async function airflowLogin() {
  await page.goto(`${e.AIRFLOW_URL}/login/`);
  await page.fill('input[name="username"]', e.ADMIN_USER);
  await page.fill('input[name="password"]', e.AIRFLOW_PASSWORD);
  await page.click('input[type="submit"]');
  await page.waitForLoadState("networkidle");
}
async function grafanaLogin() {
  await page.goto(`${e.GRAFANA_URL}/login`);
  await page.fill('input[name="user"]', e.ADMIN_USER);
  await page.fill('input[name="password"]', e.GRAFANA_PASSWORD);
  await page.click('button[type="submit"]');
  await page.waitForLoadState("networkidle");
}

for (const pair of shots) {
  const [fileName, shot] = pair.split(":");
  file = fileName;
  if (shot === "airflow-dag") {
    await airflowLogin();
    // Show the newest green run: the graph then shows every task of the pipeline succeeding.
    const runId = await page.evaluate(async () => {
      const r = await fetch("/api/v1/dags/orders_elt/dagRuns?state=success&order_by=-start_date&limit=1");
      const body = await r.json();
      return body.dag_runs?.[0]?.dag_run_id ?? "";
    });
    const query = runId ? `?dag_run_id=${encodeURIComponent(runId)}&tab=graph` : "/graph";
    await page.goto(runId ? `${e.AIRFLOW_URL}/dags/orders_elt/grid${query}` : `${e.AIRFLOW_URL}/dags/orders_elt/graph`);
    await page.waitForTimeout(6000);
    await page.screenshot({ path: out() });
  } else if (shot === "grafana-elt") {
    await grafanaLogin();
    await page.goto(`${e.GRAFANA_URL}/d/elt-ops/elt-operations?orgId=1&refresh=5s&from=now-30m&to=now&kiosk`);
    await page.waitForTimeout(9000);
    await page.screenshot({ path: out() });
  } else if (shot === "alert-firing") {
    await grafanaLogin();
    await page.goto(`${e.GRAFANA_URL}/alerting/list?view=list`);
    await page.waitForTimeout(5000);
    await page.getByText("ELT", { exact: true }).first().click().catch(() => {});
    await page.waitForTimeout(3000);
    await page.screenshot({ path: out() });
  } else if (shot === "dbt-docs") {
    await page.goto(`${e.DOCS_URL}/index.html#!/model/model.orders_elt.fct_orders`);
    await page.waitForTimeout(5000);
    await page.screenshot({ path: out() });
  } else if (shot === "ci") {
    await page.goto(e.CI_URL);
    await page.waitForTimeout(4000);
    await page.screenshot({ path: out() });
  } else {
    throw new Error(`unknown shot ${shot}`);
  }
}
await browser.close();
