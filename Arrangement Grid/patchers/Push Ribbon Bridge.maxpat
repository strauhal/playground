{
	"patcher": {
		"fileversion": 1,
		"appversion": {"major": 8, "minor": 1, "revision": 10, "architecture": "x64", "modernui": 1},
		"classnamespace": "box",
		"rect": [100.0, 100.0, 720.0, 420.0],
		"bglocked": 0,
		"openinpresentation": 0,
		"default_fontsize": 13.0,
		"default_fontface": 0,
		"default_fontfile": "Arial",
		"boxes": [
			{"box": {"id": "obj-1", "maxclass": "comment", "text": "PUSH 2 RIBBON BRIDGE", "patching_rect": [24.0, 20.0, 260.0, 24.0], "fontface": 1, "fontsize": 18.0}},
			{"box": {"id": "obj-2", "maxclass": "comment", "text": "Select the Push MIDI input below, then leave this patch running.", "patching_rect": [24.0, 54.0, 460.0, 20.0]}},
			{"box": {"id": "obj-3", "maxclass": "newobj", "text": "midiin", "patching_rect": [24.0, 126.0, 80.0, 22.0]}},
			{"box": {"id": "obj-4", "maxclass": "newobj", "text": "js \"/Users/erneststrauhal/GitHub/playground/max-patches/javascript/push_ribbon_bridge.js\"", "patching_rect": [144.0, 126.0, 220.0, 22.0]}},
			{"box": {"id": "obj-5", "maxclass": "newobj", "text": "udpsend 127.0.0.1 9001", "patching_rect": [400.0, 126.0, 190.0, 22.0]}},
			{"box": {"id": "obj-6", "maxclass": "message", "text": "port Push 2 User Port", "patching_rect": [24.0, 184.0, 150.0, 22.0]}},
			{"box": {"id": "obj-7", "maxclass": "comment", "text": "If your system names it differently, edit the port message (for example: port Push 2 Live Port).", "patching_rect": [24.0, 218.0, 560.0, 20.0]}},
			{"box": {"id": "obj-8", "maxclass": "button", "patching_rect": [190.0, 184.0, 24.0, 24.0]}},
			{"box": {"id": "obj-9", "maxclass": "message", "text": "reset", "patching_rect": [230.0, 184.0, 48.0, 22.0]}},
			{"box": {"id": "obj-10", "maxclass": "comment", "text": "UDP: 127.0.0.1:9001  |  Ribbon position is 0–16383  |  Release preserves the zoom level", "patching_rect": [24.0, 282.0, 620.0, 20.0]}},
			{"box": {"id": "obj-11", "maxclass": "comment", "text": "Keep this patch open while Ableton Live is running. The Arrangement Grid device receives the ribbon globally.", "patching_rect": [24.0, 316.0, 640.0, 20.0]}}
			,{"box": {"id": "obj-12", "maxclass": "loadbang", "patching_rect": [24.0, 360.0, 20.0, 20.0]}}
		],
		"lines": [
			{"patchline": {"source": ["obj-3", 0], "destination": ["obj-4", 0]}},
			{"patchline": {"source": ["obj-6", 0], "destination": ["obj-3", 0]}},
			{"patchline": {"source": ["obj-4", 0], "destination": ["obj-5", 0]}},
			{"patchline": {"source": ["obj-8", 0], "destination": ["obj-6", 0]}},
			{"patchline": {"source": ["obj-9", 0], "destination": ["obj-4", 0]}}
			,{"patchline": {"source": ["obj-12", 0], "destination": ["obj-6", 0]}}
		]
	}
}
