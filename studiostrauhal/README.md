# studiostrauhal

A native macOS 13+ studio combining Pix2Pix Studio and Canny Studio.

- **Create:** Pix2Pix single images and sketches; Image Folder for batches.
- **Prepare:** Canny image/video edges, Grid layouts, and Slice extraction.
- **Motion:** feedback animation, Next Frame training/prediction, and StyleGAN2.
- **Library:** model/dataset downloads and file locations.

Use **Send to Pix2Pix** in Canny Edges to transfer the current processed frame directly. Existing Pix2Pix model downloads and Python environments are reused from `~/Library/Application Support/Pix2Pix Studio`; original apps remain independent.

## Folder processing

1. Choose **Image Folder** and select a folder of images. Supported extensions: PNG, JPG/JPEG, TIFF, BMP, HEIC. Files are naturally sorted; subfolders are not traversed.
2. Choose a model, output size, and either center crop or white borders. Landscape images receive top/bottom borders; portrait images receive left/right borders.
3. Optionally apply Canny using the parameters set in **Canny Edges**. Leave this off for images already exported from Canny.
4. Choose whether to display the input preview and whether to retain prepared input/Canny PNGs in an `inputs` subfolder.
5. Click **Export Folder…**. The popup asks for a new destination folder. Generated PNGs have numbered, source-based names to prevent collisions. Stop keeps completed images. The first unreadable image or model error stops the run with an error.

Inference runs sequentially and uses the original model backend (including automatic Metal/CPU selection). Each image currently starts its own inference helper; large batches incur repeated model-loading time. Models must be installed before exporting; runtime setup can download dependencies on first use.

Single Pix2Pix results and Canny stills/sequences also export through a folder popup. Motion tools retain their existing persistent run folders and Finder controls.

## Build

```sh
./Scripts/build-app.sh
open "dist/studiostrauhal.app"
```

The build embeds the supplied eyes artwork as the Finder/Dock icon and signs the bundle for local use. Model inference requires the original Python dependencies; Canny, Grid, and Slice run natively.

Run `./Scripts/verify-fitting.sh` to verify portrait/landscape fitting and folder enumeration with the Command Line Tools Swift installation (no XCTest required). Native processor and Grid/Slice verification scripts in `../CannyStudio/Scripts` also work with the corresponding merged sources.

Generated images default to `~/Pictures/studiostrauhal`. The app reuses the existing Pix2Pix model/runtime library to avoid duplicate large downloads.

## Drag and temporal consistency

Drop Finder images onto Pix2Pix, Next Frame, Slice, or the StyleGAN reference target. Canny accepts image/video drops. Grid accepts a folder dropped onto its workspace; Image Folder accepts folders on its source bar. Video workflows retain video drop support.

Image Folder enables **Smooth consecutive frames** by default (55%). Each image still runs through the selected model using its own source. A source-difference mask blends the previous generated result only where inputs stay similar, suppresses history around changed contours, and resets at detected scene cuts. This is adaptive temporal filtering, not a video-trained model or optical-flow warping: large movement can still flicker and high consistency can soften movement or leave trails. Lower consistency for fast motion; disable it for unrelated stills. Natural filename ordering defines frame order. PyTorch inference now uses a fixed seed to reduce random variation.

`Scripts/verify-temporal.py`, run with the Pix2Pix Python environment, checks static blending, disabling, cut reset, and changed-contour rejection.

## Video sources

**Pix2Pix Sequence** (formerly Image Folder) and **Grid** accept a dropped video or image folder, and their source pickers accept both. For video, set Sample FPS and Max frames before export (defaults: 12 FPS, first 600 frames). Sampling never exceeds the source's nominal FPS. Limits are clamped to 0.1–60 FPS and 1–10,000 frames. macOS AVFoundation codec support applies; MOV/MP4/M4V are typical choices. Frames preserve orientation and aspect ratio and are decoded at up to 2048 px before fitting. Temporary sampled PNGs are removed after completion or cancellation. Pix2Pix exports generated PNG frames; Grid exports numbered PNG grid pages, without audio.

## Saved sequence settings and neural junk

Pix2Pix Sequence automatically saves model, fitting, output dimensions, sampling FPS/frame limit, Canny toggle, input retention/visibility, smoothing toggle/strength, and cleanup toggle/strength in app preferences. Sources and running jobs are not restored automatically. Model/fitting/output dimensions are shared with single-image Pix2Pix.

The Cats export contains active TF1 dropout layers. Imported random operations now receive fixed seeds so identical input yields repeatable output across helper processes. Temporal stabilization uses backward local block matching on the source frames before blending generated frames, with changed-region rejection and scene-cut resets. The consistency range now reaches 95%; the default is 75%. Fast movement, disocclusion, or model-domain mismatch can still flicker or trail.

**Keep neural junk** bypasses texture cleanup. With it off, adjustable median and Gaussian filtering at the generator's 256 px scale suppresses speckles/scratchy detail before temporal smoothing. This also softens authentic detail and does not remove all hallucinated structure. Cats is trained for cat outlines; arbitrary footage can remain abstract even after cleanup. Consistency is independent: turn smoothing off as well for unfiltered individual generated frames.

### Crisp consistency update

Temporal stabilization now selects whole RGB pixels from the current frame or motion-aligned history using a source-confidence threshold. It does not average colors. Higher consistency retains more history and can cause holding/trails when motion is ambiguous. Cleanup now targets isolated outliers only, selecting an existing neighboring RGB value; it no longer uses blur or image blending. Generated exports use nearest-neighbor resizing for crisp pixel boundaries. These replace the earlier blend/blur behavior described above; existing saved control values remain valid.

### Pixel Art finish

Pix2Pix Sequence now defaults to **Pixel Art · flat colors**, a 64 × 64 grid and a fixed 64-color RGB palette. Grid options are 32/64/128/256; palette options are 8/27/64/125 colors. Applied after stabilization, this finish snaps the complete result back to a uniform pixel grid, quantizes channels without dithering, and enlarges with nearest-neighbor sampling. The palette is fixed across frames. Export sizes below the chosen grid cap the grid at the output size. Choose **Native model texture** to bypass the finish. All finish settings persist. This deliberate stylization removes gradual color shading, rather than promising to reconstruct sharp detail missing from model output.
