"""App Store Connect API helpers shared by submit_for_review.py and
testflight_distribute.py.

Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY (.p8 contents), ASC_APP_ID,
BUILD_NUMBER; optional WAIT_MINUTES (default 90).
"""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com"
APP_ID = os.environ["ASC_APP_ID"]
BUILD_NUMBER = os.environ["BUILD_NUMBER"]
DEADLINE = time.time() + int(os.environ.get("WAIT_MINUTES", "90")) * 60


def token():
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200,
         "aud": "appstoreconnect-v1"},
        os.environ["ASC_PRIVATE_KEY"], algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"]},
    )


def call(method, path, body=None, params=None):
    url = API + path + ("?" + urllib.parse.urlencode(params) if params else "")
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {path} -> {e.code}: {e.read().decode()}")


def wait_for(what, fn):
    while True:
        result = fn()
        if result is not None:
            return result
        if time.time() > DEADLINE:
            sys.exit(f"Timed out waiting for {what}")
        time.sleep(30)


def find_build():
    builds = call("GET", "/v1/builds", params={
        "filter[app]": APP_ID, "filter[version]": BUILD_NUMBER,
        "filter[preReleaseVersion.platform]": "IOS", "limit": 1})["data"]
    return builds[0]["id"] if builds else None  # upload not registered yet


def processed_build(build_id):
    """The build's version string once Apple has finished processing it."""
    b = call("GET", f"/v1/builds/{build_id}",
             params={"include": "preReleaseVersion"})
    state = b["data"]["attributes"]["processingState"]
    if state in ("FAILED", "INVALID"):
        sys.exit(f"Build processing {state}")
    if state != "VALID":
        return None
    version = next(i for i in b["included"] if i["type"] == "preReleaseVersions")
    return version["attributes"]["version"]


def wait_for_processed_build():
    """(build id, version string) of build BUILD_NUMBER, once processed."""
    build_id = wait_for(f"App Store Connect to list build {BUILD_NUMBER}", find_build)
    version = wait_for("build processing", lambda: processed_build(build_id))
    print(f"Build {BUILD_NUMBER} ({build_id}) is version {version}")
    return build_id, version
