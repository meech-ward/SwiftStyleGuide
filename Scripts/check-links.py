"""Check the guide's relative Markdown links and heading fragments, offline."""
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit

root = Path(__file__).resolve().parents[1]
ignored = {".git", ".build", ".swiftpm", "SwiftReviews", "xcuserdata", "DerivedData"}
headings = re.compile(r"^#{1,6} +(.+)$", re.MULTILINE)
links = re.compile(r"\]\(([^)\n]+)\)")


def anchors(path):
    used = set()
    for title in headings.findall(path.read_text(encoding="utf-8")):
        base = re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-")
        slug = base
        suffix = 0
        while slug in used:
            suffix += 1
            slug = f"{base}-{suffix}"
        used.add(slug)
    return used


def valid(page, url):
    relative = unquote(url.path)
    target = (page.parent / relative).resolve() if relative else page
    if not target.is_relative_to(root) or not target.exists():
        return False
    if url.fragment and target.suffix == ".md":
        return unquote(url.fragment) in anchors(target)
    return True


count = 0
broken = []
for page in sorted(root.rglob("*.md")):
    if ignored.intersection(page.relative_to(root).parts):
        continue
    for link in links.findall(page.read_text(encoding="utf-8")):
        url = urlsplit(link)
        if url.scheme in {"http", "https", "mailto"}:
            continue
        count += 1
        if not valid(page, url):
            broken.append(f"{page.relative_to(root)} -> {link}")

if broken:
    raise SystemExit("Broken local links\n" + "\n".join(broken))
print(f"Checked {count} local Markdown links and anchors.")
