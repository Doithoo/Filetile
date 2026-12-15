"""Render the bilingual guide and release history. Requires Pandoc 3."""
import csv
import re
import subprocess
from datetime import date
from html import escape
from pathlib import Path

DOCS = Path(__file__).resolve().parents[1] / "docs"
SITE = "https://doithoo.github.io/Filetile/"
GROUPS = {
    "start": ("Getting started", "开始使用"),
    "panes": ("Workspace", "浏览工作区"),
    "files": ("Organize files", "整理文件"),
    "archives": ("Tools", "实用工具"),
    "privacy": ("Storage", "存储与安全"),
    "toolbar": ("Reference", "设置与帮助"),
}


def guide(zh, assets):
    source = DOCS / ("GUIDE.zh-CN.md" if zh else "GUIDE.md")
    html = subprocess.check_output(
        ["pandoc", "-f", "gfm", "-t", "html5", "--wrap=none", str(source)], text=True
    )
    # The Markdown heading anchors give both translations the same public URLs.
    parts = re.split(r'<h2[^>]*><a id="([a-z-]+)"></a>([^<]+)</h2>', html)
    if len(parts) != 1 + 3 * source.read_text().count('\n## '):
        raise ValueError(f"Missing or invalid chapter anchor in {source}")

    def picture(match):
        image, alt = match.groups()
        language, mode = image.rsplit("-", 1)
        dark = f"{language}-dark-{mode}"
        for filename in (image, dark):
            if not (DOCS / "images" / filename).is_file():
                raise ValueError(f"Missing guide image {filename} in {source}")
        width, height = (677, 288) if mode == "stack.webp" else (1680, 945)
        return (f'<picture><source data-dark media="(prefers-color-scheme: dark)" srcset="{assets}images/{dark}">'
                f'<img src="{assets}images/{image}" width="{width}" height="{height}" alt="{alt}" loading="lazy"></picture>')

    chapters = {}
    for key, title, body in zip(parts[1::3], parts[2::3], parts[3::3]):
        if key in chapters:
            raise ValueError(f"Duplicate chapter {key}")
        body = re.sub(r'<p><img src="images/([^"]+)" alt="([^"]+)" /></p>', picture, body)
        body = body.replace(SITE + ("zh/" if zh else "") + "changelog/", "../changelog/")
        chapters[key] = (title, body.strip())
    homepage = DOCS / ("zh/index.html" if zh else "index.html")
    linked = set(re.findall(r'href="guide/#([^"]+)"', homepage.read_text()))
    if missing := linked - chapters.keys():
        raise ValueError(f"Unknown guide chapters linked from {homepage}: {sorted(missing)}")
    return chapters


def guide_sections(chapters, zh):
    for key, (title, body) in chapters.items():
        group = GROUPS[key][zh] if key in GROUPS else ""
        yield group, key, title, f'<h2><a href="#{key}">{title}</a></h2>\n{body}'


def releases(chapters, zh):
    last = None
    versions = set()
    with Path(__file__).with_name("site-releases.csv").open(newline="") as f:
        for row in csv.DictReader(f):
            version, topic = row["version"], row["topic"]
            day = date.fromisoformat(row["date"])
            if (version in versions or (last and day > last)
                    or not (DOCS / "releases" / f"{version}.md").is_file()
                    or not row["zh"] or not row["en"]):
                raise ValueError(f"Check release {version}")
            if zh:
                label = f"{day.year}年{day.month}月{day.day}日"
                month = f"{day.year}年{day.month}月"
            else:
                label = f"{day:%B} {day.day}, {day.year}"
                month = f"{day:%B %Y}"
            group = month if not last or (day.year, day.month) != (last.year, last.month) else ""
            latest = ""
            if not last:
                latest = '<span class="latest">' + ("最新版" if zh else "Latest") + '</span>'
            last = day
            versions.add(version)
            key = "v" + version
            title = chapters[topic][0]
            body = escape(row["zh" if zh else "en"])
            label_in_index = f"{version} <small>{title}</small>"
            yield group, key, label_in_index, f"""<div class="version"><h2><a href="#{key}">{version}</a></h2>{latest}
<time datetime="{day}">{label}</time></div>
<p>{body}</p>
<a class="related" href="../guide/#{topic}">{title} <span aria-hidden="true">›</span></a>"""


def render(zh, slug, entries):
    def tr(en, cn):
        return cn if zh else en

    language = tr("en", "zh-CN")
    base = tr("", "zh/")
    assets = tr("../", "../../")
    canonical = SITE + base + slug + "/"
    if slug == "guide":
        title = tr("User guide", "使用指南")
        desc = tr("Learn to browse folders side by side, organize files and customize Filetile on your Mac.",
                  "从第一次整理下载文件开始，学习多窗格浏览、批量操作和自定义 Filetile。")
        search = tr("Search the guide", "搜索使用指南")
        intro = tr("New to Filetile?", "初次使用？") + ' <a href="#install">' + tr("Install on your Mac", "安装 Filetile") + ' ›</a>'
    else:
        title = tr("What’s new", "更新记录")
        desc = tr("Explore Filetile for Mac release notes, improvements and fixes by version.",
                  "查看 Filetile 各版本的新功能、体验改进与问题修复。")
        search = tr("Search updates", "搜索版本或功能")
        intro = tr("Choose Filetile → Check for Updates…", "打开「Filetile → 检查更新…」即可升级。")
        intro += ' <a href="../guide/#updates">' + tr("How to update", "更新方式") + ' ›</a>'

    # Reuse the localized site navigation, including the menu icons and download link.
    home = (DOCS / base / "index.html").read_text()
    nav = home[home.index('  <a class="skip"'):home.index("  <main")]
    footer = home[home.index("  <footer"):home.index("  </footer>") + len("  </footer>")]
    # The footer's back-to-top link belongs to the current page.
    footer = re.sub(r'href="(?=#(?!top")|guide/|changelog/)', 'href="../', footer)
    nav = nav.replace('href="#top"', 'href="../"').replace('href="#', 'href="../#').replace('../#main', '#main')
    nav = nav.replace('src="' + tr("", "../") + 'images/', f'src="{assets}images/')
    other = tr("../zh/", "../../") + slug + "/"
    nav = re.sub(r'(class="language" lang="[^"]+" href=")[^"]+', r'\g<1>' + other, nav)
    for path in ("guide", "changelog"):
        link = f'href="{path}/"'
        target = f'href="../{path}/"'
        nav = nav.replace(link, target + (' aria-current="page"' if path == slug else ''))

    toc, sections = [], []
    for group, key, label, content in entries:
        if group:
            toc.append(f'<h3>{group}</h3>')
        toc.append(f'<a href="#{key}">{label}</a>')
        sections.append(f'<section id="{key}" tabindex="-1">\n{content}\n</section>')
    contents = tr("Contents", "目录") if slug == "guide" else tr("Versions", "版本目录")
    page_title = tr(f"{title} — Filetile for Mac", f"Filetile {title}")
    output = DOCS / base / slug / "index.html"
    output.parent.mkdir(exist_ok=True)
    output.write_text(f"""<!doctype html>
<!-- Generated by scripts/build_reading_pages.py. See docs/UPDATES.md. -->
<html lang="{language}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{page_title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{canonical}">
<link rel="alternate" hreflang="en" href="{SITE}{slug}/">
<link rel="alternate" hreflang="zh-Hans" href="{SITE}zh/{slug}/">
<link rel="alternate" hreflang="x-default" href="{SITE}{slug}/">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Filetile">
<meta property="og:url" content="{canonical}">
<meta property="og:title" content="{page_title}">
<meta property="og:description" content="{desc}">
<meta property="og:image" content="{SITE}images/social-{tr("en", "zh-Hans")}.png">
<link rel="icon" href="{assets}images/filetile.png">
<link rel="stylesheet" href="{assets}site.css">
<link rel="stylesheet" href="{assets}dark.css" media="(prefers-color-scheme: dark)" id="dark-style">
<script src="{assets}appearance.js"></script>
<link rel="stylesheet" href="{assets}reading.css">
<script src="{assets}navigation.js" defer></script>
<script src="{assets}reading.js" defer></script>
</head>
<body id="top" class="{slug}">
{nav}  <main class="wrap reader" id="main">
    <aside aria-label="{contents}">
      <button class="outline-toggle" hidden aria-controls="outline" aria-expanded="false">{contents}</button>
      <div id="outline">
        <label class="lookup" hidden>
          <svg viewBox="0 0 20 20" aria-hidden="true"><circle cx="8" cy="8" r="6"/><path d="M13 13l5 5"/></svg>
          <input type="search" aria-label="{search}" placeholder="{search}">
        </label>
        <p role="status" hidden>{tr("No matches. Try another term.", "没有匹配项，请换个关键词。")}</p>
        <div class="topics">
{chr(10).join(toc)}
        </div>
      </div>
    </aside>
    <div class="reading">
      <header>
        <a class="crumb" href="../">Filetile</a> <span aria-hidden="true">›</span> {title}
        <h1>{title}</h1>
        <p>{intro}</p>
      </header>
{chr(10).join(sections)}
    </div>
  </main>
{footer}
</body>
</html>
""")


if __name__ == "__main__":
    en = guide(False, "../")
    cn = guide(True, "../../")
    if list(en) != list(cn):
        raise ValueError("Chapter anchors must match across languages")
    for chinese, chapters in [(False, en), (True, cn)]:
        render(chinese, "guide", guide_sections(chapters, chinese))
        render(chinese, "changelog", releases(chapters, chinese))
