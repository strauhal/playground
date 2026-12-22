#include "GrainDSP.h"
#include <CoreServices/CoreServices.h>
#include <stdlib.h>

struct GrainCapture {
    AudioUnit unit;
    GrainDSP *dsp;
    AudioBufferList *buffers;
    UInt32 channel_count;
};

static OSStatus capture_callback(void *context, AudioUnitRenderActionFlags *flags,
                                 const AudioTimeStamp *time, UInt32 bus, UInt32 frames,
                                 AudioBufferList *unused) {
    GrainCapture *capture = context;
    // Null pointers request the HAL unit's preallocated render buffers.
    for (UInt32 i = 0; i < capture->channel_count; i++) {
        capture->buffers->mBuffers[i] = (AudioBuffer){1, 0, NULL};
    }
    OSStatus status = AudioUnitRender(capture->unit, flags, time, 1, frames, capture->buffers);
    if (status == noErr) grain_capture(capture->dsp, capture->buffers, frames);
    return status;
}

GrainCapture *grain_capture_open(GrainDSP *dsp, AudioDeviceID device, OSStatus *status) {
    GrainCapture *capture = calloc(1, sizeof(*capture));
    if (!capture) {
        *status = memFullErr;
        return NULL;
    }
    capture->dsp = dsp;
    AudioComponentDescription description = {
        kAudioUnitType_Output, kAudioUnitSubType_HALOutput, kAudioUnitManufacturer_Apple, 0, 0
    };
    AudioComponent component = AudioComponentFindNext(NULL, &description);
    *status = AudioComponentInstanceNew(component, &capture->unit);
    if (*status != noErr) goto fail;

    UInt32 enabled = 1, disabled = 0;
    *status = AudioUnitSetProperty(capture->unit, kAudioOutputUnitProperty_EnableIO,
                                   kAudioUnitScope_Input, 1, &enabled, sizeof(enabled));
    if (*status != noErr) goto fail;
    *status = AudioUnitSetProperty(capture->unit, kAudioOutputUnitProperty_EnableIO,
                                   kAudioUnitScope_Output, 0, &disabled, sizeof(disabled));
    if (*status != noErr) goto fail;
    *status = AudioUnitSetProperty(capture->unit, kAudioOutputUnitProperty_CurrentDevice,
                                   kAudioUnitScope_Global, 0, &device, sizeof(device));
    if (*status != noErr) goto fail;

    AudioStreamBasicDescription format;
    UInt32 format_size = sizeof(format);
    *status = AudioUnitGetProperty(capture->unit, kAudioUnitProperty_StreamFormat,
                                   kAudioUnitScope_Input, 1, &format, &format_size);
    if (*status != noErr) goto fail;
    if (!format.mChannelsPerFrame || format.mSampleRate <= 0) {
        *status = kAudioUnitErr_FormatNotSupported;
        goto fail;
    }

    format.mFormatID = kAudioFormatLinearPCM;
    format.mFormatFlags = kAudioFormatFlagsNativeFloatPacked | kAudioFormatFlagIsNonInterleaved;
    format.mBitsPerChannel = 32;
    format.mFramesPerPacket = 1;
    format.mBytesPerFrame = sizeof(float);
    format.mBytesPerPacket = sizeof(float);
    *status = AudioUnitSetProperty(capture->unit, kAudioUnitProperty_StreamFormat,
                                   kAudioUnitScope_Output, 1, &format, sizeof(format));
    if (*status != noErr) goto fail;
    capture->channel_count = format.mChannelsPerFrame;
    capture->buffers = calloc(1, offsetof(AudioBufferList, mBuffers)
                                 + capture->channel_count * sizeof(AudioBuffer));
    if (!capture->buffers) {
        *status = memFullErr;
        goto fail;
    }
    capture->buffers->mNumberBuffers = capture->channel_count;
    grain_set_capture_rate(dsp, format.mSampleRate);
    AURenderCallbackStruct callback = {capture_callback, capture};
    *status = AudioUnitSetProperty(capture->unit, kAudioOutputUnitProperty_SetInputCallback,
                                   kAudioUnitScope_Global, 0, &callback, sizeof(callback));
    if (*status != noErr) goto fail;
    *status = AudioUnitInitialize(capture->unit);
    if (*status != noErr) goto fail;
    return capture;

fail:
    grain_capture_close(capture);
    return NULL;
}

OSStatus grain_capture_start(GrainCapture *capture) {
    return AudioOutputUnitStart(capture->unit);
}

void grain_capture_close(GrainCapture *capture) {
    if (capture->unit) {
        AudioOutputUnitStop(capture->unit);
        AudioUnitUninitialize(capture->unit);
        AudioComponentInstanceDispose(capture->unit);
    }
    free(capture->buffers);
    free(capture);
}
