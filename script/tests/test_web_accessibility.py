import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


class WebAccessibilityTests(unittest.TestCase):
    def test_docs_index_accessibility_hooks(self):
        html = (ROOT / "docs" / "index.html").read_text(encoding="utf-8")
        self.assertIn("scroll-padding-top: 84px;", html)
        self.assertIn("scroll-padding-top: 176px;", html)
        self.assertIn("scroll-margin-top: 84px;", html)
        self.assertIn('[tabindex="0"]:focus-visible', html)
        self.assertIn('class="checklist" role="group"', html)
        self.assertIn('aria-live="polite"', html)
        self.assertIn('id="wb-target-text" lang="ko"', html)
        self.assertIn('engineCheck.setAttribute("aria-checked", String(!keyBlocked))', html)

    def test_intro_html_contrast_and_mobile_nav(self):
        html = (ROOT / "intro.html").read_text(encoding="utf-8")
        self.assertIn("--blue: #0062CC;", html)
        self.assertNotIn("--blue: #1686ff;", html)
        self.assertIn("min-height: 36px;", html)
        self.assertNotIn(".nav-links {\n        display: none;\n      }", html)
        self.assertIn("display: flex;\n        flex-wrap: wrap;", html)


if __name__ == "__main__":
    unittest.main()
