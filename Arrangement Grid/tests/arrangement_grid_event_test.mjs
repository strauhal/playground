import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const testDirectory = path.dirname(fileURLToPath(import.meta.url));
const source = fs.readFileSync(
    path.join(testDirectory, "..", "javascript", "arrangement_grid.js"),
    "utf8"
);
const writes = [];
function MockTask(fn, context) {
    this.cancel = function () {};
    this.freepeer = function () {};
    this.schedule = function () {};
    this.fn = fn;
    this.context = context;
}
const sandbox = {
    arrayfromargs: function (args) { return Array.prototype.slice.call(args); },
    outlet: function () {},
    post: function () {},
    Task: MockTask,
    LiveAPI: function () {}
};

vm.createContext(sandbox);
vm.runInContext(source, sandbox, { filename: "arrangement_grid.js" });

sandbox.enabled = true;
sandbox.heldPads = sandbox.makeFilledArray(64, false);
sandbox.cells = sandbox.makeFilledArray(64, null);
sandbox.cells[2 * 8 + 3] = {
    clip: {
        muted: false,
        api: {
            set: function (property, value) { writes.push([property, value]); }
        }
    }
};
sandbox.renderGrid = function () {};

// Native Push events contain velocity, column, row, is_momentary. Press,
// continued pressure, and release must produce exactly one toggle.
sandbox.handleMatrixEvent([127, 3, 2, 1]);
sandbox.handleMatrixEvent([64, 3, 2, 1]);
sandbox.handleMatrixEvent([0, 3, 2, 1]);
assert.deepEqual(writes, [["muted", 1]]);

// The next distinct press toggles the same clip back on.
sandbox.handleMatrixEvent([100, 3, 2, 1]);
sandbox.handleMatrixEvent([0, 3, 2, 1]);
assert.deepEqual(writes, [["muted", 1], ["muted", 0]]);

// Legacy three-atom matrix proxies remain supported.
sandbox.handleMatrixEvent([90, 3, 2]);
sandbox.handleMatrixEvent([0, 3, 2]);
assert.deepEqual(writes, [["muted", 1], ["muted", 0], ["muted", 1]]);

// Scroll follow keeps the current bar in the fourth column, leaving four
// upcoming bars visible. Page follow advances only at eight-bar boundaries.
let songTime = 20;
let followEnabled = 1;
sandbox.songApi = { get: function () { return songTime; } };
sandbox.songViewApi = { get: function () { return followEnabled; } };
sandbox.rebuildArrangementGrid = function () {};
sandbox.WINDOW_START = 0;
sandbox.FOLLOW_MODE = sandbox.FOLLOW_SCROLL;
sandbox.updateFollowWindow();
assert.equal(sandbox.WINDOW_START, 8);
assert.equal(sandbox.currentPlayheadColumn(), 3);
const lookAheadCells = sandbox.makeFilledArray(64, null);
sandbox.assignClipToCells(lookAheadCells, 0, { start: 24, end: 28 });
assert.ok(lookAheadCells[4], "the next bar's clip should render before the playhead reaches it");

sandbox.FOLLOW_MODE = sandbox.FOLLOW_PAGE;
sandbox.WINDOW_START = 0;
songTime = 36;
sandbox.updateFollowWindow();
assert.equal(sandbox.WINDOW_START, 32);

followEnabled = 0;
sandbox.FOLLOW_PLAYHEAD = false;
songTime = 100;
sandbox.updateFollowWindow();
assert.equal(sandbox.WINDOW_START, 32);

// The persisted menu may output before live.thisdevice is ready. It may store
// the mode then, but must not touch LiveAPI until init.
let earlyApiCalls = 0;
const earlyMenuSandbox = {
    arrayfromargs: function (args) { return Array.prototype.slice.call(args); },
    outlet: function () {},
    post: function () {},
    Task: function () {},
    LiveAPI: function () { earlyApiCalls += 1; }
};
vm.createContext(earlyMenuSandbox);
vm.runInContext(source, earlyMenuSandbox, { filename: "arrangement_grid.js" });
earlyMenuSandbox.followmode(1);
assert.equal(earlyMenuSandbox.FOLLOW_MODE, earlyMenuSandbox.FOLLOW_PAGE);
assert.equal(earlyApiCalls, 0);

// Only one device instance may own the matrix. A waiting duplicate can claim
// it after the original instance releases ownership.
const sharedOwner = {};
function makeOwnershipSandbox(deviceId) {
    const context = {
        arrayfromargs: function (args) { return Array.prototype.slice.call(args); },
        outlet: function () {},
        post: function () {},
        Task: function () {},
        Global: function () { return sharedOwner; },
        LiveAPI: function (_callback, path) {
            this.id = path === "this_device" ? deviceId : 0;
        }
    };
    vm.createContext(context);
    vm.runInContext(source, context, { filename: "arrangement_grid.js" });
    return context;
}
const firstOwner = makeOwnershipSandbox(101);
const secondOwner = makeOwnershipSandbox(202);
assert.equal(firstOwner.claimInstanceOwnership(), true);
assert.equal(secondOwner.claimInstanceOwnership(), false);
firstOwner.releaseInstanceOwnership();
assert.equal(secondOwner.claimInstanceOwnership(), true);

// Push's raw high-resolution pitch bend is treated relative to the first
// position in each gesture. One octave of upward travel halves the beat span;
// the same downward travel doubles it again. Rendering is coalesced and can be
// flushed independently of the MIDI event rate.
sandbox.BEATS_PER_CELL = 4;
sandbox.WINDOW_START = 0;
sandbox.FOLLOW_PLAYHEAD = false;
sandbox.songApi = { get: function () { return 12; } };
let zoomRebuilds = 0;
sandbox.rebuildArrangementGrid = function () { zoomRebuilds += 1; };
sandbox.renderGrid = function () {};
sandbox.beginTouchGesture();
sandbox.applyTouchPosition(-7000);
sandbox.applyTouchPosition(-4270);
assert.ok(Math.abs(sandbox.pendingZoomBeats - 2) < 0.0001);
sandbox.flushPendingZoom();
assert.ok(Math.abs(sandbox.BEATS_PER_CELL - 2) < 0.0001);
assert.equal(zoomRebuilds, 1);
// The trailing center-return packet remains buffered and is discarded when
// the position stream goes idle. The last rendered zoom is never recalculated
// on lift, and note-12 contact/release events are not part of the state machine.
sandbox.touchPositionBuffer = [0];
sandbox.pendingZoomBeats = 4;
sandbox.endTouchGesture();
assert.equal(sandbox.touchActive, false, "position-stream silence must end the gesture");
assert.ok(Math.abs(sandbox.BEATS_PER_CELL - 2) < 0.0001,
    "release-time pitch reset must not restore the old zoom");
assert.equal(sandbox.pendingZoomBeats, null,
    "release must cancel rather than flush an unrendered reset value");
sandbox.handleTouchPosition([0]);
assert.equal(sandbox.touchActive, true,
    "the next position stream must automatically start a fresh gesture");
assert.equal(sandbox.touchOrigin, null,
    "a fresh gesture must not reuse the previous origin");
sandbox.endTouchGesture();

// A short position-only swipe must become active after a few MIDI packets;
// the release guard must not swallow the complete gesture.
sandbox.BEATS_PER_CELL = 4;
sandbox.handleTouchPosition([0]);
sandbox.handleTouchPosition([100]);
sandbox.handleTouchPosition([2730]);
sandbox.handleTouchPosition([2830]);
assert.ok(sandbox.pendingZoomBeats < 2.1 && sandbox.pendingZoomBeats > 1.9,
    "short ribbon swipes must reach the zoom renderer");
sandbox.flushPendingZoom();
assert.ok(Math.abs(sandbox.BEATS_PER_CELL - 2) < 0.0001);
sandbox.handleTouchPosition([0]);
sandbox.endTouchGesture();
assert.ok(Math.abs(sandbox.BEATS_PER_CELL - 2) < 0.0001,
    "the buffered center packet on lift must not undo the visible zoom");

sandbox.beginTouchGesture();
sandbox.applyTouchPosition(0);
sandbox.applyTouchPosition(-2730);
sandbox.flushPendingZoom();
assert.ok(Math.abs(sandbox.BEATS_PER_CELL - 4) < 0.0001);
sandbox.endTouchGesture();

// The manual ribbon reset preserves the committed zoom while clearing every
// piece of transient touch state and discarding an unfinished queued change.
sandbox.BEATS_PER_CELL = 2;
sandbox.touchActive = true;
sandbox.touchOrigin = 321;
sandbox.touchPositionBuffer = [654];
sandbox.pendingZoomBeats = 1;
sandbox.resetTouchRibbon();
assert.equal(sandbox.BEATS_PER_CELL, 2);
assert.equal(sandbox.touchActive, false);
assert.equal(sandbox.touchOrigin, null);
assert.equal(sandbox.touchPositionBuffer.length, 0);
assert.equal(sandbox.pendingZoomBeats, null);

// Live 10 must exit before taking ownership of the Push matrix.
const live10Outlets = [];
const live10Sandbox = {
    arrayfromargs: function (args) { return Array.prototype.slice.call(args); },
    outlet: function () { live10Outlets.push(Array.prototype.slice.call(arguments)); },
    post: function () {},
    Task: function () {},
    LiveAPI: function (_callback, path) {
        this.id = 1;
        this.call = function (method) {
            if (path === "live_app" && method === "get_major_version") {
                return 10;
            }
            throw new Error("Unexpected Live 10 API call: " + method);
        };
    }
};
vm.createContext(live10Sandbox);
vm.runInContext(source, live10Sandbox, { filename: "arrangement_grid.js" });
live10Sandbox.init();
assert.equal(live10Sandbox.enabled, false);
assert.equal(live10Sandbox.matrixId, 0);
assert.match(live10Outlets.at(-1)[1], /Live 11 or newer required/);

// The user's Push bridge exposes touch-strip bytes on the exact FromPush
// virtual input. Keep one high-resolution parser to avoid conflicting sources.
// In M4L the host track MUST route FromPush with Monitor In; an object port
// argument does not make this stream independent of monitoring or arm state.
const patch = JSON.parse(fs.readFileSync(
    path.join(testDirectory, "..", "patchers", "Arrangement Grid.maxpat"),
    "utf8"
));
const boxes = patch.patcher.boxes.map((entry) => entry.box);
const controlRouter = boxes.find((box) => box.id === "obj-26");
assert.match(controlRouter.text, /repeat accent/,
    "Repeat and Accent must be routed to the manual ribbon reset");
const fromPush = boxes.find((box) => box.id === "obj-46" && box.text === "midiin");
assert.ok(fromPush, "host-track MIDI input must exist");
const directParserLine = patch.patcher.lines.find((entry) =>
    entry.patchline.source[0] === fromPush.id
);
assert.ok(directParserLine, "FromPush input must have a destination");
const directParser = boxes.find((box) => box.id === directParserLine.patchline.destination[0]);
assert.equal(directParser?.text, "midiparse @hires 2",
    "the host MIDI input must have a high-resolution parser");
const otherParserInputs = patch.patcher.lines.filter((entry) =>
    entry.patchline.destination[0] === directParser.id &&
    entry.patchline.source[0] !== fromPush.id
);
assert.equal(otherParserInputs.length, 0,
    "raw MIDI sources must never be merged before parsing");
assert.equal(boxes.filter((box) => box.text === "midiparse @hires 2").length, 1,
    "zoom must use exactly one raw MIDI source to prevent conflicting values");
assert.equal(boxes.some((box) => box.text === "prepend touch_strip_midi_contact"), false,
    "unreliable note-12 contact/release data must not drive ribbon state");

console.log("Arrangement Grid matrix event test: PASS");
