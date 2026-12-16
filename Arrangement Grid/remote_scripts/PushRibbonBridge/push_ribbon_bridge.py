"""Track-independent Push ribbon forwarder.

This script deliberately does not claim buttons, pads, or encoders. It only
parses the Push ribbon's pitch-bend and touch messages and forwards them to the
Arrangement Grid over localhost UDP. Assign it to the Push User Port (or the
dedicated MIDI port exposed by the installation) as a second control surface.
"""

from __future__ import absolute_import, division, print_function, unicode_literals

import socket
import struct

try:
    from _Framework.ControlSurface import ControlSurface
except ImportError:  # Live 12's framework is private and only exists in Live.
    ControlSurface = object


UDP_HOST = "127.0.0.1"
UDP_PORT = 9001
TOUCH_NOTE = 12


def _osc_string(value):
    raw = value.encode("utf-8") + b"\0"
    return raw + (b"\0" * ((4 - len(raw) % 4) % 4))


def _osc_int(address, value):
    return _osc_string(address) + _osc_string(",i") + struct.pack(">i", int(value))


class PushRibbonBridge(ControlSurface):
    """A non-invasive MIDI Remote Script that forwards only ribbon data."""

    def __init__(self, c_instance):
        if ControlSurface is object:
            return
        super(PushRibbonBridge, self).__init__(c_instance)
        self._socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._last_position = None
        self._touched = False
        self.show_message("Push Ribbon Bridge active: forwarding ribbon to UDP 9001")

    def disconnect(self):
        try:
            self._socket.close()
        except Exception:
            pass
        if ControlSurface is not object:
            super(PushRibbonBridge, self).disconnect()

    def _send(self, address, value):
        try:
            self._socket.sendto(_osc_int(address, value), (UDP_HOST, UDP_PORT))
        except Exception:
            pass

    def receive_midi(self, midi_bytes):
        """Forward pitch bend and note-12 touch state without claiming controls."""
        if not midi_bytes or len(midi_bytes) < 3:
            return
        status = midi_bytes[0] & 0xF0
        data1 = midi_bytes[1] & 0x7F
        data2 = midi_bytes[2] & 0x7F
        if status == 0xE0:
            position = data1 | (data2 << 7)
            if position != self._last_position:
                self._last_position = position
                self._send("/push/ribbon", position)
        elif data1 == TOUCH_NOTE and status in (0x90, 0x80):
            touched = status == 0x90 and data2 > 0
            if touched != self._touched:
                self._touched = touched
                self._send("/push/touch", 1 if touched else 0)
