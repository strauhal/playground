autowatch = 1;
inlets = 2;
outlets = 4;

var GRID_WIDTH = 8;
var GRID_HEIGHT = 8;
var BEATS_PER_CELL = 4.0;
var MIN_BEATS_PER_CELL = 0.25;
var MAX_BEATS_PER_CELL = 32.0;
var TOUCH_UNITS_PER_OCTAVE = 2730.0;
var ZOOM_STEPS_PER_OCTAVE = 48;
var ZOOM_STEP_HYSTERESIS = 0.6;
// Keep only the newest packet uncommitted. Push sends a final center packet
// when the finger lifts; holding one packet is enough to discard that reset
// without making ordinary short swipes disappear.
var TOUCH_LOOKBEHIND_SAMPLES = 1;
var TOUCH_STREAM_IDLE_MS = 150;
var ZOOM_RENDER_INTERVAL_MS = 33;
var WINDOW_START = 0.0;
var TRACK_OFFSET = 0;
var FOLLOW_SCROLL = 0;
var FOLLOW_PAGE = 1;
var FOLLOW_MODE = FOLLOW_SCROLL;
var FOLLOW_COLUMN = 3;
var FOLLOW_PLAYHEAD = true;
var GRID_ZOOM_PARAMETER = 4.0;
var OWNER_TIMEOUT_MS = 3000;
var OFF = 0;
var WHITE = 122;
var CONTROL_NAMES = {
    octave_down: "Octave_Down_Button",
    octave_up: "Octave_Up_Button",
    page_left: "Page_Left_Button",
    page_right: "Page_Right_Button",
    repeat: "Repeat_Button",
    accent: "Accent_Button"
};

// Extracted from the installed Live 12.4.2 legacy Push 2 implementation.
// It maps Live's 70 clip color indices to Push 2's configured palette.
var LIVE_TO_PUSH = [
    1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 7,
    2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 5,
    1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 22, 25, 17,
    1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 21,
    2, 4, 6, 8, 10, 12, 14, 20, 19, 18, 22, 23, 26, 6
];

var enabled = false;
var surfaceApi = null;
var matrixId = 0;
var controlIds = {};
var heldControls = {};
var songApi = null;
var cachedTrackIds = [];
var trackClipCache = {};
var clipApiCache = {};
var cells = [];
var clipsById = {};
var lastLedValues = [];
var heldPads = [];
var ownerState = null;
var selfDeviceId = 0;
var hasInstanceOwnership = false;
var playheadPhase = false;
var tickCount = 0;
var task = null;
var touchActive = false;
var touchOrigin = null;
var touchStartBeatsPerCell = BEATS_PER_CELL;
var touchAnchorTime = 0;
var touchAnchorColumn = 0;
var touchLastEventTime = 0;
var touchZoomChanged = false;
var touchZoomStep = 0;
var touchPositionBuffer = [];
var pendingZoomBeats = null;
var zoomRenderTask = null;
var touchEndTask = null;
var touchTelemetryTime = 0;
var touchInputSource = null;

function init() {
    if (enabled) {
        return;
    }
    var liveMajor = getLiveMajorVersion();
    if (liveMajor > 0 && liveMajor < 11) {
        status("Live 11 or newer required: Live 10 does not expose Arrangement clips to Max for Live");
        return;
    }
    enabled = true;
    clearState();
    if (!claimInstanceOwnership()) {
        status("inactive: another Arrangement Grid instance owns the Push matrix");
        ensureTask();
        return;
    }
    status("initializing");
    findAndGrabPushMatrix();
    ensureTask();
}

function enable(value) {
    if (value) {
        init();
    } else {
        shutdown();
    }
}

function shutdown() {
    if (!enabled && !surfaceApi) {
        return;
    }
    enabled = false;
    stopTask();
    releasePushMatrix();
    releaseInstanceOwnership();
    clearState();
    status("disabled; standard Push controls restored");
}

function freebang() {
    shutdown();
}

function clearState() {
    cells = makeFilledArray(GRID_WIDTH * GRID_HEIGHT, null);
    clipsById = {};
    lastLedValues = makeFilledArray(GRID_WIDTH * GRID_HEIGHT, -1);
    heldPads = makeFilledArray(GRID_WIDTH * GRID_HEIGHT, false);
    heldControls = {};
    cachedTrackIds = [];
    trackClipCache = {};
    clipApiCache = {};
    FOLLOW_PLAYHEAD = true;
    touchActive = false;
    touchOrigin = null;
    touchLastEventTime = 0;
    touchZoomChanged = false;
    touchZoomStep = 0;
    touchPositionBuffer = [];
    touchStartBeatsPerCell = BEATS_PER_CELL;
    pendingZoomBeats = null;
    touchTelemetryTime = 0;
    touchInputSource = null;
    stopZoomRenderTask();
    stopTouchEndTask();
    playheadPhase = false;
    tickCount = 0;
}

function ensureTask() {
    if (task) {
        return;
    }
    task = new Task(tick, this);
    task.interval = 125;
    task.repeat();
}

function stopTask() {
    if (task) {
        task.cancel();
        task.freepeer();
        task = null;
    }
}

function stopZoomRenderTask() {
    if (zoomRenderTask) {
        zoomRenderTask.cancel();
        zoomRenderTask.freepeer();
        zoomRenderTask = null;
    }
    pendingZoomBeats = null;
}

function stopTouchEndTask() {
    if (touchEndTask) {
        touchEndTask.cancel();
        touchEndTask.freepeer();
        touchEndTask = null;
    }
}

function tick() {
    if (!enabled) {
        return;
    }
    tickCount += 1;
    if (hasInstanceOwnership) {
        refreshInstanceOwnership();
    }
    if (!hasInstanceOwnership) {
        if (tickCount % 16 === 0 && claimInstanceOwnership()) {
            status("initializing after previous Arrangement Grid instance closed");
            findAndGrabPushMatrix();
        }
        return;
    }
    if (!matrixId) {
        if (tickCount % 16 === 0) {
            findAndGrabPushMatrix();
        }
        return;
    }
    var currentTime = playheadTime();
    updateFollowWindow(currentTime);
    // Full Live API scans are deliberately slow. Keep the refresh cadence
    // independent of Live's currently selected track so ribbon input remains
    // a device-level control rather than a selected-track feature.
    if (!touchActive && tickCount % 16 === 0) {
        rebuildArrangementGrid(false);
    }
    // Flash at two full cycles per second, halving control-proxy LED traffic.
    if (!touchActive && tickCount % 2 === 0) {
        playheadPhase = !playheadPhase;
        renderGrid(currentTime);
    }
}

function findAndGrabPushMatrix() {
    if (matrixId || !enabled || !hasInstanceOwnership) {
        return;
    }
    var found = null;
    var index;
    for (index = 0; index < 16; index += 1) {
        try {
            var candidate = new LiveAPI(null, "control_surfaces " + index);
            if (!candidate || candidate.id === 0) {
                continue;
            }
            var names = candidate.call("get_control_names");
            if (containsAtom(names, "Button_Matrix") &&
                    containsAtom(names, CONTROL_NAMES.octave_down) &&
                    containsAtom(names, CONTROL_NAMES.page_left)) {
                found = candidate;
                break;
            }
        } catch (error) {
            // Sparse control-surface indices are expected.
        }
    }

    if (!found) {
        status("Push 2 matrix/navigation controls not available; retrying");
        return;
    }

    try {
        var result = found.call("get_control", "Button_Matrix");
        var id = firstId(result);
        if (!id) {
            status("Push matrix control returned no id; retrying");
            return;
        }
        surfaceApi = found;
        matrixId = id;

        // The native Max live.object performs control-proxy operations.
        outlet(0, "id", surfaceApi.id);
        outlet(0, "call", "grab_control", "Button_Matrix");
        outlet(1, "matrix", "id", matrixId);

        grabNavigationControls();

        songApi = new LiveAPI(null, "live_set");
        status("active: Push grid, navigation, and follow controls grabbed");
        rebuildArrangementGrid(false);
        renderGrid();
    } catch (error2) {
        surfaceApi = null;
        matrixId = 0;
        status("Push matrix grab failed: " + error2);
    }
}

function grabNavigationControls() {
    controlIds = {};
    var key;
    for (key in CONTROL_NAMES) {
        if (!CONTROL_NAMES.hasOwnProperty(key)) {
            continue;
        }
        try {
            var controlName = CONTROL_NAMES[key];
            var id = firstId(surfaceApi.call("get_control", controlName));
            if (!id) {
                status("Push control not available: " + controlName);
                continue;
            }
            controlIds[key] = id;
            outlet(0, "call", "grab_control", controlName);
            outlet(1, key, "id", id);
        } catch (error) {
            status("could not grab " + CONTROL_NAMES[key] + ": " + error);
        }
    }
}

function claimInstanceOwnership() {
    try {
        var thisDevice = new LiveAPI(null, "this_device");
        selfDeviceId = integerValue(thisDevice.id, 0);
        if (!selfDeviceId || typeof Global === "undefined") {
            hasInstanceOwnership = true;
            return true;
        }
        if (!ownerState) {
            ownerState = new Global("ArrangementGridPushMatrixOwner");
        }
        var previousOwner = integerValue(ownerState.deviceId, 0);
        if (previousOwner && previousOwner !== selfDeviceId) {
            var previousHeartbeat = numberValue(ownerState.heartbeat, 0);
            if (new Date().getTime() - previousHeartbeat < OWNER_TIMEOUT_MS) {
                hasInstanceOwnership = false;
                return false;
            }
        }
        ownerState.deviceId = selfDeviceId;
        ownerState.heartbeat = new Date().getTime();
        hasInstanceOwnership = true;
        return true;
    } catch (error) {
        // Older Max runtimes without Global support retain the prior behavior.
        hasInstanceOwnership = true;
        return true;
    }
}

function refreshInstanceOwnership() {
    if (ownerState && selfDeviceId && integerValue(ownerState.deviceId, 0) === selfDeviceId) {
        ownerState.heartbeat = new Date().getTime();
    }
}

function releaseInstanceOwnership() {
    if (ownerState && selfDeviceId && integerValue(ownerState.deviceId, 0) === selfDeviceId) {
        ownerState.deviceId = 0;
        ownerState.heartbeat = 0;
    }
    hasInstanceOwnership = false;
    selfDeviceId = 0;
}

function releasePushMatrix() {
    if (surfaceApi) {
        try {
            outlet(0, "id", surfaceApi.id);
            outlet(0, "call", "release_control", "Button_Matrix");
            var key;
            for (key in controlIds) {
                if (controlIds.hasOwnProperty(key)) {
                    outlet(0, "call", "release_control", CONTROL_NAMES[key]);
                }
            }
        } catch (error) {
            post("Arrangement Grid: release failed: " + error + "\n");
        }
    }
    // Disconnect the matrix proxy and every button observer.
    outlet(1, "matrix", "id", 0);
    var controlKey;
    for (controlKey in CONTROL_NAMES) {
        if (CONTROL_NAMES.hasOwnProperty(controlKey)) {
            outlet(1, controlKey, "id", 0);
        }
    }
    surfaceApi = null;
    matrixId = 0;
    controlIds = {};
}

function rebuildArrangementGrid(useCachedData) {
    if (!songApi) {
        try {
            songApi = new LiveAPI(null, "live_set");
        } catch (error) {
            return;
        }
    }

    if (!useCachedData || !cachedTrackIds.length) {
        try {
            cachedTrackIds = idsFrom(songApi.get("tracks"));
        } catch (error2) {
            return;
        }
    }
    var nextCells = makeFilledArray(GRID_WIDTH * GRID_HEIGHT, null);
    var nextClips = {};
    var trackIds = cachedTrackIds;
    var row;

    for (row = 0; row < GRID_HEIGHT; row += 1) {
        var trackIndex = TRACK_OFFSET + row;
        if (trackIndex >= trackIds.length) {
            continue;
        }
        var trackId = trackIds[trackIndex];
        var trackClips = trackClipCache[trackId];
        if (!useCachedData || !trackClips) {
            trackClips = readTrackClips(trackId);
            trackClipCache[trackId] = trackClips;
        }
        var clipIndex;
        for (clipIndex = firstPotentialClipIndex(trackClips, WINDOW_START);
                clipIndex < trackClips.length; clipIndex += 1) {
            var clip = trackClips[clipIndex];
            if (clip && clip.start >= windowEnd()) {
                break;
            }
            if (!clip || clip.end <= WINDOW_START) {
                continue;
            }
            nextClips[clip.id] = clip;
            assignClipToCells(nextCells, row, clip);
        }
    }

    cells = nextCells;
    clipsById = nextClips;
}

function readTrackClips(trackId) {
    var result = [];
    var track = apiFromId(trackId);
    if (!track) {
        return result;
    }
    try {
        // Group tracks do not expose arrangement_clips. Avoid asking for the
        // invalid property, which otherwise fills Live's log every refresh.
        if (integerValue(track.get("is_foldable"), 0) !== 0) {
            result._prefixMaxEnds = [];
            return result;
        }
        var clipIds = idsFrom(track.get("arrangement_clips"));
        var index;
        for (index = 0; index < clipIds.length; index += 1) {
            var clip = readClip(clipIds[index]);
            if (clip) {
                result.push(clip);
            }
        }
    } catch (error) {
        return [];
    }
    result.sort(function(left, right) {
        return left.start - right.start;
    });
    var maximumEnd = -1;
    result._prefixMaxEnds = [];
    for (index = 0; index < result.length; index += 1) {
        maximumEnd = Math.max(maximumEnd, result[index].end);
        result._prefixMaxEnds.push(maximumEnd);
    }
    return result;
}

function firstPotentialClipIndex(trackClips, visibleStart) {
    var prefixMaxEnds = trackClips._prefixMaxEnds;
    if (!prefixMaxEnds || !prefixMaxEnds.length) {
        return 0;
    }
    var low = 0;
    var high = prefixMaxEnds.length;
    while (low < high) {
        var middle = Math.floor((low + high) / 2);
        if (prefixMaxEnds[middle] <= visibleStart) {
            low = middle + 1;
        } else {
            high = middle;
        }
    }
    return low;
}

function readClip(id) {
    try {
        var api = clipApiCache[id] || apiFromId(id);
        if (!api) {
            return null;
        }
        clipApiCache[id] = api;
        return {
            id: id,
            api: api,
            start: numberValue(api.get("start_time"), 0),
            end: numberValue(api.get("end_time"), 0),
            colorIndex: integerValue(api.get("color_index"), 0),
            muted: integerValue(api.get("muted"), 0) !== 0
        };
    } catch (error) {
        return null;
    }
}

function assignClipToCells(targetCells, row, clip) {
    var column;
    for (column = 0; column < GRID_WIDTH; column += 1) {
        var cellStart = WINDOW_START + column * BEATS_PER_CELL;
        var cellEnd = cellStart + BEATS_PER_CELL;
        var overlap = Math.min(cellEnd, clip.end) - Math.max(cellStart, clip.start);
        if (overlap <= 0) {
            continue;
        }
        var index = row * GRID_WIDTH + column;
        var previous = targetCells[index];
        if (!previous || overlap > previous.overlap) {
            targetCells[index] = { clip: clip, overlap: overlap };
        }
    }
}

function renderGrid(songTime) {
    if (!matrixId) {
        return;
    }
    var playheadColumn = currentPlayheadColumn(songTime);
    var row;
    for (row = 0; row < GRID_HEIGHT; row += 1) {
        var column;
        for (column = 0; column < GRID_WIDTH; column += 1) {
            var index = row * GRID_WIDTH + column;
            var cell = cells[index];
            var value = cell ? colorForClip(cell.clip) : OFF;
            if (column === playheadColumn && playheadPhase) {
                value = WHITE;
            }
            if (lastLedValues[index] !== value) {
                outlet(2, "call", "send_value", column, row, value);
                lastLedValues[index] = value;
            }
        }
    }
}

function currentPlayheadColumn(songTime) {
    if (!songApi) {
        return -1;
    }
    try {
        var time = typeof songTime === "number" ? songTime : playheadTime();
        if (time < WINDOW_START || time >= windowEnd()) {
            return -1;
        }
        return Math.floor((time - WINDOW_START) / BEATS_PER_CELL);
    } catch (error) {
        return -1;
    }
}

function updateFollowWindow(songTime) {
    if (!songApi || !FOLLOW_PLAYHEAD) {
        return;
    }
    try {
        var time = typeof songTime === "number" ? songTime : playheadTime();
        if (time < 0) {
            return;
        }
        var nextStart = WINDOW_START;
        if (FOLLOW_MODE === FOLLOW_PAGE) {
            if (time < WINDOW_START || time >= windowEnd()) {
                nextStart = Math.floor(time / windowWidth()) * windowWidth();
            }
        } else {
            var currentCellStart = Math.floor(time / BEATS_PER_CELL) * BEATS_PER_CELL;
            nextStart = currentCellStart - FOLLOW_COLUMN * BEATS_PER_CELL;
        }
        nextStart = Math.max(0, nextStart);
        if (nextStart !== WINDOW_START) {
            WINDOW_START = nextStart;
            rebuildArrangementGrid(true);
        }
    } catch (error2) {
        // Follow is a visual convenience; a failed read must not affect pads.
    }
}

function setWindowStart(value) {
    var nextStart = Math.max(0, value);
    if (nextStart === WINDOW_START) {
        return;
    }
    WINDOW_START = nextStart;
    invalidateAndRebuild(true);
}

function moveTrackBank(direction) {
    if (!songApi) {
        return;
    }
    if (!cachedTrackIds.length) {
        try {
            cachedTrackIds = idsFrom(songApi.get("tracks"));
        } catch (error) {
            return;
        }
    }
    var trackCount = cachedTrackIds.length;
    var maximumOffset = Math.max(0, trackCount - GRID_HEIGHT);
    TRACK_OFFSET = Math.max(0, Math.min(maximumOffset, TRACK_OFFSET + direction));
    // A one-row move reads only the newly exposed track; the other seven rows
    // reuse cached clip objects.
    invalidateAndRebuild(true);
    status("showing tracks " + (TRACK_OFFSET + 1) + "–" + Math.min(trackCount, TRACK_OFFSET + GRID_HEIGHT));
}

function moveTimePage(direction) {
    FOLLOW_PLAYHEAD = false;
    setWindowStart(WINDOW_START + direction * BEATS_PER_CELL);
    status("playhead follow off; page starts at beat " + WINDOW_START);
}

function beginTouchGesture(source) {
    stopTouchEndTask();
    touchActive = true;
    touchOrigin = null;
    touchStartBeatsPerCell = BEATS_PER_CELL;
    touchAnchorColumn = FOLLOW_PLAYHEAD ? FOLLOW_COLUMN : GRID_WIDTH / 2;
    touchAnchorTime = playheadTime();
    if (touchAnchorTime < WINDOW_START || touchAnchorTime >= windowEnd()) {
        touchAnchorTime = WINDOW_START + touchAnchorColumn * BEATS_PER_CELL;
    }
    touchLastEventTime = new Date().getTime();
    touchZoomChanged = false;
    touchZoomStep = 0;
    touchPositionBuffer = [];
    touchInputSource = source || null;
}

function endTouchGesture() {
    // The visible BEATS_PER_CELL value is already the committed zoom. Never
    // flush a queued position at release: it may be Push's hardware recenter
    // packet. Canceling it guarantees that lifting cannot change the display.
    stopZoomRenderTask();
    stopTouchEndTask();
    if (touchActive && touchZoomChanged) {
        status("zoom: " + formatBeats(BEATS_PER_CELL) + " beats per pad");
    }
    touchActive = false;
    touchOrigin = null;
    touchLastEventTime = 0;
    touchZoomChanged = false;
    touchPositionBuffer = [];
    touchInputSource = null;
}

function handleTouchPosition(values, source) {
    if (!enabled) {
        return;
    }
    var value = firstNumberValue(values, null);
    if (value === null || !isFinite(value) || value < -8192 || value > 16383) {
        return;
    }
    var now = new Date().getTime();
    source = source || "midi";
    if (touchActive && now - touchLastEventTime > TOUCH_STREAM_IDLE_MS) {
        endTouchGesture();
    }
    if (!touchActive) {
        beginTouchGesture(source);
    } else if (touchInputSource && touchInputSource !== source) {
        return;
    }
    var bufferedCount = touchPositionBuffer.length;
    if (bufferedCount && touchPositionBuffer[bufferedCount - 1] === value) {
        return;
    }
    touchLastEventTime = now;
    scheduleTouchEnd();
    touchPositionBuffer.push(value);
    if (touchPositionBuffer.length <= TOUCH_LOOKBEHIND_SAMPLES) {
        return;
    }
    value = touchPositionBuffer.shift();
    applyTouchPosition(value);
}

function scheduleTouchEnd() {
    if (!touchEndTask) {
        touchEndTask = new Task(finishTouchAfterIdle, this);
        touchEndTask.schedule(TOUCH_STREAM_IDLE_MS);
    }
}

function finishTouchAfterIdle() {
    // Max's low-priority callbacks can run late. An old deadline must not
    // terminate a gesture that has received newer movement in the meantime.
    var remaining = TOUCH_STREAM_IDLE_MS - (new Date().getTime() - touchLastEventTime);
    if (touchActive && remaining > 0 && touchEndTask) {
        touchEndTask.schedule(Math.min(remaining, TOUCH_STREAM_IDLE_MS));
        return;
    }
    endTouchGesture();
}

function applyTouchPosition(value) {
    if (!touchActive) {
        beginTouchGesture("midi");
    }
    touchLastEventTime = new Date().getTime();
    if (touchOrigin === null) {
        touchOrigin = value;
        return;
    }
    var delta = value - touchOrigin;
    var rawStep = (-delta / TOUCH_UNITS_PER_OCTAVE) * ZOOM_STEPS_PER_OCTAVE;
    if (Math.abs(rawStep - touchZoomStep) >= ZOOM_STEP_HYSTERESIS) {
        touchZoomStep = Math.round(rawStep);
    }
    var octaveDelta = touchZoomStep / ZOOM_STEPS_PER_OCTAVE;
    var targetBeats = touchStartBeatsPerCell * Math.pow(2, octaveDelta);
    targetBeats = Math.max(MIN_BEATS_PER_CELL, Math.min(MAX_BEATS_PER_CELL, targetBeats));
    queueZoom(targetBeats);
    reportTouchTelemetry(value, targetBeats);
}

function reportTouchTelemetry(value, targetBeats) {
    var now = new Date().getTime();
    if (now - touchTelemetryTime < 250) {
        return;
    }
    touchTelemetryTime = now;
    outlet(3, "strip " + Math.round(value) + " | " + formatBeats(targetBeats) + " beats/pad");
}

function queueZoom(beatsPerCell) {
    if (!enabled || !isFinite(beatsPerCell) || beatsPerCell <= 0) {
        return;
    }
    pendingZoomBeats = beatsPerCell;
    if (!zoomRenderTask) {
        zoomRenderTask = new Task(flushPendingZoom, this);
        zoomRenderTask.schedule(ZOOM_RENDER_INTERVAL_MS);
    }
}

function flushPendingZoom() {
    if (zoomRenderTask) {
        zoomRenderTask.cancel();
        zoomRenderTask.freepeer();
        zoomRenderTask = null;
    }
    if (!enabled) {
        pendingZoomBeats = null;
        return;
    }
    if (pendingZoomBeats === null) {
        return;
    }
    var nextBeats = pendingZoomBeats;
    pendingZoomBeats = null;
    if (Math.abs(nextBeats - BEATS_PER_CELL) < 0.0001) {
        return;
    }
    BEATS_PER_CELL = nextBeats;
    WINDOW_START = Math.max(0, touchAnchorTime - touchAnchorColumn * BEATS_PER_CELL);
    rebuildArrangementGrid(true);
    renderGrid(touchAnchorTime);
    touchZoomChanged = true;
}

function playheadTime() {
    if (!songApi) {
        return -1;
    }
    try {
        return numberValue(songApi.get("current_song_time"), -1);
    } catch (error) {
        return -1;
    }
}

function togglePlayheadFollow() {
    FOLLOW_PLAYHEAD = !FOLLOW_PLAYHEAD;
    if (FOLLOW_PLAYHEAD) {
        snapToPlayhead();
        invalidateAndRebuild(true);
        status("playhead follow on; snapped to playhead");
    } else {
        status("playhead follow off; page buttons can browse freely");
    }
}

function resetTouchRibbon() {
    // Preserve the last rendered zoom and discard only unfinished input. This
    // deliberately mirrors the useful part of the device Refresh button
    // without resetting beats-per-cell or the visible time window.
    stopZoomRenderTask();
    touchActive = false;
    touchOrigin = null;
    touchLastEventTime = 0;
    touchZoomChanged = false;
    touchZoomStep = 0;
    touchPositionBuffer = [];
    stopTouchEndTask();
    rebuildArrangementGrid(false);
    renderGrid();
    status("touch ribbon reset; zoom remains " + formatBeats(BEATS_PER_CELL) + " beats per pad");
}

function snapToPlayhead() {
    var time = playheadTime();
    if (time < 0) {
        return;
    }
    if (FOLLOW_MODE === FOLLOW_PAGE) {
        WINDOW_START = Math.floor(time / windowWidth()) * windowWidth();
    } else {
        var currentCellStart = Math.floor(time / BEATS_PER_CELL) * BEATS_PER_CELL;
        WINDOW_START = Math.max(0, currentCellStart - FOLLOW_COLUMN * BEATS_PER_CELL);
    }
}

function invalidateAndRebuild(useCachedData, songTime) {
    rebuildArrangementGrid(useCachedData === true);
    renderGrid(songTime);
}

function handleControlEvent(name, values) {
    if (!enabled || !hasInstanceOwnership || !matrixId) {
        return;
    }
    var value = numberValue(values, 0);
    if (value <= 0) {
        heldControls[name] = false;
        return;
    }
    if (heldControls[name]) {
        return;
    }
    heldControls[name] = true;
    if (name === "octave_down") {
        moveTrackBank(1);
    } else if (name === "octave_up") {
        moveTrackBank(-1);
    } else if (name === "page_left") {
        moveTimePage(-1);
    } else if (name === "page_right") {
        moveTimePage(1);
    } else if (name === "repeat" || name === "accent") {
        togglePlayheadFollow();
    }
}

function followmode(value) {
    FOLLOW_MODE = integerValue(value, FOLLOW_SCROLL) === FOLLOW_PAGE ? FOLLOW_PAGE : FOLLOW_SCROLL;
    if (!enabled) {
        return;
    }
    if (FOLLOW_PLAYHEAD) {
        snapToPlayhead();
    }
    invalidateAndRebuild(true);
}

function gridzoom(value) {
    var normalized = Math.max(0, Math.min(1, numberValue(value, 0.5)));
    var exponent = -2 + normalized * 4;
    BEATS_PER_CELL = Math.max(MIN_BEATS_PER_CELL,
        Math.min(MAX_BEATS_PER_CELL, 4 * Math.pow(2, exponent)));
    GRID_ZOOM_PARAMETER = BEATS_PER_CELL;
    if (enabled) {
        FOLLOW_PLAYHEAD = false;
        invalidateAndRebuild(true);
    }
    status("grid zoom: " + formatBeats(BEATS_PER_CELL) + " beats per pad");
}

function followcolumn(value) {
    FOLLOW_COLUMN = Math.max(0, Math.min(GRID_WIDTH - 1, integerValue(value, 3)));
    if (enabled && FOLLOW_PLAYHEAD) {
        snapToPlayhead();
        invalidateAndRebuild(true);
    }
    status("playhead column: " + (FOLLOW_COLUMN + 1));
}

function colorForClip(clip) {
    var liveIndex = clip.colorIndex;
    if (liveIndex < 0 || liveIndex >= LIVE_TO_PUSH.length) {
        liveIndex = 0;
    }
    var bright = LIVE_TO_PUSH[liveIndex];
    return clip.muted ? WHITE : bright;
}

function handleMatrixEvent(values) {
    if (!enabled || values.length < 3) {
        return;
    }
    // Live 12's native Push matrix emits velocity, column, row, is_momentary.
    // Legacy proxies may omit the final flag, so accept both shapes. Releases
    // arrive with velocity 0 and must never toggle the clip.
    var eventStart = values.length >= 4 ? values.length - 4 : values.length - 3;
    var velocity = parseInt(values[eventStart], 10);
    var column = parseInt(values[eventStart + 1], 10);
    var row = parseInt(values[eventStart + 2], 10);
    if (column < 0 || column >= GRID_WIDTH || row < 0 || row >= GRID_HEIGHT) {
        return;
    }
    var index = row * GRID_WIDTH + column;
    if (velocity <= 0) {
        heldPads[index] = false;
        return;
    }
    // A pressure-sensitive pad can emit more than one positive value while it
    // is held. Toggle only on the transition from released to pressed.
    if (heldPads[index]) {
        return;
    }
    heldPads[index] = true;
    var cell = cells[index];
    if (!cell || !cell.clip) {
        return;
    }
    try {
        cell.clip.api.set("muted", cell.clip.muted ? 0 : 1);
        cell.clip.muted = !cell.clip.muted;
        renderGrid();
    } catch (error) {
        status("clip activator toggle failed: " + error);
    }
}

function anything() {
    var args = arrayfromargs(arguments);
    if (inlet === 1) {
        if (messagename === "value") {
            handleMatrixEvent(args);
        } else {
            args.unshift(messagename);
            handleMatrixEvent(args);
        }
        return;
    }
    if (messagename === "init") {
        init();
    } else if (messagename === "enable") {
        enable(integerValue(args, 0) !== 0);
    } else if (messagename === "refresh") {
        rebuildArrangementGrid(false);
        renderGrid();
    } else if (messagename === "followmode") {
        followmode(args);
    } else if (messagename === "gridzoom") {
        gridzoom(args);
    } else if (messagename === "followcolumn") {
        followcolumn(args);
    } else if (messagename === "shutdown") {
        shutdown();
    } else if (messagename === "touch_strip_midi") {
        handleTouchPosition(args);
    } else if (CONTROL_NAMES.hasOwnProperty(messagename)) {
        handleControlEvent(messagename, args);
    }
}

function list() {
    var args = arrayfromargs(arguments);
    if (inlet === 1) {
        handleMatrixEvent(args);
    }
}

function msg_int(value) {
    if (inlet === 0) {
        enable(value !== 0);
    }
}

function status(message) {
    outlet(3, message);
    post("Arrangement Grid: " + message + "\n");
}

function windowEnd() {
    return WINDOW_START + windowWidth();
}

function windowWidth() {
    return GRID_WIDTH * BEATS_PER_CELL;
}

function apiFromId(id) {
    try {
        var api = new LiveAPI(null);
        api.id = id;
        return api;
    } catch (error) {
        return null;
    }
}

function firstId(value) {
    var ids = idsFrom(value);
    return ids.length ? ids[0] : 0;
}

function getLiveMajorVersion() {
    try {
        var application = new LiveAPI(null, "live_app");
        return integerValue(application.call("get_major_version"), 0);
    } catch (error) {
        return 0;
    }
}

function idsFrom(value) {
    var atoms = value instanceof Array ? value : [value];
    var result = [];
    var i;
    for (i = 0; i < atoms.length; i += 1) {
        if (atoms[i] === "id" && i + 1 < atoms.length) {
            result.push(parseInt(atoms[i + 1], 10));
            i += 1;
        } else if (typeof atoms[i] === "number" && atoms[i] > 0) {
            result.push(parseInt(atoms[i], 10));
        }
    }
    return result;
}

function containsAtom(value, expected) {
    var atoms = value instanceof Array ? value : [value];
    var i;
    for (i = 0; i < atoms.length; i += 1) {
        if (String(atoms[i]) === expected) {
            return true;
        }
    }
    return false;
}

function numberValue(value, fallback) {
    var atoms = value instanceof Array ? value : [value];
    var i;
    for (i = atoms.length - 1; i >= 0; i -= 1) {
        var converted = Number(atoms[i]);
        if (!isNaN(converted)) {
            return converted;
        }
    }
    return fallback;
}

function firstNumberValue(value, fallback) {
    var atoms = value instanceof Array ? value : [value];
    var i;
    for (i = 0; i < atoms.length; i += 1) {
        var converted = Number(atoms[i]);
        if (!isNaN(converted)) {
            return converted;
        }
    }
    return fallback;
}

function formatBeats(value) {
    return String(Math.round(value * 1000) / 1000);
}

function integerValue(value, fallback) {
    return Math.round(numberValue(value, fallback));
}

function makeFilledArray(length, value) {
    var result = [];
    var i;
    for (i = 0; i < length; i += 1) {
        result.push(value);
    }
    return result;
}
