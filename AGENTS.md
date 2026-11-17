# Working Agreement — UR Laundry

This file is the contract for how we (you, the developer, and the AI assistant)
work together on this project. Read it before doing anything.

> **Starting a session?** Read this file, then **`docs/STATUS.md`** — it says
> where we are, how the code is structured, and what the next step is. Then follow
> the per-step loop below.

## How we work

- **Small steps.** One step = one goal, one verification, one commit. No batching
  multiple goals into a single change.
- **Explain before changing.** Before touching code, state plainly *what* will
  change and *why*. Wait for the change to make sense before writing it.
- **Verification is the developer's job.** After a change, provide a verification
  checklist the developer runs themselves. The checklist must include:
  - where to set breakpoints,
  - what to inspect at each breakpoint (values, state, UI),
  - the expected result.
- **Never silently touch project configuration.** Do not change build settings,
  `Info.plist` keys, entitlements, or capabilities on your own. Instead, name the
  exact place in Xcode (target, tab, field) and let the developer make the change.
- **Don't modernize working-but-unverified code.** Do not rewrite or "clean up"
  provided code until we have verified it works as given. Make it work first,
  refactor later and only when asked.
- **Docs stay current as part of the step.** Update the relevant files in `docs/`
  within the same step that changes behavior — never "later."
- **Suggest, don't commit.** At the end of every step, suggest a commit message.
  The developer runs the commit.

## Project targets (do not weaken to silence errors)

- **iOS:** 26
- **Xcode:** 26.6
- **Language:** Swift, using the project's default concurrency settings.

If an error appears, fix the root cause. Do **not** lower the deployment target,
disable Swift concurrency checking, or loosen other safety settings just to make
an error go away. If a target change is genuinely required, stop and discuss it
first.

## The per-step loop (how every step runs)

1. **Say the plan** — what you'll change and why — before editing code.
2. **Make the change** (small; one goal).
3. **Build** with the Xcode `BuildProject` tool; fix errors at the root.
4. **Update `docs/`** affected by the change in the same step.
5. **Give the developer a verification checklist** (steps, breakpoints, expected
   results) to run themselves.
6. **Suggest a commit message**; the developer commits.

## Docs map

- `docs/STATUS.md` — **start here**: current progress, architecture/file map, next step.
- `docs/APP_OVERVIEW.md` — what the app does and what each screen does.
- `docs/README.md` — what UR Laundry is, how to build/run, simulator needs.
- `docs/AGENDA.md` — milestones with status, each with a "done when" test.
- `docs/BUGLIST.md` — running bug log.
- `docs/DECISIONS.md` — running decision log (every decision + why).
