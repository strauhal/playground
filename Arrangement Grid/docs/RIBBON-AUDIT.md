# Ribbon reliability audit — 2026-09-20

## Confirmed defects corrected

- The renderer allocated a Max Task for each frame, canceled it, then discarded its reference without `freepeer()`. Gesture-end and main-loop Tasks had the same lifecycle problem. Max native Task peers persist beyond JavaScript scope until explicitly freed or the script reloads. All three disposal paths now free their peers.
- Idle callbacks previously ended a gesture unconditionally. They now check the latest movement time and reschedule for the remaining interval when necessary. The deadline Task is no longer canceled and rescheduled for every incoming MIDI packet.
- Identical position packets no longer extend the active gesture's deadline indefinitely.
- Disabled ribbon input and non-finite/out-of-range positions no longer schedule zoom or poison grid geometry. A pending render also checks whether the device is enabled.

Source: [Cycling '74 Task API](https://docs.cycling74.com/apiref/js/task/), especially `freepeer()` and low-priority timing.

## Verification

Run `node tests/arrangement_grid_event_test.mjs` and `node tests/ribbon_scheduler_test.mjs`.

The scheduler harness models native peers separately from scheduled callbacks, uses a virtual clock, and sends positions through the actual input handler. It checks 2,000 repeated gestures, bounded live peers, visible zoom persistence after a single center-return packet, idle cleanup, delayed callbacks, duplicate packets, reset, disabled input, malformed numeric input, zoom bounds, and scheduling recovery after a renderer exception. It verifies at most two simultaneous ribbon Task peers and none after each completed gesture. The existing suite checks pad toggles, follow behavior, ownership, Live version rejection, and direct MIDI routing.

Patch review confirmed one FromPush pitch parser, no MIDI echo path, and unchanged matrix/navigation/reset routing. Removing the unused `midiout` echo prevents incoming ribbon bytes from being fed back into Push or Live. This fix does not change the one-packet trailing buffer, 150 ms gesture timeout, zoom direction, sensitivity, or rendering cadence.

## Remaining hardware validation

Follow-up reproduction: the user isolated the dropout to selecting another track. The device track in the `davis` set was visibly configured as All Ins / Monitor Auto / No Output. It was changed to FromPush / All Channels / Monitor In / No Output. Max for Live's MIDI objects receive the host track's MIDI; a port-name argument does not bypass monitoring. The previous claim of monitoring-independent input was incorrect. This routing correction addresses the selection dependency separately from the confirmed Task resource leak. Save the routing with the Live Set. See [Max for Live limitations](https://docs.cycling74.com/userguide/m4l/live_limitations/) and [Live monitoring](https://help.ableton.com/hc/en-us/articles/360006569179-Monitoring-in-Ableton-Live-FAQ).

Live was initially closed, then the user opened it. The updated device was loaded into MIDI track 1 of the empty Untitled set and its visible status reported that Push grid/navigation/follow controls were grabbed. The current log lists FromPush and reports Max 9.1.4; no new Arrangement Grid errors appeared in the inspected log tail. Physical swipes were requested for live verification. A real performance run and a captured raw MIDI trace are still necessary to establish whether these defects explain every reported dropout. The resource leak is confirmed; its contribution to the user's particular dropout is not directly measured.

The position-only gesture heuristic has unavoidable limits: silence cannot distinguish holding a finger still from lifting it; multiple distinct recenter packets cannot always be distinguished from finger movement. A pause over 150 ms starts a new origin. Loss of the FromPush stream, a disconnected controller, or a stalled Live scheduler cannot be repaired by this JavaScript change. No automatic refresh or control re-grab was added.

Reload the device once to clear previously retained Task peers and load the updated external script. Keep this checkout with the device because the development AMXD references the JavaScript here.
