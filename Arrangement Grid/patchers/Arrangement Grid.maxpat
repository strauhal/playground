{
  "patcher": {
    "fileversion": 1,
    "appversion": {
      "major": 8,
      "minor": 1,
      "revision": 10,
      "architecture": "x64",
      "modernui": 1
    },
    "classnamespace": "box",
    "rect": [
      80,
      80,
      780,
      480
    ],
    "openrect": [
      0,
      0,
      780,
      170
    ],
    "bglocked": 0,
    "openinpresentation": 1,
    "default_fontsize": 11,
    "default_fontface": 0,
    "default_fontname": "Arial",
    "gridonopen": 1,
    "gridsize": [
      8,
      8
    ],
    "gridsnaponopen": 1,
    "objectsnaponopen": 1,
    "statusbarvisible": 2,
    "toolbarvisible": 1,
    "enablehscroll": 1,
    "enablevscroll": 1,
    "devicewidth": 780,
    "description": "Miniature Arrangement View on the Push 2 pad matrix",
    "digest": "8 tracks by 8 bars on Push 2 without User Mode",
    "tags": "Push 2 Arrangement grid",
    "title": "Arrangement Grid",
    "boxes": [
      {
        "box": {
          "id": "obj-3",
          "maxclass": "newobj",
          "text": "live.thisdevice",
          "patching_rect": [
            32,
            216,
            84,
            22
          ],
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "bang",
            "int"
          ]
        }
      },
      {
        "box": {
          "id": "obj-4",
          "maxclass": "newobj",
          "text": "deferlow",
          "patching_rect": [
            112,
            216,
            56,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-5",
          "maxclass": "message",
          "text": "init",
          "patching_rect": [
            184,
            216,
            34,
            22
          ],
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-6",
          "maxclass": "newobj",
          "text": "js ../javascript/arrangement_grid.js",
          "patching_rect": [
            248,
            216,
            215,
            22
          ],
          "numinlets": 2,
          "numoutlets": 4,
          "outlettype": [
            "",
            "",
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-7",
          "maxclass": "newobj",
          "text": "live.object",
          "patching_rect": [
            248,
            280,
            69,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-8",
          "maxclass": "newobj",
          "text": "live.object",
          "patching_rect": [
            368,
            280,
            69,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-9",
          "maxclass": "newobj",
          "text": "live.observer value",
          "patching_rect": [
            488,
            280,
            118,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-10",
          "maxclass": "newobj",
          "text": "print ArrangementGrid",
          "patching_rect": [
            624,
            280,
            130,
            22
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-11",
          "maxclass": "comment",
          "text": "ARRANGEMENT GRID",
          "fontface": 1,
          "fontsize": 15,
          "patching_rect": [
            16,
            14,
            180,
            24
          ],
          "presentation": 1,
          "presentation_rect": [
            16,
            12,
            190,
            24
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-12",
          "maxclass": "comment",
          "text": "Octave: one track • Page: one column • Strip: zoom • Shift/Select: standard Push",
          "fontsize": 12,
          "patching_rect": [
            16,
            48,
            460,
            22
          ],
          "presentation": 1,
          "presentation_rect": [
            16,
            46,
            460,
            22
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-13",
          "maxclass": "comment",
          "text": "Press a lit pad to toggle Clip Activator.",
          "fontsize": 11,
          "patching_rect": [
            16,
            76,
            410,
            22
          ],
          "presentation": 1,
          "presentation_rect": [
            16,
            74,
            410,
            22
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-14",
          "maxclass": "comment",
          "text": "The screen, browser, and transport remain under standard Push control.",
          "fontsize": 10,
          "patching_rect": [
            16,
            106,
            410,
            22
          ],
          "presentation": 1,
          "presentation_rect": [
            16,
            104,
            410,
            22
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-15",
          "maxclass": "button",
          "patching_rect": [
            32,
            280,
            24,
            24
          ],
          "presentation": 1,
          "presentation_rect": [
            16,
            136,
            20,
            20
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            "bang"
          ]
        }
      },
      {
        "box": {
          "id": "obj-16",
          "maxclass": "message",
          "text": "refresh",
          "patching_rect": [
            72,
            280,
            50,
            22
          ],
          "presentation": 1,
          "presentation_rect": [
            44,
            135,
            58,
            22
          ],
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-17",
          "maxclass": "comment",
          "text": "refresh",
          "patching_rect": [
            112,
            136,
            50,
            20
          ],
          "hidden": 1,
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-18",
          "maxclass": "newobj",
          "text": "deferlow",
          "patching_rect": [
            488,
            328,
            56,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-21",
          "maxclass": "comment",
          "text": "",
          "fontsize": 10,
          "patching_rect": [
            200,
            136,
            52,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            258,
            135,
            50,
            20
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-22",
          "maxclass": "comment",
          "text": "PLACEMENT",
          "fontface": 1,
          "fontsize": 11,
          "patching_rect": [
            488,
            216,
            100,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            438,
            14,
            100,
            20
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-23",
          "maxclass": "comment",
          "text": "MIDI TRACK ONLY — place before the instrument.",
          "fontface": 1,
          "fontsize": 10,
          "patching_rect": [
            488,
            240,
            280,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            438,
            39,
            320,
            20
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-24",
          "maxclass": "comment",
          "text": "Load one instance. Audio, Return, and Main are unsupported.",
          "fontsize": 10,
          "patching_rect": [
            488,
            264,
            280,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            438,
            65,
            330,
            20
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-25",
          "maxclass": "comment",
          "text": "Touch strip zoom stays active independently of the selected Live track.",
          "fontsize": 9,
          "patching_rect": [
            488,
            288,
            280,
            20
          ],
          "presentation": 1,
          "presentation_rect": [
            438,
            92,
            330,
            20
          ],
          "numinlets": 1,
          "numoutlets": 0
        }
      },
      {
        "box": {
          "id": "obj-26",
          "maxclass": "newobj",
          "text": "route matrix octave_down octave_up page_left page_right shift select repeat accent",
          "patching_rect": [
            320,
            248,
            486,
            22
          ],
          "numinlets": 1,
          "numoutlets": 10,
          "outlettype": [
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-27",
          "maxclass": "newobj",
          "text": "live.observer value",
          "patching_rect": [
            16,
            424,
            118,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-28",
          "maxclass": "newobj",
          "text": "prepend octave_down",
          "patching_rect": [
            144,
            424,
            132,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-29",
          "maxclass": "newobj",
          "text": "live.observer value",
          "patching_rect": [
            16,
            456,
            118,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-30",
          "maxclass": "newobj",
          "text": "prepend octave_up",
          "patching_rect": [
            144,
            456,
            124,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-31",
          "maxclass": "newobj",
          "text": "live.observer value",
          "patching_rect": [
            288,
            424,
            118,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-32",
          "maxclass": "newobj",
          "text": "prepend page_left",
          "patching_rect": [
            416,
            424,
            116,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-33",
          "maxclass": "newobj",
          "text": "live.observer value",
          "patching_rect": [
            288,
            456,
            118,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-34",
          "maxclass": "newobj",
          "text": "prepend page_right",
          "patching_rect": [
            416,
            456,
            122,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-38",
          "maxclass": "newobj",
          "text": "prepend touch_strip_midi",
          "patching_rect": [
            216,
            520,
            158,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-43",
          "maxclass": "newobj",
          "text": "deferlow",
          "patching_rect": [
            448,
            552,
            56,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-46",
          "maxclass": "newobj",
          "text": "midiin",
          "patching_rect": [
            320,
            376,
            178,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            "int"
          ]
        }
      },
      {
        "box": {
          "id": "obj-47",
          "maxclass": "newobj",
          "text": "midiparse @hires 2",
          "patching_rect": [
            320,
            408,
            112,
            22
          ],
          "numinlets": 1,
          "numoutlets": 8,
          "outlettype": [
            "list",
            "list",
            "list",
            "int",
            "int",
            "int",
            "int",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-48",
          "maxclass": "newobj",
          "text": "prepend set",
          "patching_rect": [
            624,
            312,
            76,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-49",
          "maxclass": "message",
          "text": "strip: MIDI FromPush input",
          "patching_rect": [
            624,
            344,
            240,
            22
          ],
          "presentation": 1,
          "presentation_rect": [
            438,
            120,
            320,
            22
          ],
          "numinlets": 2,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-54",
          "maxclass": "newobj",
          "text": "live.observer value",
          "patching_rect": [
            368,
            584,
            118,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-55",
          "maxclass": "newobj",
          "text": "prepend repeat",
          "patching_rect": [
            496,
            584,
            94,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-56",
          "maxclass": "newobj",
          "text": "live.observer value",
          "patching_rect": [
            368,
            616,
            118,
            22
          ],
          "numinlets": 2,
          "numoutlets": 2,
          "outlettype": [
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-57",
          "maxclass": "newobj",
          "text": "prepend accent",
          "patching_rect": [
            496,
            616,
            94,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-60",
          "maxclass": "newobj",
          "text": "udpreceive 9001",
          "patching_rect": [
            624,
            376,
            116,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-61",
          "maxclass": "newobj",
          "text": "route /push/ribbon /push/touch",
          "patching_rect": [
            624,
            408,
            210,
            22
          ],
          "numinlets": 1,
          "numoutlets": 3,
          "outlettype": [
            "",
            "",
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-62",
          "maxclass": "newobj",
          "text": "prepend touch_strip_midi",
          "patching_rect": [
            624,
            440,
            158,
            22
          ],
          "numinlets": 1,
          "numoutlets": 1,
          "outlettype": [
            ""
          ]
        }
      },
      {
        "box": {
          "id": "obj-63",
          "maxclass": "comment",
          "text": "Standalone Push Ribbon Bridge: UDP 9001",
          "patching_rect": [
            624,
            472,
            220,
            20
          ]
        }
      },
      {
        "box": {
          "id": "obj-64",
          "maxclass": "button",
          "patching_rect": [
            624,
            504,
            24,
            24
          ]
        }
      },
      {
        "box": {
          "id": "obj-65",
          "maxclass": "comment",
          "text": "Launch standalone ribbon bridge",
          "patching_rect": [
            660,
            506,
            190,
            20
          ]
        }
      },
      {
        "box": {
          "id": "obj-66",
          "maxclass": "message",
          "text": "open -a Max \"/Users/erneststrauhal/GitHub/playground/max-patches/patchers/Push Ribbon Bridge.maxpat\"",
          "patching_rect": [
            624,
            536,
            520,
            22
          ]
        }
      },
      {
        "box": {
          "id": "obj-67",
          "maxclass": "newobj",
          "text": "shell",
          "patching_rect": [
            624,
            568,
            50,
            22
          ],
          "numinlets": 1,
          "numoutlets": 2,
          "outlettype": [
            "",
            "bang"
          ]
        }
      }
    ],
    "lines": [
      {
        "patchline": {
          "source": [
            "obj-3",
            0
          ],
          "destination": [
            "obj-4",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-4",
            0
          ],
          "destination": [
            "obj-5",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-5",
            0
          ],
          "destination": [
            "obj-6",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-6",
            0
          ],
          "destination": [
            "obj-7",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-46",
            0
          ],
          "destination": [
            "obj-47",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-47",
            5
          ],
          "destination": [
            "obj-38",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-6",
            1
          ],
          "destination": [
            "obj-26",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            0
          ],
          "destination": [
            "obj-8",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            0
          ],
          "destination": [
            "obj-9",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-6",
            2
          ],
          "destination": [
            "obj-8",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-6",
            3
          ],
          "destination": [
            "obj-10",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-6",
            3
          ],
          "destination": [
            "obj-48",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-48",
            0
          ],
          "destination": [
            "obj-49",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-9",
            0
          ],
          "destination": [
            "obj-18",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-18",
            0
          ],
          "destination": [
            "obj-6",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-15",
            0
          ],
          "destination": [
            "obj-16",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-16",
            0
          ],
          "destination": [
            "obj-6",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            1
          ],
          "destination": [
            "obj-27",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-27",
            0
          ],
          "destination": [
            "obj-28",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-28",
            0
          ],
          "destination": [
            "obj-43",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            2
          ],
          "destination": [
            "obj-29",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-29",
            0
          ],
          "destination": [
            "obj-30",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-30",
            0
          ],
          "destination": [
            "obj-43",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            3
          ],
          "destination": [
            "obj-31",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-31",
            0
          ],
          "destination": [
            "obj-32",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-32",
            0
          ],
          "destination": [
            "obj-43",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            4
          ],
          "destination": [
            "obj-33",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-33",
            0
          ],
          "destination": [
            "obj-34",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-34",
            0
          ],
          "destination": [
            "obj-43",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            7
          ],
          "destination": [
            "obj-54",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-54",
            0
          ],
          "destination": [
            "obj-55",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-55",
            0
          ],
          "destination": [
            "obj-43",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-26",
            8
          ],
          "destination": [
            "obj-56",
            1
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-56",
            0
          ],
          "destination": [
            "obj-57",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-57",
            0
          ],
          "destination": [
            "obj-43",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-38",
            0
          ],
          "destination": [
            "obj-43",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-43",
            0
          ],
          "destination": [
            "obj-6",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-60",
            0
          ],
          "destination": [
            "obj-61",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-61",
            0
          ],
          "destination": [
            "obj-62",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-62",
            0
          ],
          "destination": [
            "obj-6",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-64",
            0
          ],
          "destination": [
            "obj-66",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-66",
            0
          ],
          "destination": [
            "obj-67",
            0
          ]
        }
      },
      {
        "patchline": {
          "source": [
            "obj-3",
            0
          ],
          "destination": [
            "obj-66",
            0
          ]
        }
      }
    ],
    "dependency_cache": [
      {
        "name": "arrangement_grid.js",
        "bootpath": "../javascript",
        "patcherrelativepath": "../javascript",
        "type": "TEXT",
        "implicit": 1
      }
    ],
    "latency": 0,
    "project": {
      "version": 1,
      "creationdate": 0,
      "modificationdate": 0,
      "viewrect": [
        0,
        0,
        300,
        500
      ],
      "autoorganize": 0,
      "hideprojectwindow": 1,
      "showdependencies": 1,
      "autolocalize": 0,
      "contents": {
        "patchers": {}
      },
      "layout": {},
      "searchpath": {},
      "detailsvisible": 0,
      "amxdtype": 1835887981,
      "readonly": 0,
      "devpathtype": 0,
      "devpath": ".",
      "sortmode": 0,
      "viewmode": 0
    },
    "autosave": 0
  }
}
