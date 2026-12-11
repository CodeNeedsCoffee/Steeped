"""Hand the build the release workflow just uploaded to TestFlight testers.

Used for pushes to the `preview` branch (what Xcode Cloud's "Preview"
workflow did): find build $BUILD_NUMBER -> wait for processing -> set "What to
Test" -> add it to each group in $BETA_GROUP_IDS -> if any of them is an
external group, submit the build for Beta App Review (Apple requires it before
external testers get a build; later builds of an approved version usually pass
at once).

Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY, ASC_APP_ID, BUILD_NUMBER,
BETA_GROUP_IDS (comma-separated TestFlight group ids); optional RELEASE_NOTES,
WAIT_MINUTES. Helpers in asc.py.
"""
import os

from asc import call, wait_for_processed_build

GROUP_IDS = [g.strip() for g in os.environ["BETA_GROUP_IDS"].split(",") if g.strip()]
LOCALE = "en-US"


def set_what_to_test(build_id, notes):
    locs = call("GET", f"/v1/builds/{build_id}/betaBuildLocalizations")["data"]
    for loc in locs:
        if loc["attributes"]["locale"] == LOCALE:
            call("PATCH", f"/v1/betaBuildLocalizations/{loc['id']}", {"data": {
                "type": "betaBuildLocalizations", "id": loc["id"],
                "attributes": {"whatsNew": notes}}})
            return
    call("POST", "/v1/betaBuildLocalizations", {"data": {
        "type": "betaBuildLocalizations",
        "attributes": {"locale": LOCALE, "whatsNew": notes},
        "relationships": {"build": {"data": {"type": "builds", "id": build_id}}},
    }})


def add_to_groups(build_id):
    """Adds the build to each group; True if any group is external."""
    any_external = False
    for group_id in GROUP_IDS:
        group = call("GET", f"/v1/betaGroups/{group_id}")["data"]["attributes"]
        name = group["name"]
        if group.get("isInternalGroup") and group.get("hasAccessToAllBuilds"):
            print(f"{name}: internal group with access to all builds, nothing to add")
            continue
        call("POST", f"/v1/betaGroups/{group_id}/relationships/builds",
             {"data": [{"type": "builds", "id": build_id}]})
        print(f"{name}: build added")
        any_external = any_external or not group.get("isInternalGroup")
    return any_external


def submit_beta_review(build_id):
    existing = call("GET", "/v1/betaAppReviewSubmissions",
                    params={"filter[build]": build_id})["data"]
    if existing:
        print(f"Beta App Review: already {existing[0]['attributes'].get('betaReviewState')}")
        return
    sub = call("POST", "/v1/betaAppReviewSubmissions", {"data": {
        "type": "betaAppReviewSubmissions",
        "relationships": {"build": {"data": {"type": "builds", "id": build_id}}},
    }})["data"]
    print(f"Beta App Review: {sub['attributes'].get('betaReviewState')}")


def main():
    build_id, version = wait_for_processed_build()
    notes = os.environ.get("RELEASE_NOTES", "").strip()
    if notes:
        set_what_to_test(build_id, notes[:4000])
    if add_to_groups(build_id):
        submit_beta_review(build_id)
    print(f"{version} ({os.environ['BUILD_NUMBER']}) sent to TestFlight testers")


main()
