"""Заставка: логотип собирается из частиц, держится, рассыпается в пыль. Фон чёрный.

Запуск:
  blender -b --factory-startup -P intro.py -- <logo-mark.png> <папка вывода> preview|video
preview — несколько кадров PNG в половинном размере, video — intro.mp4 1080×1920.
"""
import math
import os
import sys

import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
MARK, OUT, MODE = argv[0], argv[1], argv[2]
os.makedirs(OUT, exist_ok=True)

FPS = 30
N = 9000                 # частиц
LOGO = 4.2               # ширина логотипа в единицах сцены
SEED = 7

# Тайминг (кадры, 30 к/с)
A_END = 92               # частицы долетели
LOGO_IN = (74, 98)       # чёткий логотип проявляется
LOGO_OUT = (124, 140)    # и снова становится частицами
D_START, D_END = 128, 188  # рассыпание
F_END = 198

rng = np.random.default_rng(SEED)

# ---------- сцена ----------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.render.resolution_x, scene.render.resolution_y = 1080, 1920
scene.render.fps = FPS
scene.frame_start, scene.frame_end = 1, F_END
scene.render.film_transparent = False
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
scene.render.use_lock_interface = True
try:
    scene.eevee.taa_render_samples = 24
except AttributeError:
    pass

world = bpy.data.worlds.new("Black")
world.color = (0, 0, 0)
scene.world = world
if world.node_tree:
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0, 0, 0, 1)
        bg.inputs["Strength"].default_value = 0

cam_data = bpy.data.cameras.new("Cam")
cam_data.type = "ORTHO"
screen_w = LOGO / 0.5                      # логотип ≈ половина ширины экрана
cam_data.ortho_scale = screen_w * 1920 / 1080
cam = bpy.data.objects.new("Cam", cam_data)
cam.location = (0, 0, 10)
scene.collection.objects.link(cam)
scene.camera = cam

# ---------- материалы ----------
def emission_material(name, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = (1, 1, 1, 1)
    emit.inputs["Strength"].default_value = strength
    out = nodes.new("ShaderNodeOutputMaterial")
    links.new(emit.outputs[0], out.inputs["Surface"])
    return mat

particle_mat = emission_material("Particle", 1.0)

# ---------- точки логотипа ----------
img = bpy.data.images.load(MARK)
w, h = img.size
pixels = np.empty(w * h * 4, dtype=np.float32)
img.pixels.foreach_get(pixels)
alpha = pixels.reshape(h, w, 4)[:, :, 3]
cand = np.argwhere(alpha > 0.5)                       # (row, col), строки снизу вверх
pick = cand[rng.choice(len(cand), N, replace=len(cand) < N)]
jitter = rng.random((N, 2)) - 0.5
target = np.zeros((N, 3), dtype=np.float32)
target[:, 0] = ((pick[:, 1] + jitter[:, 1]) / w - 0.5) * LOGO
target[:, 1] = ((pick[:, 0] + jitter[:, 0]) / h - 0.5) * LOGO

# откуда летят: кольцо вокруг экрана
angle = rng.random(N) * 2 * math.pi
radius = 5.0 + rng.random(N) * 5.5
start = np.zeros((N, 3), dtype=np.float32)
start[:, 0] = np.cos(angle) * radius
start[:, 1] = np.sin(angle) * radius * 1.4
swirl = (0.9 + rng.random(N) * 0.9) * np.where(rng.random(N) < 0.5, -1, 1) * 0.0 + (1.1 + rng.random(N) * 0.8)
delay_in = rng.random(N) * 0.38
base_size = 0.021 * (0.65 + rng.random(N) * 0.7)
phase = rng.random(N) * 2 * math.pi

# куда разлетаются: от центра + «ветер» вправо-вверх
outward = target[:, :2] / (np.linalg.norm(target[:, :2], axis=1, keepdims=True) + 1e-4)
wind = np.array([1.6, 1.0])
spread = rng.normal(size=(N, 2)) * 0.9
disperse_dir = outward * (1.2 + rng.random((N, 1)) * 2.2) + wind + spread
nx = (target[:, 0] / LOGO + 0.5)
delay_out = np.clip(nx * 0.45 + rng.random(N) * 0.2, 0, 0.62)


def smootherstep(x):
    x = np.clip(x, 0, 1)
    return x * x * x * (x * (x * 6 - 15) + 10)


def rotate(xy, a):
    c, s = np.cos(a), np.sin(a)
    return np.stack([xy[:, 0] * c - xy[:, 1] * s, xy[:, 0] * s + xy[:, 1] * c], axis=1)


def state(f):
    pos = target.copy()
    size = base_size.copy()

    if f < A_END:
        tau = f / A_END
        u = np.clip((tau - delay_in) / (1 - 0.38), 0, 1)
        e = smootherstep(u)
        lerp = start[:, :2] + (target[:, :2] - start[:, :2]) * e[:, None]
        pos[:, :2] = rotate(lerp, swirl * (1 - e) ** 2)
        size = base_size * (0.35 + 0.65 * e) * smootherstep(u / 0.12)
    elif f < D_START:
        wob = 0.004 * np.sin(f * 0.15 + phase)
        pos[:, 0] += wob
        pos[:, 1] += 0.004 * np.cos(f * 0.13 + phase)
    else:
        tau = (f - D_START) / (D_END - D_START)
        u = np.clip((tau - delay_out) / 0.38, 0, 1)
        e = u ** 2.2
        drift = disperse_dir * (e * 4.2)[:, None]
        curl = rotate(drift, 0.6 * e * np.sin(phase))
        pos[:, :2] = target[:, :2] + curl
        size = base_size * (1 - smootherstep(u)) ** 1.3 * (1 + 0.6 * np.sin(phase) * e)
    return pos, np.clip(size, 0, None)


# ---------- частицы: точки + круг на каждой через Geometry Nodes ----------
mesh = bpy.data.meshes.new("Points")
mesh.vertices.add(N)
mesh.attributes.new("pscale", "FLOAT", "POINT")
points = bpy.data.objects.new("Points", mesh)
scene.collection.objects.link(points)

ng = bpy.data.node_groups.new("Particles", "GeometryNodeTree")
ng.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
ng.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
n_in = ng.nodes.new("NodeGroupInput")
n_out = ng.nodes.new("NodeGroupOutput")
circle = ng.nodes.new("GeometryNodeMeshCircle")
circle.fill_type = "NGON"
circle.inputs["Vertices"].default_value = 14
circle.inputs["Radius"].default_value = 1.0
set_mat = ng.nodes.new("GeometryNodeSetMaterial")
set_mat.inputs["Material"].default_value = particle_mat
inst = ng.nodes.new("GeometryNodeInstanceOnPoints")
named = ng.nodes.new("GeometryNodeInputNamedAttribute")
named.data_type = "FLOAT"
named.inputs["Name"].default_value = "pscale"
ng.links.new(n_in.outputs[0], inst.inputs["Points"])
ng.links.new(circle.outputs["Mesh"], set_mat.inputs["Geometry"])
ng.links.new(set_mat.outputs["Geometry"], inst.inputs["Instance"])
ng.links.new(named.outputs["Attribute"], inst.inputs["Scale"])
ng.links.new(inst.outputs["Instances"], n_out.inputs[0])
mod = points.modifiers.new("Particles", "NODES")
mod.node_group = ng


def update(scn, *_):
    f = scn.frame_current + scn.frame_subframe
    pos, size = state(f)
    mesh.vertices.foreach_set("co", pos.ravel())
    mesh.attributes["pscale"].data.foreach_set("value", size)
    mesh.update()


bpy.app.handlers.frame_change_pre.append(update)

# ---------- чёткий логотип поверх частиц ----------
bpy.ops.mesh.primitive_plane_add(size=LOGO, location=(0, 0, 0.5))
plane = bpy.context.active_object
logo_mat = bpy.data.materials.new("Logo")
logo_mat.use_nodes = True
try:
    logo_mat.surface_render_method = "BLENDED"
except AttributeError:
    logo_mat.blend_method = "BLEND"
nodes, links = logo_mat.node_tree.nodes, logo_mat.node_tree.links
nodes.clear()
tex = nodes.new("ShaderNodeTexImage")
tex.image = img
fade = nodes.new("ShaderNodeValue")
mult = nodes.new("ShaderNodeMath")
mult.operation = "MULTIPLY"
emit = nodes.new("ShaderNodeEmission")
emit.inputs["Color"].default_value = (1, 1, 1, 1)
transparent = nodes.new("ShaderNodeBsdfTransparent")
mix = nodes.new("ShaderNodeMixShader")
out = nodes.new("ShaderNodeOutputMaterial")
links.new(tex.outputs["Alpha"], mult.inputs[0])
links.new(fade.outputs[0], mult.inputs[1])
links.new(mult.outputs[0], mix.inputs["Fac"])
links.new(transparent.outputs[0], mix.inputs[1])
links.new(emit.outputs[0], mix.inputs[2])
links.new(mix.outputs[0], out.inputs["Surface"])
plane.data.materials.append(logo_mat)


def key_fade(frame, value):
    fade.outputs[0].default_value = value
    fade.outputs[0].keyframe_insert("default_value", frame=frame)


key_fade(1, 0.0)
key_fade(LOGO_IN[0], 0.0)
key_fade(LOGO_IN[1], 1.0)
key_fade(LOGO_OUT[0], 1.0)
key_fade(LOGO_OUT[1], 0.0)

# ---------- свечение (если компоновщик доступен) ----------
try:
    comp = bpy.data.node_groups.new("Comp", "CompositorNodeTree")
    comp.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    layers = comp.nodes.new("CompositorNodeRLayers")
    glare = comp.nodes.new("CompositorNodeGlare")
    group_out = comp.nodes.new("NodeGroupOutput")
    for name, value in (("Type", "Bloom"), ("Quality", "High")):
        if name in glare.inputs:
            glare.inputs[name].default_value = value
    for name, value in (("Threshold", 0.8), ("Strength", 0.35), ("Size", 0.5)):
        if name in glare.inputs:
            glare.inputs[name].default_value = value
    comp.links.new(layers.outputs["Image"], glare.inputs["Image"])
    comp.links.new(glare.outputs["Image"], group_out.inputs[0])
    scene.compositing_node_group = comp
    scene.render.use_compositing = True
    print("glow: on")
except Exception as error:  # noqa: BLE001
    print("glow: off", error)

# ---------- рендер ----------
if MODE == "preview":
    scene.render.resolution_percentage = 40
    scene.render.image_settings.file_format = "PNG"
    for f in (10, 35, 55, 75, 95, 115, 140, 155, 170, 190):
        scene.frame_set(f)
        scene.render.filepath = os.path.join(OUT, f"p_{f:03d}.png")
        bpy.ops.render.render(write_still=True)
else:
    scene.render.resolution_percentage = 100
    settings = scene.render.image_settings
    try:
        settings.media_type = "VIDEO"
    except (AttributeError, TypeError):
        pass
    settings.file_format = "FFMPEG"
    ff = scene.render.ffmpeg
    ff.format = "MPEG4"
    ff.codec = "H264"
    ff.constant_rate_factor = "HIGH"
    ff.ffmpeg_preset = "GOOD"
    ff.audio_codec = "NONE"
    scene.render.filepath = os.path.join(OUT, "intro.mp4")
    bpy.ops.render.render(animation=True)
print("done")
