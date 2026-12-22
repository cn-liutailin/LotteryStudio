"""Optional browser integration test. Run from the repository root against the shipped demo configuration."""
import json
import os
import tempfile
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
from threading import Thread

from PIL import Image
from playwright.sync_api import sync_playwright
from pyzbar.pyzbar import decode


def main(root, playwright):
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), SimpleHTTPRequestHandler)
    Thread(target=httpd.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{httpd.server_port}/web/"
    chrome = playwright.chromium.launch(executable_path=os.environ.get("CHROMIUM") or None)
    ctx = chrome.new_context(viewport={"width": 390, "height": 844}, is_mobile=True, has_touch=True)
    ctx.grant_permissions(["clipboard-read", "clipboard-write"])
    page = ctx.new_page()
    page.set_default_timeout(7000)
    vectors = json.loads(Path("tests/vectors.json").read_text(encoding="utf-8"))
    example = vectors[1]
    for address in [url, Path("web/index.html").resolve().as_uri()]:
        page.goto(address)
        page.wait_for_selector("#issue:enabled")
        assert page.locator('input[name="role"]').count()==0
        assert page.locator("#idlabel").inner_text()=="学工号"
        assert "年份" not in page.locator("#id").get_attribute("placeholder")
        page.fill("#name", "演示嘉宾 001")
        page.fill("#id", "2025000001")
        page.check("#verified")
        page.click("#issue")
        page.wait_for_selector('body[data-phase="attached"]')
        page.click("#tear")
        page.wait_for_selector('body[data-phase="free"]')
        page.wait_for_function("document.getAnimations().filter(a => a.effect.getTiming().iterations !== Infinity).length === 0")
        assert page.locator("#number").inner_text() == example["credential"]["ticket"]
        assert page.locator("#suffix").inner_text() == example["suffix"]
        page.screenshot(path=root/"ticket.png", full_page=True)
        for selector, name in [("#save", "receipt.png"), ("#go", "rehearsal.csv")]:
            with page.expect_download() as dl:
                page.click(selector)
            dl.value.save_as(root/name)
        for file in ["ticket.png", "receipt.png"]:
            assert decode(Image.open(root/file))[0].data.decode() == example["qr"]
        if address == url:
            page.click("#copy")
            page.wait_for_function("document.querySelector('#copyState').textContent.includes('已复制')")
            assert json.loads(page.evaluate("navigator.clipboard.readText()"))["id"]=="2025000001"
    page.goto(url+"entry.html")
    page.fill("#url", "https://example.org/LotteryStudio/")
    page.fill("#eid", "GALA-TEST")
    page.click("#make button:not([type])")
    with page.expect_download() as dl:
        page.click("#download")
    dl.value.save_as(root/"entry.png")
    assert decode(Image.open(root/"entry.png"))[0].data.decode() == "https://example.org/LotteryStudio/?event=GALA-TEST"
    page.goto(url+"?event=UNKNOWN")
    page.wait_for_selector("#err:not(:empty)")
    assert page.locator("#issue").is_disabled()
    chrome.close()
    httpd.shutdown()
    print("PASS browser, PNG, CSV, clipboard, ticket QR, entry QR")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        main(Path(tmp), pw)
