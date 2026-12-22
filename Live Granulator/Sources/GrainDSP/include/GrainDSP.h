#ifndef GRAIN_DSP_H
#define GRAIN_DSP_H

#include <AudioToolbox/AudioToolbox.h>

typedef struct GrainDSP GrainDSP;
typedef enum {
    GrainSize, GrainDensity, GrainPosition, GrainScatter, GrainPitch, GrainDetune,
    GrainSpread, GrainReverse, GrainShape, GrainFeedback, GrainMix, GrainInput,
    GrainOutput, GrainFreeze, GrainMute, GrainEnabled, GrainLevel, GrainLimit, GrainTarget,
    GrainStretch, GrainDiffusion, GrainStutter, GrainDecay, GrainChord, GrainScale,
    GrainGlide, GrainPitchReturn, GrainDrive, GrainCrush, GrainErosion, GrainDrop,
    GrainOrbit, GrainDoppler, GrainChannel, GrainSpectral, GrainSendA, GrainSendB,
    GrainSendC, GrainSendD, GrainParameterCount
} GrainParameter;

GrainDSP *grain_create(double sample_rate);
void grain_destroy(GrainDSP *dsp);
void grain_set(GrainDSP *dsp, GrainParameter parameter, float value);
void grain_engine_set(GrainDSP *dsp, unsigned index, GrainParameter parameter, float value);
unsigned grain_count(GrainDSP *dsp, unsigned index);
float grain_frequency(GrainDSP *dsp);
void grain_capture(GrainDSP *dsp, const AudioBufferList *input, unsigned frames);
void grain_render(GrainDSP *dsp, AudioBufferList *output, unsigned frames);
void grain_meter(GrainDSP *dsp, float *input, float *left, float *right, unsigned *voices);
enum { GrainScopeCount = 320 };
void grain_scope(GrainDSP *dsp, float *samples);
void grain_set_capture_rate(GrainDSP *dsp, double rate);

typedef struct GrainCapture GrainCapture;
GrainCapture *grain_capture_open(GrainDSP *dsp, AudioDeviceID device, OSStatus *status);
OSStatus grain_capture_start(GrainCapture *capture);
void grain_capture_close(GrainCapture *capture);

#endif
