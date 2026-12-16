# Push Ribbon Bridge control-surface script

`remote_scripts/PushRibbonBridge` is an optional Ableton Live MIDI Remote
Script. It forwards only Push ribbon pitch-bend and touch messages to the
Arrangement Grid's UDP listener on `127.0.0.1:9001`; it does not grab pads,
buttons, or encoders.

Copy the `PushRibbonBridge` folder into Ableton's `MIDI Remote Scripts` folder,
restart Live, and select it in Preferences → Link, Tempo & MIDI as an
additional Control Surface. Choose the Push MIDI input that actually emits the
ribbon. Keep the native Push control surface assigned to its normal Live port.

If the Push port cannot be selected by two control surfaces simultaneously,
this script cannot coexist with native Push control on that Live version. In
that case, do not replace the native Push surface: Live's private control
surface implementation must be extended or patched instead.
