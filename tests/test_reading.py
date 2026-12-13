import sqlite3
import sys
import tempfile
import time
import unittest
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import reading, spaces  # noqa: E402

T0 = time.mktime((2026, 12, 13, 12, 0, 0, 0, 0, -1))

AO3 = """<!DOCTYPE html><html><head><title>Tea - x [Archive of Our Own]</title></head><body>
<div id="preface"><div class="meta"><h1>Tea &amp; Toast</h1><div class="byline">by <a rel="author" href="/u">Mira</a></div>
<p>Summary here</p></div></div>
<div id="chapters" class="userstuff">
<div class="meta group"><h2 class="heading">Chapter 1: Kettle</h2></div>
<div class="userstuff"><p class="x">The <em>kettle</em> sang.</p><script>bad()</script><img src="a.png"></div>
<div class="meta group"><h2 class="heading">Chapter 2: Cups</h2></div>
<div class="userstuff"><p>Two cups.</p></div>
</div><div id="afterword">End notes</div></body></html>"""


class ReadingTest(unittest.TestCase):
    def test_progress_counts_forward_reading_only(self):
        d = {"books": {}, "days": {}, "goals": []}
        self.assertEqual(reading.record(d, "/b.pdf", 10, 100, 20, T0), {})          # first seen: nothing counted
        reading.record(d, "/b.pdf", 25, 100, 20, T0 + 60)
        self.assertEqual(reading.today_pages(d, T0), 15)
        reading.record(d, "/b.pdf", 5, 100, 20, T0 + 120)                         # back again: no pages
        self.assertEqual(reading.record(d, "/b.pdf", 31, 100, 20, T0 + 180), {"goal": True})
        self.assertEqual(reading.record(d, "/b.pdf", 40, 100, 20, T0 + 200), {})      # the goal only once a day
        self.assertEqual(reading.record(d, "/b.pdf", 100, 100, 20, T0 + 300), {"done": True})
        self.assertEqual(reading.goal_streak(d, T0), 1)

    def test_ao3(self):
        self.assertEqual(reading.ao3_work("https://archiveofourown.org/works/12345/chapters/678"), "12345")
        self.assertEqual(reading.ao3_work("12345"), "12345")
        self.assertIsNone(reading.ao3_work("https://example.com/works/1"))
        page = '<h2 class="title heading">\n  Tea &amp; Toast\n</h2> <a href="/downloads/12345/Tea_Toast.html?updated_at=1">HTML</a>'
        self.assertEqual(reading.ao3_title(page), "Tea & Toast")
        self.assertEqual(reading.ao3_download_link(page), "/downloads/12345/Tea_Toast.html?updated_at=1")
        self.assertEqual(reading.safe_name("Tea: a/b?"), "Tea ab")

    def test_chapters(self):
        chs = reading.chapters(AO3)
        self.assertEqual([c["title"] for c in chs], ["Chapter 1: Kettle", "Chapter 2: Cups"])
        self.assertEqual(chs[0]["html"], "<p>The <em>kettle</em> sang.</p>")
        self.assertEqual(chs[1]["start"], chs[0]["length"])
        self.assertEqual(reading.text_pages(chs), 1)
        one = reading.chapters("<html><body><p>Just <b>one</b></p></body></html>")
        self.assertEqual(one[0]["html"], "<p>Just <b>one</b></p>")

    def test_files(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            work = d / "Tea (AO3 1).html"
            work.write_text(AO3)
            self.assertEqual(reading.info(work), {"title": "Tea & Toast", "author": "Mira"})
            self.assertEqual(spaces.ao3_kind(work), "AO3")
            (d / "page.html").write_text("<html>hi</html>")
            self.assertIsNone(spaces.ao3_kind(d / "page.html"))
            cbz = d / "vol1.cbz"
            with zipfile.ZipFile(cbz, "w") as z:
                for n in ("p10.jpg", "p2.jpg", "p1.jpg", "notes.txt"):
                    z.writestr("ch1/" + n, b"x")
            pages = reading.comic_pages(cbz, d / "cache")
            self.assertEqual(len(pages), 3)                                          # notes.txt is not a page
            self.assertTrue(all(Path(p).exists() for p in pages))
            self.assertEqual([Path(p).name.split("_", 1)[1] for p in pages], ["p1.jpg", "p2.jpg", "p10.jpg"])
            self.assertEqual(reading.comic_pages(cbz, d / "cache"), pages)           # unpacked once

    def test_zathura_history(self):
        with tempfile.TemporaryDirectory() as d:
            db = Path(d) / "bookmarks.sqlite"
            con = sqlite3.connect(db)
            con.execute("CREATE TABLE fileinfo (file TEXT PRIMARY KEY, page INTEGER)")
            con.execute("INSERT INTO fileinfo VALUES ('/a.pdf', 4)")
            con.commit(); con.close()
            self.assertEqual(reading.zathura_pages(db), {"/a.pdf": 5})
            self.assertEqual(reading.zathura_pages(Path(d) / "none.sqlite"), {})


class Ao3FetchTest(unittest.TestCase):
    """A network that cuts AO3's TLS by name: the page comes over HTTP/3 instead."""
    def test_falls_back_to_http3(self):
        from unittest import mock
        import urllib.error
        cut = urllib.error.URLError("[SSL: WRONG_VERSION_NUMBER] wrong version number")
        with mock.patch.object(reading.urllib.request, "urlopen", side_effect=cut):
            with mock.patch.object(reading, "fetch_http3", return_value=(200, b"<html>ok</html>")):
                self.assertEqual(reading.fetch("https://archiveofourown.org/works/1"), b"<html>ok</html>")
            with mock.patch.object(reading, "fetch_http3", return_value=(503, b"slow")):
                with self.assertRaises(urllib.error.HTTPError) as busy:
                    reading.fetch("https://archiveofourown.org/works/1")
                self.assertEqual(busy.exception.code, 503)
            with mock.patch.object(reading, "fetch_http3", return_value=None):
                with self.assertRaises(urllib.error.URLError):
                    reading.fetch("https://archiveofourown.org/works/1")
