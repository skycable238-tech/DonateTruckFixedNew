# Browser click-through of every button (needs: pip install playwright; playwright install chromium; app on 127.0.0.1:8080)
import sys, datetime
from playwright.sync_api import sync_playwright
B="http://127.0.0.1:8080"; PW="DonateTrack#2026"; T=datetime.date.today().isoformat()
res=[]
def ok(n,c,extra=""): res.append((n,bool(c))); print(("PASS " if c else "FAIL ")+n+(" :: "+extra if (extra and not c) else ""))
with sync_playwright() as p:
    br=p.chromium.launch(); ctx=br.new_context(); pg=ctx.new_page()
    errs=[]; pg.on("pageerror",lambda e:errs.append(str(e))); pg.on("dialog",lambda d:d.accept())
    def login(u):
        pg.goto(B+"/logout.php"); pg.goto(B+"/login.php"); pg.fill("#username",u); pg.fill("#password",PW); pg.click("button")
    def alert(): 
        a=pg.locator(".alert"); return " | ".join(a.all_inner_texts()) if a.count() else ""
    login("coordinator"); ok("coord login",pg.url.endswith("dashboard.php"))
    # every nav link loads w/o 5xx
    for href in pg.eval_on_selector_all(".navbar-nav a","e=>e.map(x=>x.getAttribute('href'))"):
        r=pg.goto(B+"/"+href); ok("nav "+href, r.status==200, str(r.status))
    # ---- USERS add/edit/toggle/delete
    pg.goto(B+"/users.php"); pg.click("text=+ Add user")
    pg.fill("#username","tester1"); pg.fill("#full_name","Test Er"); pg.select_option("#role","VOLUNTEER"); pg.fill("#password","Passw0rd!"); pg.click("button:has-text('Save user')")
    ok("add user", "User created" in alert(), alert())
    pg.goto(B+"/users.php"); row=pg.locator("tr",has_text="tester1")
    row.locator("text=Edit").click(); pg.fill("#full_name","Test Edited"); pg.click("button:has-text('Save user')")
    ok("edit user", "User updated" in alert(), alert())
    row=pg.locator("tr",has_text="tester1"); row.locator("button:has-text('Deactivate')").click()
    ok("deactivate user", "status changed" in alert() and pg.locator("tr",has_text="tester1").locator("text=Inactive").count()==1, alert())
    pg.locator("tr",has_text="tester1").locator("button:has-text('Activate')").click()
    ok("activate user", pg.locator("tr",has_text="tester1").locator("text=Active").count()>=1)
    pg.click("text=+ Add user"); pg.fill("#username","tester1"); pg.fill("#full_name","Dup"); pg.fill("#password","Passw0rd!"); pg.click("button:has-text('Save user')")
    ok("duplicate username rejected", "already taken" in pg.content(), alert())
    pg.goto(B+"/users.php"); pg.locator("tr",has_text="tester1").locator("button:has-text('Delete')").click()
    ok("delete user", "User deleted" in alert() and pg.locator("tr",has_text="tester1").count()==0, alert())
    pg.locator("tr",has_text="coordinator").locator("button:has-text('Delete')").first.click()
    ok("cannot delete self", "cannot" in alert(), alert())
    pg.locator("tr",has_text="volunteer1").locator("button:has-text('Delete')").click()
    ok("delete user with donations blocked", "cannot be deleted" in alert() or "used by" in alert(), alert())
    # ---- CATEGORIES
    pg.goto(B+"/categories.php"); pg.click("text=+ Add category"); pg.fill("#category_name","Blankets"); pg.fill("#unit","pieces"); pg.click("button:has-text('Save category')")
    ok("add category","Category added" in alert(),alert())
    pg.locator("tr",has_text="Blankets").locator("text=Edit").click(); pg.fill("#description","Warm"); pg.click("button:has-text('Save category')")
    ok("edit category","Category updated" in alert(),alert())
    pg.locator("tr",has_text="Blankets").locator("button:has-text('Deactivate')").click(); ok("toggle category","status changed" in alert())
    pg.locator("tr",has_text="Blankets").locator("button:has-text('Delete')").click(); ok("delete category","Category deleted" in alert(),alert())
    pg.locator("tr",has_text="Rice").locator("button:has-text('Delete')").click(); ok("delete used category blocked","cannot be deleted" in alert(),alert())
    # ---- DONORS
    pg.goto(B+"/donors.php"); pg.click("text=+ Add donor"); pg.fill("#donor_name","Test Donor"); pg.fill("#email","t@example.com"); pg.click("button:has-text('Save donor')")
    ok("add donor","Donor added" in alert(),alert())
    pg.goto(B+"/donors.php?q=Test+Donor"); pg.locator("tr",has_text="Test Donor").locator("text=Edit").click(); pg.fill("#phone","0917"); pg.click("button:has-text('Save donor')"); ok("edit donor","Donor updated" in alert(),alert())
    pg.click("text=+ Add donor"); pg.fill("#donor_name","Dup"); pg.fill("#email","t@example.com"); pg.click("button:has-text('Save donor')"); ok("dup email rejected","already exists" in pg.content())
    pg.goto(B+"/donors.php?q=Test+Donor"); pg.locator("tr",has_text="Test Donor").locator("button:has-text('Deactivate')").click(); ok("toggle donor","status changed" in alert(),alert())
    pg.goto(B+"/donors.php?q=Test+Donor"); pg.locator("tr",has_text="Test Donor").locator("button:has-text('Delete')").click(); ok("delete donor","Donor deleted" in alert(),alert())
    pg.goto(B+"/donors.php?q=Maria"); pg.locator("tr",has_text="Maria").locator("button:has-text('Delete')").click(); ok("delete donor w/ donations blocked","cannot be deleted" in alert(),alert())
    # ---- DONATIONS full lifecycle
    pg.goto(B+"/donation_form.php"); pg.select_option("#donor_id",label="Ana Reyes"); pg.select_option("#category_id",label="Rice (kg)"); pg.fill("#quantity","40"); pg.fill("#notes","click test"); pg.click("button:has-text('Save as RECORDED')")
    ok("record donation","recorded with status RECORDED" in alert(),alert()); did=pg.url.split("id=")[-1]
    pg.click("text=Edit"); pg.fill("#quantity","50"); pg.click("button:has-text('Save as RECORDED')"); ok("edit donation","updated" in alert() and "50" in pg.content(),alert())
    pg.click("button:has-text('Verify')"); ok("verify","verified" in alert(),alert())
    pg.fill("#recipient_name","R1"); pg.fill("#recipient_area","Lahug"); pg.fill("#quantity","20"); pg.click("button:has-text('Save distribution')"); ok("partial distribute","PARTIAL" in alert(),alert())
    pg.fill("#recipient_name","R2"); pg.fill("#recipient_area","Apas"); pg.fill("#quantity","99"); pg.click("button:has-text('Save distribution')"); ok("over-distribute rejected","exceeds" in alert(),alert())
    pg.fill("#recipient_name","R2"); pg.fill("#recipient_area","Apas"); pg.fill("#quantity","30"); pg.click("button:has-text('Save distribution')"); ok("final distribute","DISTRIBUTED" in alert(),alert())
    ok("no edit/delete on distributed", pg.locator("text=Edit").count()==0 and pg.locator("button:has-text('Delete')").count()==0)
    # cancel + delete path
    pg.goto(B+"/donation_form.php"); pg.select_option("#donor_id",label="Ana Reyes"); pg.select_option("#category_id",label="Rice (kg)"); pg.fill("#quantity","5"); pg.click("button:has-text('Save as RECORDED')")
    pg.fill("#cancel_reason","oops"); pg.click("button:has-text('Cancel donation')"); ok("cancel","cancelled" in alert(),alert())
    pg.goto(B+"/donation_form.php"); pg.select_option("#donor_id",label="Ana Reyes"); pg.select_option("#category_id",label="Rice (kg)"); pg.fill("#quantity","5"); pg.click("button:has-text('Save as RECORDED')")
    pg.locator("form:has(input[value=delete]) button").click(); ok("delete donation","deleted" in alert(),alert())
    # list features
    pg.goto(B+"/donations.php"); pg.click("a.sort >> text=Quantity"); ok("sort link", "sort=quantity" in pg.url)
    pg.goto(B+"/donations.php?page=2"); ok("page 2", pg.locator("tbody tr").count()>0)
    pg.goto(B+"/report_totals.php?from=2026-01-01&to=2026-12-31"); ok("totals", pg.locator("tbody tr").count()>=6)
    # ---- volunteer & donor roles
    login("volunteer1"); ok("vol login",pg.url.endswith("dashboard.php"))
    r=pg.goto(B+"/users.php"); ok("vol 403 users",r.status==403)
    pg.goto(B+"/donation_form.php"); pg.select_option("#donor_id",label="Ana Reyes"); pg.select_option("#category_id",label="Rice (kg)"); pg.fill("#quantity","7"); pg.click("button:has-text('Save as RECORDED')"); ok("vol record","recorded" in alert(),alert())
    ok("vol has no verify", pg.locator("button:has-text('Verify')").count()==0)
    pg.click("text=Edit"); pg.fill("#quantity","8"); pg.click("button:has-text('Save as RECORDED')"); ok("vol edit own","updated" in alert(),alert())
    login("donor1"); ok("donor lands",pg.url.endswith("my_donations.php")); r=pg.goto(B+"/donations.php"); ok("donor 403",r.status==403)
    r=pg.goto(B+"/my_donations.php"); ok("donor sees rows", pg.locator("tbody tr").count()>0)
    login("volunteer3"); ok("inactive blocked","deactivated" in pg.content())
    ok("no JS errors", not errs, str(errs))
    br.close()
f=[n for n,c in res if not c]; print("\n%d/%d passed"%(len(res)-len(f),len(res))); print("FAILED:",f)
