"""Two-step Firebase release: preview first, promote a separately verified version."""
import json
import os
import re
import subprocess
from pathlib import Path

PROJECT = "angelleaf"
REPO = "https://github.com/unders73/angel-leaf-website.git"
TEMP = Path(os.environ["RUNNER_TEMP"])
CLI = TEMP / "cli/node_modules/.bin/firebase"
REQUEST = json.loads(Path(".github/angel-leaf-request.json").read_text())


def run(args, cwd=None):
    result = subprocess.run(args, cwd=cwd, stdout=subprocess.PIPE, text=True)
    if args[0] == CLI:
        # The CLI can print notices before its JSON response.
        for start in re.finditer(r"(?m)^\s*\{", result.stdout):
            try:
                reply, _ = json.JSONDecoder().raw_decode(result.stdout[start.start():].lstrip())
            except ValueError:
                continue
            if isinstance(reply, dict) and "status" in reply:
                if result.returncode or reply["status"] != "success":
                    raise SystemExit("Firebase error: " + str(reply.get("error", reply["status"])))
                return json.dumps(reply)
        log = Path(cwd or ".") / "firebase-debug.log"
        if log.exists():
            for line in log.read_text(errors="replace").splitlines():
                match = re.search(r"(?:TypeError|Error|FirebaseError|ReferenceError): ([^\\n]{1,230})", line)
                if match:
                    safe = re.sub(r"[a-zA-Z0-9._=-]{35,}", "[omitted]", match[1])
                    print("CLI exception:", safe, flush=True)
        print("CLI status:", result.returncode, "output length:", len(result.stdout), flush=True)
        diagnostic = [line for line in result.stdout.splitlines() if re.search(
            r"error|permission|failed|denied|quota|requires|unable|deprecated|not supported|billing", line, re.I)]
        raise SystemExit("Firebase CLI diagnostic: " + " ".join(diagnostic)[:2000])
    result.check_returncode()
    return result.stdout.strip()


def firebase(*args, cwd=None):
    output = run([CLI, *args, "--project", PROJECT, "--non-interactive", "--debug", "--json"], cwd)
    return json.loads(output).get("result")


def channels():
    result = firebase("hosting:channel:list", "--site", PROJECT)
    return {item["name"].split("/")[-1]: item for item in result["channels"]}


def require(condition, reason):
    if not condition:
        raise SystemExit(reason)


def main():
    operation = REQUEST["operation"]
    current = channels()
    before = current["live"]["release"]["version"]["name"]
    print("Current Firebase live version:", before, flush=True)
    if operation == "check":
        return
    require(operation in ("preview", "promote"), "Unknown operation")
    sha = REQUEST["approved_commit"]
    require(re.fullmatch("[0-9a-f]{40}", sha), "Invalid approved commit")
    require(before == REQUEST["expected_live_version"], "Live version has changed")
    require(run(["git", "ls-remote", REPO, "refs/heads/main"]).split()[0] == sha,
            "The approved revision is no longer main")
    channel = "review-" + sha[:12]
    if operation == "preview":
        site = TEMP / "angel-leaf-site"
        run(["git", "clone", "--quiet", "--depth=1", "--branch", "main", REPO, site])
        require(run(["git", "rev-parse", "HEAD"], site) == sha, "Source changed during checkout")
        config = json.loads((site / "firebase.json").read_text())["hosting"]
        require(config["site"] == PROJECT and config["public"] == ".", "Unexpected Hosting configuration")
        result = firebase(
            "hosting:channel:deploy", channel, "--expires", "1d", "--no-authorized-domains", cwd=site)
        print("Firebase preview:", result[PROJECT]["url"])
        print("Preview version:", result[PROJECT]["version"])
        return
    version = REQUEST["verified_preview_version"]
    require(re.fullmatch("[0-9a-f]+", version), "Invalid verified preview version")
    reviewed = current[channel]["release"]["version"]["name"]
    require(reviewed.endswith("/versions/" + version), "Preview changed since verification")
    require(channels()["live"]["release"]["version"]["name"] == before, "Live release changed")
    require(run(["git", "ls-remote", REPO, "refs/heads/main"]).split()[0] == sha, "Source changed")
    firebase("hosting:clone", PROJECT + "@" + version, PROJECT + ":live")
    print("Live Firebase version:", channels()["live"]["release"]["version"]["name"])


if __name__ == "__main__":
    main()
