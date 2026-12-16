#!/usr/bin/env python3
"""Game page setup through Open Cloud. Runs ONLY inside GitHub Actions (.github/workflows/ops.yml).

What it does, each step on its own (one failing step does not stop the others):
1. Sets the start place's name, description and Max Players.
2. Uploads the store art in tools/store/out (made by tools/store/render.js) as image assets.
   Uploaded IDs are kept in tools/ops/store-assets.json by file hash, so a re-run only
   uploads the images that changed.
3. Sets the game icon and the thumbnails. If the Assets API refuses, it falls back to the
   localization endpoints for English.
4. Takes every old Carrot Market game pass and developer product off sale.
5. Writes a sanitized log to tools/ops/ops-log.md (status codes and short bodies, never the key).

The API key comes from the environment variable ROBLOX_KEY (the Actions secret). It is never
printed or written to disk.
"""
import hashlib
import json
import os
import time
import urllib.error
import urllib.request
import uuid

UNIVERSE = "10769879996"
PLACE = "87874194731556"
API = "https://apis.roblox.com"
ART_DIR = "tools/store/out"
ASSETS_FILE = "tools/ops/store-assets.json"
LOG_FILE = "tools/ops/ops-log.md"

NAME = "City of Thieves"
SERVER_SIZE = 8
DESCRIPTION = """Sneak into the bank, grab the loot and stack it SKY HIGH on your back!

The higher your stack, the more cash you make... but you get slower and easier to spot.
Should you take one more thing?

- Stack loot on your back: TVs, piggy banks, golden toilets!
- Sneak past the guards: stay out of their yellow vision cones
- THROW loot to distract them: guards always save the loot first
- Load the van and DRIVE before the police show up
- Spend your cash on businesses that earn money while you're away

Cartoon slapstick. No weapons, no blood. Works great on phones.

Early prototype: more banks, crews and bosses are coming!"""

ICON = "icon.png"
THUMBNAILS = [
    ("hero.png", "A thief carries a tall stack of loot past a guard"),
    ("stack.png", "Stack your loot sky high"),
    ("throw.png", "Throw loot to distract the guard"),
    ("van.png", "Load the van and drive away with the cash"),
    ("sneak.png", "Sneak past the guards' vision cones"),
]

KEY = os.environ.get("ROBLOX_KEY", "").strip()
log_lines = []


def log(line):
    # Never let the key reach the log, whatever an API echoes back.
    if KEY:
        line = line.replace(KEY, "***")
    print(line)
    log_lines.append(line)


def short(text, n=400):
    text = (text or "").strip().replace("\n", " ")
    return text if len(text) <= n else text[:n] + "…"


def request(method, url, body=None, content_type=None):
    headers = {"x-api-key": KEY}
    if content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(url, data=body, method=method, headers=headers)
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return r.status, r.read().decode("utf-8", "replace")
        except urllib.error.HTTPError as e:
            text = e.read().decode("utf-8", "replace")
            if e.code in (429, 500, 502, 503) and attempt < 3:
                time.sleep(5 * (attempt + 1))
                continue
            return e.code, text
        except urllib.error.URLError as e:
            if attempt < 3:
                time.sleep(3)
                continue
            return 0, str(e)
    return 0, "retries exhausted"


def multipart(fields, files=None):
    """fields: name -> str. files: name -> (filename, bytes, content type)."""
    boundary = "----cot" + uuid.uuid4().hex
    out = b""
    for k, v in fields.items():
        out += f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n'.encode() + str(v).encode() + b"\r\n"
    for k, (fname, data, ctype) in (files or {}).items():
        out += (
            f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"; filename="{fname}"\r\n'
            f"Content-Type: {ctype}\r\n\r\n"
        ).encode() + data + b"\r\n"
    out += f"--{boundary}--\r\n".encode()
    return out, f"multipart/form-data; boundary={boundary}"


def as_json(text):
    try:
        return json.loads(text or "{}")
    except ValueError:
        return {}


# --- 1. Name, description, Max Players ---------------------------------------------------


def set_place_info():
    body = json.dumps({"displayName": NAME, "description": DESCRIPTION, "serverSize": SERVER_SIZE}).encode()
    url = f"{API}/cloud/v2/universes/{UNIVERSE}/places/{PLACE}?updateMask=displayName,description,serverSize"
    status, text = request("PATCH", url, body, "application/json")
    log(f"- PLACE name/description/serverSize: HTTP {status} {short(text, 200)}")
    if status == 200:
        return True
    # Max Players can need a different permission: try name and description alone.
    url = f"{API}/cloud/v2/universes/{UNIVERSE}/places/{PLACE}?updateMask=displayName,description"
    body = json.dumps({"displayName": NAME, "description": DESCRIPTION}).encode()
    status, text = request("PATCH", url, body, "application/json")
    log(f"- PLACE name/description (retry without serverSize): HTTP {status} {short(text, 200)}")
    return status == 200


# --- 2. Upload images --------------------------------------------------------------------


def creator():
    status, text = request("GET", f"{API}/cloud/v2/universes/{UNIVERSE}")
    log(f"- UNIVERSE: HTTP {status} {short(text, 200)}")
    data = as_json(text)
    if data.get("group"):
        return {"groupId": str(data["group"]).split("/")[-1]}
    if data.get("user"):
        return {"userId": str(data["user"]).split("/")[-1]}
    return None


def wait_operation(op_path):
    for _ in range(30):
        status, text = request("GET", f"{API}/assets/v1/{op_path}")
        data = as_json(text)
        if status != 200:
            log(f"  - operation: HTTP {status} {short(text, 200)}")
            return None
        if data.get("done"):
            asset_id = (data.get("response") or {}).get("assetId")
            if not asset_id:
                log(f"  - operation done without asset: {short(text, 300)}")
            return asset_id
        time.sleep(2)
    log("  - operation timed out")
    return None


def upload_image(fname, who, known):
    path = os.path.join(ART_DIR, fname)
    data = open(path, "rb").read()
    digest = hashlib.sha256(data).hexdigest()
    if known.get(fname, {}).get("sha256") == digest:
        log(f"- IMAGE {fname}: unchanged, asset {known[fname]['assetId']}")
        return known[fname]["assetId"]
    req = {
        "assetType": "Image",
        "displayName": f"City of Thieves {fname.removesuffix('.png')}",
        "description": "Game page art for City of Thieves",
        "creationContext": {"creator": who},
    }
    body, ctype = multipart({"request": json.dumps(req)}, {"fileContent": (fname, data, "image/png")})
    status, text = request("POST", f"{API}/assets/v1/assets", body, ctype)
    log(f"- IMAGE {fname}: HTTP {status} {short(text, 200)}")
    op = as_json(text).get("path")
    if status != 200 or not op:
        return None
    asset_id = wait_operation(op)
    if asset_id:
        known[fname] = {"sha256": digest, "assetId": str(asset_id)}
        log(f"  - asset {asset_id}")
    return asset_id


# --- 3. Icon and thumbnails --------------------------------------------------------------


def patch_place_asset(mask, payload):
    payload = {"assetId": PLACE, **payload}
    body, ctype = multipart({"request": json.dumps(payload)})
    status, text = request("PATCH", f"{API}/assets/v1/assets/{PLACE}?updateMask={mask}", body, ctype)
    log(f"- PLACE {mask}: HTTP {status} {short(text, 300)}")
    return status == 200


def legacy_icon():
    data = open(os.path.join(ART_DIR, ICON), "rb").read()
    body, ctype = multipart({}, {"Files": (ICON, data, "image/png")})
    url = f"{API}/legacy-game-internationalization/v1/game-icon/games/{UNIVERSE}/language-codes/en"
    status, text = request("POST", url, body, ctype)
    log(f"- ICON (fallback, en): HTTP {status} {short(text, 300)}")
    return status == 200


def legacy_thumbnails():
    ok = True
    base = f"{API}/legacy-game-internationalization/v1/game-thumbnails/games/{UNIVERSE}/language-codes/en"
    for fname, alt in THUMBNAILS:
        data = open(os.path.join(ART_DIR, fname), "rb").read()
        body, ctype = multipart({}, {"Files": (fname, data, "image/png")})
        status, text = request("POST", f"{base}/image", body, ctype)
        log(f"- THUMBNAIL {fname} (fallback, en): HTTP {status} {short(text, 200)}")
        ok = ok and status == 200
        image_id = as_json(text).get("mediaAssetId")
        if image_id:
            body = json.dumps(alt).encode()
            s2, t2 = request("POST", f"{base}/images/{image_id}/alt-text", body, "application/json")
            log(f"  - alt text: HTTP {s2} {short(t2, 120)}")
    return ok


# --- 4. Old Carrot Market passes and products off sale ------------------------------------


def items_of(obj):
    out = []
    if isinstance(obj, list):
        out.extend(x for x in obj if isinstance(x, dict) and "name" in x)
    elif isinstance(obj, dict):
        for v in obj.values():
            if isinstance(v, list):
                out.extend(items_of(v))
    return out


def find_id(obj):
    for k in ("productId", "developerProductId", "gamePassId", "id", "targetId"):
        v = obj.get(k)
        if isinstance(v, int) and v > 0:
            return v
        if isinstance(v, str) and v.isdigit():
            return int(v)
    return None


def take_off_sale(kind):
    path = (
        f"/game-passes/v1/universes/{UNIVERSE}/game-passes"
        if kind == "pass"
        else f"/developer-products/v2/universes/{UNIVERSE}/developer-products"
    )
    token, items = "", []
    for _ in range(20):
        url = f"{API}{path}/creator?pageSize=50" + (f"&pageToken={token}" if token else "")
        status, text = request("GET", url)
        log(f"- LIST {kind}: HTTP {status} {short(text, 200)}")
        if status != 200:
            return False
        data = as_json(text)
        items.extend(items_of(data))
        token = data.get("nextPageToken") if isinstance(data, dict) else None
        if not token:
            break
    ok = True
    for it in items:
        item_id = find_id(it)
        if not item_id or it.get("isForSale") is False:
            continue
        body, ctype = multipart({"isForSale": "false"})
        status, text = request("PATCH", f"{API}{path}/{item_id}", body, ctype)
        log(f"  - off sale {kind} {item_id} '{it.get('name')}': HTTP {status} {short(text, 150)}")
        ok = ok and status in (200, 204)
    return ok


def main():
    if not KEY:
        log("ROBLOX_KEY is empty: nothing done.")
        return
    results = {}
    results["name/description"] = set_place_info()

    known = as_json(open(ASSETS_FILE).read()) if os.path.exists(ASSETS_FILE) else {}
    who = creator()
    ids = {}
    if who:
        for fname in [ICON] + [f for f, _ in THUMBNAILS]:
            ids[fname] = upload_image(fname, who, known)
        with open(ASSETS_FILE, "w") as f:
            json.dump(known, f, indent=2, sort_keys=True)
            f.write("\n")

    icon_ok = bool(ids.get(ICON)) and patch_place_asset("icon", {"icon": f"assets/{ids[ICON]}"})
    results["icon"] = icon_ok or legacy_icon()

    previews = [{"asset": f"assets/{ids[f]}", "altText": alt} for f, alt in THUMBNAILS if ids.get(f)]
    thumbs_ok = len(previews) == len(THUMBNAILS) and patch_place_asset("previews", {"previews": previews})
    results["thumbnails"] = thumbs_ok or legacy_thumbnails()

    results["passes off sale"] = take_off_sale("pass")
    results["products off sale"] = take_off_sale("product")

    log("")
    log("## Summary")
    for k, v in results.items():
        log(f"- {k}: {'OK' if v else 'FAILED'}")


if __name__ == "__main__":
    try:
        main()
    finally:
        with open(LOG_FILE, "w") as f:
            f.write("# ops log (store page)\n\n" + time.strftime("%Y-%m-%d %H:%M UTC", time.gmtime()) + "\n\n")
            f.write("\n".join(log_lines) + "\n")
