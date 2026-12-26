"""Check local pages, dated catalogues and no-script navigation."""
from pathlib import Path
import re
import shutil
import sys
from urllib.parse import urlsplit

from playwright.sync_api import expect, sync_playwright


ROOT = Path(__file__).resolve().parents[1]
BASE = sys.argv[1].rstrip("/")
pages = {"/" + p.stem: p.read_text() for p in (ROOT / "content").glob("*.md")}
slugs = re.findall(r"\]\(/?([\w-]+)\)", pages["/albums"])
reviews = {"/" + slug: re.search(r"(?m)^date:\s*(.+)", pages["/" + slug])[1] for slug in slugs}


def check_catalogue(page, year=None):
    visible = [url for url in reviews if not year or reviews[url][:4] <= year]
    visible.sort(key=reviews.get, reverse=True)
    actual = page.locator(".track").evaluate_all("links => links.map(a => a.pathname)")
    assert actual == visible, (year, actual, visible)


with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=shutil.which("chromium"))
    errors = []
    titles = set()
    found = {"/"}
    page = browser.new_page(java_script_enabled=False)
    page.on("response", lambda response: errors.append(response.url) if response.status >= 400 else None)
    for path in ["/", *pages]:
        assert page.goto(BASE + path).ok, path
        assert page.title() not in titles, path
        titles.add(page.title())
        expect(page.locator("main h1")).to_have_count(1)
        for link in page.locator("a[href]").evaluate_all("links => links.map(a => a.href)"):
            if link.startswith(BASE + "/"):
                found.add(urlsplit(link).path)
        if path == "/albums":
            check_catalogue(page)
        if path in reviews:
            assert page.locator(".cover").get_attribute("src") == "/static/art" + path + ".webp"
    assert set(pages) <= found, set(pages) - found
    for path in found - set(pages):
        assert page.goto(BASE + path).ok, path
        if path.startswith("/albums/"):
            check_catalogue(page, path.split("/")[-1])
    assert not errors, errors
    for path in ("/not-a-review", "/albums/not-a-year"):
        assert page.request.get(BASE + path).status == 404
    print("PASS", len(pages), "Markdown pages and", len(found), "routes without scripts")
    page.close()

    for width in (1440, 1024, 820, 390, 320):
        page = browser.new_page(viewport={"width": width, "height": 920})
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.on("response", lambda r: errors.append(r.url) if r.status >= 400 else None)
        for path in ("/", "/albums", "/upcoming-releases", "/beyond-the-sleeve", *reviews):
            assert page.goto(BASE + path).ok
            page.evaluate("document.fonts.ready")
            page.evaluate("Promise.all([...document.images].map(i => {i.loading='eager';return i.decode()}))")
            assert page.evaluate("document.documentElement.scrollWidth <= innerWidth"), (width, path)
        page.goto(BASE + "/")
        expect(page.get_by_role("link", name="Join the conversation")).to_have_attribute(
            "href", "https://web.libera.chat/#paren.works")
        page.get_by_role("link", name="Read the review").click()
        expect(page).to_have_url(BASE + max(reviews, key=reviews.get))
        page.get_by_role("link", name="Albums", exact=True).click()
        check_catalogue(page)
        search = page.get_by_role("searchbox")
        search.fill("boards OF canada")
        expect(page.locator(".track:visible")).to_have_count(1)
        search.fill("no such record")
        expect(page.locator("#count")).to_contain_text("No matching reviews")
        search.clear()
        page.get_by_role("link", name="Through 2024").click()
        check_catalogue(page, "2024")
        page.go_back()
        check_catalogue(page)
        assert not errors, errors
        page.close()
        print("PASS", width)
    browser.close()
