# Takes the screen samples of images/ with a headless Chrome, from the Redmine that reset.sh
# started. The arguments are the names of the pictures (see tools/README.md).
import os
import sys
from playwright.sync_api import sync_playwright

BASE = "http://127.0.0.1:3000"
P = "/projects/ecommerce"
D = "basis_date=2026-12-16"
OUT = os.environ.get("EVM_SHOT_OUT", "/home/claude/shot/png/")  # ends with "/"

# Log in as the administrator of the sample data.
def login(page):
    page.goto(BASE + "/login")
    page.fill("#username", "admin")
    page.fill("#password", "admin1234")
    page.click("#login-submit")
    page.wait_for_load_state("networkidle")

# Open a page and wait until it is drawn (the charts are loaded after the page).
def go(page, url):
    page.goto(BASE + url)
    page.wait_for_load_state("networkidle")
    page.wait_for_timeout(800)

# Open or close the box of the options (its title switches it).
def open_options(page):
    page.click("#options legend")
    page.wait_for_timeout(300)

# A page of a breakdown (by version, assignee, ...): choose items of the list `field` (all,
# or those at the positions `pick`), with the chart when `chart` is true, and apply.
def breakdown(page, path, field, chart, pick=None):
    go(page, f"{P}/{path}?{D}")
    open_options(page)
    values = page.eval_on_selector_all(f"#{field} option", "os => os.map(o => o.value)")
    page.select_option(f"#{field}", values if pick is None else [values[i] for i in pick])
    if chart:
        page.check("#display_chart")
    page.click("p.buttons a.icon-checked")
    page.wait_for_load_state("networkidle")
    page.wait_for_timeout(1200)
    open_options(page)

# Show a tab of the trend section of the main page; returns the box of the section.
def trend(page, tab):
    go(page, f"{P}/evms?{D}")
    page.click(f"label[for=TAB-0{tab}]")
    page.wait_for_timeout(1200)
    return page.locator(".evm-section-trend").bounding_box()

jobs = sys.argv[1:]
with sync_playwright() as p:
    browser = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
    page = browser.new_page(viewport={"width": 1920, "height": 1010}, device_scale_factor=1, locale="en-US")
    login(page)
    for name in jobs:
        if name == "screenshot_main1":
            go(page, f"{P}/evms?{D}")
            bottom = page.locator(".evm-section-status").bounding_box()
            page.screenshot(path=OUT + name + ".png", clip={"x": 0, "y": 0, "width": 1920, "height": bottom["y"] + bottom["height"] + 16})
        elif name in ("screenshot_main2", "screenshot_main3", "screenshot_main4", "screenshot_main_es"):
            tab = {"screenshot_main2": 1, "screenshot_main3": 2, "screenshot_main4": 3, "screenshot_main_es": 4}[name]
            box = trend(page, tab)
            page.screenshot(path=OUT + name + ".png", full_page=True,
                            clip={"x": 0, "y": box["y"] - 16, "width": 1920, "height": box["height"] + 32})
        elif name == "screenshot_explanation":
            # the dialog of the explanation of the terms, opened from the top right of the main page
            go(page, f"{P}/evms?{D}")
            page.click("a[data-evm-dialog-open=evm-explanation]")
            page.wait_for_timeout(600)
            page.screenshot(path=OUT + name + ".png")
        elif name == "screenshot_main5":
            # two days later than the other pictures, when both lists have issues
            go(page, f"{P}/evmincompletes?basis_date=2026-12-18")
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_overrun":
            go(page, f"{P}/evmoverruns?{D}")
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_version":
            breakdown(page, "evmversions", "selected_version_id", True, pick=[0])
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_assignee":
            breakdown(page, "evmassignees", "selected_assignee_id", False, pick=[2, 3, 4])
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_parent_issue":
            breakdown(page, "evmparentissues", "selected_parent_issue_id", True, pick=[0, 1])
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_tracker":
            breakdown(page, "evmtrackers", "selected_tracker_id", False, pick=[0, 1])
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_new_baseline":
            # the based-on date is today by default: the date of the other pictures is given
            go(page, f"{P}/evmbaselines/new")
            page.fill("#evmbaseline_subject", "Re-plan (12/16)")
            page.fill("#evmbaseline_based_on", "2026-12-16")
            page.fill("#evmbaseline_description", "Added: the rounding bug (4h) and performance tuning (12h). "
                      "The payment gateway needs 4h more.")
            page.wait_for_timeout(300)
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_history_baseline":
            go(page, f"{P}/evmbaselines")
            page.screenshot(path=OUT + name + ".png", full_page=True)
        elif name == "screenshot_common_setting":
            # the setting that sample_data.rb made: the only one of the database
            go(page, f"{P}/evmsettings/1/edit")
            page.screenshot(path=OUT + name + ".png", full_page=True)
        print(name, page.title(), flush=True)
    browser.close()
