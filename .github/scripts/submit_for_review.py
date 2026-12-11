"""Submit the build the release workflow just uploaded to App Review.

Flow: find the build with $BUILD_NUMBER (uploaded by .github/workflows/
release.yml) -> wait for it to finish processing -> get-or-create the App
Store version for that build -> set "What's New" -> attach the build ->
submit for review.

Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY (.p8 contents), ASC_APP_ID,
BUILD_NUMBER; optional RELEASE_NOTES, WAIT_MINUTES (default 90). Helpers in
asc.py.
"""
import os
import sys

from asc import APP_ID, call, wait_for_processed_build

EDITABLE = {
    "PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED",
    "METADATA_REJECTED", "INVALID_BINARY",
}
IN_FLIGHT = {
    "WAITING_FOR_REVIEW", "IN_REVIEW", "PENDING_APPLE_RELEASE",
    "PENDING_DEVELOPER_RELEASE", "PROCESSING_FOR_APP_STORE", "READY_FOR_REVIEW",
}


def get_or_create_version(version):
    existing = call("GET", f"/v1/apps/{APP_ID}/appStoreVersions",
                    params={"filter[platform]": "IOS", "limit": 10})["data"]
    for v in existing:
        a = v["attributes"]
        if a["versionString"] == version:
            if a["appStoreState"] in EDITABLE:
                return v["id"]
            sys.exit(f"Version {version} is already {a['appStoreState']}; "
                     "bump `version:` in pubspec.yaml to ship a new one")
    for v in existing:
        if v["attributes"]["appStoreState"] in IN_FLIGHT:
            sys.exit(f"Version {v['attributes']['versionString']} is still "
                     f"{v['attributes']['appStoreState']}; skipping this push")
    return call("POST", "/v1/appStoreVersions", {"data": {
        "type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": version,
                       "releaseType": "AFTER_APPROVAL"},
        "relationships": {"app": {"data": {"type": "apps", "id": APP_ID}}},
    }})["data"]["id"]


def set_whats_new(version_id, notes):
    locs = call("GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations")["data"]
    for loc in locs:
        call("PATCH", f"/v1/appStoreVersionLocalizations/{loc['id']}", {"data": {
            "type": "appStoreVersionLocalizations", "id": loc["id"],
            "attributes": {"whatsNew": notes}}})


def submit(version_id):
    subs = call("GET", f"/v1/apps/{APP_ID}/reviewSubmissions",
                params={"filter[platform]": "IOS", "filter[state]": "READY_FOR_REVIEW"})["data"]
    if subs:
        sub_id = subs[0]["id"]
    else:
        sub_id = call("POST", "/v1/reviewSubmissions", {"data": {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": {"data": {"type": "apps", "id": APP_ID}}},
        }})["data"]["id"]
        call("POST", "/v1/reviewSubmissionItems", {"data": {
            "type": "reviewSubmissionItems", "relationships": {
                "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}},
            }}})
    call("PATCH", f"/v1/reviewSubmissions/{sub_id}", {"data": {
        "type": "reviewSubmissions", "id": sub_id, "attributes": {"submitted": True}}})


def main():
    build_id, version = wait_for_processed_build()

    version_id = get_or_create_version(version)
    notes = os.environ.get("RELEASE_NOTES", "").strip()
    if notes:
        try:
            set_whats_new(version_id, notes)
        except SystemExit as e:  # a first release has no What's New field
            print(f"Skipping What's New: {e}")
    call("PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build",
         {"data": {"type": "builds", "id": build_id}})
    submit(version_id)
    print(f"Submitted {version} for App Review")


main()
