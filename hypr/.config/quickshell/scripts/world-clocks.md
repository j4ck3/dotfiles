# world-clocks.py sources

`world-clocks.py` feeds the clock hover popup (`popups/ClockPopup.qml`). It lists
the regions that use Claude and OpenAI most for work and estimates when shared
API capacity is busiest. Researched 2026-11-05; revisit when new Economic Index
or traffic data lands.

## Regions

No public per-country numbers exist for Claude Code or Codex, so the list blends
general usage with developer counts.

- Anthropic Economic Index, Sept 2025: US 21.6% of Claude.ai use, India 7.2%,
  Brazil 3.7%. Within the US: California 25.3%, New York 9.3%, Texas 6.7%,
  Virginia 4.0%.
  <https://www.anthropic.com/research/anthropic-economic-index-september-2025-report>
- India brief: India is #2 at 5.8% and the most coding-heavy country.
  <https://www.anthropic.com/research/india-brief-economic-index>
- Similarweb, Sept 2026. claude.ai: US 25.1%, India 10.2%, UK 4.1%, France 3.6%,
  Japan 3.4%. chatgpt.com: US 21.1%, India 9.7%, Brazil 5.2%, Japan 4.9%,
  South Korea 3.25%.
- GitHub Octoverse 2025 developers: US 28M, India 21.9M, Brazil 6.9M, then UK,
  Japan, Germany, Indonesia 4.4M.
- Codex weekly users in India grew 27x in 2026 (CRN Asia).

Washington is included as the fifth state for its tech workforce and high
per-capita use; the report text names only four states by volume.

## Slow and fast windows

- Slowest: Anthropic's published peak, weekdays 05:00–11:00 Pacific
  (14:00–20:00 Stockholm year-round). Anthropic used it for faster session-limit
  drain from March 2026. Claude incidents in Aug–Sep 2026 clustered around
  13:50–16:11 UTC.
- Fastest: 00:00–05:00 UTC (01:00–06:00 Stockholm in winter). An OpenRouter
  sample from Nov 2–5, 2026 showed OpenAI first-party tok/s 5–8% above median
  there and about 10% below median at 15–16 UTC. Anthropic tok/s stayed within
  ±3% all day; its time to first token was best in the same night hours and
  4–8% worse at 08–17 UTC.
- Weekends ran 3–10% faster for both vendors.

Caveat: the throughput sample is short, and OpenRouter traffic is not the same
pool as Claude Code subscriptions. Anthropic mostly absorbs peak load through
latency, limits and overload errors rather than slower token streams.
