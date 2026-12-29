"""Opens the built web app in Chrome and waits until Flutter has drawn it.

Fails on a crash while starting. Saves a picture of the first screen.
"""
import sys

from playwright.sync_api import sync_playwright

url, picture = sys.argv[1:3]
problems = []
with sync_playwright() as p:
    browser = p.chromium.launch(
        channel="chrome", args=["--enable-unsafe-swiftshader"])
    page = browser.new_page(viewport={"width": 1280, "height": 800})
    page.on("pageerror", lambda e: problems.append(str(e)))
    page.on("console", lambda m: print(m.type, m.text))
    page.goto(url)
    page.wait_for_selector(
        "flutter-view, flt-glass-pane", state="attached", timeout=90000)
    page.wait_for_timeout(8000)
    page.screenshot(path=picture)
    browser.close()
if problems:
    sys.exit("The app crashed while starting:\n" + "\n".join(problems))
