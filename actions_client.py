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
def request(action, *, method="GET", **kwargs):
    ref = os.environ["GITHUB_REF_NAME"]
    match = re.fullmatch(r"native-ci/(android)/([0-9a-f]{32})-([0-9]+)", ref)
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



def build():
    import tempfile, time
    global stage
    stage = "source"
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        archive = root / "input.zip"
        with request("source") as response:
            expected = response.headers["X-Teno-SHA256"]
            with archive.open("wb") as f:
                shutil.copyfileobj(response, f)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != expected:
            raise ValueError("source integrity")
        with zipfile.ZipFile(archive) as z:
            z.extractall(root)
        meta = json.loads((root / "job.json").read_text())
        apk = meta["mode"] == "unsigned"
        env = {k: os.environ[k] for k in ("JAVA_HOME","ANDROID_HOME","HOME","PATH","LANG") if k in os.environ}
        env["GRADLE_USER_HOME"] = str(root / "cache")
        cmd = ["java","-classpath","gradle/wrapper/gradle-wrapper.jar","org.gradle.wrapper.GradleWrapperMain",
               "--no-daemon","--console=plain","--max-workers=2",
               "-PtenoVersionCode=" + str(meta["version_code"]), "-PtenoVersionName=" + meta["version_name"],
               ":app:assembleRelease" if apk else ":app:compileReleaseJavaWithJavac"]
        log = root / "build.log"
        stage = "gradle"
        with log.open("wb") as out:
            proc = subprocess.run(cmd, cwd=root/"app-android", env=env, stdout=out, stderr=subprocess.STDOUT, timeout=2400)
        stage = "receipt"
        result = root / "result.zip"
        with zipfile.ZipFile(result,"w") as z:
            z.writestr("receipt.json", json.dumps(dict(meta, source=expected, exit=proc.returncode)))
            if proc.returncode:
                import re
                errors = [m[0] for m in re.finditer(r'(?:^|\s)(?:FAILURE: Build failed|(?:e: |error: )[^:\n]{0,200}:\d+|Execution failed for task [\x27:a-zA-Z0-9_-]+|Could not resolve [\w.:-]+)', log.read_text(errors="replace"), re.M)]
                z.writestr("diagnostics.txt","\n".join(errors[:30]))
            elif apk:
                stage = "locate APK"
                outputs = list((root/"app-android/.build/gradle/app/outputs/apk/release").glob("*-unsigned.apk"))
                if len(outputs) != 1:
                    raise ValueError("APK count")
                path = outputs[0]
                z.write(path,"candidate-unsigned.apk")
        stage = "return APK" if not proc.returncode else "return diagnostic"
        sha = hashlib.sha256(result.read_bytes()).hexdigest()
        headers = {"X-Teno-SHA256":sha, "Content-Type":"application/zip", "Content-Length":str(result.stat().st_size)}
        for i in range(3):
            try:
                with result.open("rb") as stream, request("result", method="PUT", data=stream, headers=headers) as res:
                    if json.load(res)["sha256"] != sha:
                        raise ValueError("delivery")
                break
            except OSError as exc:
                print(f"::warning::Transfer {i+1} {type(exc).__name__} {getattr(exc,'code',0)}")
                if i == 2:
                    raise
                time.sleep(5)
        stage = "confirm"
        with request("success" if not proc.returncode else "failure", method="POST",data=b"") as response:
            if not json.load(response).get("received"):
                raise ValueError("callback")
        return proc.returncode

if __name__ == "__main__":
    try:
        sys.exit(build())
    except Exception as exc:
        print(f"::error::{stage} {type(exc).__name__} {getattr(exc,'code',0)}")
        sys.exit(1)

