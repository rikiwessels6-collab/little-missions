#!/usr/bin/env python3
"""Small App Store Connect API helper for the TestFlight workflow.

Apple's automatic signing can't set up iCloud apps with an API key, so the
workflow signs by hand: it makes a short-lived distribution certificate and an
App Store profile with the API key, signs and uploads, then deletes both.

Needs ASC_KEY_ID, ASC_ISSUER_ID and the key file path in ASC_KEY_FILE.
Uses only the Python standard library and openssl.
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def token() -> str:
    key = os.environ["ASC_KEY_FILE"]
    kid = os.environ["ASC_KEY_ID"]
    iss = os.environ["ASC_ISSUER_ID"]
    now = int(time.time())
    head = b64url(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}).encode())
    body = b64url(json.dumps({"iss": iss, "iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"}).encode())
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key],
                         input=f"{head}.{body}".encode(), capture_output=True, check=True).stdout
    # DER ECDSA signature -> raw r||s
    i = 4 if der[1] < 0x80 else 5
    rlen = der[i - 1]
    r = der[i:i + rlen]
    i += rlen + 2
    slen = der[i - 1]
    s = der[i:i + slen]
    raw = r.lstrip(b"\0").rjust(32, b"\0") + s.lstrip(b"\0").rjust(32, b"\0")
    return f"{head}.{body}.{b64url(raw)}"


def call(method: str, path: str, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as resp:
            text = resp.read().decode()
            return json.loads(text) if text else {}
    except urllib.error.HTTPError as err:
        detail = err.read().decode()
        sys.stderr.write(f"Apple answered HTTP {err.code} to {method} {path}:\n{detail}\n")
        sys.exit(1)


def main():
    cmd = sys.argv[1]
    if cmd == "check":
        bundle = sys.argv[2]
        res = call("GET", f"/bundleIds?filter%5Bidentifier%5D={bundle}&include=bundleIdCapabilities")
        ids = [d for d in res.get("data", []) if d["attributes"]["identifier"] == bundle]
        if not ids:
            sys.stderr.write(f"The app ID {bundle} is not registered on developer.apple.com.\n")
            sys.exit(1)
        caps = sorted({c["attributes"].get("capabilityType", "") for c in res.get("included", [])})
        print(ids[0]["id"])
        sys.stderr.write(f"App ID found. Capabilities: {', '.join(caps) or 'none'}\n")
    elif cmd == "register-bundle":
        # Registers an iOS app ID if it isn't there yet, and prints its id.
        bundle, name = sys.argv[2], sys.argv[3]
        res = call("GET", f"/bundleIds?filter%5Bidentifier%5D={bundle}")
        ids = [d for d in res.get("data", []) if d["attributes"]["identifier"] == bundle]
        if ids:
            sys.stderr.write(f"{bundle} is already registered.\n")
            print(ids[0]["id"])
        else:
            res = call("POST", "/bundleIds", {"data": {"type": "bundleIds", "attributes": {
                "identifier": bundle, "name": name, "platform": "IOS"}}})
            sys.stderr.write(f"Registered {bundle}.\n")
            print(res["data"]["id"])
    elif cmd == "enable-cap":
        # Switches on a capability (such as APP_GROUPS) for an app ID if it is off.
        bundle_res_id, cap = sys.argv[2], sys.argv[3]
        res = call("GET", f"/bundleIds/{bundle_res_id}/bundleIdCapabilities")
        if any(d["attributes"].get("capabilityType") == cap for d in res.get("data", [])):
            sys.stderr.write(f"{cap} is already on.\n")
        else:
            call("POST", "/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities",
                "attributes": {"capabilityType": cap},
                "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bundle_res_id}}}}})
            sys.stderr.write(f"Switched on {cap}.\n")
    elif cmd == "list":
        # Read-only: the app IDs whose identifier contains the given text.
        q = "" if sys.argv[2] == "*" else f"filter%5Bidentifier%5D={sys.argv[2]}&"
        res = call("GET", f"/bundleIds?{q}limit=200&include=bundleIdCapabilities")
        caps = {}
        for c in res.get("included", []):
            caps[c["id"]] = c["attributes"].get("capabilityType", "")
        for d in res.get("data", []):
            mine = [caps.get(r["id"], "") for r in d.get("relationships", {}).get("bundleIdCapabilities", {}).get("data", []) or []]
            print(f"{d['attributes']['identifier']}  ({d['attributes'].get('name', '')})  {', '.join(sorted(m for m in mine if m))}")
    elif cmd == "create-cert":
        csr = open(sys.argv[2]).read()
        csr_body = "".join(l for l in csr.splitlines() if "-----" not in l)
        res = call("POST", "/certificates", {"data": {"type": "certificates", "attributes": {
            "certificateType": "DISTRIBUTION", "csrContent": csr_body}}})
        open(sys.argv[3], "wb").write(base64.b64decode(res["data"]["attributes"]["certificateContent"]))
        print(res["data"]["id"])
    elif cmd == "create-profile":
        bundle_res_id, cert_id, name, out = sys.argv[2:6]
        res = call("POST", "/profiles", {"data": {"type": "profiles", "attributes": {
            "name": name, "profileType": "IOS_APP_STORE"},
            "relationships": {
                "bundleId": {"data": {"type": "bundleIds", "id": bundle_res_id}},
                "certificates": {"data": [{"type": "certificates", "id": cert_id}]}}}})
        open(out, "wb").write(base64.b64decode(res["data"]["attributes"]["profileContent"]))
        print(res["data"]["id"])
    elif cmd == "delete-cert":
        call("DELETE", f"/certificates/{sys.argv[2]}")
    elif cmd == "delete-profile":
        call("DELETE", f"/profiles/{sys.argv[2]}")
    else:
        sys.exit(f"Unknown command {cmd}")


if __name__ == "__main__":
    main()
