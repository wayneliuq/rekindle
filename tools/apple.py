"""Talks to App Store Connect for the TestFlight build. Needs only Python and openssl.

    apple.py check              says what is wrong with the three secrets, and asks Apple if it takes them
    apple.py key <file>         writes the key to a file, for xcodebuild
    apple.py prepare <folder>   registers the app's identifier, makes a certificate and a profile for one build, and writes them to the folder
    apple.py clean <folder>     revokes that certificate; builds that were sent keep working
    apple.py testers            makes sure the team's own test group gets every build
    apple.py status             the latest builds: is Apple done with them, and can they be tested
    apple.py purchase           makes the one purchase, the full game, or whatever part of it is still missing, and says how it stands
    apple.py feedback           what testers wrote, sent and crashed on, locked with the public key in READER (one line of base64)

ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8 come from the environment."""
import base64, json, os, re, subprocess, sys, tempfile, time, urllib.error, urllib.request
from pathlib import Path

BUNDLE, NAME = "io.github.wayneliuq.rekindle", "Rekindle"
AGE = "DECLARED_AGE_RANGE"
FULL, PRICE = BUNDLE + ".full", "2.99"  # game/ios/plugins/store/store.swift asks for this product
API = "https://api.appstoreconnect.apple.com/v1/"


def key() -> str:
    """The key as its file has it. The first and last line may be missing from the secret, or its line breaks."""
    text = os.environ["ASC_KEY_P8"].strip().strip("\"'").replace("\\n", "\n")
    for _ in range(2):
        body = "".join(re.sub(r"-+(BEGIN|END)[A-Z ]*-+", "", text).split())
        try: der = base64.b64decode(body, validate=True)
        except ValueError: break
        if b"PRIVATE KEY" in der: text = der.decode()  # the whole file, encoded once more
        elif der[:1] == b"\x30" and 100 < len(der) < 250:
            return "\n".join(["-----BEGIN PRIVATE KEY-----"] + re.findall(".{1,64}", body) + ["-----END PRIVATE KEY-----", ""])
        else: break
    sys.exit(f"::error::ASC_KEY_P8 is not the key: it holds {kind(text)}. It should be the text inside the .p8 file.")


def kind(text: str) -> str:
    """What a secret looks like, without showing it."""
    if re.fullmatch(r"[0-9a-fA-F-]{36}", text): return "an issuer ID"
    if re.fullmatch(r"[A-Z0-9]{10}", text): return "a key ID"
    if text.endswith(".p8"): return "the name of a file"
    return f"{len(text)} characters in {len(text.splitlines())} lines of something else"


def check():
    for name, want in (("ASC_KEY_ID", "a key ID"), ("ASC_ISSUER_ID", "an issuer ID")):
        got = kind(os.environ[name].strip())
        if got != want: print(f"::error::{name} should be {want}, but it holds {got}.")
    key()
    call("GET", "bundleIds?limit=1")
    print("Apple takes the key.")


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
    with tempfile.NamedTemporaryFile("w", suffix=".p8") as file:  # readable only by this user
        file.write(key())
        file.flush()
        der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", file.name], input=text.encode(), capture_output=True, check=True).stdout
    return f"{text}.{b64(raw(der))}"


def reasons(body: bytes) -> str:
    """Without the details, which can name people. An outage answers with a web page."""
    try: return "; ".join(f"{x.get('code')}: {x.get('title')}" for x in json.loads(body).get("errors", []))
    except (ValueError, AttributeError): return "no reason given"


def call(way: str, path: str, body=None, may_fail=False, included=None) -> dict:
    ask = urllib.request.Request((API.removesuffix("v1/") if path.startswith("v2/") else API) + path, method=way, data=json.dumps({"data": body} | ({"included": included} if included else {})).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(ask, timeout=60) as got: return json.loads(got.read() or b"{}")
    except urllib.error.HTTPError as e:
        said = f"Apple refused {way} {path.split('?')[0]} ({e.code}): {reasons(e.read())}"
        if not may_fail: sys.exit(said)
        print(said)
        return {"data": []}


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
    if AGE not in has:  # the name is a guess: Apple has no list. If it is wrong, the capability is switched on by hand, once, at developer.apple.com
        call("POST", "bundleIdCapabilities", {"type": "bundleIdCapabilities", "relationships": {"bundleId": link("bundleIds", app["id"])}, "attributes": {"capabilityType": AGE}}, may_fail=True)
    subprocess.run(["openssl", "req", "-new", "-newkey", "rsa:2048", "-nodes", "-keyout", to / "key.pem", "-out", to / "ask.csr", "-subj", f"/CN={NAME}"], check=True, capture_output=True)
    cert = call("POST", "certificates", {"type": "certificates", "attributes": {"certificateType": "DISTRIBUTION", "csrContent": (to / "ask.csr").read_text()}})["data"]
    (to / "certificate-id").write_text(cert["id"])
    for x in ("displayName", "name"):  # a person's name, and the logs of a public repository are public
        if cert["attributes"].get(x): print("::add-mask::" + cert["attributes"][x].removeprefix("Apple Distribution: ").split(" (")[0])
    (to / "cert.cer").write_bytes(base64.b64decode(cert["attributes"]["certificateContent"]))
    for old in call("GET", "profiles?limit=200")["data"]:  # those of earlier builds, whose certificates are gone
        if old["attributes"]["name"].startswith(f"{NAME} build "): call("DELETE", f"profiles/{old['id']}")
    name = f"{NAME} build {os.environ.get('GITHUB_RUN_ID', 'local')}-{os.environ.get('GITHUB_RUN_ATTEMPT', '1')}"
    profile = call("POST", "profiles", {"type": "profiles", "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
                   "relationships": {"bundleId": link("bundleIds", app["id"]), "certificates": {"data": [{"type": "certificates", "id": cert["id"]}]}}})["data"]["attributes"]
    content = base64.b64decode(profile["profileContent"])
    (to / "app.mobileprovision").write_bytes(content)
    age = "yes" if b"com.apple.developer.declared-age-range" in content else "no"
    (to / "names").write_text(f"TEAM={app['attributes']['seedId']}\nPROFILE={name}\nPROFILE_ID={profile['uuid']}\nAGE={age}\n")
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


def status():
    app = call("GET", f"apps?filter[bundleId]={BUNDLE}")["data"][0]["id"]
    builds = call("GET", f"builds?filter[app]={app}&sort=-uploadedDate&limit=5&include=buildBetaDetail")
    test = {x["id"]: x["attributes"] for x in builds.get("included", [])}
    for b in builds["data"]:
        a, t = b["attributes"], test.get((b["relationships"]["buildBetaDetail"].get("data") or {}).get("id"), {})
        print(f"::notice title=Build {a['version']}::{a['processingState']}, testers: {t.get('internalBuildState')}, sent {a['uploadedDate']}, for {a.get('buildAudienceType')}")
    if not builds["data"]: print("::notice::Apple lists no builds yet.")
    for g in call("GET", f"apps/{app}/betaGroups")["data"]:
        who = call("GET", f"betaGroups/{g['id']}/betaTesters")["data"]
        print(f"Group {g['attributes']['name']}, inside the team: {g['attributes']['isInternalGroup']}, all builds: {g['attributes'].get('hasAccessToAllBuilds')}, testers: {[x['attributes'].get('state') or x['attributes'].get('inviteType') for x in who]}")
    for u in call("GET", f"apps/{app}/buildUploads?limit=5", may_fail=True)["data"]:  # also those that Apple turned down
        a = u["attributes"]
        print(f"Upload {a.get('cfBundleVersion')}: {json.dumps(a.get('state'))}")


def purchase():
    """Never puts anything on sale or up for review. The product's identifier and Family Sharing can't be changed afterwards."""
    app = call("GET", f"apps?filter[bundleId]={BUNDLE}")["data"][0]["id"]
    def find(): return [x for x in call("GET", f"apps/{app}/inAppPurchasesV2?limit=200")["data"] if x["attributes"]["productId"] == FULL]
    if not find():
        call("POST", "v2/inAppPurchases", {"type": "inAppPurchases", "relationships": {"app": link("apps", app)},
             "attributes": {"name": "Full game", "productId": FULL, "inAppPurchaseType": "NON_CONSUMABLE", "familySharable": True,
                            "reviewNote": "Unlocks the realms after the second one, their card packs, all heroes and all Omens. The offer opens after the boss of the second realm, and from the menu under Settings, Full game."}})
    id = find()[0]["id"]
    mine = link("inAppPurchases", id)
    versions = call("GET", f"v2/inAppPurchases/{id}/versions", may_fail=True)["data"] or [call("POST", "inAppPurchaseVersions", {"type": "inAppPurchaseVersions", "relationships": {"inAppPurchase": mine}})["data"]]
    if not call("GET", f"inAppPurchaseVersions/{versions[0]['id']}/localizations")["data"]:
        call("POST", "v2/inAppPurchaseLocalizations", {"type": "inAppPurchaseLocalizations", "relationships": {"version": link("inAppPurchaseVersions", versions[0]["id"])},
             "attributes": {"locale": "en-US", "name": "The full game", "description": "All realms, packs, heroes and Omens"}})
    def prices():
        got = call("GET", f"inAppPurchasePriceSchedules/{id}/manualPrices?filter[territory]=USA&include=inAppPurchasePricePoint", may_fail=True)
        return [x["attributes"]["customerPrice"] for x in got.get("included", []) if x["type"] == "inAppPurchasePricePoints"]
    if not prices():
        point = next(x["id"] for x in call("GET", f"v2/inAppPurchases/{id}/pricePoints?filter[territory]=USA&limit=8000")["data"] if float(x["attributes"]["customerPrice"]) == float(PRICE))
        call("POST", "inAppPurchasePriceSchedules", {"type": "inAppPurchasePriceSchedules", "relationships": {"inAppPurchase": mine, "baseTerritory": link("territories", "USA"),
             "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${price}"}]}}}, included=[{"type": "inAppPurchasePrices", "id": "${price}", "attributes": {"startDate": None},
             "relationships": {"inAppPurchaseV2": mine, "inAppPurchasePricePoint": link("inAppPurchasePricePoints", point)}}])
    if not call("GET", f"v2/inAppPurchases/{id}/inAppPurchaseAvailability", may_fail=True)["data"]:  # where the app itself is sold decides in the end
        lands = [{"type": "territories", "id": x["id"]} for x in call("GET", "territories?limit=200")["data"]]
        call("POST", "inAppPurchaseAvailabilities", {"type": "inAppPurchaseAvailabilities", "attributes": {"availableInNewTerritories": True},
             "relationships": {"inAppPurchase": mine, "availableTerritories": {"data": lands}}})
    a = find()[0]["attributes"]
    print(f"::notice title=The full game::{a['productId']}, {a['inAppPurchaseType']}, Family Sharing: {a['familySharable']}, state: {a['state']}, price in US dollars: {prices()}")


def feedback():
    """The logs of a public repository are public, and feedback is not: it is printed so that only the holder of the private key can read it."""
    reader = base64.b64decode(os.environ["READER"])
    if b"BEGIN PUBLIC KEY" not in reader: sys.exit("::error::READER is not a public key.")
    app = call("GET", f"apps?filter[bundleId]={BUNDLE}")["data"][0]["id"]
    with tempfile.TemporaryDirectory() as at:
        at = Path(at)
        out = at / "feedback"
        out.mkdir()
        notes = []
        for what, more in (("Screenshot", ",screenshots"), ("Crash", "")):
            name = f"betaFeedback{what}Submissions"
            got = call("GET", f"apps/{app}/{name}?limit=50&sort=-createdDate&include=build&fields[builds]=version&fields[{name}]=createdDate,comment,deviceModel,osVersion,locale,appUptimeInMilliseconds,batteryPercentage,build{more}", may_fail=True)
            builds = {x["id"]: x["attributes"]["version"] for x in got.get("included", []) if x["type"] == "builds"}
            for x in got["data"]:
                a = x["attributes"]
                a["kind"], a["build"] = what, builds.get(((x.get("relationships") or {}).get("build", {}).get("data") or {}).get("id"))
                a["files"] = []
                for i, picture in enumerate(a.pop("screenshots", None) or []):
                    file = f"{x['id']}-{i}"
                    with urllib.request.urlopen(picture["url"], timeout=60) as got_: (out / file).write_bytes(got_.read())
                    a["files"].append(file)
                if what == "Crash": a["log"] = (call("GET", f"{name}/{x['id']}/crashLog", may_fail=True)["data"] or {}).get("attributes", {}).get("logText")
                notes.append(a)
        (out / "notes.json").write_text(json.dumps(notes))
        subprocess.run(["tar", "-czf", at / "all.tgz", "-C", at, "feedback"], check=True)
        (at / "pass").write_text(base64.b64encode(os.urandom(32)).decode())
        (at / "reader.pem").write_bytes(reader)
        subprocess.run(["openssl", "enc", "-aes-256-cbc", "-pbkdf2", "-in", at / "all.tgz", "-out", at / "all.enc", "-pass", f"file:{at / 'pass'}"], check=True)
        subprocess.run(["openssl", "pkeyutl", "-encrypt", "-pubin", "-inkey", at / "reader.pem", "-pkeyopt", "rsa_padding_mode:oaep", "-in", at / "pass", "-out", at / "pass.enc"], check=True)
        for part in ("pass", "all"): print(f"{part.upper()} " + "\n".join(re.findall(".{1,4000}", base64.b64encode((at / f"{part}.enc").read_bytes()).decode())) + "\nEND")


if __name__ == "__main__":
    if sys.argv[1] == "testers": testers()
    elif sys.argv[1] == "check": check()
    elif sys.argv[1] == "status": status()
    elif sys.argv[1] == "purchase": purchase()
    elif sys.argv[1] == "feedback": feedback()
    elif sys.argv[1] == "key": Path(sys.argv[2]).write_text(key())
    else: {"prepare": prepare, "clean": clean}[sys.argv[1]](Path(sys.argv[2]))
