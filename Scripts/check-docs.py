"""Check the guide's local links and shared Observation example, offline."""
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


# Readers paste these two excerpts together. Keep them in step with the file CI builds.
def excerpt(page, marker):
    sections = (root / page).read_text(encoding="utf-8").split("```swift\n")[1:]
    code, = (part.split("```")[0] for part in sections if marker in part.split("```")[0])
    return code.strip()


def swift_lines(code):
    # The runnable version conditionally imports SwiftUI and includes a CLI driver.
    return [line.strip() for line in code.splitlines() if line.strip()
            and line.strip() not in {"#if canImport(SwiftUI)", "#endif", "import SwiftUI"}]


source = (root / "Examples/ImportProgress.swift").read_text(encoding="utf-8")
example = source[source.index("import Observation"):source.index("@main")]
combined = excerpt("STYLE_GUIDE.md", "actor ImportDomain") + "\n" + excerpt("APPLE.md", "struct ImportStatus")
if swift_lines(combined) != swift_lines(example):
    raise SystemExit("Keep both import excerpts in sync with Examples/ImportProgress.swift.")
print("The two import excerpts match the runnable example.")
