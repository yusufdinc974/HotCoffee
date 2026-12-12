"""Tests for the usage meter: python3 -m unittest discover tests   (standard library only)."""
import json
import os
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from hub import usage                      # noqa: E402
from hub.store import Store                # noqa: E402

MODEL = "claude-fable-5-2"


def answer(ident, tokens_in, out, read=0, write=0, model=MODEL, side=False, write_1h=0):
    """One assistant line as Claude Code writes it."""
    return {"type": "assistant", "isSidechain": side, "uuid": "u-" + ident,
            "message": {"id": ident, "model": model, "role": "assistant",
                        "usage": {"input_tokens": tokens_in, "output_tokens": out, "cache_read_input_tokens": read,
                                  "cache_creation_input_tokens": write,
                                  "cache_creation": {"ephemeral_1h_input_tokens": write_1h,
                                                     "ephemeral_5m_input_tokens": write - write_1h}}}}


class Files(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)
        self.transcript = self.dir / "session.jsonl"

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, *entries, raw=""):
        with self.transcript.open("a") as out:
            for entry in entries:
                out.write(json.dumps(entry) + "\n")
            out.write(raw)


class ClaudeTranscript(Files):
    def test_sums_answers_and_takes_context_from_the_last(self):
        self.write({"type": "user", "message": {"content": "hi"}},
                   answer("a", 10, 100, read=5000, write=200),
                   answer("b", 20, 300, read=6000, write=400))
        count, context, model, mark = usage.read_claude(self.transcript, 0)
        self.assertEqual((count["in"], count["out"], count["cache_read"], count["cache_write"]), (30, 400, 11000, 600))
        self.assertEqual(context, 20 + 6000 + 400)
        self.assertEqual(model, MODEL)
        self.assertEqual(mark, self.transcript.stat().st_size)

    def test_an_answer_written_as_several_lines_counts_once(self):
        self.write(answer("a", 10, 100), answer("a", 10, 100), answer("a", 10, 100))
        count = usage.read_claude(self.transcript, 0)[0]
        self.assertEqual((count["in"], count["out"]), (10, 100))

    def test_reads_only_what_is_new(self):
        self.write(answer("a", 10, 100))
        _, _, _, mark = usage.read_claude(self.transcript, 0)
        self.write(answer("b", 1, 7))
        count, _, _, mark = usage.read_claude(self.transcript, mark)
        self.assertEqual((count["in"], count["out"]), (1, 7))
        self.assertEqual(usage.read_claude(self.transcript, mark)[0]["out"], 0)

    def test_a_first_look_only_sets_the_starting_point(self):
        self.write(answer("old", 999, 999))
        count, _, _, mark = usage.read_claude(self.transcript, None)
        self.assertEqual(count["out"], 0)
        self.assertEqual(mark, self.transcript.stat().st_size)

    def test_half_written_line_waits_and_junk_is_skipped(self):
        half = json.dumps(answer("b", 5, 50))
        self.write(answer("a", 1, 10), raw="not json at all \"usage\"\n" + half[:40])
        count, _, _, mark = usage.read_claude(self.transcript, 0)
        self.assertEqual(count["out"], 10)
        self.write(raw=half[40:] + "\n")
        self.assertEqual(usage.read_claude(self.transcript, mark)[0]["out"], 50)

    def test_helpers_and_made_up_messages_are_left_out(self):
        self.write(answer("a", 1, 10), answer("side", 9, 90, side=True), answer("fake", 9, 90, model="<synthetic>"))
        self.assertEqual(usage.read_claude(self.transcript, 0)[0]["out"], 10)

    def test_missing_file(self):
        count, context, model, mark = usage.read_claude(self.dir / "nope.jsonl", 0)
        self.assertEqual((count["out"], context, model, mark), (0, 0, "", 0))


class CodexTranscript(Files):
    def totals(self, tokens_in, cached, out, last_in, window=272000):
        return {"type": "event_msg", "payload": {"type": "token_count", "info": {
            "total_token_usage": {"input_tokens": tokens_in, "cached_input_tokens": cached, "output_tokens": out},
            "last_token_usage": {"input_tokens": last_in}, "model_context_window": window}}}

    def test_running_totals_become_differences(self):
        self.write(self.totals(1000, 600, 50, 900))
        count, context, _, mark, window = usage.read_codex(self.transcript, None)
        self.assertEqual((count["in"], count["out"], context, window), (0, 0, 900, 272000))
        self.write({"type": "response_item"}, self.totals(3000, 2000, 150, 1800))
        count, context, _, mark, _ = usage.read_codex(self.transcript, mark)
        self.assertEqual((count["in"], count["cache_read"], count["out"], context), (600, 1400, 100, 1800))

    def test_no_totals_in_the_file(self):
        self.write({"type": "response_item"})
        self.assertEqual(usage.read_codex(self.transcript, None)[0]["out"], 0)

    def test_a_new_session_counts_from_zero(self):
        mark = usage.read_codex(self.dir / "not-yet.jsonl", None)[3]
        self.write(self.totals(1000, 600, 50, 900))
        count = usage.read_codex(self.transcript, mark)[0]
        self.assertEqual((count["in"], count["cache_read"], count["out"]), (400, 600, 50))


class Prices(unittest.TestCase):
    def test_claude(self):
        million = {"in": 1_000_000, "out": 1_000_000, "cache_read": 1_000_000, "cache_write": 1_000_000}
        self.assertAlmostEqual(usage.price("claude-fable-5-2", million), 8 + 10 + 0.20 + 40)
        self.assertAlmostEqual(usage.price("claude-fable-5-2", million, write_1h=1_000_000), 8 + 16 + 0.20 + 40)
        self.assertAlmostEqual(usage.price("claude-opus-4-1-20250805", million), 15 + 18.75 + 1.50 + 75)
        self.assertAlmostEqual(usage.price("claude-sonnet-5-5[1m]", million), 2 + 2.50 + 0.10 + 10)

    def test_haiku_55_costs_more_on_long_prompts(self):
        short = {"in": 50_000, "out": 0, "cache_read": 0, "cache_write": 0}
        long = {"in": 200_000, "out": 0, "cache_read": 0, "cache_write": 0}
        self.assertAlmostEqual(usage.price("claude-haiku-5-5", short), 0.005)
        self.assertAlmostEqual(usage.price("claude-haiku-5-5", long), 0.1)

    def test_no_guess_for_unknown_models(self):
        some = {"in": 10, "out": 10, "cache_read": 0, "cache_write": 0}
        for model in ("", "llama-3", "claude-opus-9", "claude-opus-4-9", "gpt-5-pro", "gpt-5.2-codex", "gpt-7"):
            self.assertIsNone(usage.price(model, some), model)
        self.assertAlmostEqual(usage.price("gpt-5.3-codex", {"in": 1_000_000, "out": 0, "cache_read": 0, "cache_write": 0}), 1.75)

    def test_windows(self):
        self.assertEqual(usage.window_of("claude-fable-5-2"), 1_000_000)
        self.assertEqual(usage.window_of("claude-haiku-4-5-20251001"), 200_000)
        self.assertEqual(usage.window_of("claude-sonnet-4-20250514"), 200_000)
        self.assertEqual(usage.window_of("claude-sonnet-4-6"), 1_000_000)
        self.assertEqual(usage.window_of("mystery"), 0)


class DailyTotals(Files):
    def test_days_agents_and_projects(self):
        totals = usage.Totals(self.dir)
        now = time.time()
        one = {"in": 10, "out": 20, "cache_read": 300, "cache_write": 40, "cost": 0.5}
        totals.record(now, "claude-code", "shop", one, took=60, requests=1)
        totals.record(now, "codex", "shop", one, took=30, requests=1)
        totals.record(now - 86400, "claude-code", "blog", one)
        totals.record(now, "codex", "shop")                       # nothing happened: nothing written
        days = totals.last_days(14, now)
        self.assertEqual(len(days), 14)
        today, yesterday = days[-1], days[-2]
        self.assertEqual(today["day"], usage.day_of(now))
        self.assertEqual((today["in"], today["out"], today["took"], today["requests"]), (20, 40, 90, 2))
        self.assertAlmostEqual(today["cost"], 1.0)
        self.assertEqual(today["agents"]["codex"]["took"], 30)
        self.assertEqual(today["projects"]["shop"]["cache_read"], 600)
        self.assertEqual(yesterday["projects"]["blog"]["out"], 20)
        self.assertEqual(days[0]["out"], 0)

    def test_old_days_are_dropped(self):
        totals = usage.Totals(self.dir)
        now = time.time()
        for back in range(usage.KEEP_DAYS + 5):
            totals.record(now - back * 86400, "a", "p", {"in": 1, "out": 1, "cache_read": 0, "cache_write": 0})
        self.assertLessEqual(len(totals.read()["days"]), usage.KEEP_DAYS)


class ThroughTheStore(Files):
    """Events in, numbers out: the way the hooks drive it."""

    def event(self, kind, **more):
        return {"agent": "claude-code", "session": "s1", "kind": kind, "cwd": str(self.dir),
                "transcript": str(self.transcript), **more}

    def test_a_request_from_start_to_done(self):
        store = Store(self.dir / "state")
        self.write(answer("before", 500, 500))                    # said before the desktop was watching
        store.apply(self.event("start"))
        store.apply(self.event("prompt", detail="add a docs page"))
        store.apply(self.event("tool", tool="Edit", detail="docs/index.md"))
        self.write(answer("a", 10, 100, read=900_000, write=10))
        session, _ = store.apply(self.event("done", detail="Added it", result="Added the page.\nTwo files."))
        used = session["usage"]
        self.assertEqual((used["in"], used["out"], used["context"], used["window"]), (10, 100, 900_020, 1_000_000))
        self.assertTrue(usage.nearly_full(session))
        self.assertTrue(used["priced"])

        entry = store.history()[-1]
        self.assertEqual((entry["session"], entry["cwd"], entry["tokens"]["out"]), ("s1", str(self.dir), 100))
        self.assertEqual(entry["result"], "Added the page.\nTwo files.")
        self.assertEqual(entry["events"], [{"kind": "tool", "tool": "Edit", "detail": "docs/index.md"}])

        today = store.totals.last_days(1)[0]
        self.assertEqual((today["out"], today["requests"]), (100, 1))
        self.assertEqual(today["agents"]["claude-code"]["out"], 100)
        self.assertIn(self.dir.name, today["projects"])

        store.apply(self.event("prompt", detail="and again"))     # nothing new in the file: nothing counted twice
        store.apply(self.event("done"))
        self.assertEqual(store.totals.last_days(1)[0]["out"], 100)

    def test_history_search(self):
        store = Store(self.dir / "state")
        store.remember({"t": 100, "agent": "codex", "project": "shop", "prompt": "Fix the cart", "result": ""})
        store.remember({"t": 200, "agent": "claude-code", "project": "blog", "prompt": "Write docs", "result": "done"})
        self.assertEqual([e["t"] for e in store.history(query="docs")], [200])
        self.assertEqual([e["t"] for e in store.history(query="codex cart")], [100])
        self.assertEqual([e["t"] for e in store.history(until=150)], [100])
        self.assertEqual(store.history(query="nothing like it"), [])


if __name__ == "__main__":
    unittest.main()
