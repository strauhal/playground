"""Run using the installed Pix2Pix Python environment (Pillow and NumPy)."""
import ast
from pathlib import Path
import numpy as np
from PIL import Image

swift = (Path(__file__).resolve().parents[1] / 'Sources/studiostrauhal/PythonBackend.swift').read_text()
backend = swift.split('#"""', 1)[1].rsplit('"""#', 1)[0]
module = ast.parse(backend)
functions = [node for node in module.body if isinstance(node, ast.FunctionDef) and node.name in ('stabilize', 'clean_texture', 'pixel_finish')]
namespace = {}
exec(compile(ast.Module(body=functions, type_ignores=[]), '<stabilize>', 'exec'), namespace)
stabilize = namespace['stabilize']
image = lambda value: Image.new('RGB', (64, 64), (value,)*3)
# Static regions retain actual prior pixels without averaging.
assert np.all(np.asarray(stabilize(image(100), image(200), image(0), image(0), .5)) == 200)
# Disable is exactly the current result.
assert np.all(np.asarray(stabilize(image(100), image(200), image(0), image(0), 0)) == 100)
# A scene cut must never carry over the preceding scene.
assert np.all(np.asarray(stabilize(image(100), image(200), image(255), image(0), .8)) == 100)
# Local source changes reject old output while static regions retain smoothing.
source = np.zeros((64,64,3), dtype=np.uint8); source[28:32,28:32] = 255
result = np.asarray(stabilize(image(100), image(200), Image.fromarray(source), image(0), .8))
assert result[30,30,0] <= 102
assert result[2,2,0] >= 175
print('PASS: discrete history selection, disabled identity, scene-cut reset, and changed-contour rejection')

# Cleanup bypass is pixel-identical; filtering lowers high-frequency variation.
clean = namespace['clean_texture']
pixels = np.full((256,256,3),255,dtype=np.uint8)
pixels[128,128] = 0
noisy = Image.fromarray(pixels)
assert np.array_equal(np.asarray(clean(noisy,0)),pixels)
filtered = np.asarray(clean(noisy,1))
assert np.all(filtered[128,128] == 255)
assert set(map(tuple,filtered.reshape(-1,3))).issubset(set(map(tuple,pixels.reshape(-1,3))))
# A crisp two-color edge is untouched by the isolated-speckle rule.
edge = pixels.copy(); edge[:,:128] = 0
edge[128,128] = 255
assert np.array_equal(np.asarray(clean(Image.fromarray(edge),1)),edge)
# Motion matching should carry a localized generated feature with a moving source.
rng = np.random.default_rng(42)
old_source = rng.integers(0,256,(64,64,3),dtype=np.uint8)
new_source = np.roll(old_source,2,axis=1)
old_render = np.zeros((64,64,3),dtype=np.uint8); old_render[20:44,20:44]=200
new_render = np.zeros_like(old_render)
motion = np.asarray(stabilize(Image.fromarray(new_render), Image.fromarray(old_render), Image.fromarray(new_source), Image.fromarray(old_source), .9))
assert motion[30,43,0] > 100
assert motion[30,19,0] < 10
print('PASS: cleanup bypass, texture reduction, and source-motion alignment')

# Even maximum stabilization must never create a blended RGB color.
current = rng.integers(0,256,(64,64,3),dtype=np.uint8)
previous = rng.integers(0,256,(64,64,3),dtype=np.uint8)
result = np.asarray(stabilize(Image.fromarray(current),Image.fromarray(previous),Image.fromarray(new_source),Image.fromarray(old_source),.95))
palette = set(map(tuple,current.reshape(-1,3))) | set(map(tuple,previous.reshape(-1,3)))
assert all(tuple(pixel) in palette for pixel in result.reshape(-1,3))
print('PASS: sharp edge preservation and no blended colors at maximum consistency')

# Flat palette, exact uniform pixel cells, and deterministic finish.
finish = namespace['pixel_finish']
texture = Image.fromarray(rng.integers(0,256,(256,256,3),dtype=np.uint8))
finished = np.asarray(finish(texture,64,4))
assert set(np.unique(finished)).issubset({0,85,170,255})
assert len(set(map(tuple,finished.reshape(-1,3)))) <= 64
for y in range(0,256,4):
    for x in range(0,256,4):
        assert np.all(finished[y:y+4,x:x+4] == finished[y,x])
assert np.array_equal(finished,np.asarray(finish(texture,64,4)))
assert np.array_equal(np.asarray(texture),np.asarray(finish(texture,0,4)))
assert finish(texture,256,3).size == texture.size
print('PASS: flat fixed palette, hard pixel cells, deterministic finish, and native-texture bypass')
