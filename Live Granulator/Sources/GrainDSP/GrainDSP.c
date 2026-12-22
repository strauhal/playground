#include "GrainDSP.h"
#include <math.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>

#include "Spectrum.h"

enum { engines = 4, fifo_size = 16384, voice_count = 256, scope_size = GrainScopeCount };

typedef struct {
    double position;
    float rate, glide, left, right, shape, gain, drive, steps;
    const float *source;
    unsigned age, duration;
} Voice;

typedef struct {
    Voice voices[voice_count];
    Spectrum spectrum;
    float *returns;
    unsigned count, sequence;
    double lag, repeat_phase, orbit;
    float countdown, decay, level, previous;
    float pitch_buffer[4096], shift_phase, shift_step;
    unsigned pitch_head;
    float p[GrainParameterCount];
    _Atomic float settings[GrainParameterCount];
    _Atomic unsigned active;
} Engine;

struct GrainDSP {
    float fifo[fifo_size][2];
    _Atomic uint32_t read, write;
    float *history, *left, *right;
    Engine engine[engines];
    FFTSetup fft;
    float window[bins];
    _Atomic float frequency;
    unsigned period;
    float last_input;
    unsigned capacity, head, recorded;
    double sample_rate, capture_ratio, capture_phase;
    bool was_frozen;
    float input_gain, mix, output_gain;
    uint32_t random;

    _Atomic float input_peak, left_peak, right_peak;
    _Atomic unsigned active, scope_head;
    _Atomic float scope[scope_size];
    unsigned scope_count;
    float scope_peak;
};

static float clamp(float value, float minimum, float maximum) {
    return fminf(maximum, fmaxf(minimum, value));
}

GrainDSP *grain_create(double sample_rate) {
    GrainDSP *dsp = calloc(1, sizeof(*dsp));
    if (!dsp) return NULL;
    dsp->sample_rate = sample_rate;
    dsp->capture_ratio = 1;
    dsp->capacity = (unsigned)ceil(sample_rate * 12);
    dsp->history = calloc((3 + engines) * dsp->capacity, sizeof(float));
    if (!dsp->history) {
        free(dsp);
        return NULL;
    }
    dsp->left = dsp->history + dsp->capacity;
    dsp->right = dsp->left + dsp->capacity;
    dsp->fft = vDSP_create_fftsetup(fft_bits, kFFTRadix2);
    if (!dsp->fft) { grain_destroy(dsp); return NULL; }
    vDSP_hann_window(dsp->window, bins, vDSP_HANN_DENORM);
    for (unsigned i = 0; i < engines; i++) {
        Engine *e = &dsp->engine[i];
        e->returns = dsp->history + (3 + i) * dsp->capacity;
        e->decay = 1;
        e->settings[GrainEnabled] = i == 0;
        e->settings[GrainLimit] = 128;
        e->settings[GrainStretch] = 1;
        e->settings[GrainDensity] = 48;
        e->settings[GrainShape] = 0.4;
        e->settings[GrainSize] = 55;
    }
    dsp->random = 0xa75193u;
    dsp->input_gain = 1;
    return dsp;
}

void grain_destroy(GrainDSP *dsp) {
    if (dsp->fft) vDSP_destroy_fftsetup(dsp->fft);
    free(dsp->history);
    free(dsp);
}

void grain_set(GrainDSP *dsp, GrainParameter parameter, float value) {
    grain_engine_set(dsp, 0, parameter, value);
}

void grain_engine_set(GrainDSP *dsp, unsigned index, GrainParameter parameter, float value) {
    if (index < engines && parameter < GrainParameterCount && isfinite(value))
        atomic_store_explicit(&dsp->engine[index].settings[parameter], value, memory_order_relaxed);
}

unsigned grain_count(GrainDSP *dsp, unsigned index) {
    return index < engines ? atomic_load_explicit(&dsp->engine[index].active, memory_order_relaxed) : 0;
}

float grain_frequency(GrainDSP *dsp) {
    return atomic_load_explicit(&dsp->frequency, memory_order_relaxed);
}

void grain_capture(GrainDSP *dsp, const AudioBufferList *input, unsigned frames) {
    if (!input->mNumberBuffers || !input->mBuffers[0].mData) return;
    const float *left = input->mBuffers[0].mData;
    const float *right = input->mNumberBuffers > 1 ? input->mBuffers[1].mData : left;
    if (!right) right = left;
    uint32_t write = atomic_load_explicit(&dsp->write, memory_order_relaxed);
    uint32_t read = atomic_load_explicit(&dsp->read, memory_order_acquire);
    unsigned count = frames < fifo_size - (write - read) ? frames : fifo_size - (write - read);
    for (unsigned i = 0; i < count; i++) {
        dsp->fifo[(write + i) % fifo_size][0] = left[i];
        dsp->fifo[(write + i) % fifo_size][1] = right[i];
    }
    atomic_store_explicit(&dsp->write, write + count, memory_order_release);
}

static float random_unit(GrainDSP *dsp) {
    uint32_t value = dsp->random;
    value ^= value << 13;
    value ^= value >> 17;
    value ^= value << 5;
    dsp->random = value;
    return (float)(value >> 8) / 16777216.0f;
}

static float limit(float value) {
    float magnitude = fabsf(value);
    if (magnitude <= 0.8f) return value;
    return copysignf(0.8f + 0.19f * (magnitude - 0.8f) / (magnitude - 0.61f), value);
}

static float tune(float pitch, int scale) {
    if (!scale) return pitch;
    if (scale == 1) return roundf(pitch);
    static const int notes[][7] = {{0,2,4,5,7,9,11}, {0,2,3,5,7,8,10}, {0,2,4,7,9,12,12}};
    float base = 12 * floorf(pitch / 12);
    float nearest = base + 12;
    for (int i = 0; i < 7; i++) {
        float candidate = base + notes[scale-2][i];
        if (fabsf(candidate-pitch) < fabsf(nearest-pitch)) nearest = candidate;
    }
    return nearest;
}

static void spawn(GrainDSP *dsp, Engine *e, bool frozen, float overlap) {
    const float *p = e->p;
    if (dsp->recorded < 12 || random_unit(dsp) < p[GrainDrop]) return;
    static const float chords[][4] = {{0,0,0,0},{0,12,-12,24},{0,7,12,19},{0,4,7,12},{0,3,7,12}};
    float pitch = p[GrainPitch] + chords[(int)p[GrainChord]][e->sequence++ % 4];
    pitch += (2 * random_unit(dsp)-1) * p[GrainDetune];
    float pan = (2 * random_unit(dsp)-1) * p[GrainSpread];
    if (p[GrainOrbit]) pan = clamp(sinf(e->orbit) + pan * 0.3f, -1, 1);
    int channel = p[GrainChannel];
    if (channel == 1 || channel == 2) pan = channel == 1 ? -1 : 1;
    float angle = (pan + 1) * (float)M_PI_4;
    pitch = tune(pitch, p[GrainScale]);
    if (p[GrainOrbit]) pitch += p[GrainDoppler] * cosf(e->orbit);
    float rate = exp2f(clamp(pitch, -48, 48) / 12);
    if (random_unit(dsp) < p[GrainReverse]) rate = -rate;
    unsigned duration = p[GrainSize] * dsp->sample_rate / 1000;
    float end_rate = rate * exp2f(p[GrainGlide] / 12);
    float head_speed = frozen ? 0 : 1;
    float forward = fmaxf(0, fmaxf(rate, end_rate) - head_speed);
    float backward = fmaxf(0, head_speed - fminf(rate, end_rate));
    if ((forward + backward) * duration > dsp->recorded - 8)
        duration = (dsp->recorded - 8) / (forward + backward);
    if (duration < 4) return;
    float delay = p[GrainPosition] + (2 * random_unit(dsp)-1) * p[GrainScatter];
    // Spread starts over available audio, even before the ring has filled.
    float available_ms = dsp->recorded * 1000 / dsp->sample_rate;
    delay += p[GrainDiffusion] * random_unit(dsp) * fmaxf(0, available_ms - delay);
    delay = clamp(delay * dsp->sample_rate / 1000 + e->lag,
                  3 + forward * duration, dsp->recorded - 3 - backward * duration);
    float drive = p[GrainDrive] * (1 + random_unit(dsp) * 14);
    float steps = p[GrainCrush] ? exp2f(15 - p[GrainCrush] * (10 + 4 * random_unit(dsp))) : 0;
    float gain = sqrtf(2 / ((1 - (44.0f / 35) * p[GrainShape]) * fmaxf(1, overlap)));
    // Identical read positions add coherently instead of averaging like noise.
    if (!p[GrainScatter] && !p[GrainDiffusion] && !p[GrainDetune] && !pitch && !p[GrainReverse])
        gain /= sqrtf(fmaxf(1, overlap));
    e->voices[e->count++] = (Voice){
        .position = dsp->head - (double)delay,
        .rate = rate, .glide = (end_rate-rate)/duration,
        .left = cosf(angle), .right = sinf(angle),
        .shape = p[GrainShape], .duration = duration, .gain = gain,
        .drive = drive, .steps = steps,
        .source = channel == 1 ? dsp->left : channel == 2 ? dsp->right : dsp->history
    };
}

static float shifted_return(Engine *e, float sample) {
    const unsigned mask = 4095;
    e->pitch_buffer[e->pitch_head] = sample;
    e->pitch_head = (e->pitch_head + 1) & mask;
    if (!e->shift_step) return sample;
    e->shift_phase += e->shift_step;
    e->shift_phase -= floorf(e->shift_phase);
    float sum = 0;
    for (int tap = 0; tap < 2; tap++) {
        float phase = e->shift_phase + 0.5f * tap;
        if (phase >= 1) phase -= 1;
        float position = e->pitch_head + 4096 - 2 - phase * 4092;
        unsigned i = position;
        float a = e->pitch_buffer[i & mask];
        float b = e->pitch_buffer[(i+1) & mask];
        sum += (a + (b-a)*(position-i)) * (1 - fabsf(2*phase-1));
    }
    return sum;
}

static void render_engine(GrainDSP *dsp, Engine *e, bool frozen, float *left, float *right) {
    const float *p = e->p;
    double sr = dsp->sample_rate;
    e->orbit += 2 * M_PI * p[GrainOrbit] / sr;
    if (e->orbit >= 2*M_PI) e->orbit -= 2*M_PI;
    if (p[GrainStutter] > 0) {
        double length = sr * p[GrainStutter] / 1000;
        if (++e->repeat_phase >= length) {
            e->repeat_phase = 0;
            e->countdown = 0;
        }
        // Replay a fixed slice of the recent past while the recording head advances.
        if (frozen) e->lag = length - e->repeat_phase;
        else {
            if (e->repeat_phase == 0) e->lag += length;
            if (e->lag + p[GrainPosition] * sr / 1000 > dsp->capacity - 4) e->lag = 0;
        }
    } else if (p[GrainStretch] > 1) {
        e->lag += frozen ? -1 / p[GrainStretch] : 1 - 1 / p[GrainStretch];
        if (e->lag > dsp->capacity - 4) e->lag = 0;
        if (e->lag < 0) e->lag += dsp->recorded;
    }
    unsigned cap = p[GrainLimit];
    float overlap = p[GrainDensity] * p[GrainSize] / 1000;
    float hz = p[GrainDensity];
    if (p[GrainTarget]) {
        overlap = cap;
        hz = cap * 1000 / p[GrainSize];
    }
    e->countdown -= hz / sr;
    if (e->countdown <= 0) {
        if (e->count < cap) {
            spawn(dsp, e, frozen, fminf(cap, overlap));
            e->countdown += p[GrainTarget] ? 1 : 0.8f + 0.4f * random_unit(dsp);
        } else {
            e->countdown = 0;
        }
    }
    unsigned before = e->count;
    float l = 0, r = 0;
    for (unsigned v = 0; v < e->count;) {
        Voice *voice = &e->voices[v];
        if (voice->position < 0) voice->position += dsp->capacity;
        if (voice->position >= dsp->capacity) voice->position -= dsp->capacity;
        unsigned index = voice->position;
        unsigned next = index + 1 == dsp->capacity ? 0 : index+1;
        float fraction = voice->position - index;
        float a = voice->source[index] + e->returns[index];
        float b = voice->source[next] + e->returns[next];
        float sample = a + fraction * (b-a);
        if (voice->drive) sample *= (1 + voice->drive) / (1 + voice->drive * fabsf(sample));
        if (voice->steps) sample = nearbyintf(sample * voice->steps) / voice->steps;
        if (p[GrainErosion]) {
            // Degrade only this engine's copy by writing a correction into its return path.
            e->returns[index] += p[GrainErosion] * 0.04f * (0.92f * b - a);
        }
        float phase = (float)voice->age / (voice->duration-1);
        float ramp = fminf(1, fminf(phase,1-phase)/voice->shape);
        sample *= ramp * ramp * (3 - 2*ramp) * voice->gain;
        l += sample * voice->left;
        r += sample * voice->right;
        voice->position += voice->rate;
        voice->rate += voice->glide;
        if (++voice->age == voice->duration) *voice = e->voices[--e->count];
        else v++;
    }
    // Replace completed target voices at the sample boundary after the initial ramp.
    if (p[GrainTarget] && before == cap && e->count < before) {
        for (unsigned i = e->count; i < before; i++) spawn(dsp, e, frozen, overlap);
        e->countdown = 1;
    }
    float mono = spectral_sample(&e->spectrum, dsp->fft, dsp->window, (l+r)*0.5f,
                                 p[GrainSpectral] > 0, &dsp->random);
    if (p[GrainSpectral] && e->spectrum.held) {
        float pan = p[GrainOrbit] ? sinf(e->orbit) : 0;
        l = p[GrainChannel] == 2 ? 0 : mono * sqrtf(1 - pan);
        r = p[GrainChannel] == 1 ? 0 : mono * sqrtf(1 + pan);
    }
    float level = e->level * e->decay;
    *left += l * level;
    *right += r * level;
    e->previous = shifted_return(e, limit(mono * level));
}

void grain_render(GrainDSP *dsp, AudioBufferList *output, unsigned frames) {
    float *left = output->mBuffers[0].mData;
    float *right = output->mBuffers[1].mData;
    for (unsigned j = 0; j < engines; j++) {
        Engine *e = &dsp->engine[j];
        for (unsigned i = 0; i < GrainParameterCount; i++)
            e->p[i] = atomic_load_explicit(&e->settings[i], memory_order_relaxed);
    }
    const float *p = dsp->engine[0].p;
    bool frozen = p[GrainFreeze] > 0;
    float target_mix = frozen ? 1 : p[GrainMix];
    float levels[engines], fades[engines];
    for (unsigned j = 0; j < engines; j++) {
        Engine *e = &dsp->engine[j];
        const float *q = e->p;
        e->shift_step = (1 - exp2f(q[GrainPitchReturn]/12)) / 4092;
        levels[j] = q[GrainEnabled] && q[GrainLevel] > -60 ? powf(10, q[GrainLevel]/20) : 0;
        fades[j] = q[GrainDecay] > 0 ? expf(-6.907755 / (q[GrainDecay]*dsp->sample_rate)) : 1;
        if (frozen != dsp->was_frozen) {
            e->countdown = 0;
            e->lag = e->repeat_phase = 0;
        }
        if (!frozen) e->decay = 1;
        if (!q[GrainStutter]) {
            e->repeat_phase = 0;
            if (q[GrainStretch] == 1) e->lag = 0;
        }
        if (e->count > q[GrainLimit]) e->count = (unsigned)q[GrainLimit];
    }
    dsp->was_frozen = frozen;
    float target_input = powf(10, p[GrainInput] / 20);
    float target_output = p[GrainMute] > 0 ? 0 : powf(10, p[GrainOutput] / 20);
    float smooth = 1 - expf(-1 / (0.003 * dsp->sample_rate));
    uint32_t read = atomic_load_explicit(&dsp->read, memory_order_relaxed);
    uint32_t write = atomic_load_explicit(&dsp->write, memory_order_acquire);
    // Bound latency when independent input/output clocks drift or a callback arrives late.
    unsigned backlog_limit = (unsigned)(dsp->sample_rate * 0.045) + frames;
    if (write - read > backlog_limit) read = write - backlog_limit;
    float input_peak = 0, left_peak = 0, right_peak = 0;
    // Nudge the resampling ratio by a fraction of a percent to track independent clocks.
    double available = write - read;
    double target = frames * dsp->capture_ratio * 2;
    double ratio = dsp->capture_ratio * (1 + clamp((available - target) * 0.000006f, -0.004f, 0.004f));

    for (unsigned i = 0; i < frames; i++) {
        dsp->input_gain += smooth * (target_input - dsp->input_gain);
        dsp->output_gain += smooth * (target_output - dsp->output_gain);
        dsp->mix += smooth * (target_mix - dsp->mix);

        float dry_left = 0, dry_right = 0;
        if (read != write) {
            const float *current = dsp->fifo[read % fifo_size];
            const float *next = write - read > 1 ? dsp->fifo[(read + 1) % fifo_size] : current;
            dry_left = (current[0] + (next[0] - current[0]) * dsp->capture_phase) * dsp->input_gain;
            dry_right = (current[1] + (next[1] - current[1]) * dsp->capture_phase) * dsp->input_gain;
            dsp->capture_phase += ratio;
            unsigned advance = (unsigned)dsp->capture_phase;
            dsp->capture_phase -= advance;
            read += advance < write - read ? advance : write - read;
        }
        float mono = (dry_left + dry_right) * 0.5f;
        input_peak = fmaxf(input_peak, fmaxf(fabsf(dry_left), fabsf(dry_right)));

        if (!frozen) {
            float capture = limit(mono);
            dsp->left[dsp->head] = limit(dry_left);
            dsp->right[dsp->head] = limit(dry_right);
            for (unsigned j = 0; j < engines; j++) {
                Engine *e = &dsp->engine[j];
                float send = e->previous * e->p[GrainFeedback];
                for (unsigned k = 0; k < engines; k++)
                    send += dsp->engine[k].previous * e->p[GrainSendA+k];
                e->returns[dsp->head] = limit(send);
            }
            dsp->history[dsp->head] = capture;
            dsp->head = (dsp->head + 1) % dsp->capacity;
            if (dsp->recorded < dsp->capacity) dsp->recorded++;
            if (fabsf(capture) > fabsf(dsp->scope_peak)) dsp->scope_peak = capture;
            if (++dsp->scope_count >= 2 * dsp->sample_rate / scope_size) {
                unsigned head = atomic_load_explicit(&dsp->scope_head, memory_order_relaxed);
                atomic_store_explicit(&dsp->scope[head], dsp->scope_peak, memory_order_relaxed);
                atomic_store_explicit(&dsp->scope_head, (head + 1) % scope_size, memory_order_relaxed);
                dsp->scope_count = 0;
                dsp->scope_peak = 0;
            }
        }
        if (++dsp->period > dsp->sample_rate / 25) {
            atomic_store_explicit(&dsp->frequency, 0, memory_order_relaxed);
            dsp->period = 0;
        }
        if (mono > 0.001f && dsp->last_input <= 0.001f && dsp->period > dsp->sample_rate / 4000) {
            atomic_store_explicit(&dsp->frequency, dsp->sample_rate / dsp->period, memory_order_relaxed);
            dsp->period = 0;
        }
        dsp->last_input = mono;
        float wet_left = 0, wet_right = 0;
        for (unsigned j = 0; j < engines; j++) {
            Engine *e = &dsp->engine[j];
            e->level += smooth * (levels[j] - e->level);
            if (!e->p[GrainEnabled] && e->level < 0.0001f) {
                e->count = 0;
                e->previous = e->countdown = 0;
                e->spectrum.held = false;
                continue;
            }
            e->decay *= fades[j];
            render_engine(dsp, e, frozen, &wet_left, &wet_right);
        }
        left[i] = limit((dry_left * (1 - dsp->mix) + wet_left * dsp->mix) * dsp->output_gain);
        right[i] = limit((dry_right * (1 - dsp->mix) + wet_right * dsp->mix) * dsp->output_gain);
        left_peak = fmaxf(left_peak, fabsf(left[i]));
        right_peak = fmaxf(right_peak, fabsf(right[i]));
    }
    atomic_store_explicit(&dsp->read, read, memory_order_release);
    float decay = expf(-(double)frames / (0.20 * dsp->sample_rate));
    float last_input = atomic_load_explicit(&dsp->input_peak, memory_order_relaxed);
    float last_left = atomic_load_explicit(&dsp->left_peak, memory_order_relaxed);
    float last_right = atomic_load_explicit(&dsp->right_peak, memory_order_relaxed);
    atomic_store_explicit(&dsp->input_peak, fmaxf(input_peak, last_input * decay), memory_order_relaxed);
    atomic_store_explicit(&dsp->left_peak, fmaxf(left_peak, last_left * decay), memory_order_relaxed);
    atomic_store_explicit(&dsp->right_peak, fmaxf(right_peak, last_right * decay), memory_order_relaxed);
    unsigned total = 0;
    for (unsigned j = 0; j < engines; j++) {
        total += dsp->engine[j].count;
        atomic_store_explicit(&dsp->engine[j].active, dsp->engine[j].count, memory_order_relaxed);
    }
    atomic_store_explicit(&dsp->active, total, memory_order_relaxed);
}

void grain_meter(GrainDSP *dsp, float *input, float *left, float *right, unsigned *voices) {
    *input = atomic_load_explicit(&dsp->input_peak, memory_order_relaxed);
    *left = atomic_load_explicit(&dsp->left_peak, memory_order_relaxed);
    *right = atomic_load_explicit(&dsp->right_peak, memory_order_relaxed);
    *voices = atomic_load_explicit(&dsp->active, memory_order_relaxed);
}

void grain_scope(GrainDSP *dsp, float *samples) {
    unsigned head = atomic_load_explicit(&dsp->scope_head, memory_order_relaxed);
    for (unsigned i = 0; i < scope_size; i++) {
        samples[i] = atomic_load_explicit(&dsp->scope[(head + i) % scope_size], memory_order_relaxed);
    }
}

void grain_set_capture_rate(GrainDSP *dsp, double rate) {
    dsp->capture_ratio = rate / dsp->sample_rate;
}
