#!/usr/bin/env python3
"""Capture screenshots of the running app (headless Chrome) for the test evidence (needs: pip install playwright && playwright install chromium)."""
import subprocess, sys, os, datetime, requests
from playwright.sync_api import sync_playwright
from bs4 import BeautifulSoup
BASE = "http://127.0.0.1:8080"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else f"{ROOT}/docs/screenshots"
os.makedirs(OUT, exist_ok=True)
PW = "DonateTrack#2026"
TODAY = datetime.date.today().isoformat()

for f in ("01_schema.sql", "02_sample_data.sql", "03_functions.sql", "04_procedures.sql", "05_triggers.sql", "06_app_user.sql"):
    subprocess.run(["mysql", "-uroot"], stdin=open(f"{ROOT}/database/{f}"), check=True, capture_output=True)

def login(u):
    s = requests.Session()
    t = BeautifulSoup(s.get(f"{BASE}/login.php").text, "html.parser").find("input", {"name": "csrf"})["value"]
    s.post(f"{BASE}/login.php", data={"username": u, "password": PW, "csrf": t})
    return s

def tok(s):
    return BeautifulSoup(s.get(f"{BASE}/donor_form.php").text, "html.parser").find("input", {"name": "csrf"})["value"]

pw = sync_playwright().start()
page = pw.chromium.launch().new_page(viewport={"width": 1280, "height": 500})

def shot(name, html, h=0):
    html = html.replace("<head>", f'<head><base href="{BASE}/">', 1)
    p = f"/tmp/{name}.html"
    open(p, "w").write(html)
    page.goto(f"file://{p}", wait_until="networkidle")
    page.screenshot(path=f"{OUT}/{name}.png", full_page=True)
    print("saved", name)

anon = requests.Session()
shot("01_login", anon.get(f"{BASE}/login.php").text, 520)
c = login("coordinator"); v = login("volunteer1"); d = login("donor1")
shot("02_dashboard", c.get(f"{BASE}/dashboard.php").text, 820)
shot("03_donors", c.get(f"{BASE}/donors.php").text, 900)
t = tok(v)
shot("04_record_validation_error", v.post(f"{BASE}/donation_form.php", data={"csrf": t, "donor_id": 4, "category_id": 1, "quantity": "0", "donation_date": TODAY, "notes": ""}).text, 820)
shot("05_donations_filtered", c.get(f"{BASE}/donations.php?status=VERIFIED&sort=quantity&dir=desc").text, 700)
t = tok(v)
shot("15_procedure_record", v.post(f"{BASE}/donation_form.php", data={"csrf": t, "donor_id": 4, "category_id": 1, "quantity": "90", "donation_date": TODAY, "notes": "Demo record"}).text)
nid = 17
t = tok(c)
def act(**k): return c.post(f"{BASE}/donation_action.php", data={"csrf": t, "donation_id": nid, **k}).text
shot("16_verify_trigger_audit", act(action="verify"))
rel = dict(action="distribute", recipient_name="Barangay Lahug Relief Desk", recipient_area="Lahug", distribution_date=TODAY, remarks="")
shot("07_over_distribution_rejected", act(quantity="999", **rel))
shot("06_donation_detail", act(quantity="40", **rel))
shot("08_distribution_saved", act(quantity="50", **rel))
shot("17_audit_trail", c.get(f"{BASE}/audit.php").text)
shot("18_reports", c.get(f"{BASE}/reports.php").text)
shot("09_category_totals", c.get(f"{BASE}/report_totals.php?from=2026-10-01&to={TODAY}").text, 640)
shot("10_categories", c.get(f"{BASE}/categories.php").text, 640)
shot("11_users", c.get(f"{BASE}/users.php").text, 640)
shot("12_access_denied_403", v.get(f"{BASE}/users.php").text, 420)
shot("13_donor_my_donations", d.get(f"{BASE}/my_donations.php").text, 420)
shot("14_donor_form", c.get(f"{BASE}/donor_form.php").text, 700)
