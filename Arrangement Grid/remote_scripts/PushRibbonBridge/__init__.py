"""Ableton Live MIDI Remote Script entry point for the Push ribbon bridge."""

from .push_ribbon_bridge import PushRibbonBridge


def create_instance(c_instance):
    return PushRibbonBridge(c_instance)
