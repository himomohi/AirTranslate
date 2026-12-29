import re
import unittest
from html.parser import HTMLParser
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


class Page(HTMLParser):
    def __init__(self, html):
        super().__init__()
        self.tags = []
        self.feed(html)

    def handle_starttag(self, tag, attrs):
        self.tags.append((tag, dict(attrs)))

    def handle_endtag(self, tag):
        self.tags.append(("/" + tag, {}))


def luminance(color):
    def linear(channel):
        c = int(channel, 16) / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (linear(color[i:i + 2]) for i in (0, 2, 4))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


class WebAccessibilityTests(unittest.TestCase):
    def test_docs_index_accessibility_hooks(self):
        html = (ROOT / "docs" / "index.html").read_text(encoding="utf-8")
        # Sticky navigation and its clearance must share the same viewport guard.
        large = html.split("@media (min-width: 961px) and (min-height: 520px) {")[1].split("\n    }")[0]
        self.assertIn("position: sticky;", large)
        self.assertIn("scroll-padding-top: calc(var(--topbar-height", large)
        self.assertNotIn("position: sticky;", html.replace(large, ""))
        self.assertNotIn("scroll-margin-top:", html)
        self.assertIn('[tabindex="0"]:focus-visible', html)
        self.assertIn('class="checklist" role="group"', html)
        self.assertIn('aria-live="polite"', html)
        self.assertIn('id="wb-target-text" lang="ko"', html)
        self.assertIn('engineCheck.setAttribute("aria-checked", String(!keyBlocked))', html)

    def test_skip_links_landmarks_and_headings(self):
        for name in ("intro.html", "docs/index.html"):
            with self.subTest(page=name):
                page = Page((ROOT / name).read_text(encoding="utf-8"))
                tags = [tag for tag, _ in page.tags]
                self.assertEqual(tags.count("main"), 1)
                self.assertLess(tags.index("header"), tags.index("nav"))
                self.assertLess(tags.index("/nav"), tags.index("/header"))
                self.assertLess(tags.index("/header"), tags.index("main"))
                skip = page.tags[tags.index("a")][1]
                main = page.tags[tags.index("main")][1]
                self.assertEqual(skip["class"], "skip-link")
                self.assertEqual(skip["href"], "#" + main["id"])
                self.assertEqual(main["tabindex"], "-1")
                self.assertEqual(tags.count("h1"), 1)
                if name == "intro.html":
                    start = next(i for i, (_, a) in enumerate(page.tags) if a.get("id") == "workspace")
                    heading = next((tag, a) for tag, a in page.tags[start:] if re.fullmatch(r"h[1-6]", tag))
                    self.assertEqual(heading[0], "h2")
                    self.assertEqual(page.tags[start][1]["aria-labelledby"], heading[1]["id"])

    def test_radio_contrast_and_selection_cue(self):
        html = (ROOT / "docs/index.html").read_text(encoding="utf-8")
        palette = dict(re.findall(r"--([\w-]+): #([0-9a-fA-F]{6});", html))
        for light, dark, threshold in [
            ("control-border", "surface", 3), ("accent", "surface", 3),
            ("accent", "accent-ink", 4.5), ("ink-secondary", "surface", 4.5),
        ]:
            ratio = (luminance(palette[light]) + 0.05) / (luminance(palette[dark]) + 0.05)
            self.assertGreaterEqual(ratio, threshold, (light, dark))
        self.assertEqual(html.count('role="radiogroup"'), 3)
        self.assertIn("border: 1px solid var(--control-border)", html)
        selected = html.split(".segmented input:checked + label,")[1].split("}")[0]
        self.assertIn(".engine-tabs input:checked + label", selected)
        self.assertIn("background: var(--accent)", selected)
        self.assertIn("text-decoration: underline", selected)

    def test_intro_html_contrast_and_mobile_nav(self):
        html = (ROOT / "intro.html").read_text(encoding="utf-8")
        self.assertIn("--blue: #0062CC;", html)
        self.assertNotIn("--blue: #1686ff;", html)
        self.assertIn("min-height: 36px;", html)
        self.assertNotIn(".nav-links {\n        display: none;\n      }", html)
        self.assertIn("display: flex;\n        flex-wrap: wrap;", html)


if __name__ == "__main__":
    unittest.main()
