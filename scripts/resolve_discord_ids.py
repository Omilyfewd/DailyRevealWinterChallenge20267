import json
import os
import urllib.error
import urllib.request

DISCORD_TOKEN = os.environ["DISCORD_BOT_TOKEN"].strip()
GUILD_ID = os.environ["DISCORD_GUILD_ID"].strip()
SUPABASE_URL = os.environ["SUPABASE_URL"].strip().rstrip("/")
SUPABASE_KEY = os.environ["SUPABASE_SERVICE_ROLE_KEY"].strip()
DRY_RUN = os.environ.get("DRY_RUN", "true").strip().lower() in ("true", "1", "yes")


def http_json(url, method="GET", headers=None, payload=None):
    req_headers = dict(headers or {})
    data = None
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        req_headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=req_headers, method=method)
    try:
        with urllib.request.urlopen(req) as resp:
            body = resp.read().decode("utf-8")
            return json.loads(body) if body else None
    except urllib.error.HTTPError as e:
        err_body = e.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {e.code} on {url}: {err_body}") from e


def fetch_all_members():
    headers = {
        "Authorization": f"Bot {DISCORD_TOKEN}",
        "User-Agent": "CoCTrackerBotIDResolver/1.0",
    }
    members = []
    after = None
    while True:
        query = "?limit=1000" + (f"&after={after}" if after else "")
        url = f"https://discord.com/api/v10/guilds/{GUILD_ID}/members{query}"
        batch = http_json(url, headers=headers)
        if not batch:
            break
        members.extend(batch)
        if len(batch) < 1000:
            break
        after = batch[-1]["user"]["id"]
    return members


def fetch_participants():
    url = f"{SUPABASE_URL}/rest/v1/participants?select=username,discord_user_id"
    headers = {"apikey": SUPABASE_KEY}
    return http_json(url, headers=headers) or []


def upsert_snowflake_map(rows):
    url = f"{SUPABASE_URL}/rest/v1/snowflake_map?on_conflict=username"
    headers = {
        "apikey": SUPABASE_KEY,
        "Prefer": "resolution=merge-duplicates",
    }
    chunk_size = 200 #smol chunks to stay under upsert limits :O
    for i in range(0, len(rows), chunk_size):
        chunk = rows[i : i + chunk_size]
        http_json(url, method="POST", headers=headers, payload=chunk)


def main():
    members = fetch_all_members()
    discord_map = {}
    for m in members:
        user = m.get("user") or {}
        if user.get("bot"):
            continue
        username = user["username"].strip().lower().rstrip("_") #underscore stripped in discord scraping
        discord_map[username] = str(user["id"])

    print(f"Fetched {len(discord_map)} non-bot members from Discord guild {GUILD_ID}.")

    participants = fetch_participants()
    matched_rows = []
    unmatched_usernames = []

    for p in participants:
        uname = (p.get("username") or "").strip().lower() 
        if not uname:
            continue
        lookup = uname.rstrip("_") #i know this is a little goofy, but its to prevent duplicates
        if lookup in discord_map:
            matched_rows.append({
                "username": uname,
                "snowflake_id": discord_map[lookup],
            })
        else:
            unmatched_usernames.append(uname)

    print(f"Participants in DB: {len(participants)}")
    print(f"Matched to Discord server: {len(matched_rows)}")
    print(f"Unmatched (not in server or typo): {len(unmatched_usernames)}")

    if unmatched_usernames:
        print("Unmatched usernames:")
        for u in sorted(unmatched_usernames):
            print(f"  - {u}")

    if not matched_rows:
        print("No matching rows to upsert. Exiting.")
        return

    if DRY_RUN:
        print("\nDRY_RUN=true — Preview of matched rows (nothing written to Supabase):")
        for r in matched_rows:
            print(f"  {r['username']} -> {r['snowflake_id']}")
        return

    upsert_snowflake_map(matched_rows)
    print(f"\nUpserted {len(matched_rows)} rows into public.snowflake_map.")


if __name__ == "__main__":
    main()
