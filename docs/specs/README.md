# Specs

What No AI Collisions Pro Edition must do, as numbered requirements. The offline tests in `tests/` name the IDs
they check; `spec_coverage.py` lists the requirements no test covers (DTM-Mods/.github, `ci/README.md`, section
"Specs"). Run the tests with `python tests/run_tests.py` and the check with
`python ../.github/ci/spec_coverage.py --strict` from the mod's folder; the CI build runs both (`spec-check: strict`
in `.github/workflows/build.yml`).

New work starts here: change the spec first, then the code and the tests. A requirement that is dropped is
struck through and stays (`~~**HELP-012**~~ Retired in 1.6.0.0, replaced by HELP-031.`); its number is never used
again.

| File | Area | IDs |
|------|------|-----|
| [package.md](package.md) | The mod package: modDesc.xml, loading, what it needs from the engine, multiplayer | `MOD-` |
| [traffic.md](traffic.md) | AI traffic: stopped traffic cars become pass-through and solid again | `TRAF-` |
| [helpers.md](helpers.md) | Stopped helpers: when a helper drives on, what is in its path, stuck AutoDrive helpers | `HELP-` |
| [queue.md](queue.md) | Other helpers in the path: queues, deadlocks, the same destination | `QUEUE-` |
| [passthrough.md](passthrough.md) | Passing through: what is switched off and when it comes back, the helper's load | `PASS-` |
| [contact.md](contact.md) | The contact check (AutoDrive helpers) and the tree check (every helper) | `CONT-` |
| [hooks.md](hooks.md) | Hooks into AutoDrive, Courseplay and the base game helper | `HOOK-` |
| [overdrive.md](overdrive.md) | AutoDrive Overdrive's per-vehicle "Drive through obstructions" setting | `OD-` |

Tags at the end of a requirement: `[manual]` only checkable in the game (no test needed), `[todo]` planned, not built.

Written in American English, like everything the player reads (color, center, plow; cover crop, not `catch crop`):
the spec check reports British spellings and terms.
