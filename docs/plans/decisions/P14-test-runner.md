# P14 Test runner and tooling: decisions

Answered questions for the test runner and the capture tooling. Each row's outcome is in the code
and docs it names.

| # | Question | Options | Recommendation | Status |
|---|----------|---------|----------------|--------|
| 1 | TL3: how the capture scan tells a clip on purpose | A Label trims or ellipsizes (`text_overrun_behavior`), or caps its lines (`max_lines_visible`, height only); a RichTextLabel only while `scroll_active` (height only); anything else cut is reported, measured against the box less its style margins with half a pixel of slack | **As built** (`tools/capture_screens.gd`); text cut by a clipping parent isn't covered yet | **Answered** (user, November 29, 2026): as built |
| 2 | TL3: how the rule lands | Fail now / a known-issues list that fails only on new hits | **Known list** (`KNOWN_CLIPS`): one entry, the hint bar's text "too tall" (BUG-068); a width clip on the bar still fails; an entry matching nothing prints a NOTE to remove it | **Answered** (user, November 29, 2026): as built |
