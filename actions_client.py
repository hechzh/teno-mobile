"""Trusted GitHub runner transport. The public trigger checkout contains this driver only."""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

ORIGIN = "https://54-214-180-183.sslip.io"
AUDIENCE = "teno-webui-mobile-build"
ROOTS = ("app", "ios", "shared-ui", "gradle", "scripts", "tests", "gradlew", "gradlew.bat",
         "build.gradle", "gradle.properties", "settings.gradle", "toolchain.json", ".gitignore", ".gitattributes")
IOS_PACKAGER = "scripts/package_ios_source.py"
IOS_PACKAGER_FIXES = {
    "94186486ed1bf1ee6909cb2d735246122fb5faa5": "631417cd9a510649c7982f2287a071d943d93e06",
    "8eb55b4b54e5e8b3f1da967cc033cb2f71fc2371": "631417cd9a510649c7982f2287a071d943d93e06",
}


def ios_packaging_tool(repo, revision):
    entry = subprocess.check_output(["git", "-C", str(repo), "ls-tree", revision, "--", IOS_PACKAGER], text=True)
    return IOS_PACKAGER_FIXES.get(entry.split()[2]) if entry else None


def hash_file(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def request(action, *, method="GET", **kwargs):
    ref = os.environ["GITHUB_REF_NAME"]
    match = re.fullmatch(r"webui-ci/(android|ios)/([0-9a-f]{32})-([0-9]+)", ref)
    if not match:
        raise ValueError("Invalid dispatch ref")
    url = os.environ["ACTIONS_ID_TOKEN_REQUEST_URL"]
    token_req = urllib.request.Request(url + ("&" if "?" in url else "?") + urllib.parse.urlencode({"audience": AUDIENCE}),
                                       headers={"Authorization": "Bearer " + os.environ["ACTIONS_ID_TOKEN_REQUEST_TOKEN"]})
    with urllib.request.urlopen(token_req, timeout=30) as res:
        token = json.load(res)["value"]
    endpoint = f"{ORIGIN}/mcp/web-ui/ci/{match[2]}/{action}"
    headers = {"Authorization": "Bearer " + token, **kwargs.pop("headers", {})}
    return urllib.request.urlopen(urllib.request.Request(endpoint, method=method, headers=headers, **kwargs), timeout=240)


def checkout(temp):
    pack = temp / "candidate.pack"
    with request("source") as response, pack.open("wb") as out:
        commit, sha, key = (response.headers[k] for k in ("X-Teno-Commit", "X-Teno-SHA256", "X-Teno-Archive-Key"))
        shutil.copyfileobj(response, out)
    if not re.fullmatch("[0-9a-f]{40}", commit) or hash_file(pack) != sha:
        raise ValueError("Frozen source pack failed verification")
    keyfile = temp / "candidate-archive.key"
    keyfile.write_text(key + "\n")
    keyfile.chmod(0o600)
    subprocess.run(["git", "init", "-q"], check=True)
    with pack.open("rb") as stream:
        subprocess.run(["git", "index-pack", "--stdin"], stdin=stream, stdout=subprocess.DEVNULL, check=True)
    Path(".git/shallow").write_text(commit + "\n")
    subprocess.run(["git", "update-ref", "HEAD", commit], check=True)
    names = subprocess.check_output(["git", "ls-tree", "--name-only", "HEAD"], text=True).splitlines()
    subprocess.run(["git", "checkout", "HEAD", "--", *[n for n in ROOTS if n in names]], check=True)
    if os.environ["GITHUB_REF_NAME"].startswith("webui-ci/ios/"):
        packager = ios_packaging_tool(".", commit)
        if packager:
            Path(IOS_PACKAGER).write_bytes(subprocess.check_output(["git", "cat-file", "blob", packager]))
    pack.unlink()


def result(temp):
    platform = os.environ["GITHUB_REF_NAME"].split("/")[1]
    if platform == "ios":
        base = Path("ios")
        patterns = ["build/handoff/*.zip", "build/*.ipa", "build/ci-xcode-version.txt", "build/toolchain.json",
                    "build/screenshots/01-login.png", "build/screenshots/flutter/primary-template-picker-zh.png",
                    "build/screenshots/flutter/note-tabs-zh.png", "build/screenshots/flutter/workspace-home-zh.png",
                    "INSTALL.txt", "PREVIEW-RELEASE.txt"]
    else:
        base = Path(".")
        patterns = ["app/build/outputs/apk/release/*-unsigned.apk", "app/build/reports/lint-results-release.xml",
                    "candidate-shots/**/*.png"]
    package = temp / "candidate-result.zip"
    with zipfile.ZipFile(package, "w", zipfile.ZIP_STORED) as z:
        for pattern in patterns:
            files = sorted(base.glob(pattern))
            if not files and pattern == "candidate-shots/**/*.png":
                continue
            if not files:
                raise ValueError("Missing build output: " + pattern)
            for path in files:
                z.write(path, path.relative_to(base).as_posix())
    keyfile = temp / "candidate-archive.key"
    subprocess.run(["openssl", "enc", "-aes-256-cbc", "-salt", "-pbkdf2", "-iter", "200000",
                    "-pass", "file:" + str(keyfile), "-in", str(package), "-out", str(temp / "candidate-result.enc")], check=True)
    sha = hash_file(package)
    for attempt in range(3):
        try:
            with package.open("rb") as stream, request("result", method="PUT", data=stream,
                    headers={"Content-Length": str(package.stat().st_size), "Content-Type": "application/zip",
                             "X-Teno-SHA256": sha}) as response:
                if json.load(response)["sha256"] != sha:
                    raise ValueError("Server receipt digest differs")
            break
        except OSError:
            if attempt == 2:
                raise
    keyfile.unlink()


if __name__ == "__main__":
    command = sys.argv[1]
    temp = Path(os.environ["RUNNER_TEMP"])
    if command == "checkout":
        checkout(temp)
    elif command == "return":
        result(temp)
    elif command in ("failure", "success"):
        with request(command, method="POST", data=b""):
            pass
