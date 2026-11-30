# Build Report Template

Every build agent writes its final report from this template, so the orchestrator can check it
and merge it in one pass. The REPORT block of each build prompt points here
([prompt-kit.md](prompt-kit.md#prompt-skeleton)).

## Rules

- Keep every section, in this order. Write "None" in a section with nothing in it; never drop one.
- Paste real output (verdict lines, paths, hashes). Don't paraphrase it.
- Name things by path, class and case file; give markers and assumptions as `path:line`.
- One line per item. Say what now happens, not how you got there.
- The report is your final message, as plain Markdown. Don't commit it as a file.
- It replaces the CLAUDE.md §5 summary: every part of §5 has a section here.

## Template

````markdown
# <ID> report: <scope, as in the prompt's first line>

Branch: `feature/<ID>` in `../Bandit_Bash-<ID>`, branched from `dev` at <short hash>

## Status

| Field | Value |
|-------|-------|
| Step | <ID>, <plan>, Lane <X> |
| Result | Done / Partial: <what is left> / Blocked: <on what> |
| Commits | <short hash> <subject>, one per line; dev merged in at <dev short hash> |
| Full run | <cases> cases in <suites> suites: ALL PASS (or see Verification) |
| Report | <path printed by run_tests.sh> |
| Captures | <folder>, 0 layout issues at 1280x720, 1920x1080, 1280x800 / No UI |
| Save impact | None / <block, section key, version change> |
| Network impact | None / <messages, routing or gates>; PROTOCOL_REVISION <old> -> <new> |
| Breaking changes | None / see Breaking Changes |
| Open questions | None / <count>, under Open questions |

## Built

Numbered to match the prompt's BUILD steps; one or two lines each.

1. <what now happens, and where>

## Not built

Anything in the prompt left out or done differently, and why. Bugs found outside the scope go
under Proposed record entries.

## Open questions

Everything waiting on the user, including choices you made that need confirming. Each is a
decision row; give the file and the numbers you used.

- Rows written: docs/plans/decisions/<file>, questions <N> to <M>

| Q | Question | Recommend | Why | Built meanwhile as |
|---|----------|-----------|-----|--------------------|
| <N> | <question> | <answer> | <reason> | <what the code does now> |

## Files changed

New, changed and deleted, grouped by folder, a few words each. Name any `.uid` moved and any
structural scene change (gdscript.md §7).

## Port summary

Gameplay or ported steps only; otherwise "Not a port".

- Vision sections read:
- Godot_FE/ files read:
- Behaviors preserved:
- Behaviors changed or dropped, and why:
- Values carried over: <value> from <source file>

## Assumptions and markers

- ASSUMPTION `path:line`: <what was assumed; what needs confirming>
- Marker added `<ID>` at `path:line`, mirrored in the class doc: yes / no
- Marker met and left `<ID>` at `path:line`

## Lane check

- Shared files appended to: <file>: <what>; enum values taken: <name = value>
- Files outside the lane touched: None / <file and why>
- Capture group: `<number_name>.gd`, runs after `<group>` / No captures
- The user's files untouched (boot.tscn, greybox_tile_set.tres, bandit_camp.tscn,
  game_theme.tres, .vscode/, assests/, untracked sprites): yes / <which and why>

## Verification

- Import and `--check-only`: <result>
- Full run: <paste the summary line and every FAIL or HUNG line>
- New cases: <count> in <suite> (`<case file>`)
- Capture run: <folder>; layout issues <n>; clipped-label scan <result>
- Checked by hand: <what> / Nothing

## Breaking Changes

The table from docs/standards/gdscript/names-and-scenes.md §6.4. Appended enum values and new or
changed network messages are rows here. Otherwise the line: No breaking changes.

| Change | Kind | Current | Proposed | Status | Places to check | Risk |
|--------|------|---------|----------|--------|-----------------|------|

## Proposed record entries

The orchestrator files these; don't edit the records yourself.

- Bug tracker: <title>: <steps>, expected vs actual, where it lives
- rebalance-and-features.md / ui-lift.md / design-items.md: <ID or "new">: <entry>
- Follow-ups for a later step: <what>

## Merge notes

Conflicts the orchestrator may meet with dev or a running lane, and what to try by hand after
the merge. Or "None".
````

## How the orchestrator reads it

1. **Branch and Status:** the branch line names what to merge; Result, commits, full run and the
   two impact rows decide whether it merges now.
2. **Built and Not built** against the prompt's BUILD steps: scope kept, nothing silently left out.
3. **Open questions and Assumptions:** go to the user in one batch, each with its recommendation,
   and are recorded in the decision file.
4. **Lane check** against the prompt's LANE block: owned folders, appended enums, capture number.
5. **Save, network and Breaking Changes:** only what the prompt allowed; a protocol bump when
   message meaning, routing or gates changed.
6. **Proposed record entries:** filed in the merge commit, under the next free IDs.
7. **Merge notes:** read before `git merge`; the orchestrator's own full run follows.
