# Canny Studio

A native SwiftUI macOS 13+ image and video edge workspace, styled after Pix2Pix Studio: sidebar controls, purple accents, paired rounded preview cards and activity feedback.

Build a locally signed app:

```sh
./Scripts/build-app.sh
open "dist/Canny Studio.app"
```

Open or drop an image or an AVFoundation-compatible movie. Adjust thresholds, odd Gaussian kernels, Sobel apertures, L1/L2 gradient, inversion, edge thickness and original blend, or apply a preset. Scrub or play a sampled video preview. Command-O opens media; Command-E saves the current preview-matched PNG. Video export writes a numbered PNG sequence directly to a new folder you name in the save dialog. Cancel preserves completed frames; Finder reveals the result. Preview and export share the same processing resolution (images: 1100 pixel longest edge; video: fits 1100 × 800) for identical edge appearance; playback is sampled, not real-time full-rate video playback.

The processing pipeline is Swift: grayscale → separable Gaussian → Sobel → nonmaximum suppression → double threshold → connected-edge hysteresis. Larger Sobel apertures are normalized to keep the threshold controls comparable, so output is not promised pixel-identical to OpenCV. No runtime downloads or Python dependencies. Codec support depends on macOS; MKV/WebM/AVI are not universally supported. Sequence export replaces the browser ZIP workflow to avoid accumulating frames in memory. The app exports silent images, not an encoded movie.

Processor verification:

```sh
swiftc Sources/CannyStudio/EdgeProcessor.swift Scripts/verify-processor.swift -o /tmp/canny-verify
/tmp/canny-verify
```

Open `Package.swift` in Xcode for development. The build script produces an ad-hoc signed app for local use, not a notarized distribution.

Edge thickness ranges from 1 (original edges) to 20. Each step adds one pixel of dilation radius before inversion and blending, at the processing resolution.


## Grid and Slice

Grid accepts an image folder, sorts filenames naturally, stretches each image to the chosen tile dimensions, and writes numbered PNG pages in row-major order. Unused cells are black. Slice divides the full source into the chosen rows and columns, including remainder pixels, and saves numbered PNG frames in row-major order. Both tools let you choose a starting number, create a new destination folder, show progress, cancel while keeping completed files, and reveal output in Finder. Grid allocations are limited to 100 million pixels per page.

Workflow verification (from this directory):

```sh
swiftc Sources/CannyStudio/EdgeProcessor.swift Sources/CannyStudio/StudioState.swift Sources/CannyStudio/ImageTools.swift Sources/CannyStudio/SavedSettings.swift Scripts/verify-workflows.swift -o /tmp/canny-workflows
/tmp/canny-workflows
```

Canny controls and Grid/Slice numeric fields save automatically in local app preferences and restore on relaunch. Grid and Slice keep separate values. Reset Parameters saves the default Canny settings.

Grid overlay offers Black, White, and Custom color choices through the macOS color picker. It adds crisp 1-pixel lines along cell boundaries and the outer border using the current rows and columns. The toggle, color choice, and custom color are remembered between launches. Existing numeric preferences remain intact after upgrading.
