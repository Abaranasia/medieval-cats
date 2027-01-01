# Archive Report: multiplayer-foundation

Archived 2027-01-01. Verify verdict: PASS WITH WARNINGS (0 critical). All 19 tasks complete.
Review: lineage review-0f5e7b2bc9a21f20, approved and bound to the change.

## Specs promoted to `openspec/specs/`
New domains, copied unchanged: `network-session`, `multiplayer-lobby`, `player-replication`.

## Open follow-ups
- Unauthenticated peers can hold pending slots for up to 8 s, which disables Start and can make joiners see "Session is full".
- A client kicked by the ready timeout sees "Host disconnected." although the host is still running.
- The player spawner fails silently when its node exports are not wired.
- Comments in `network_manager.gd` still describe the admission spike as unverified.
- The two-machine check ran before the spawner reference fix (`fc64704`).
