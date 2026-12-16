import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

let now = 1000;
const peers = new Set();
let peak = 0;
class Task {
    constructor(fn, context) {
        this.fn = fn; this.context = context; this.due = Infinity;
        peers.add(this); peak = Math.max(peak, peers.size);
    }
    schedule(delay) { assert.ok(peers.has(this)); this.due = now + delay; }
    cancel() { this.due = Infinity; }
    freepeer() { this.cancel(); peers.delete(this); }
}
const s = { Task, Date: class extends Date { getTime() { return now; } },
    outlet() {}, post() {}, LiveAPI() {}, arrayfromargs: a => Array.from(a) };
vm.createContext(s);
vm.runInContext(fs.readFileSync(new URL('../javascript/arrangement_grid.js', import.meta.url), 'utf8'), s);
s.enabled = true;
s.songApi = { get() { return 12; } };
s.rebuildArrangementGrid = () => {};
s.renderGrid = () => {};
function advance(ms) {
    const end = now + ms;
    for (;;) {
        const next = [...peers].filter(t => t.due <= end).sort((a,b) => a.due-b.due)[0];
        if (!next) break;
        now = next.due; next.due = Infinity; next.fn.call(next.context);
    }
    now = end;
}
function move(value) { s.handleTouchPosition([value]); advance(10); }

// Exercise the real input handler and asynchronous renderer, including lift.
for (let gesture = 0; gesture < 2000; gesture++) {
    s.BEATS_PER_CELL = 4;
    for (let p = -6000; p <= -3000; p += 100) move(p);
    advance(40);
    assert.ok(s.BEATS_PER_CELL < 4);
    move(0); // final recenter stays buffered
    advance(40);
    const committed = s.BEATS_PER_CELL;
    advance(200);
    assert.equal(s.BEATS_PER_CELL, committed);
    assert.equal(s.touchActive, false);
    assert.equal(peers.size, 0, 'Max native Task peers must not accumulate');
}
assert.ok(peak <= 2, `ribbon retained ${peak} simultaneous Task peers`);

// An earlier idle callback cannot close a more recently moving gesture.
move(100); advance(100); move(500); advance(50);
assert.equal(s.touchActive, true);
advance(200);
assert.equal(s.touchActive, false);

// Identical packets cannot prevent idle cleanup indefinitely.
for (let i = 0; i < 40; i++) move(0);
advance(200);
assert.equal(s.touchActive, false);
assert.equal(peers.size, 0);

// Invalid numbers cannot poison geometry; disabled input schedules no work.
const scale = s.BEATS_PER_CELL;
for (const value of [NaN, Infinity, -Infinity, 999999]) move(value);
assert.equal(s.BEATS_PER_CELL, scale);
assert.equal(peers.size, 0);
s.enabled = false;
move(100); move(200); move(300);
assert.equal(peers.size, 0);
s.enabled = true;

// Reset with both callbacks outstanding preserves committed zoom and resumes.
move(0); move(100); move(500);
s.resetTouchRibbon();
const resetScale = s.BEATS_PER_CELL;
advance(1000);
assert.equal(s.BEATS_PER_CELL, resetScale);
assert.equal(peers.size, 0);
move(-5000); move(-4000); move(-3000); advance(40);
assert.ok(s.BEATS_PER_CELL < resetScale);
advance(200);
assert.equal(peers.size, 0);

// A delayed idle callback delivered after newer input must honor its deadline.
move(0);
const delayed = s.touchEndTask;
now += 200; // simulate a blocked low-priority scheduler
s.handleTouchPosition([1000]);
// The old Task is freed when the incoming event recognizes the gap.
assert.equal(peers.has(delayed), false);
advance(200);
assert.equal(peers.size, 0);

// Disabling with a render pending cancels output even before full teardown.
move(0); move(1000); move(2000);
const beforeDisable = s.BEATS_PER_CELL;
s.enabled = false;
advance(200);
assert.equal(s.BEATS_PER_CELL, beforeDisable);
assert.equal(peers.size, 0);
s.enabled = true;

// A transient renderer exception must not leave a non-null dead Task that
// prevents all subsequent zoom scheduling.
move(0); move(1000);
s.renderGrid = () => { throw new Error('simulated renderer failure'); };
s.handleTouchPosition([2000]);
assert.throws(() => advance(40), /simulated renderer failure/);
assert.equal(s.zoomRenderTask, null);
s.renderGrid = () => {};
move(3000); advance(40);
assert.ok(Number.isFinite(s.BEATS_PER_CELL));
advance(200);
assert.equal(peers.size, 0);

// Both limits remain finite and later gestures can move away from a limit.
for (const start of [s.MIN_BEATS_PER_CELL, s.MAX_BEATS_PER_CELL]) {
    s.BEATS_PER_CELL = start;
    for (let p = -8000; p < 8000; p += 100) move(p);
    advance(200);
    assert.ok(s.BEATS_PER_CELL >= s.MIN_BEATS_PER_CELL);
    assert.ok(s.BEATS_PER_CELL <= s.MAX_BEATS_PER_CELL);
    assert.equal(peers.size, 0);
}
console.log('Ribbon scheduler: PASS (2,000 gestures; bounded native Task peers, delayed callbacks, reset, exceptions, limits, invalid and disabled input)');
