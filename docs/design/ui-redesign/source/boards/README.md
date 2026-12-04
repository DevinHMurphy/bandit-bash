# Board source

Each `.dc.html` file is one board from the Claude Design canvas, written in HTML. Use them to read
exact sizes, colours, spacing and strings, not to port. `{{…}}` placeholders and `<sc-for>` /
`<sc-if>` blocks are filled by the canvas at render time from the script at the bottom of each
file. Read that script for the example data and per-state logic.

`<dc-import name="X">` pulls in `X.dc.html`, so a screen board is built from shared parts:

- `HudScreen2`: the battle HUD frame
- `MapScene7`: the map with unit tokens and objective overlays (`scenario` prop)
- `MapUnits7`: the unit token in every state
- `Panel11`: the forecast panel
- `Objective`: the objective panel

`canvas.json` is the canvas layout, with every board's title, size and page.
