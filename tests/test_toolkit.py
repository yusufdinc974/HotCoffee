"""Tests of the Toolkit backend, on a made-up home folder.

    python3 -m unittest tests.test_toolkit          # run them
    python3 tests/test_toolkit.py --fixture DIR     # only build the made-up home in DIR (for previews)

Nothing here ever looks at the real ~/.claude or ~/.codex: HOTCOFFEE_HOME points
at a temporary folder, and the backend refuses to write outside it.
"""
import json
import os
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from hub import toolkit  # noqa: E402

SECRETS = ["ghp_FAKEFAKEFAKEFAKEFAKEFAKEFAKEFAKE1234", "hunter2", "tok-123-secret", "SUPERSECRET", "pg-pass-1"]


def put(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def skill(name, description, body):
    return f"---\nname: {name}\ndescription: {description}\n---\n\n{body}\n"


def make_fixture(root):
    """A small pretend home: user-wide config of both agents and three projects."""
    home = Path(root)
    web, game, essay = home / "projects/webshop", home / "projects/star-hopper", home / "projects/essay"
    for project in (web, game, essay):
        (project / ".git").mkdir(parents=True, exist_ok=True)

    put(home / ".claude.json", json.dumps({
        "numStartups": 42,
        "mcpServers": {
            "github": {"type": "http", "url": "https://api.githubcopilot.com/mcp/",
                       "headers": {"Authorization": "Bearer " + SECRETS[0]}},
            "notes": {"command": "uvx", "args": ["mcp-notes", "--api-key=" + SECRETS[3]], "env": {"NOTES_TOKEN": SECRETS[2]}},
        },
        "projects": {str(web): {"hasTrustDialogAccepted": True, "mcpServers": {
            "scratch-db": {"command": "python3", "args": ["-m", "scratch_db"], "env": {"DB_PASSWORD": SECRETS[1]}}}}},
    }, indent=2) + "\n")
    put(home / ".claude/settings.json", json.dumps({
        "model": "sonnet",
        "enabledPlugins": {"code-review@claude-plugins-official": True, "frontend-design@claude-plugins-official": False},
        "hooks": {
            "SessionStart": [{"hooks": [{"type": "command", "command": "hotcoffee agent emit --agent claude-code", "async": True}]}],
            "PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "~/.claude/hooks/no-force-push.sh"}]}],
        },
    }, indent=2) + "\n")
    put(home / ".claude/skills/commit-helper/SKILL.md", skill(
        "commit-helper", "Write a clear commit message from the staged changes. Use when asked to commit.",
        "# Commit helper\n\n1. Read `git diff --staged`.\n2. Say what changed and why in one line under 70 characters.\n3. Add a short body only when the why is not obvious."))
    put(home / ".claude/skills/pdf-notes/SKILL.md", skill(
        "pdf-notes", "Turn a PDF into short study notes with page numbers.",
        "# PDF notes\n\nRead the PDF section by section and keep the page number beside every note."))
    put(home / ".claude/agents/reviewer.md",
        "---\nname: reviewer\ndescription: Reads a change and points out bugs before you commit.\ntools: Read, Grep, Glob\n---\n\n"
        "You review code. Look for bugs first, style last.\n")
    put(home / ".claude/CLAUDE.md", "# How I like to work\n\n- Small steps, and show me each one.\n- Plain words in comments.\n")

    put(home / ".codex/config.toml",
        'model = "gpt-5.2-codex"\napproval_policy = "on-request"\n\n'
        '[mcp_servers.github]\nurl = "https://api.githubcopilot.com/mcp/"\nbearer_token_env_var = "GITHUB_TOKEN"\n\n'
        '[mcp_servers.docs]\ncommand = "npx"\nargs = ["-y", "@upstash/context7-mcp"]\n\n'
        '[plugins."lint@local"]\nenabled = true\n\n'
        f'[projects."{web}"]\ntrust_level = "trusted"\n')
    put(home / ".codex/hooks.json", json.dumps({"hooks": {"Stop": [{"hooks": [
        {"type": "command", "command": "hotcoffee agent emit --agent codex", "timeout": 5}]}]}}, indent=2) + "\n")
    put(home / ".codex/AGENTS.md", "# For every project\n\nAnswer briefly. Ask before installing anything.\n")
    put(home / ".agents/skills/shell-tips/SKILL.md", skill(
        "shell-tips", "Safer shell habits: quote variables, prefer long flags.", "# Shell tips\n\nQuote every variable."))
    (home / ".agents/skills/commit-helper").symlink_to("../../.claude/skills/commit-helper")   # one copy, used by both

    put(web / ".mcp.json", json.dumps({"mcpServers": {
        "playwright": {"command": "npx", "args": ["-y", "@playwright/mcp@latest"]},
        "postgres": {"command": "python3", "args": ["-m", "pg_mcp", "postgresql://shop:" + SECRETS[4] + "@localhost/shop"],
                     "env": {"PGPASSWORD": "${PGPASSWORD}"}},
    }}, indent=2) + "\n")
    put(web / ".claude/settings.json", json.dumps({"hooks": {"PostToolUse": [
        {"matcher": "Edit|Write", "hooks": [{"type": "command", "command": "npm run lint --silent"}]}]}}, indent=2) + "\n")
    put(web / ".claude/settings.local.json", json.dumps({"disabledMcpjsonServers": ["postgres"]}, indent=2) + "\n")
    put(web / ".claude/skills/release-notes/SKILL.md", skill(
        "release-notes", "Write release notes from the commits since the last tag.",
        "# Release notes\n\nGroup the commits into New, Fixed and Changed. Write for customers, not developers."))
    put(web / ".claude/agents/test-writer.md",
        "---\nname: test-writer\ndescription: Writes tests for a function you point at.\n---\n\nWrite the smallest test that would have caught the bug.\n")
    put(web / "CLAUDE.md", "# Webshop\n\nA small shop built with Vite and Express.\n\n- `npm run dev` starts it on port 5173.\n" + "- Keep it simple.\n" * 40)
    put(web / "AGENTS.md", "# Webshop\n\nSee CLAUDE.md; the same rules count for every agent.\n")
    put(web / "package.json", '{"name": "webshop"}\n')

    put(game / "project.godot", '[application]\nconfig/name="Star Hopper"\n')
    put(game / "CLAUDE.md", "# Star Hopper\n\nA small platformer.\n")
    put(essay / "essay.md", "# Why cities need trees\n")
    return {"home": home, "web": web, "game": game, "essay": essay}


class ToolkitTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.old = {k: os.environ.get(k) for k in ("HOTCOFFEE_HOME", "XDG_STATE_HOME", "XDG_CONFIG_HOME")}
        os.environ["HOTCOFFEE_HOME"] = self.temp.name
        os.environ.pop("XDG_STATE_HOME", None)
        os.environ.pop("XDG_CONFIG_HOME", None)
        self.f = make_fixture(self.temp.name)
        self.assertEqual(str(toolkit.home()), self.temp.name)     # never the real home

    def tearDown(self):
        for key, value in self.old.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        self.temp.cleanup()

    def items(self, project=None):
        return {i["id"]: i for i in toolkit.listing(project)["items"]}

    def json(self, path):
        return json.loads(Path(path).read_text())

    # --- reading ---
    def test_reads_every_kind(self):
        items = self.items(self.f["web"])
        for ident in ("mcp:project:playwright", "mcp:project:postgres", "mcp:user:github", "mcp:user:notes", "mcp:local:scratch-db",
                      "mcp:user:docs", "skill:user:commit-helper", "skill:user:pdf-notes", "skill:user:shell-tips",
                      "skill:project:release-notes", "plugin:user:code-review@claude-plugins-official", "plugin:user:lint@local",
                      "hook:all", "hook:user:claude:PreToolUse:0:0", "hook:project:claude:PostToolUse:0:0", "hook:user:codex:Stop:0:0",
                      "agent:user:reviewer", "agent:project:test-writer", "doc:project:CLAUDE.md", "doc:project:AGENTS.md",
                      "doc:user:~/.claude/CLAUDE.md", "doc:user:~/.codex/AGENTS.md"):
            self.assertIn(ident, items)
        self.assertFalse(items["mcp:project:postgres"]["claude"]["on"])       # disabledMcpjsonServers
        self.assertTrue(items["mcp:project:playwright"]["claude"]["on"])
        self.assertTrue(items["mcp:user:github"]["claude"]["has"] and items["mcp:user:github"]["codex"]["has"])
        self.assertFalse(items["plugin:user:frontend-design@claude-plugins-official"]["claude"]["on"])
        self.assertTrue(items["skill:user:commit-helper"]["detail"]["shared"])  # the symlinked copy
        self.assertEqual(items["skill:user:pdf-notes"]["link"]["to"], "codex")
        doc = items["doc:project:CLAUDE.md"]
        self.assertEqual(doc["detail"]["tokens"], len((self.f["web"] / "CLAUDE.md").read_text()) // 4)
        self.assertEqual(items["mcp:project:playwright"]["scope_label"], "this project")
        self.assertEqual(items["mcp:local:scratch-db"]["scope_label"], "only this machine")

    def test_everywhere_view_has_no_project_items(self):
        items = self.items()
        self.assertIn("mcp:user:github", items)
        self.assertFalse(any(i["scope"] != "user" for i in items.values() if i["id"] != "hook:all"))
        self.assertFalse(items["mcp:user:github"]["claude"]["can"])            # Claude switches these per project only
        self.assertTrue(items["mcp:user:github"]["claude"]["why"])

    def test_secret_values_never_leave(self):
        text = json.dumps(toolkit.listing(self.f["web"])) + json.dumps(toolkit.listing())
        for secret in SECRETS:
            self.assertNotIn(secret, text)
        items = self.items(self.f["web"])
        self.assertEqual(items["mcp:user:notes"]["detail"]["env"], ["NOTES_TOKEN"])
        self.assertEqual(items["mcp:user:github"]["detail"]["headers"], ["Authorization"])
        self.assertIn("PGPASSWORD", items["mcp:project:postgres"]["detail"]["env"])
        self.assertIn("GITHUB_TOKEN", toolkit.mcp_detail({"url": "https://x", "bearer_token_env_var": "GITHUB_TOKEN"})["env"])

    def test_hooks_show_their_command_but_have_no_single_switch(self):
        hook = self.items(self.f["web"])["hook:user:claude:PreToolUse:0:0"]
        self.assertEqual(hook["detail"]["command"], "~/.claude/hooks/no-force-push.sh")
        self.assertFalse(hook["claude"]["can"])
        self.assertTrue(hook["claude"]["why"])
        with self.assertRaises(toolkit.ToolkitError):
            toolkit.plan_set(hook["id"], "claude", False, self.f["web"])

    # --- switching ---
    def test_dry_run_writes_nothing(self):
        before = (self.f["web"] / ".claude/settings.local.json").read_text()
        plan = toolkit.plan_set("mcp:project:playwright", "claude", False, self.f["web"])
        changes = plan.to_json()["changes"]
        self.assertEqual([c["display"] for c in changes], [".claude/settings.local.json"])
        self.assertTrue(any(l["k"] == "+" and "playwright" in l["s"] for l in changes[0]["lines"]))
        self.assertIn("This will change .claude/settings.local.json", plan.render())
        self.assertEqual((self.f["web"] / ".claude/settings.local.json").read_text(), before)
        self.assertFalse(toolkit.backup_dir().exists())

    def test_project_mcp_off_and_on_for_claude(self):
        local = self.f["web"] / ".claude/settings.local.json"
        mcp_before = (self.f["web"] / ".mcp.json").read_text()
        toolkit.plan_set("mcp:project:playwright", "claude", False, self.f["web"]).apply()
        self.assertEqual(sorted(self.json(local)["disabledMcpjsonServers"]), ["playwright", "postgres"])
        self.assertFalse(self.items(self.f["web"])["mcp:project:playwright"]["claude"]["on"])
        toolkit.plan_set("mcp:project:postgres", "claude", True, self.f["web"]).apply()
        data = self.json(local)
        self.assertEqual(data["disabledMcpjsonServers"], ["playwright"])
        self.assertEqual(data["enabledMcpjsonServers"], ["postgres"])
        self.assertEqual((self.f["web"] / ".mcp.json").read_text(), mcp_before)   # the server itself is never touched

    def test_user_mcp_is_switched_per_project_in_claude_json(self):
        toolkit.plan_set("mcp:user:github", "claude", False, self.f["web"]).apply()
        data = self.json(self.f["home"] / ".claude.json")
        self.assertEqual(data["projects"][str(self.f["web"])]["disabledMcpServers"], ["github"])
        self.assertIn("github", data["mcpServers"])                 # still there
        self.assertEqual(data["numStartups"], 42)
        self.assertFalse(self.items(self.f["web"])["mcp:user:github"]["claude"]["on"])
        self.assertTrue(self.items(self.f["game"])["mcp:user:github"]["claude"]["on"])   # other projects keep it
        toolkit.plan_set("mcp:user:github", "claude", True, self.f["web"]).apply()
        self.assertNotIn("disabledMcpServers", self.json(self.f["home"] / ".claude.json")["projects"][str(self.f["web"])])

    def test_codex_mcp_uses_enabled_false_and_keeps_the_rest(self):
        config = self.f["home"] / ".codex/config.toml"
        before_text = config.read_text()
        before = tomllib.loads(before_text)
        toolkit.plan_set("mcp:user:github", "codex", False, self.f["web"]).apply()
        after = tomllib.loads(config.read_text())
        self.assertIs(after["mcp_servers"]["github"]["enabled"], False)
        del after["mcp_servers"]["github"]["enabled"]
        self.assertEqual(after, before)
        self.assertFalse(self.items()["mcp:user:github"]["codex"]["on"])
        toolkit.plan_set("mcp:user:github", "codex", True, self.f["web"]).apply()
        self.assertEqual(config.read_text(), before_text)           # back to the very same text

    def test_both_agents_in_one_change(self):
        plan = toolkit.plan_set("mcp:user:github", "both", False, self.f["web"])
        self.assertEqual(sorted(c["display"] for c in plan.to_json()["changes"]), ["~/.claude.json", "~/.codex/config.toml"])
        plan.apply()
        item = self.items(self.f["web"])["mcp:user:github"]
        self.assertFalse(item["claude"]["on"] or item["codex"]["on"])

    def test_skill_switches(self):
        web = self.f["web"]
        toolkit.plan_set("skill:project:release-notes", "claude", False, web).apply()
        self.assertEqual(self.json(web / ".claude/settings.local.json")["skillOverrides"], {"release-notes": "off"})
        self.assertFalse(self.items(web)["skill:project:release-notes"]["claude"]["on"])
        toolkit.plan_set("skill:project:release-notes", "claude", True, web).apply()
        self.assertNotIn("skillOverrides", self.json(web / ".claude/settings.local.json"))
        # Codex: a [[skills.config]] entry, and it goes away again
        config = self.f["home"] / ".codex/config.toml"
        before = config.read_text()
        toolkit.plan_set("skill:user:shell-tips", "codex", False).apply()
        rules = tomllib.loads(config.read_text())["skills"]["config"]
        self.assertEqual(rules, [{"path": str(self.f["home"] / ".agents/skills/shell-tips/SKILL.md"), "enabled": False}])
        self.assertFalse(self.items()["skill:user:shell-tips"]["codex"]["on"])
        toolkit.plan_set("skill:user:shell-tips", "codex", True).apply()
        self.assertEqual(config.read_text(), before)
        self.assertTrue((self.f["home"] / ".agents/skills/shell-tips/SKILL.md").exists())

    def test_plugin_subagent_doc_and_all_hooks(self):
        web, home = self.f["web"], self.f["home"]
        local = web / ".claude/settings.local.json"
        toolkit.plan_set("plugin:user:code-review@claude-plugins-official", "claude", False, web).apply()
        toolkit.plan_set("agent:user:reviewer", "claude", False, web).apply()
        toolkit.plan_set("doc:project:CLAUDE.md", "claude", False, web).apply()
        toolkit.plan_set("hook:all", "both", False, web).apply()
        data = self.json(local)
        self.assertIs(data["enabledPlugins"]["code-review@claude-plugins-official"], False)
        self.assertEqual(data["permissions"]["deny"], ["Agent(reviewer)"])
        self.assertEqual(data["claudeMdExcludes"], [str(web / "CLAUDE.md")])
        self.assertIs(data["disableAllHooks"], True)
        self.assertIs(tomllib.loads((home / ".codex/config.toml").read_text())["features"]["hooks"], False)
        self.assertTrue(self.json(home / ".claude/settings.json")["enabledPlugins"]["code-review@claude-plugins-official"])
        items = self.items(web)
        for ident in ("plugin:user:code-review@claude-plugins-official", "agent:user:reviewer", "doc:project:CLAUDE.md", "hook:all"):
            self.assertFalse(items[ident]["claude"]["on"], ident)
        self.assertFalse(items["hook:all"]["codex"]["on"])
        self.assertFalse(items["hook:user:claude:PreToolUse:0:0"]["claude"]["on"])
        self.assertTrue((home / ".claude/agents/reviewer.md").exists() and (web / "CLAUDE.md").exists())   # nothing deleted
        toolkit.plan_set("agent:user:reviewer", "claude", True, web).apply()
        toolkit.plan_set("hook:all", "both", True, web).apply()
        data = self.json(local)
        self.assertNotIn("permissions", data)
        self.assertNotIn("disableAllHooks", data)
        self.assertNotIn("features", tomllib.loads((home / ".codex/config.toml").read_text()))

    def test_compact_toml_is_refused_not_guessed(self):
        config = self.f["home"] / ".codex/config.toml"
        config.write_text('mcp_servers = { tiny = { command = "tiny-mcp" } }\n')
        item = self.items()["mcp:user:tiny"]
        self.assertFalse(item["codex"]["can"])
        self.assertTrue(item["codex"]["why"])
        with self.assertRaises(toolkit.ToolkitError):
            toolkit.toml_set(config.read_text(), ["mcp_servers", "tiny"], "enabled", False)

    def test_toml_edit_inside_a_tricky_file(self):
        text = '# my servers\n[mcp_servers."my.server"]  # dotted name\ncommand = "x"\nnote = """\n[not.a.table]\nenabled = true\n"""\n\n[other]\nenabled = true\n'
        off = toolkit.toml_set(text, ["mcp_servers", "my.server"], "enabled", False)
        self.assertIs(tomllib.loads(off)["mcp_servers"]["my.server"]["enabled"], False)
        self.assertIn("# my servers", off)
        self.assertEqual(toolkit.toml_set(off, ["mcp_servers", "my.server"], "enabled", None), text)

    def test_link_a_skill_into_the_other_agent(self):
        plan = toolkit.plan_link("skill:user:pdf-notes")
        change = plan.to_json()["changes"][0]
        self.assertEqual((change["action"], change["display"]), ("link", "~/.agents/skills/pdf-notes"))
        plan.apply()
        link = self.f["home"] / ".agents/skills/pdf-notes"
        self.assertTrue(link.is_symlink() and (link / "SKILL.md").is_file())
        item = self.items()["skill:user:pdf-notes"]
        self.assertTrue(item["codex"]["has"] and item["detail"]["shared"] and item["link"] is None)
        toolkit.plan_undo().apply()
        self.assertFalse(os.path.lexists(link))
        self.assertTrue((self.f["home"] / ".claude/skills/pdf-notes/SKILL.md").exists())

    # --- undo and backups ---
    def test_undo_restores_the_last_change(self):
        local = self.f["web"] / ".claude/settings.local.json"
        before = local.read_text()
        backup = toolkit.plan_set("mcp:project:playwright", "claude", False, self.f["web"]).apply()
        self.assertEqual((toolkit.backup_dir() / backup / "0").read_text(), before)     # the copy kept before writing
        self.assertNotEqual(local.read_text(), before)
        self.assertEqual(toolkit.listing()["undo"], "Switch playwright off for Claude Code")
        toolkit.plan_undo().apply()
        self.assertEqual(local.read_text(), before)
        with self.assertRaises(toolkit.ToolkitError):
            toolkit.plan_undo()                                    # nothing left to undo

    def test_undo_removes_a_file_the_change_created(self):
        game = self.f["game"]
        toolkit.plan_set("doc:project:CLAUDE.md", "claude", False, game).apply()
        self.assertTrue((game / ".claude/settings.local.json").exists())
        toolkit.plan_undo().apply()
        self.assertFalse((game / ".claude").exists())

    def test_writes_outside_the_home_are_refused(self):
        outside = tempfile.TemporaryDirectory()
        self.addCleanup(outside.cleanup)
        plan = toolkit.Plan("escape")
        plan.write(Path(outside.name) / "x.json", "{}\n")
        with self.assertRaises(toolkit.ToolkitError):
            plan.apply()
        self.assertFalse((Path(outside.name) / "x.json").exists())

    def test_broken_json_is_not_overwritten(self):
        local = self.f["web"] / ".claude/settings.local.json"
        local.write_text("{ not json")
        with self.assertRaises(toolkit.ToolkitError):
            toolkit.plan_set("mcp:project:playwright", "claude", False, self.f["web"])
        self.assertEqual(local.read_text(), "{ not json")

    # --- presets ---
    def test_presets_are_listed_with_what_they_need(self):
        found = {p["id"]: p for p in toolkit.presets(self.f["game"])}
        self.assertEqual(set(found), {"godot-game", "web-app", "school-writing"})
        self.assertTrue(found["godot-game"]["fits"])               # project.godot is there
        self.assertFalse(found["web-app"]["fits"])
        self.assertEqual(found["godot-game"]["mcp"][0]["args"], ["-y", "@coding-solo/godot-mcp"])
        old_path = os.environ["PATH"]
        os.environ["PATH"] = self.temp.name                        # a machine without node
        try:
            needs = toolkit.preset_summary(toolkit.load_preset("godot-game"))["needs"]
            notes = toolkit.plan_preset("godot-game", self.f["game"]).notes
        finally:
            os.environ["PATH"] = old_path
        self.assertEqual(needs, [{"label": "Node.js", "for": "godot"}])
        self.assertTrue(any("Node.js" in n for n in notes))

    def test_apply_godot_preset_and_undo(self):
        game = self.f["game"]
        claude_md = (game / "CLAUDE.md").read_text()
        plan = toolkit.plan_preset("godot-game", game)
        self.assertEqual(sorted(c["display"] for c in plan.to_json()["changes"]),
                         [".codex/config.toml", ".mcp.json", "AGENTS.md", "CLAUDE.md"])
        self.assertFalse((game / ".mcp.json").exists())            # a plan writes nothing
        plan.apply()
        server = self.json(game / ".mcp.json")["mcpServers"]["godot"]
        self.assertEqual(server, {"command": "npx", "args": ["-y", "@coding-solo/godot-mcp"]})
        self.assertEqual(tomllib.loads((game / ".codex/config.toml").read_text())["mcp_servers"]["godot"]["command"], "npx")
        new = (game / "CLAUDE.md").read_text()
        self.assertTrue(new.startswith(claude_md) and "GDScript conventions" in new)
        self.assertIn("GDScript conventions", (game / "AGENTS.md").read_text())
        self.assertIn("mcp:project:godot", self.items(game))
        again = toolkit.plan_preset("godot-game", game)            # applying twice changes nothing
        self.assertTrue(again.to_json()["empty"])
        toolkit.plan_undo().apply()
        self.assertEqual((game / "CLAUDE.md").read_text(), claude_md)
        for gone in (".mcp.json", "AGENTS.md", ".codex"):
            self.assertFalse((game / gone).exists(), gone)

    def test_preset_with_a_skill_links_it_for_codex(self):
        essay = self.f["essay"]
        toolkit.plan_preset("school-writing", essay).apply()
        self.assertTrue((essay / ".claude/skills/draft-review/SKILL.md").is_file())
        self.assertTrue((essay / ".agents/skills/draft-review").is_symlink())
        item = self.items(essay)["skill:project:draft-review"]
        self.assertTrue(item["claude"]["has"] and item["codex"]["has"] and item["detail"]["shared"])

    def test_save_current_as_preset(self):
        web = self.f["web"]
        toolkit.plan_save_preset("My shop kit", web).apply()
        saved = self.json(toolkit.config_dir() / "presets/my-shop-kit.json")
        self.assertEqual(set(saved["mcp"]), {"playwright", "postgres"})
        self.assertEqual(saved["skills"][0]["name"], "release-notes")
        self.assertNotIn(SECRETS[4], json.dumps(saved))
        self.assertIn("my-shop-kit", [p["id"] for p in toolkit.presets()])
        toolkit.plan_preset("my-shop-kit", self.f["essay"]).apply()
        self.assertIn("playwright", self.json(self.f["essay"] / ".mcp.json")["mcpServers"])

    def test_known_projects(self):
        names = {p["name"] for p in toolkit.known_projects()}
        self.assertEqual(names, {"webshop", "star-hopper", "essay"})


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--fixture":
        make_fixture(sys.argv[2])
        print("fixture home in", sys.argv[2])
    else:
        unittest.main()
