"""Talks to App Store Connect for the TestFlight build. Needs only Python and openssl.

    apple.py prepare <folder>   registers the app's identifier, makes a certificate and a profile for one build, and writes them to the folder
    apple.py clean <folder>     revokes that certificate; builds that were sent keep working
    apple.py testers            makes sure the team's own test group gets every build

ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8 come from the environment."""
import base64, json, os, subprocess, sys, tempfile, time, urllib.error, urllib.request
from pathlib import Path

BUNDLE, NAME = "io.github.wayneliuq.rekindle", "Rekindle"
API = "https://api.appstoreconnect.apple.com/v1/"


def b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def raw(der: bytes) -> bytes:
    """openssl gives a signature as DER; a token needs its two numbers, 32 bytes each."""
    at, out = 2, b""
    for _ in range(2):
        n = der[at + 1]
        out += der[at + 2:at + 2 + n].lstrip(b"\0").rjust(32, b"\0")
        at += 2 + n
    return out


def token() -> str:
    now = int(time.time())
    parts = ({"alg": "ES256", "kid": os.environ["ASC_KEY_ID"].strip(), "typ": "JWT"},
             {"iss": os.environ["ASC_ISSUER_ID"].strip(), "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"})
    text = ".".join(b64(json.dumps(p).encode()) for p in parts)
    with tempfile.NamedTemporaryFile("w", suffix=".p8") as key:  # readable only by this user
        key.write(os.environ["ASC_KEY_P8"].strip() + "\n")
        key.flush()
        der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key.name], input=text.encode(), capture_output=True, check=True).stdout
    return f"{text}.{b64(raw(der))}"


def call(way: str, path: str, body=None) -> dict:
    ask = urllib.request.Request(API + path, method=way, data=json.dumps({"data": body}).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(ask, timeout=60) as got: return json.loads(got.read() or b"{}")
    except urllib.error.HTTPError as e:
        why = [f"{x.get('code')}: {x.get('title')}" for x in json.loads(e.read() or b"{}").get("errors", [])]  # not the details, which can name people
        sys.exit(f"Apple refused {way} {path.split('?')[0]} ({e.code}): {'; '.join(why)}")


def link(kind: str, id: str) -> dict:
    return {"data": {"type": kind, "id": id}}


def prepare(to: Path):
    to.mkdir(parents=True, exist_ok=True)
    ids = [x for x in call("GET", f"bundleIds?filter[identifier]={BUNDLE}&limit=200")["data"] if x["attributes"]["identifier"] == BUNDLE]
    app = ids[0] if ids else call("POST", "bundleIds", {"type": "bundleIds", "attributes": {"identifier": BUNDLE, "name": NAME, "platform": "IOS"}})["data"]
    has = {x["attributes"]["capabilityType"] for x in call("GET", f"bundleIds/{app['id']}/bundleIdCapabilities")["data"]}
    if "ICLOUD" not in has:
        call("POST", "bundleIdCapabilities", {"type": "bundleIdCapabilities", "relationships": {"bundleId": link("bundleIds", app["id"])},
             "attributes": {"capabilityType": "ICLOUD", "settings": [{"key": "ICLOUD_VERSION", "options": [{"key": "XCODE_6"}]}]}})
    subprocess.run(["openssl", "req", "-new", "-newkey", "rsa:2048", "-nodes", "-keyout", to / "key.pem", "-out", to / "ask.csr", "-subj", f"/CN={NAME}"], check=True, capture_output=True)
    cert = call("POST", "certificates", {"type": "certificates", "attributes": {"certificateType": "DISTRIBUTION", "csrContent": (to / "ask.csr").read_text()}})["data"]
    (to / "certificate-id").write_text(cert["id"])
    (to / "cert.cer").write_bytes(base64.b64decode(cert["attributes"]["certificateContent"]))
    for old in call("GET", "profiles?limit=200")["data"]:  # those of earlier builds, whose certificates are gone
        if old["attributes"]["name"].startswith(f"{NAME} build "): call("DELETE", f"profiles/{old['id']}")
    name = f"{NAME} build {os.environ.get('GITHUB_RUN_ID', 'local')}-{os.environ.get('GITHUB_RUN_ATTEMPT', '1')}"
    profile = call("POST", "profiles", {"type": "profiles", "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
                   "relationships": {"bundleId": link("bundleIds", app["id"]), "certificates": {"data": [{"type": "certificates", "id": cert["id"]}]}}})["data"]["attributes"]
    (to / "app.mobileprovision").write_bytes(base64.b64decode(profile["profileContent"]))
    (to / "names").write_text(f"TEAM={app['attributes']['seedId']}\nPROFILE={name}\nPROFILE_ID={profile['uuid']}\n")
    if not call("GET", f"apps?filter[bundleId]={BUNDLE}")["data"]: print("::warning::App Store Connect has no app with this identifier yet, so the build can't be sent.")


def clean(at: Path):
    if (at / "certificate-id").exists(): call("DELETE", "certificates/" + (at / "certificate-id").read_text())


def testers():
    app = call("GET", f"apps?filter[bundleId]={BUNDLE}")["data"][0]["id"]
    groups = [x for x in call("GET", f"apps/{app}/betaGroups")["data"] if x["attributes"]["isInternalGroup"]]
    if not groups:
        groups = [call("POST", "betaGroups", {"type": "betaGroups", "attributes": {"name": "Team", "isInternalGroup": True, "hasAccessToAllBuilds": True},
                                              "relationships": {"app": link("apps", app)}})["data"]]
    if call("GET", f"betaGroups/{groups[0]['id']}/betaTesters")["data"]: return
    for user in call("GET", "users?filter[roles]=ACCOUNT_HOLDER")["data"]:
        who = user["attributes"]
        call("POST", "betaTesters", {"type": "betaTesters", "attributes": {"email": who["username"], "firstName": who["firstName"], "lastName": who["lastName"]},
                                     "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": groups[0]["id"]}]}}})


if __name__ == "__main__":
    if sys.argv[1] == "testers": testers()
    else: {"prepare": prepare, "clean": clean}[sys.argv[1]](Path(sys.argv[2]))
