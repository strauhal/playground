#include <Accelerate/Accelerate.h>

// Re-synthesize a held magnitude spectrum with independent random phases
// and four overlapping Hann-windowed frames.
enum { fft_bits = 11, bins = 1 << fft_bits, hop = bins / 4 };
typedef struct {
    float input[bins], real[bins], imag[bins], magnitude[bins], output[bins];
    unsigned cursor, collected;
    bool held;
} Spectrum;

static float spectral_sample(Spectrum *s, FFTSetup fft, const float *window,
                             float sample, bool hold, uint32_t *seed) {
    unsigned pos = s->cursor;
    s->input[pos] = sample;
    s->cursor = (pos + 1) % bins;
    if (!s->held && (s->collected || fabsf(sample) > 1e-6f) && s->collected < bins)
        s->collected++;
    if (!hold || s->collected < bins) {
        if (s->held) s->collected = 0;
        s->held = false;
        return sample;
    }
    DSPSplitComplex split = {s->real, s->imag};
    if (!s->held) {
        for (unsigned i = 0; i < bins; i++) {
            s->real[i] = s->input[(s->cursor + i) % bins] * window[i];
            s->imag[i] = s->output[i] = 0;
        }
        vDSP_fft_zip(fft, &split, 1, fft_bits, FFT_FORWARD);
        vDSP_zvabs(&split, 1, s->magnitude, 1, bins / 2);
    }
    if (!s->held || pos % hop == 0) {
        s->held = true;
        s->real[0] = s->imag[0] = s->real[bins/2] = s->imag[bins/2] = 0;
        for (unsigned i = 1; i < bins / 2; i++) {
            *seed = *seed * 1664525u + 1013904223u;
            float angle = *seed * (2.0 * M_PI / 4294967296.0);
            s->real[i] = s->real[bins-i] = s->magnitude[i] * cosf(angle);
            s->imag[i] = s->magnitude[i] * sinf(angle);
            s->imag[bins-i] = -s->imag[i];
        }
        vDSP_fft_zip(fft, &split, 1, fft_bits, FFT_INVERSE);
        for (unsigned i = 0; i < bins; i++)
            s->output[(pos + i) % bins] += s->real[i] * window[i] * (1.333333f / bins);
    }
    float result = s->output[pos];
    s->output[pos] = 0;
    return result;
}
