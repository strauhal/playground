# Live Granulator

Standalone macOS instrument for processing a live audio input into overlapping stereo grains. Requires macOS 13 or newer.

## Open

Double-click **Live Granulator.app** in `dist`. To build it from source with the macOS Command Line Tools, run `./build-app.sh` from this directory.

1. Choose **Audio input** and **Audio output** in the app. The menus list devices exposed by macOS, including connected USB interfaces and headphones. **System Default** follows the macOS Sound selection. The app uses the first two input channels, or duplicates a mono input. Use headphones when monitoring a microphone.
2. Click **Start audio** and allow microphone access when macOS asks. Speak or play into your input. Input gain starts at +12 dB and reaches +36 dB. Set it to 0 dB for unity gain. The two-second capture display automatically scales quiet signals. The input meter shows the actual level after gain.
3. Raise **Output gain** to taste. The app starts with a fully wet mix and output gain at 0 dB, with 16 ms lookback and 8 ms scatter.
4. Click **Freeze** to keep granulating the captured audio while the recording head is stopped. Click again to resume capture. Freeze fades out the live input and plays only the frozen grains. Resume live restores the wet mix setting.

## Controls

| Control | Effect |
| --- | --- |
| Size | Duration of each grain in milliseconds |
| Density | Average grains spawned per second |
| Lookback | Target distance in milliseconds behind the capture head |
| Scatter | Random variation around the lookback for each grain |
| Pitch | Playback pitch offset in semitones |
| Pitch jitter | Random pitch variation per grain |
| Stereo spread | Range of random left/right grain placement |
| Reverse chance | Probability that a grain plays backward |
| Envelope fade | Percentage of the grain duration used for each fade |
| Feedback | Amount of the wet signal fed into the capture buffer while recording |
| Wet mix | Balance from direct stereo monitoring to fully granulated audio |
| Input gain / Output gain | Levels before capture and before the output limiter |

Click a numeric readout to type a value without its unit. Return applies it and Escape cancels. Values are limited to the control range and step. Click a slider track to jump directly to that position. Drag knobs up to increase or down to decrease. Hold Shift before dragging for fine adjustments. Double-click a knob to reset it, or focus it and use the arrow keys for step adjustments. **Space** starts or stops audio, **F** freezes capture, and **M** mutes output.

The capture buffer holds up to 12 seconds in memory. The display shows the most recent two seconds of capture. Grains use a mono sum of the input and pan independently. Stop and start audio to open a fresh buffer. Changing either menu while audio is running reconnects it with a fresh capture buffer. If a chosen device disconnects, choose an available device and start audio again. Some wired headphones share the built-in output device and are selected by plugging them in.

## four layers

select a, b, c or d to edit a layer. the filled circles show which layers are on. click **on** to add or remove the selected layer. all four read the same twelve seconds of audio. each has its own level, playhead, processing, modulation and feedback. input gain, wet mix, output gain, freeze and mute are global. the waveform shows the shared input before layer effects. drag across it to set the selected layer’s lookback within the last two seconds.

**polyphony** limits each layer to 1–256 simultaneous grains. with **target** off, size in seconds times density in hz estimates the average voice count. turn target on to let the engine set density automatically. allow roughly one grain duration for the count to build. dropout, insufficient history and very short grains at low sample rates can reduce the count. the waveform footer shows each layer’s count and the total.

| page | try this |
| --- | --- |
| grains | set size to 400 ms, polyphony to 40 and enable target. increase scatter to separate the voices. |
| time | stretch slows the playhead. diffusion reaches into older audio. stutter repeats a slice until the ring overwrites it. set stutter to zero to resume stretch. freeze decay is the time to fade by 60 db, with zero for indefinite sustain. |
| pitch | stack intervals using chord. scale snaps the resulting pitch offsets to semitone patterns relative to the source. glide changes pitch within each grain. return pitch shifts each pass through feedback or a matrix send. |
| texture | distortion and bit crush vary by grain. dropout skips grain starts. erosion progressively alters the layer’s copy. spectral freeze resynthesizes the last spectrum of that layer while recording continues. |
| space | orbit sweeps the pan position. doppler adds a synchronized pitch shift. set a to left only and b to right only for independent stereo processing. |
| matrix | to feed a into b, select b and raise from a. the four amounts are incoming sends. local feedback and the diagonal send add together. freeze pauses recording of returns. |
| motion | add a route, choose a source and destination, then set signed depth as a percentage of the destination range. multiple routes add together. the readout shows the base value. remove a route with −. |

motion runs at 60 updates per second. sine, triangle, square, random interpolation, smooth random walk and sample and hold use rate in hz. envelope uses rate for release speed. amplitude follows the input meter. frequency uses a zero-crossing estimate, best for single notes. pad x and y are centered at zero. midi cc uses the entered controller number (0–127) across connected sources and channels. an enabled layer can also modulate global gains and mix.

## patches

the patch menu replaces all four layers and their routes. it preserves global gains and wet mix. reset controls restores the starting settings. patches and edits are held in memory for this session.

- **dust** scatters 144 short grains.
- **cathedral** sends a fifths cloud into a lower octave.
- **broken tape** combines stutter, reverse, dropout and drifting pitch.
- **infinite choir** freezes the current capture into two vocal layers. if selected before starting, it waits for input and captures about 1.2 seconds.
- **memory decay** recirculates an eroding, bit-crushed texture. freeze to hear a 45-second fade.
- **black hole** shifts returns downward while density oscillates.
- **swarm** spreads 180 detuned grains around the stereo field.
- **ghost radio** pulls intermittent fragments from the available history.
- **four corners** layers left and right processing, reversed fragments and a moving minor chord.

## lush

the first section of the patch menu holds ten complete sounds. each recalls all layers and motion routes in one selection. input gain, wet mix and output gain stay where you set them.

| patch | what to play |
| --- | --- |
| soft focus | try a full mix. the middle stays clear while two slightly detuned copies drift apart. |
| rosewater | leave space between piano chords for the reversed swells and high octave to answer. |
| string garden | sustain a voice or a bowed note. two vibrato rates and quiet outer octaves thicken the unison. |
| pearl diver | play a short pluck at 80 bpm. listen for echoes after half a beat, a beat and two beats. |
| low lanterns | play in a higher register to leave room for the low octave and the fifth above it. |
| sun through glass | single notes become a major chord with a high ninth. |
| blue hour | try a sparse melody. a minor third and seventh arrive over a low fifth. |
| silk tide | let a chord ring, then freeze. the high octave fades first and the reversed layer lingers longest. |
| evening snow | short notes keep their attack, followed by scattered high harmonics. |
| still lake | play slowly for a few seconds, then pause. four layers of the original harmony reach back more than six seconds. |

## full performance presets

one selection from the patch menu recalls grains, time, pitch, texture, space, matrix and motion together. every preset below changes all seven pages on layer a and configures any additional layers. use the same menu from any page.

| patch | sound |
| --- | --- |
| glass rain | high pentatonic fragments over a reversed fifths cloud |
| submerged | low stretched swells with envelope-driven grit |
| needle skip | alternating stutters and rhythmic dropouts |
| twin reels | left and right tape drift with cross-feedback |
| solar flare | rising grains and octave returns |
| salt flats | a dense bed of crushed micrograins |
| frozen brass | a sustained spectrum over a shifting low register |
| mirror maze | three layers feeding each other in a ring |
| flutter choir | slow chords with vibrato |
| flyby | orbit speed and pitch follow separate modulation sources |
| afterimage | eroding tails with a 28-second fade when frozen |
| four winds | four coupled layers with separate motion routes |
