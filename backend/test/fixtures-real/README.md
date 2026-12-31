# Real fixtures (live backend responses, trimmed)

Captured 2026-12-31 by probing the deployed GolBeGol backend Worker
(which proxies GOAL API; the API key stays a Worker secret).
These are **backend-normalized** responses, NOT raw GOAL API payloads:
the Worker strips/renames upstream fields, so absence of a field here
does not prove absence upstream (see the v2 audit report).

Arrays are trimmed (usually first 3 items; events/stats 8, lineups 11,
standings 5) to keep the repo small. Values are real, unedited.
