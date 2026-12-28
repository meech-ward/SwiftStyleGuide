"""Check local links and Swift excerpts without network access."""
import argparse
from functools import cache
from pathlib import Path
import re
from string import Template
from urllib.parse import unquote, urlsplit

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--readme-tests", type=Path, help="Write tests for the Swift and research chapters into a temporary package")
args = parser.parse_args()

root = Path(__file__).resolve().parents[1]
ignored = {".git", ".build", ".swiftpm", "SwiftReviews", "xcuserdata", "DerivedData"}
headings = re.compile(r"^#{1,6} +(.+)$", re.MULTILINE)
links = re.compile(r"\]\(([^)\n]+)\)")


@cache
def markdown(path):
    """Separate prose from fenced examples, including longer fences around Markdown samples."""
    prose, swift = [], []
    lines = iter(path.read_text(encoding="utf-8").splitlines())
    for line in lines:
        opening = re.match(r"^ {0,3}(`{3,}|~{3,})(.*)$", line)
        if not opening:
            prose.append(line)
            continue
        fence, language = opening.groups()
        closing = re.compile(r" {0,3}" + fence + fence[0] + r"*[ \t]*")
        block = []
        for line in lines:
            if closing.fullmatch(line):
                break
            block.append(line)
        else:
            raise SystemExit(f"Unclosed fence in {path.relative_to(root)}")
        if language.strip() == "swift":
            swift.append("\n".join(block))
    return "\n".join(prose), swift


def anchors(path):
    used = set()
    prose, _ = markdown(path)
    for title in headings.findall(prose):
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
    prose, _ = markdown(page)
    for link in links.findall(prose):
        url = urlsplit(link)
        if url.scheme in {"http", "https", "mailto"}:
            continue
        count += 1
        if not valid(page, url):
            broken.append(f"{page.relative_to(root)} -> {link}")

if broken:
    raise SystemExit("Broken local links\n" + "\n".join(broken))
print(f"Checked {count} local Markdown links and anchors.")


def excerpt(page, marker):
    _, blocks = markdown(root / page)
    matches = [block for block in blocks if marker in block]
    if len(matches) != 1:
        raise SystemExit(f"Expected one Swift example containing {marker!r} in {page}, found {len(matches)}.")
    return matches[0]


def swift_lines(code):
    # The runnable version conditionally imports SwiftUI and includes a CLI driver.
    return [line.strip() for line in code.splitlines() if line.strip()
            and line.strip() not in {"#if canImport(SwiftUI)", "#endif", "import SwiftUI"}]


# Readers paste these two excerpts together. Keep them in step with the file CI builds.
source = (root / "Examples/ImportProgress.swift").read_text(encoding="utf-8")
example = source[source.index("import Observation"):source.index("@main")]
combined = excerpt("STYLE_GUIDE.md", "actor ImportDomain") + "\n" + excerpt("APPLE.md", "struct ImportStatus")
if swift_lines(combined) != swift_lines(example):
    raise SystemExit("Keep both import excerpts in sync with Examples/ImportProgress.swift.")
print("The two import excerpts match the runnable example.")

if args.readme_tests:
    # Use the actual examples. Allow other snippets and changes in reading order.
    fixture = Template((root / "Scripts/README.swift.in").read_text(encoding="utf-8"))
    chapter = "Swift/ValuesAndFunctions.md"
    dependencies = "Swift/ProtocolsAndDependencies.md"
    reading = "Research/ReadingState.md"
    tests = fixture.substitute(
        pages=excerpt(chapter, "struct CachedPage"),
        cleanup=excerpt(chapter, "func removeExpiredPages("),
        store=excerpt(dependencies, "from: store"),
        method=excerpt(dependencies, "remove: store.remove"),
        recording=excerpt(dependencies, "var removed"),
        mixed=excerpt(reading, "let processed = progress.current"),
        snapshot=excerpt(reading, "let batch = progress.current"),
    )
    with args.readme_tests.open("x", encoding="utf-8") as output:
        output.write(tests)
