import Foundation

enum PythonBackend {
    static let source = #"""
import argparse, base64, json, os
from pathlib import Path

def run_pix2pix(args):
    import torch
    torch.manual_seed(42)
    import torch.nn as nn
    from PIL import Image, ImageOps
    from torchvision.transforms import functional as TF

    class Block(nn.Module):
        def __init__(self, outer, inner, input_nc=None, sub=None, outermost=False, innermost=False, dropout=False):
            super().__init__()
            input_nc = input_nc or outer
            downrelu = nn.LeakyReLU(.2, True)
            uprelu = nn.ReLU(True)
            norm = nn.BatchNorm2d
            if outermost:
                downconv = nn.Conv2d(input_nc, inner, 4, 2, 1, bias=False)
                layers = [downconv, sub, uprelu, nn.ConvTranspose2d(inner * 2, outer, 4, 2, 1), nn.Tanh()]
            elif innermost:
                downconv = nn.Conv2d(input_nc, inner, 4, 2, 1, bias=False)
                layers = [downrelu, downconv, uprelu, nn.ConvTranspose2d(inner, outer, 4, 2, 1, bias=False), norm(outer)]
            else:
                downconv = nn.Conv2d(input_nc, inner, 4, 2, 1, bias=False)
                layers = [downrelu, downconv, norm(inner), sub, uprelu,
                          nn.ConvTranspose2d(inner * 2, outer, 4, 2, 1, bias=False), norm(outer)]
                if dropout: layers.append(nn.Dropout(.5))
            self.model = nn.Sequential(*layers)
            self.outermost = outermost
        def forward(self, x):
            y = self.model(x)
            return y if self.outermost else torch.cat([x, y], 1)

    class Generator(nn.Module):
        def __init__(self):
            super().__init__()
            b = Block(512, 512, innermost=True)
            for _ in range(3): b = Block(512, 512, sub=b, dropout=True)
            b = Block(256, 512, sub=b)
            b = Block(128, 256, sub=b)
            b = Block(64, 128, sub=b)
            self.model = Block(3, 64, input_nc=3, sub=b, outermost=True)
        def forward(self, x): return self.model(x)
    net = Generator()
    state = torch.load(args.model, map_location="cpu", weights_only=True)
    if any(k.startswith("module.") for k in state): state = {k.removeprefix("module."): v for k, v in state.items()}
    net.load_state_dict(state)
    net.eval()

    image = ImageOps.exif_transpose(Image.open(args.input)).convert("RGB").resize((256, 256), Image.Resampling.LANCZOS)
    device = torch.device("mps" if torch.backends.mps.is_available() else "cpu")
    print("Running on " + ("Apple GPU via Metal" if device.type == "mps" else "CPU"), flush=True)
    net = net.to(device)
    tensor = (TF.to_tensor(image).unsqueeze(0) * 2 - 1).to(device)
    with torch.inference_mode(): result = net(tensor)[0].clamp(-1, 1).cpu()
    TF.to_pil_image((result + 1) / 2).save(args.output, "PNG")

def run_cyclegan(args):
    import torch
    torch.manual_seed(42)
    import torch.nn as nn
    from PIL import Image, ImageOps
    from torchvision.transforms import functional as TF

    class ResnetBlock(nn.Module):
        def __init__(self, channels):
            super().__init__()
            self.conv_block = nn.Sequential(
                nn.ReflectionPad2d(1),
                nn.Conv2d(channels, channels, 3, bias=True),
                nn.InstanceNorm2d(channels),
                nn.ReLU(True),
                nn.ReflectionPad2d(1),
                nn.Conv2d(channels, channels, 3, bias=True),
                nn.InstanceNorm2d(channels),
            )
        def forward(self, x): return x + self.conv_block(x)

    class ResnetGenerator(nn.Module):
        def __init__(self):
            super().__init__()
            layers = [
                nn.ReflectionPad2d(3),
                nn.Conv2d(3, 64, 7, bias=True),
                nn.InstanceNorm2d(64),
                nn.ReLU(True),
            ]
            for level in range(2):
                width = 64 * (2 ** level)
                layers += [
                    nn.Conv2d(width, width * 2, 3, stride=2, padding=1, bias=True),
                    nn.InstanceNorm2d(width * 2),
                    nn.ReLU(True),
                ]
            layers += [ResnetBlock(256) for _ in range(9)]
            for level in range(2):
                width = 256 // (2 ** level)
                layers += [
                    nn.ConvTranspose2d(width, width // 2, 3, stride=2, padding=1, output_padding=1, bias=True),
                    nn.InstanceNorm2d(width // 2),
                    nn.ReLU(True),
                ]
            layers += [nn.ReflectionPad2d(3), nn.Conv2d(64, 3, 7, bias=True), nn.Tanh()]
            self.model = nn.Sequential(*layers)
        def forward(self, x): return self.model(x)

    net = ResnetGenerator()
    state = torch.load(args.model, map_location="cpu", weights_only=True)
    if any(k.startswith("module.") for k in state): state = {k.removeprefix("module."): v for k, v in state.items()}
    # Older official checkpoints contain InstanceNorm buffers that modern PyTorch no longer registers.
    state = {k: v for k, v in state.items() if not k.endswith(("running_mean", "running_var", "num_batches_tracked"))}
    net.load_state_dict(state)
    net.eval()

    inference_size = args.output_size if args.output_size in (64, 128) else 256
    image = ImageOps.exif_transpose(Image.open(args.input)).convert("RGB").resize((inference_size, inference_size), Image.Resampling.LANCZOS)
    device = torch.device("mps" if torch.backends.mps.is_available() else "cpu")
    native_note = " natively" if inference_size in (64, 128) else ""
    print(f"Running CycleGAN{native_note} at {inference_size}px on " + ("Apple GPU via Metal" if device.type == "mps" else "CPU"), flush=True)
    net = net.to(device)
    tensor = (TF.to_tensor(image).unsqueeze(0) * 2 - 1).to(device)
    with torch.inference_mode(): result = net(tensor)[0].clamp(-1, 1).cpu()
    TF.to_pil_image((result + 1) / 2).save(args.output, "PNG")

def run_cats(args):
    os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "2")
    import io
    import numpy as np
    import tensorflow.compat.v1 as tf
    from PIL import Image, ImageOps
    tf.disable_v2_behavior()
    model = Path(args.model)
    meta = next(model.rglob("export.meta"))
    prefix = str(meta.with_suffix(""))
    # The exported TF1 U-Net has eight downsampling stages and requires exactly 256×256.
    # Resize only the private inference copy; the user's prepared source remains untouched.
    image = ImageOps.exif_transpose(Image.open(args.input)).convert("RGB").resize((256, 256), Image.Resampling.LANCZOS)
    encoded_image = io.BytesIO()
    image.save(encoded_image, "PNG")
    encoded = base64.urlsafe_b64encode(encoded_image.getvalue()).decode("ascii")
    with tf.Graph().as_default() as graph:
        with tf.Session(graph=graph) as sess:
            definition = tf.MetaGraphDef()
            definition.ParseFromString(meta.read_bytes())
            # Imported TF1 export keeps dropout active. Seed the actual imported ops,
            # not just the new graph: every helper process must use the same masks.
            for index, node in enumerate(definition.graph_def.node):
                if node.op in ("RandomUniform", "RandomUniformInt", "RandomStandardNormal", "TruncatedNormal"):
                    node.attr["seed"].i = 42
                    node.attr["seed2"].i = index + 1
            saver = tf.train.import_meta_graph(definition)
            saver.restore(sess, prefix)
            input_vars = json.loads(tf.get_collection("inputs")[0])
            output_vars = json.loads(tf.get_collection("outputs")[0])
            input_tensor = graph.get_tensor_by_name(input_vars["input"])
            output_tensor = graph.get_tensor_by_name(output_vars["output"])
            value = sess.run(output_tensor, {input_tensor: np.expand_dims(np.array(encoded), 0)})[0]
    if isinstance(value, bytes): value = value.decode("ascii")
    value += "=" * (-len(value) % 4)
    with open(args.output, "wb") as f: f.write(base64.urlsafe_b64decode(value.encode("ascii")))

def pixel_finish(image, grid, levels):
    import numpy as np
    from PIL import Image
    if grid <= 0:
        return image
    size = image.size
    side = min(grid, *size)
    pixels = image.resize((side,side), Image.Resampling.NEAREST)
    # Fixed RGB lattice across the entire sequence: no per-frame palette drift,
    # dithering, interpolation, or newly blended colors.
    steps = min(5,max(2,levels))-1
    values = np.asarray(pixels,dtype=np.float32)
    quantized = np.rint(np.rint(values*steps/255)*255/steps).astype("uint8")
    return Image.fromarray(quantized).resize(size,Image.Resampling.NEAREST)

def clean_texture(image, strength):
    import numpy as np
    from PIL import Image, ImageFilter
    if strength <= 0:
        return image
    # Replace isolated outliers with one actual neighboring RGB pixel.
    # No Gaussian blur, color averaging, or resampling of intact detail.
    pixels = np.asarray(image, dtype=np.int16)
    median = np.asarray(image.filter(ImageFilter.MedianFilter(3)), dtype=np.int16)
    pad = np.pad(pixels, ((1,1),(1,1),(0,0)), mode="edge")
    neighbors = np.stack([pad[:-2,1:-1], pad[2:,1:-1], pad[1:-1,:-2], pad[1:-1,2:]])
    distances = np.max(np.abs(neighbors-median), axis=3)
    agreement = np.sum(distances < 36, axis=0) >= 3
    outlier = np.max(np.abs(pixels-median), axis=2) > (95-70*min(1,max(0,strength)))
    selected = np.argmin(distances, axis=0)
    yy,xx = np.indices(pixels.shape[:2])
    replacement = neighbors[selected,yy,xx]
    return Image.fromarray(np.where((agreement & outlier)[...,None],replacement,pixels).astype("uint8"))

def stabilize(current, previous, source, previous_source, strength):
    import numpy as np
    from PIL import Image, ImageChops, ImageFilter
    if strength <= 0:
        return current
    # Backward local block matching on the supplied imagery, never the hallucinated output.
    resolution, block, radius = 64, 8, 6
    now_small = np.asarray(source.resize((resolution, resolution), Image.Resampling.BILINEAR), dtype=np.float32) / 255
    old_small = np.asarray(previous_source.resize((resolution, resolution), Image.Resampling.BILINEAR), dtype=np.float32) / 255
    padded = np.pad(old_small, ((radius,radius),(radius,radius),(0,0)), mode="edge")
    offsets = [(dx,dy) for dy in range(-radius,radius+1) for dx in range(-radius,radius+1)]
    offsets.sort(key=lambda pair: pair[0]**2 + pair[1]**2)
    field_x = np.zeros((resolution//block, resolution//block), dtype=np.float32)
    field_y = field_x.copy()
    for y in range(0, resolution, block):
        for x in range(0, resolution, block):
            patch = now_small[y:y+block,x:x+block]
            best, chosen = float("inf"), (0,0)
            for dx,dy in offsets:
                candidate = padded[y+radius+dy:y+radius+dy+block,x+radius+dx:x+radius+dx+block]
                score = float(np.mean(np.abs(patch-candidate))) + .0001*(dx*dx+dy*dy)
                if score < best:
                    best, chosen = score, (dx,dy)
            field_x[y//block,x//block], field_y[y//block,x//block] = chosen
    width, height = current.size
    dx = np.asarray(Image.fromarray(field_x).resize(current.size, Image.Resampling.BILINEAR)) * width/resolution
    dy = np.asarray(Image.fromarray(field_y).resize(current.size, Image.Resampling.BILINEAR)) * height/resolution
    yy,xx = np.mgrid[0:height,0:width]
    sx,sy = np.rint(xx+dx).astype(int), np.rint(yy+dy).astype(int)
    valid = (sx>=0)&(sx<width)&(sy>=0)&(sy<height)
    sx,sy = np.clip(sx,0,width-1), np.clip(sy,0,height-1)
    old_source = np.asarray(previous_source)[sy,sx]
    difference = ImageChops.difference(source, Image.fromarray(old_source)).convert("RGB")
    channels = difference.split()
    difference = ImageChops.lighter(ImageChops.lighter(channels[0], channels[1]), channels[2])
    difference = difference.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1))
    change = np.asarray(difference, dtype=np.float32) / 255
    if float(np.mean(change)) > .22:
        return current
    # Hard history selection: every RGB pixel comes entirely from one frame.
    # Strength expands the confidence threshold; it never crossfades colors.
    retain = valid & (change < (.008 + .075*min(.95,max(0,strength))))
    now = np.asarray(current, dtype=np.uint8)
    old = np.asarray(previous, dtype=np.uint8)[sy,sx]
    return Image.fromarray(np.where(retain[...,None],old,now))

parser = argparse.ArgumentParser()
parser.add_argument("--architecture", required=True, choices=["pix2pix", "cyclegan", "cats"])
parser.add_argument("--model", required=True)
parser.add_argument("--input", required=True)
parser.add_argument("--output", required=True)
parser.add_argument("--output-size", type=int, choices=[64, 128, 256, 512, 1024, 2048], default=256)
parser.add_argument("--previous-input")
parser.add_argument("--previous-output")
parser.add_argument("--temporal-strength", type=float, default=0)
parser.add_argument("--pixel-grid", type=int, choices=[0,32,64,128,256], default=0)
parser.add_argument("--palette-levels", type=int, choices=[2,3,4,5], default=4)
parser.add_argument("--cleanup", type=float, default=0)
args = parser.parse_args()
if args.architecture == "cats": run_cats(args)
elif args.architecture == "cyclegan": run_cyclegan(args)
else: run_pix2pix(args)
from PIL import Image
image = Image.open(args.output).convert("RGB")
if args.cleanup > 0:
    image = clean_texture(image, args.cleanup)
if image.size != (args.output_size, args.output_size):
    image = image.resize((args.output_size, args.output_size), Image.Resampling.NEAREST)
image.save(args.output, "PNG")
if args.temporal_strength > 0 and args.previous_input and args.previous_output:
    from PIL import ImageOps
    def fitted(path):
        return ImageOps.exif_transpose(Image.open(path)).convert("RGB").resize((args.output_size, args.output_size), Image.Resampling.LANCZOS)
    stabilize(fitted(args.output), fitted(args.previous_output), fitted(args.input), fitted(args.previous_input), args.temporal_strength).save(args.output, "PNG")
if args.pixel_grid > 0:
    pixel_finish(Image.open(args.output).convert("RGB"), args.pixel_grid, args.palette_levels).save(args.output, "PNG")
"""#
}
