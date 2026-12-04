#!/usr/bin/env python3
"""Writes a release's notes (CHANGELOG.md) for the packager, short enough for GitHub.

    python3 Tools/release_notes.py v2.1.41 [out]     out defaults to CHANGELOG.md

The release workflow runs it before the packager; .pkgmeta's manual-changelog
points the packager at the file, which goes to CurseForge, the zip and the
GitHub release's text. It lists every commit subject since the tag before.
GitHub refuses a release text over 125000 characters (v2.1.40, ~250 commits,
failed on it), so past LIMIT the list stops with how many more there are and
a link to the whole comparison.
"""
import os
import subprocess
import sys

LIMIT = 120000


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, check=True,
                          encoding="utf-8").stdout


def main():
    tag = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else "CHANGELOG.md"
    repo = "https://github.com/" + os.environ.get("GITHUB_REPOSITORY", "sapo-wow-dev/Cinematic")
    try:
        prev = git("describe", "--tags", "--abbrev=0", "--match", "v*", tag + "^").strip()
    except subprocess.CalledProcessError:
        prev = None
    span = f"{prev}..{tag}" if prev else tag
    subjects = [s for s in git("log", "--no-merges", "--format=%s", span).splitlines() if s.strip()]
    date = git("log", "-1", "--format=%cs", tag).strip()

    head = f"# Cinematic\n\n## [{tag}]({repo}/tree/{tag}) ({date})\n"
    whole = f"{repo}/compare/{prev}...{tag}" if prev else f"{repo}/commits/{tag}"
    head += f"[Full Changelog]({whole}) [Previous Releases]({repo}/releases)\n\n"

    body, size = [], len(head)
    for i, s in enumerate(subjects):
        line = f"- {s}\n"
        rest = len(subjects) - i
        if size + len(line) > LIMIT - 300:  # room for the "more" line
            body.append(f"- ...and {rest} more: [Full Changelog]({whole})\n")
            break
        body.append(line)
        size += len(line)

    text = head + "".join(body)
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print(f"{out}: {tag}, {len(subjects)} commits since {prev}, {len(text)} characters")


if __name__ == "__main__":
    main()
