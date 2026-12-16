autowatch = 1;
outlets = 1;

// Push 2 sends the ribbon position as a standard 14-bit MIDI pitch bend.
// The touch strip's note 12 is also forwarded as a touch gate so the receiver
// can diagnose connection state without using it to reset the zoom gesture.
var runningStatus = 0;
var data = [];
var lastPosition = -1;
var touched = 0;

function reset() {
    runningStatus = 0;
    data = [];
    lastPosition = -1;
    touched = 0;
}

function msg_int(value) {
    var midiByte = value & 255;
    if (midiByte >= 0x80) {
        if (midiByte >= 0xF8) {
            return;
        }
        if (midiByte >= 0xF0) {
            runningStatus = 0;
            data = [];
            return;
        }
        runningStatus = midiByte;
        data = [];
        return;
    }
    if (!runningStatus) {
        return;
    }
    var status = runningStatus & 0xF0;
    data.push(midiByte);
    if (status === 0xE0 && data.length >= 2) {
        var position = data[0] | (data[1] << 7);
        if (position !== lastPosition) {
            lastPosition = position;
            outlet(0, "/push/ribbon", position);
        }
        data = [];
        return;
    }
    if (status === 0x90 && data.length >= 2) {
        if (data[0] === 12) {
            var nextTouched = data[1] > 0 ? 1 : 0;
            if (nextTouched !== touched) {
                touched = nextTouched;
                outlet(0, "/push/touch", touched);
            }
        }
        data = [];
        return;
    }
    if (status === 0x80 && data.length >= 2) {
        if (data[0] === 12 && touched) {
            touched = 0;
            outlet(0, "/push/touch", 0);
        }
        data = [];
        return;
    }
    var needed = status === 0xC0 || status === 0xD0 ? 1 : 2;
    if (data.length >= needed) {
        data = [];
    }
}

function list() {
    var values = arrayfromargs(arguments);
    for (var i = 0; i < values.length; i++) {
        msg_int(values[i]);
    }
}

function anything() {
    if (messagename === "reset") {
        reset();
        return;
    }
}

post("Push Ribbon Bridge: MIDI parser loaded (revision 2)\n");
