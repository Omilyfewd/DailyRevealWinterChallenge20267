import datetime
import json
import os
import urllib.error
import urllib.parse
import urllib.request

DISCORD_TOKEN = os.environ["DISCORD_BOT_TOKEN"].strip()
CHANNEL_ID = os.environ["DISCORD_SUMMARY_CHANNEL_ID"].strip()
SUPABASE_URL = os.environ["SUPABASE_URL"].strip().rstrip("/")
SUPABASE_KEY = os.environ["SUPABASE_SERVICE_ROLE_KEY"].strip()
DRY_RUN = os.environ.get("DRY_RUN", "false").strip().lower() in ("true", "1", "yes")
END_DATE_INPUT = os.environ.get("END_DATE", "").strip()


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


def get_week_window():
    if END_DATE_INPUT:
        end_date = datetime.date.fromisoformat(END_DATE_INPUT)
    else:
        # Current date in PST (UTC-8)
        pst_now = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=-8)))
        end_date = pst_now.date()
    start_date = end_date - datetime.timedelta(days=6)
    return start_date, end_date


def fetch_weekly_credits(start_date, end_date):
    params = urllib.parse.urlencode({
        "select": "challenge_date,discord_user_id",
        "and": f"(challenge_date.gte.{start_date.isoformat()},challenge_date.lte.{end_date.isoformat()})",
    })
    url = f"{SUPABASE_URL}/rest/v1/daily_credits?{params}"
    headers = {"apikey": SUPABASE_KEY}
    return http_json(url, headers=headers) or []


def post_discord_message(content):
    url = f"https://discord.com/api/v10/channels/{CHANNEL_ID}/messages"
    headers = {
        "Authorization": f"Bot {DISCORD_TOKEN}",
        "User-Agent": "CoCTrackerBotWeeklySummary/1.0",
    }
    return http_json(url, method="POST", headers=headers, payload={"content": content})


def main():
    start_date, end_date = get_week_window()
    credits = fetch_weekly_credits(start_date, end_date)

    total_completions = len(credits)
    unique_participants = len({row["discord_user_id"] for row in credits})

    message = (
        f"📊 **Weekly Recap Time!!! ({start_date.strftime('%b %d')} – {end_date.strftime('%b %d')})**\n"
        f"• **Challenges completed this week:** {total_completions}\n"
        f"• **Active participants:** {unique_participants}\n\n"
        f"We highkey cooked this week! Lets stay locked: "
        f"https://omilyfewd.github.io/DailyRevealWinterChallenge20267/"
    )

    print(message)

    if DRY_RUN:
        print("\nDRY_RUN=true — Message not posted to Discord.")
        return

    post_discord_message(message)
    print(f"\nPosted weekly summary to channel {CHANNEL_ID}.")


if __name__ == "__main__":
    main()
