# Arrangement Grid for Push 2

An experimental Max for Live device that turns Push 2's 8×8 pad matrix into a compact Arrangement View. It takes the Octave and Page buttons for navigation, the touch strip for relative zoom gestures, and Repeat or Accent for an explicit ribbon reset. Shift and Select remain under Live's standard Push integration.

Supported environment for the first prototype:

- Ableton Live 11 or newer (verified in Live 12.4.2)
- Max 8.1 or newer (verified at runtime in Max 9)
- Push 2 in Live mode (not User Mode)
- 8 tracks × a moving 8-column time window, initially one pad per 4/4 bar

The patch is stored in Max 8.1.10 format and uses Max 8-compatible JavaScript. Live 10 can load that file format, but it cannot run the Arrangement-grid feature: Live 10's documented Live Object Model does not expose `Track.arrangement_clips`. On Live 10 the device reports this limitation and leaves the standard Push matrix untouched.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the API findings and design decision.

## Run the prototype

1. Add this repository folder to Live's Browser under Places.
2. Load `ArrangementGrid.amxd` on a dedicated MIDI track without an instrument.
3. Set that track's **MIDI From: FromPush**, **All Channels**, **Monitor: In**, and **MIDI To: No Output**. This remains a fallback for direct ribbon MIDI. For ribbon capture that survives selecting another Live track, use the device's **Launch standalone ribbon bridge** button once (or let device load trigger it); it opens `patchers/Push Ribbon Bridge.maxpat` in Max, which auto-selects the configured Push MIDI port and sends ribbon data to UDP port 9001. Save these settings with the Live Set. Do not load the device on audio, return, or Main/Master tracks.
4. Keep Push 2 in its normal Live mode. The device takes the pad matrix and navigation/reset buttons. The ribbon is read from the dedicated track's MIDI input. The note-12 touch/release signal is deliberately ignored.
5. In Arrangement View, clips on the current eight-track bank and time window appear on the grid. Press any lit pad to toggle that Arrangement clip's Clip Activator.
6. Delete the device to release those controls and immediately restore Live's standard Push behavior.

Push 2 controls while the device is active:

- **Octave Up / Down** moves the grid up or down by one Arrangement track.
- **Page Left / Right** moves backward or forward by one pad column at the current zoom resolution and disengages playhead follow.
- **Touch strip** zooms continuously relative to the first position in each movement. Sliding upward zooms in and sliding downward zooms out, whether the gesture starts at the bottom or in the middle. Lifting preserves the last visible zoom; the next movement establishes a new origin automatically.
- **Repeat** or **Accent** toggles playhead following. Either button switches between the current independent window and the playhead-following window; pressing it again restores the previous mode.

Shift and Select are deliberately left under Live's normal Push control; they are not grabbed by this device. The ribbon zoom is intentionally the only continuous performance control.

The device's status line changes from `strip: waiting for FromPush` to the current strip value and beats-per-pad resolution whenever touch-strip position data is received. This distinguishes MIDI-input problems from pad-rendering problems during hardware testing.

## Standalone ribbon bridge

`patchers/Push Ribbon Bridge.maxpat` is a small standalone Max patch. It reads Push's raw pitch-bend ribbon stream without going through Live's selected-track routing and broadcasts position over UDP to `127.0.0.1:9001`. The bridge sends its port-selection message automatically on load. If macOS exposes a different Push port name, edit the message once in the bridge patch; subsequent one-tap launches reuse it. Releasing the ribbon sends only a touch-off diagnostic; it never restores the previous zoom. The launch button uses Max's `shell` object and macOS's `open` command, so it is specific to this Mac installation path.

The grid starts at four beats per pad and ranges from 0.25 to 32 beats per pad in very fine logarithmic steps. The steps suppress touch-strip jitter while remaining visually continuous.

Zoom relayout uses cached, time-indexed clip data rather than querying every clip for every touch-strip event. Strip events are coalesced to roughly 30 visual updates per second, and only pads whose displayed state changed are retransmitted. A one-packet look-behind keeps the release-time center packet out of the zoom calculation without swallowing short swipes. After 150 ms without position data, the gesture ends by discarding that trailing packet and any unrendered zoom task, leaving the already-visible scale untouched. The next position stream always starts a fresh gesture. Full Arrangement refreshes run at a slower background cadence and pause during a gesture; the playhead LED animation is also rate-limited to reduce Push control-proxy traffic.

The current development build resolves `javascript/arrangement_grid.js` from this checkout. Keep the repository together; a later packaging milestone will freeze the JavaScript dependency into a portable device.

For a track-independent ribbon source inside Live, see [docs/REMOTE-SCRIPT.md](docs/REMOTE-SCRIPT.md). The optional `remote_scripts/PushRibbonBridge` control-surface script forwards ribbon MIDI over the same UDP channel without taking ownership of Push pads or buttons. It must be assigned to a MIDI port that Live exposes independently of the native Push surface; if Live refuses to open that port twice, the native Push surface must remain untouched.

`Arrangement Grid Prototype 0.3.amxd` is an identical compatibility alias retained for Live Sets that referenced the earlier development filename. Use `ArrangementGrid.amxd` for new instances.

Only one Arrangement Grid instance can own Push at a time. Additional instances remain inactive and automatically take over if the active instance is removed; this prevents duplicate pad events from toggling a clip twice.
