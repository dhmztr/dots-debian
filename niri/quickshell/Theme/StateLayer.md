# Compositor state layer

## Coupling as it stood (before WmState)

`Theme/NiriState.qml` was the single choke point, and it was niri-shaped in its
name, its data and its actions:

- **Transport** — one long-lived `niri msg -j event-stream` `Process` in the
  singleton itself.
- **Data** — `workspaces` held *niri Workspace objects verbatim* (`id`, `idx`,
  `output`, `is_active`, `is_focused`), `_windows` held *niri Window objects
  verbatim* keyed by id, and `focusedWindow` was one of those objects, so every
  consumer read niri's own record shapes.
- **Actions** — not in the state layer at all. Each widget built its own
  `niri msg action …` argv (`Workspaces.qml`).

The seven consumers, and what each actually needed:

| consumer | reads | real need |
|---|---|---|
| `Bar/widgets/Workspaces.qml` | `workspaces`, `focusedOutput` | per-output workspace list + focus action |
| `Bar/widgets/ActiveWindow.qml` | `focusedWindow.app_id` | focused window |
| `Launcher/Launcher.qml` | `_windows` (iterates the map) | every window's `title`/`app_id`/`id` |
| `Notifications/NotifState.qml` | `focusedOutput` | focused output name |
| `OSD/OSD.qml` | `focusedOutput` | focused output name |
| `Polkit/PolkitDialog.qml` | `focusedOutput` | focused output name |
| `Bar/Dashboard/SettingsState.qml` | nothing from the singleton — shells out to `niri msg -j outputs` / `niri msg output … scale` itself | per-output scale |

So five of the seven only ever wanted `focusedOutput` or `focusedWindow`: both
neutral already. Only `Workspaces.qml` and `Launcher.qml` touched niri's actual
record shapes, and `SettingsState.qml` bypassed the choke point entirely.

## After

`Theme/WmState.qml` is the neutral singleton. It owns one normalised model and
the action verbs; `Theme/WmNiri.qml` is the backend behind it, holding the
transport and the translation out of niri's record shapes.
`Theme/NiriState.qml` stays as a thin deprecated alias so the seven consumers
did not have to change. `Bar/Dashboard/SettingsState.qml` keeps its own niri
`Process` calls for output scaling.

Columns are part of the model: niri's windows carry
`layout.pos_in_scrolling_layout` plus `tile_size`, which `WmNiri` regroups into
`{ id, width_frac, focused, windows }`. A layout with no columns reports
`columns: []` and consumers fall back to each workspace's flat `windows` list.

## Owned vs. shown, and a dynamic count

What a workspace *belongs* to and what an output *shows* are two different
things, and the layer names them apart rather than conflating them into one
flag: `output` stays ownership, `workspacesFor(output)` lists what belongs to
it, `visible` (niri's `is_active`) is the one its owner is showing, and
`focused` (niri's `is_focused`) is the single workspace holding input focus
everywhere, always also visible. `visibleWorkspace(output)` answers "what is
this output showing" directly.

Workspaces are dynamic — numbered 1..N per output, an empty one always waiting
at the end, spare empties dropped — so `Workspaces.qml` renders whatever
`workspacesFor(output)` returns instead of padding or assuming a fixed row, and
a workspace's `name` is only unique within its own owner.

`Overview.qml` is reachable with `MOD+O` (`configs/niri/config.kdl` pokes the
`qs-overview` FIFO); niri's own overview keeps `MOD+ESCAPE`.

## recency

`Launcher.qml` ranks window search results by recency as a tiebreak under
equal text-match score (so the window you just left outranks one you haven't
touched in days). niri's Window objects carry their own `focus_timestamp`;
`WmNiri` copies it onto `recency` as each window enters `windows`
(`WindowsChanged` / `WindowOpenedOrChanged`), so the ranking is exactly what it
was before this field existed on `WmState`.
