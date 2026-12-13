"""Prepare a single GitHub commit for a published firmware tag."""

import base64
import json
import os
import re
from pathlib import Path

VERSION = r"\d{4}\.\d{2}\.\d{2}-(alpha|beta|rc)\.(\d+)"
URL = "https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/"
MUTATION = """
mutation($input: CreateCommitOnBranchInput!) {
  createCommitOnBranch(input: $input) { commit { url } }
}
"""


def twice(pattern: str, replacement: str, text: str) -> str:
    result, count = re.subn(pattern, replacement, text, flags=re.MULTILINE)
    if count != 2:
        raise ValueError(f"Expected English and Russian entries for {pattern}")
    return result


def render(tag: str, digest: str, readme: str, guide: str) -> dict[str, str]:
    match = re.fullmatch("v" + VERSION, tag)
    if not match or not re.fullmatch("[a-f0-9]{64}", digest):
        raise ValueError("Expected a firmware tag and SHA-256")
    stage, number = match.groups()
    label = f"{'RC' if stage == 'rc' else stage.title()} {number}"
    link = f"{label}]({URL}{tag})"
    previous = r"(?:Alpha|Beta|RC) \d+\]\(" + re.escape(URL) + "v" + VERSION + r"\)"
    readme = twice(
        r"^(\*\*\[(?:Download|Скачать) )" + previous, r"\g<1>" + link, readme
    )
    guide = twice(
        r"^(.*`SHA256SUMS` (?:from|из) \[)" + previous, r"\g<1>" + link, guide
    )
    guide = twice(
        r"^cat RMX3357-OxygenOS-13\.1-" + VERSION + r"-super\.img\.part",
        f"cat RMX3357-OxygenOS-13.1-{tag[1:]}-super.img.part",
        guide,
    )
    guide = twice(
        r"^echo '[0-9a-f]{64}  super\.img'", f"echo '{digest}  super.img'", guide
    )
    return {"README.md": readme, "BUILD.md": guide}


def main() -> None:
    tag = os.environ["TAG"]
    digest, filename = Path("manifests/module-fix-super.sha256").read_text().split()
    if filename != "super.img":
        raise ValueError(filename)
    docs = render(
        tag, digest, Path("README.md").read_text(), Path("BUILD.md").read_text()
    )
    change = {
        "branch": {
            "repositoryNameWithOwner": os.environ["GITHUB_REPOSITORY"],
            "branchName": "main",
        },
        "expectedHeadOid": os.environ["GITHUB_SHA"],
        "message": {"headline": f"docs: point firmware downloads to {tag}"},
        "fileChanges": {
            "additions": [
                {"path": path, "contents": base64.b64encode(body.encode()).decode()}
                for path, body in docs.items()
            ]
        },
    }
    print(json.dumps({"query": MUTATION, "variables": {"input": change}}))


if __name__ == "__main__":
    main()
