#!/usr/bin/env python3
"""World clocks + estimated Claude/OpenAI API load for the Quickshell clock popup.

Zones are the countries and US states with the largest work/coding use of
Claude and OpenAI (sources in world-clocks.md next to this script). Each zone
carries a weight: its rough share of combined work-hour API traffic. The load
curve sums, for every hour, each zone's weight times how busy a typical
workday is at that local hour. Busy hours mean shared capacity and lower
tokens/sec; quiet hours mean faster streams.

Output is one JSON object on stdout. QML has no Intl/timeZone support, so the
DST-correct local times come from zoneinfo here.
"""
from __future__ import annotations

import json
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

HOME_TZ = "Europe/Stockholm"

# label, area, IANA zone, weight (rough share of combined Claude + OpenAI work
# traffic). Blend of Anthropic Economic Index shares (US 21.6%, India 7.2%,
# Brazil 3.7%; CA 25.3%, NY 9.3%, TX 6.7%, VA 4.0% of US Claude use),
# Similarweb claude.ai / chatgpt.com country traffic (Sept 2026) and GitHub
# Octoverse 2025 developer counts. Sources: world-clocks.md.
ZONES = [
    ("California", "US", "America/Los_Angeles", 0.17),
    ("New York", "US", "America/New_York", 0.08),
    ("Texas", "US", "America/Chicago", 0.05),
    ("Washington", "US", "America/Los_Angeles", 0.04),
    ("Virginia", "US", "America/New_York", 0.03),
    ("India", "IN", "Asia/Kolkata", 0.14),
    ("United Kingdom", "GB", "Europe/London", 0.06),
    ("Germany", "DE", "Europe/Berlin", 0.04),
    ("France", "FR", "Europe/Paris", 0.04),
    ("Brazil", "BR", "America/Sao_Paulo", 0.06),
    ("Japan", "JP", "Asia/Tokyo", 0.06),
    ("South Korea", "KR", "Asia/Seoul", 0.04),
    ("Indonesia", "ID", "Asia/Jakarta", 0.03),
]

# Anthropic's published peak: weekdays 05:00-11:00 Pacific. During it Claude
# subscriptions drain session limits faster; it is the busiest stretch for
# shared capacity, so expect the lowest tokens/sec here.
PEAK_TZ = "America/Los_Angeles"
PEAK_START, PEAK_END = 5, 11

# Measured on OpenRouter (Nov 2026): OpenAI first-party tok/s is ~5-8% above
# median and TTFT lowest at 00-05 UTC; Anthropic tok/s stays flat but TTFT is
# best in the same hours.
FAST_UTC_START, FAST_UTC_END = 0, 5

# Relative activity of knowledge workers by local hour (0..23), weekday.
WORKDAY = [
    0.05, 0.03, 0.02, 0.02, 0.02, 0.04, 0.10, 0.25,
    0.55, 0.85, 1.00, 1.00, 0.80, 0.90, 1.00, 1.00,
    0.90, 0.70, 0.45, 0.35, 0.30, 0.25, 0.15, 0.08,
]
WEEKEND_FACTOR = 0.30


def activity(local: datetime) -> float:
    a = WORKDAY[local.hour]
    return a * WEEKEND_FACTOR if local.weekday() >= 5 else a


def in_peak(utc: datetime) -> bool:
    la = utc.astimezone(ZoneInfo(PEAK_TZ))
    return la.weekday() < 5 and PEAK_START <= la.hour < PEAK_END


def peak_window_local(home_now: datetime) -> str:
    """Anthropic's peak converted to home time for the next weekday."""
    la = ZoneInfo(PEAK_TZ)
    d = home_now.astimezone(la).date()
    while d.weekday() >= 5:
        d += timedelta(days=1)
    s = datetime(d.year, d.month, d.day, PEAK_START, tzinfo=la).astimezone(home_now.tzinfo)
    e = datetime(d.year, d.month, d.day, PEAK_END, tzinfo=la).astimezone(home_now.tzinfo)
    return f"{s:%H}–{e:%H}"


def fast_window_local(home: ZoneInfo) -> str:
    today = datetime.now(timezone.utc).replace(minute=0, second=0, microsecond=0)
    s = today.replace(hour=FAST_UTC_START).astimezone(home)
    e = today.replace(hour=FAST_UTC_END).astimezone(home)
    return f"{s:%H}–{e:%H}"


def load_at(utc: datetime) -> float:
    return sum(w * activity(utc.astimezone(ZoneInfo(tz))) for _, _, tz, w in ZONES)


def fmt_offset(td: timedelta) -> str:
    mins = int(td.total_seconds() // 60)
    sign = "+" if mins >= 0 else "-"
    h, m = divmod(abs(mins), 60)
    return f"{sign}{h}" + (f":{m:02d}" if m else "")


def window(points: list[dict], pick_low: bool) -> str:
    """Longest circular run of hours in the bottom (or top) third of the curve."""
    n = len(points)
    vals = sorted(p["load"] for p in points)
    cut = vals[n // 3] if pick_low else vals[n - n // 3 - 1]
    hit = [(p["load"] <= cut) if pick_low else (p["load"] >= cut) for p in points]
    best_len, best_start, run_start = 0, 0, None
    for i in range(n * 2):
        if hit[i % n]:
            if run_start is None:
                run_start = i
            length = i - run_start + 1
            if best_len < length <= n:
                best_len, best_start = length, run_start
        else:
            run_start = None
    if not best_len:
        return "--"
    first = points[best_start % n]["hour"]
    return f"{first:02d}–{(first + best_len) % 24:02d}"


def main() -> None:
    now = datetime.now(timezone.utc)
    home = ZoneInfo(HOME_TZ)
    home_now = now.astimezone(home)
    home_off = home_now.utcoffset() or timedelta()

    clocks = []
    for label, area, tz, weight in ZONES:
        local = now.astimezone(ZoneInfo(tz))
        off = (local.utcoffset() or timedelta()) - home_off
        clocks.append({
            "label": label,
            "area": area,
            "tz": tz,
            "time": local.strftime("%H:%M"),
            "weekday": local.strftime("%a"),
            "rel": fmt_offset(off),
            "day": (local.date() - home_now.date()).days,
            "weight": weight,
            "working": local.weekday() < 5 and 9 <= local.hour < 18,
        })

    # Next 24 hours, starting at the current Stockholm hour.
    base = now.replace(minute=0, second=0, microsecond=0)
    curve = []
    for i in range(24):
        t = base + timedelta(hours=i)
        curve.append({
            "hour": t.astimezone(home).hour,
            "load": load_at(t + timedelta(minutes=30)),
            "peak": in_peak(t + timedelta(minutes=30)),
        })

    # Typical weekday (a Wednesday in Stockholm) for the fixed summary windows.
    wed = (home_now - timedelta(days=home_now.weekday() - 2)).replace(
        hour=0, minute=0, second=0, microsecond=0)
    weekday = [{"hour": h, "load": load_at(wed + timedelta(hours=h, minutes=30))}
               for h in range(24)]
    peak = max(max(p["load"] for p in weekday), max(p["load"] for p in curve)) or 1
    for p in curve:
        p["norm"] = round(p["load"] / peak, 3)
        del p["load"]

    print(json.dumps({
        "ok": True,
        "home_tz": HOME_TZ,
        "clocks": clocks,
        "curve": curve,
        "now_norm": round(load_at(now) / peak, 3),
        "slow_window": peak_window_local(home_now),
        "model_busy_window": window(weekday, pick_low=False),
        "in_peak": in_peak(now),
        "fast_window": fast_window_local(home),
        "model_quiet_window": window(weekday, pick_low=True),
        "weekend": home_now.weekday() >= 5,
    }))


if __name__ == "__main__":
    main()
