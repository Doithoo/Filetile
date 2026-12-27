"""Render the bilingual guide and release history. Requires Pandoc 3."""
import csv
import json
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


DMG = "https://github.com/Doithoo/Filetile/releases/download/v{}/Filetile-arm64.dmg"


def current_release():
    """Refresh on a new history row; ordinary guide edits work offline."""
    with Path(__file__).with_name("site-releases.csv").open(newline="") as f:
        row = next(csv.DictReader(f))
    version = row["version"]
    cache = Path(__file__).with_name("site-download.json")
    data = json.loads(cache.read_text()) if cache.exists() else {}
    if data.get("version") != version:
        release = json.loads(subprocess.check_output(
            ["gh", "api", "repos/Doithoo/Filetile/releases/latest"]))
        if (release["tag_name"] != "v" + version or release["published_at"][:10] != row["date"]
                or release["draft"] or release["prerelease"]):
            raise ValueError("The first history row must match the latest public release")
        asset, = (a for a in release["assets"] if a["browser_download_url"] == DMG.format(version))
        data = dict(version=version, size=asset["size"], digest=asset["digest"])
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or data["size"] <= 0 or not re.fullmatch(
            r"sha256:[a-f0-9]{64}", data["digest"]):
        raise ValueError("Invalid release metadata")
    cache.write_text(json.dumps(data, indent=2) + "\n")
    return row | data


def update_home(zh, release):
    path = DOCS / ("zh/index.html" if zh else "index.html")
    version = release["version"]
    size = f'{release["size"] / 1_000_000:.2f} MB'
    home = path.read_text()
    specs = iter([
        f'<span>macOS 26+ · {"Apple 芯片" if zh else "Apple silicon"}</span><span>{size}</span>',
        f'<span><a href="changelog/#v{version}">v{version}</a> · {size}</span>'
        f'<span>macOS 26+ · {"Apple 芯片" if zh else "Apple silicon"}</span>',
    ])
    home, count = re.subn(r'(<p class="spec">).*?(?=<a href="guide/#install">)',
                          lambda m: m[1] + next(specs), home)
    if count != 2:
        raise ValueError(f"Expected hero and download specifications in {path}")
    home = re.sub(r'https://github.com/Doithoo/Filetile/releases/(?:latest/download|download/v[\d.]+)/Filetile-arm64.dmg',
                  DMG.format(version), home)
    home = re.sub(r'  "softwareVersion": ".*?",', f'  "softwareVersion": "{version}",', home)
    home = re.sub(r'  "fileSize": ".*?",', f'  "fileSize": "{size}",', home)
    home = re.sub(r'<code id="digest">.*?</code>', f'<code id="digest">{release["digest"][7:]}</code>', home)
    home = re.sub(r'<span class="build-info">.*?</span>', f'<span class="build-info">v{version} · {size}</span>', home)
    day = date.fromisoformat(release["date"])
    label = f"{day.year}年{day.month}月{day.day}日" if zh else f"{day:%B} {day.day}, {day.year}"
    summary = release["zh" if zh else "en"]
    points = re.split(r"(?<=。)(?=\S)|(?<=[.!?]) +(?=[A-Z])", summary, maxsplit=2)
    items = "".join(f"<li>{escape(point)}</li>" for point in points)
    news = f"""    <section class="news wrap" id="news" aria-labelledby="news-title">
      <header>
        <h2 id="news-title">{"最近更新" if zh else "What’s new"}</h2>
        <a href="changelog/#v{version}">Filetile {version}</a> · <time datetime="{day}">{label}</time>
      </header>
      <div>
        <ul>{items}</ul>
        <a class="text-link" href="changelog/">{"全部更新记录" if zh else "All releases"} ›</a>
      </div>
    </section>
"""
    start = home.index('    <section class="news wrap"')
    home = home[:start] + news + home[home.index('    <section class="faq wrap"', start):]
    path.write_text(home)


def guide(zh, assets, release):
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

        def sources(filename, *, fallback=False):
            path = DOCS / "images" / filename
            if not path.is_file():
                raise ValueError(f"Missing guide image {filename} in {source}")
            url = f"{assets}images/{filename}"
            if mode not in {"two.webp", "three.webp", "four.webp"}:
                attr = "src" if fallback else "srcset"
                return f'{attr}="{url}"'
            retina = path.with_stem(path.stem + "-2x")
            if not retina.is_file():
                raise ValueError(f"Missing high-resolution image {retina.name}")
            src = f'src="{url}?v=studio" ' if fallback else ""
            return (f'{src}srcset="{url}?v=studio 1152w, {assets}images/{retina.name} 2304w" '
                    'sizes="min(90vw, 700px)"')

        width, height = {
            "origin.webp": (480, 344), "destination.webp": (480, 344),
            "stack.webp": (677, 288), "airdrop.webp": (600, 324),
            "gallery.webp": (1160, 680), "search.webp": (526, 268),
            "toolbar.webp": (880, 660), "appearance.webp": (770, 580),
        }.get(mode, (1152, 648))
        markup = (
            f'<picture><source data-dark media="(prefers-color-scheme: dark)" {sources(dark)}>'
            f'<img {sources(image, fallback=True)} width="{width}" height="{height}" alt="{alt}" loading="lazy"></picture>'
        )
        captions = {
            "origin.webp": ("Select Brief.pdf on the left", "左侧来源 · 选中 Brief.pdf"),
            "destination.webp": ("Drop below the list in Exports", "右侧目的地 · 拖到列表下方"),
        }
        if mode in captions:
            return f'<figure>{markup}<figcaption>{captions[mode][zh]}</figcaption></figure>'
        return markup

    chapters = {}
    for key, title, body in zip(parts[1::3], parts[2::3], parts[3::3]):
        if key in chapters:
            raise ValueError(f"Duplicate chapter {key}")
        body = re.sub(r'<p><img src="images/([^"]+)" alt="([^"]+)" /></p>', picture, body)
        if key == "start":
            body = re.sub(r"(<figure>.*?</figure>)\s*(<figure>.*?</figure>)",
                          r'<div class="copy-panes">\1\2</div>', body, flags=re.S)
        body = body.replace(SITE + ("zh/" if zh else ""), "../")
        body = body.replace("https://github.com/Doithoo/Filetile/releases/latest/download/Filetile-arm64.dmg",
                            DMG.format(release["version"]))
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
            if not row["title_zh"] or not row["title_en"] or (topic and topic not in chapters):
                raise ValueError(f"Check release title or related guide for {version}")
            title = escape(row["title_zh" if zh else "title_en"])
            related = (f'\n<a class="related" href="../guide/#{topic}">{chapters[topic][0]} '
                       '<span aria-hidden="true">›</span></a>') if topic else ""
            body = escape(row["zh" if zh else "en"])
            label_in_index = f"{version} <small>{title}</small>"
            yield group, key, label_in_index, f"""<div class="version"><h2><a href="#{key}">{version}</a></h2>{latest}
<time datetime="{day}">{label}</time></div>
<h3>{title}</h3>
<p>{body}</p>{related}"""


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
                  "从第一次跨窗格拷贝文件开始，学习多窗格浏览、批量操作和自定义 Filetile。")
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
    start = home.index('  <section id="install-help"')
    panel = home[start:home.index("  </section>", start) + len("  </section>")]
    panel = panel.replace('href="guide/', 'href="../guide/')
    nav = nav.replace('href="#top"', 'href="../"').replace('href="#', 'href="../#').replace('../#main', '#main')
    for attr in ("src", "srcset"):
        nav = nav.replace(f'{attr}="{tr("", "../")}images/', f'{attr}="{assets}images/')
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
<meta property="og:image" content="{SITE}images/social-{tr("en", "zh-Hans")}.png?v=blue-folder">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="{tr('Filetile for Mac: two folders in one window', 'Filetile：在一个 Mac 窗口中并排浏览两个文件夹')}">
<meta property="og:locale" content="{tr('en_US', 'zh_CN')}">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" type="image/png" sizes="32x32" href="{assets}images/favicon.png?v=blue-folder">
<link rel="icon" type="image/svg+xml" sizes="any" href="{assets}images/favicon.svg?v=blue-folder">
<link rel="stylesheet" href="{assets}site.css?v=chapters">
<link rel="stylesheet" href="{assets}dark.css" media="(prefers-color-scheme: dark)" id="dark-style">
<script src="{assets}appearance.js"></script>
<link rel="stylesheet" href="{assets}reading.css?v=studio">
<script src="{assets}navigation.js?v=studio" defer></script>
<script src="{assets}metrics.js" defer></script>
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
{panel}
</body>
</html>
""")


if __name__ == "__main__":
    release = current_release()
    en = guide(False, "../", release)
    cn = guide(True, "../../", release)
    if list(en) != list(cn):
        raise ValueError("Chapter anchors must match across languages")
    for chinese, chapters in [(False, en), (True, cn)]:
        update_home(chinese, release)
        render(chinese, "guide", guide_sections(chapters, chinese))
        render(chinese, "changelog", releases(chapters, chinese))
