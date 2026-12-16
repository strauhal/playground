# Architecture decision

## Decision

Build the device as a Max for Live MIDI device. Use the documented Live Object Model for Arrangement data and the documented `ControlSurface.grab_control` / `release_control` mechanism to take exclusive ownership of Push 2's `Button_Matrix`, Octave/Page navigation buttons, and Repeat/Accent as explicit ribbon-reset buttons. Shift and Select remain under Live's standard Push control. Parse only the touch strip's high-resolution pitch-bend position from the exact `FromPush` virtual input used by this installation. Deliberately ignore note-12 contact/release because this virtual bridge reports it unreliably. Do not merge the control-surface MIDI stream or native touch proxy with the position stream: simultaneous sources report different representations and timing, which makes relative zoom flicker.

Do not use User Mode. Do not replace or fork Ableton's Push implementation for the first milestone.

The dedicated device track must select MIDI From `FromPush`, All Channels, Monitor `In`, and MIDI To `No Output`. The patch uses the standard Max for Live `midiin` path; that input remains subject to Live's track routing and therefore cannot, by itself, guarantee ribbon capture after another track is selected.

For track-independent ribbon capture, the repository also includes `patchers/Push Ribbon Bridge.maxpat`. This standalone Max patch reads Push pitch-bend data directly and sends `/push/ribbon <0..16383>` over UDP port 9001. The M4L device receives that stream with `udpreceive`, so the ribbon remains available when Live changes the selected track. The direct `midiin` path remains as a fallback for installations that do not run the bridge.

The device is split at one important API boundary:

- JavaScript's `LiveAPI` reads tracks and Arrangement clips, computes the 8×8 view, toggles `Clip.muted`, and schedules refreshes.
- Native Max `live.object` and `live.observer` objects own and communicate with the Push control proxy. This avoids relying on JavaScript to wrap Live 12's Push `ControlProxy` objects, which has historically been unreliable.

## Verified API surface

The installed application is Live 12.4.2 (`2026-06-04_a687113d71`).

Documented Live Object Model capabilities used by the prototype:

- `Track.arrangement_clips`: observable, read-only list of Arrangement clip IDs; available since Live 11.
- `Clip.start_time` and `Clip.end_time`: Arrangement positions in beats.
- `Clip.color_index` / `Clip.color`: clip color.
- `Clip.muted`: read/write/observe; `1` means the Clip Activator is off.
- `Song.current_song_time`: read/write/observe position in beats.
- `Application.View.zoom_view`: can command a zoom operation, but there is no corresponding property for the Arrangement View's visible time range or horizontal zoom level.
- `ControlSurface.get_control`, `grab_control`, and `release_control`: documented selective ownership of an individual hardware control while other controls keep their standard behavior.
- A control's `value` can be observed with `live.observer`; a grabbed `Button_Matrix` accepts `send_value x y color`.
- Live 12's native Push proxy reports matrix input as `velocity column row is_momentary`; the decoder also accepts the legacy three-atom form without the final flag.

The installed legacy Push 2 bytecode was inspected only to verify stable hardware/control conventions, not as an API dependency. It defines the matrix as `Button_Matrix`, individual pads as `<column>_Clip_<row>_Button`, and MIDI pad notes 36–99. It also contains Live-color-to-Push-palette translation data.

## Live 12 Push caveat

Live 12 runs Push 2 on the same native technology as Push 3 by default instead of the legacy Python Remote Script. Ableton still ships the legacy script and documents the `-Push2UseLegacyScript` option, but enabling it would be a compatibility fallback, not the primary design.

The prototype must therefore validate these calls against the running native Push integration:

1. Find the active control surface whose control list includes `Button_Matrix`.
2. `grab_control Button_Matrix` without changing Push mode.
3. Observe matrix events as column, row, and velocity.
4. Send one LED value to a pad.
5. Confirm the Push display and non-grid controls continue to work.
6. Release the matrix and navigation buttons and confirm Live immediately restores their normal behavior.

If the native Push control proxy fails any of these checks, the fallback is the same Max device with Live's documented legacy Push 2 option enabled. A custom Python script remains a last resort because the Remote Script API is not publicly supported and Live 12.4 ships it as bytecode.

## Max 8 and Live 10 compatibility audit

The source patch is saved with Max 8.1.10 metadata and only uses objects and JavaScript features available in Max 8. Live 11 shipped with Max 8, so Max 8 is a supported runtime target even though the current hardware test was performed with Live 12.4.2 and Max 9.

Live 10 cannot provide the core Arrangement-grid behavior through the documented API. `Track.arrangement_clips`, the only documented way to enumerate Arrangement clips, is available since Live 11. The selective `ControlSurface.grab_control` mechanism itself predates Live 10, but matrix ownership alone cannot supply clip positions, colors, or activator state. The device therefore detects Live 10 before grabbing the matrix, reports the limitation, and leaves Push's normal behavior intact. Supporting the full feature on Live 10 would require an undocumented dependency and is intentionally out of scope.

## First-milestone behavior

- Rows 0–7 map to the current window of eight Live tracks, top to bottom. Octave Up/Down moves that window by one track.
- Columns 0–7 map to the current time window. Page Left/Right moves that window by one cell.
- The initial resolution is 4 beats per cell. A relative touch-strip gesture ranges from 0.25 to 32 beats per cell in 48 fine logarithmic steps per octave; the first position in a new stream is used only as the gesture origin. This quantization is visually continuous but rejects hardware jitter around clip-cell boundaries.
- Any clip intersecting a bar lights that cell, so long clips occupy adjacent pads.
- Active clips use the nearest Push palette color derived from Live's clip color index.
- Muted clips are white so deactivated clips remain clearly visible; active clips use their mapped Live color.
- A pad press toggles the intersecting clip's `muted` property. It never calls `fire`, `stop`, or any Session launch method.
- The playhead column alternates briefly with white so the underlying clip color remains visible.
- Empty cells are off except for the playhead indication.
- With device Follow enabled, Scroll mode keeps the playhead in column 4 (zero-based column 3). Page mode changes the window only at visible-page boundaries.
- Shift and Select are not grabbed, so Live's standard Push behavior remains available.
- Repeat or Accent cancels unfinished ribbon input, clears its origin state, refreshes Arrangement data, and redraws once while preserving the current beats-per-cell zoom.
- The complete eight-column window is rebuilt when it moves, so upcoming clips are colored before the playhead reaches them.
- A Max-wide ownership token allows exactly one device instance to grab `Button_Matrix`. Duplicate instances wait and automatically take over after the owner closes, preventing double toggles.

## Performance strategy

- Touch-strip zoom relayout reads no clip properties from Live. It uses clip metadata cached by the background refresh, coalesces the raw MIDI stream to about 30 renders per second, and sends only changed pad LEDs. Position processing trails the raw stream by one packet, keeping short swipes responsive. After 150 ms of position-stream silence, the gesture discards that trailing packet and cancels any unrendered zoom task without assigning the scale again, making the last visible zoom persistent. A later position stream begins a new gesture without depending on a touch/release note.
- Per-track clip caches are sorted and carry a prefix maximum-end index, allowing each relayout to skip clips wholly before the visible window and stop at clips after it.
- Full Live API scans run every two seconds instead of four times per second and are suppressed while a touch gesture is active.
- Track scrolling reuses seven cached rows and reads only a newly exposed track when necessary.
- LED writes remain change-only, and the playhead flash is limited to two full cycles per second.
- Shutdown releases the matrix without first sending 64 redundant off messages. Live's Push integration redraws its native grid after release, and avoiding that burst prevents writes to a stale proxy during MIDI-port reconnection.

## File structure

```text
.
├── ArrangementGrid.amxd           # generated Max for Live device
├── Arrangement Grid Prototype 0.3.amxd
│                                  # identical legacy-filename alias
├── README.md
├── docs/
│   └── ARCHITECTURE.md
├── javascript/
│   └── arrangement_grid.js        # Arrangement model, rendering, toggling
├── patchers/
│   └── Arrangement Grid.maxpat    # editable Max source patch
└── tools/
    └── build_amxd.py              # deterministic .maxpat → .amxd packer
```

## Later milestones

- Mirror Live's Arrangement viewport if Ableton exposes its visible time range and zoom level through the supported API in a future release.
- Time-signature-aware bar widths.
- Event-driven observers for clip-list, clip geometry/color/mute, track-list, and transport changes, replacing most polling.
- Defined behavior for folded groups, take lanes, overlapping clips, and recording clips.
