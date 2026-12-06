"""Regenerate the lab equipment GLBs in Blender (4.5+)."""
import math
from pathlib import Path

import bpy

OUTPUT = Path(__file__).resolve().parent


def finish(name, color, metallic=0.0, roughness=0.45, glow=0.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if glow:
        shader.inputs["Emission Color"].default_value = (*color, 1.0)
        shader.inputs["Emission Strength"].default_value = glow
    return material


def obj(name, vertices, faces, material, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in vertices], [], faces)
    mesh.update()
    part = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(part)
    part.data.materials.append(material)
    if bevel:
        rounding = part.modifiers.new("Machined edge", "BEVEL")
        rounding.width = bevel
        rounding.segments = 2
        normals = part.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return part


def plate(name, material, center, size, bevel=0.02):
    x, y, z = center
    a, b, c = (length * 0.5 for length in size)
    vertices = [(x+sx*a, y+sy*b, z+sz*c) for sz in (-1, 1)
                for sy in (-1, 1) for sx in (-1, 1)]
    faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4),
             (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    return obj(name, vertices, faces, material, min(bevel, min(size) * 0.24))


def turned(name, material, profile, center=(0, 0, 0), axis="y", sides=24):
    vertices = []
    for height, radius in profile:
        for index in range(sides):
            angle = 2 * math.pi * index / sides
            u, v = radius * math.cos(angle), radius * math.sin(angle)
            coordinate = (height, u, v) if axis == "x" else (u, height, -v)
            vertices.append(tuple(a+b for a, b in zip(coordinate, center)))
    faces = [tuple(reversed(range(sides)))]
    for ring in range(len(profile) - 1):
        for index in range(sides):
            nxt = (index + 1) % sides
            a, b = ring*sides, (ring+1)*sides
            faces.append((a+index, a+nxt, b+nxt, b+index))
    faces.append(tuple(range((len(profile)-1)*sides, len(profile)*sides)))
    return obj(name, vertices, faces, material)


def export(name, build):
    for part in list(bpy.context.scene.objects):
        bpy.data.objects.remove(part, do_unlink=True)
    build()
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / (name + ".glb")),
                              export_format="GLB", export_apply=True,
                              export_animations=False)


bpy.ops.wm.read_factory_settings(use_empty=True)
metal = finish("Blue-black enamel", (0.055, 0.115, 0.145), 0.55)
trim = finish("Cold machined aluminium", (0.30, 0.48, 0.54), 0.68)
yellow = finish("Amber equipment markers", (0.94, 0.46, 0.08), 0.22, glow=0.22)
teal = finish("Cyan status light", (0.035, 0.76, 0.95), 0.4, glow=1.0)
concrete = finish("Mineral aggregate", (0.37, 0.42, 0.38))
mirror = finish("Polished reflector", (0.52, 0.81, 0.89), 0.94, roughness=0.13)
carbon = finish("Graphite", (0.105, 0.095, 0.13), 0.2)
copper = finish("Copper windings", (0.72, 0.25, 0.105), 0.74)


def feet():
    plate("Equipment shoe", metal, (0, -0.46, 0), (0.92, 0.09, 0.94))
    for z in (-0.37, 0.37):
        plate("Anodized rail", trim, (0, -0.405, z), (0.84, 0.045, 0.055))


def panel_edges():
    for z in (-0.465, 0.465):
        plate("Edge brace", metal, (0, 0, z), (0.91, 0.93, 0.065))
        plate("Amber edge inlay", yellow, (-0.457, 0.26, z), (0.028, 0.24, 0.026))


def wall():
    plate("Ribbed barrier core", metal, (0, 0, 0), (0.87, 0.99, 0.99), 0.035)
    for edge in (-0.41, 0.41):
        plate("Longitudinal rib", trim, (0, edge, 0), (1.0, 0.105, 0.96))
    for z in (-0.34, 0.0, 0.34):
        plate("Retainer", metal, (0.455, 0, z), (0.09, 0.79, 0.07))


def shield():
    plate("Concrete panel", concrete, (0, 0, 0), (0.99, 0.95, 0.97), 0.035)
    panel_edges()
    for height in (-0.36, 0.36):
        plate("Reinforcing band", trim, (0, height, 0), (1.0, 0.055, 0.96))


def reflector():
    plate("Reflector back", metal, (0, 0, 0), (0.82, 0.99, 0.98))
    for x in (-0.46, 0.46):
        plate("Optical surface", mirror, (x, 0.025, 0), (0.08, 0.85, 0.84))
    for height in (-0.44, 0.44):
        plate("Reflector rail", trim, (0, height, 0), (0.96, 0.069, 0.96))
    panel_edges()


def magnet():
    feet()
    for z in (-0.39, 0.39):
        plate("Pole support", metal, (0, -0.09, z), (0.63, 0.71, 0.19), 0.06)
        plate("Pole shoe", trim, (0, 0.2, z), (0.72, 0.28, 0.2), 0.05)
        for y in (-0.29, -0.22, -0.15, -0.08, -0.01):
            plate("Coil winding", copper, (0, y, z), (0.72, 0.038, 0.23))
        plate("Pole marker", yellow, (0, 0.35, z), (0.34, 0.032, 0.1))


def gas():
    for x in (-0.46, 0.46):
        for z in (-0.46, 0.46):
            plate("Chamber stanchion", trim, (x, 0, z), (0.055, 0.98, 0.055))
            plate("Chamber foot", metal, (x, -0.455, z), (0.14, 0.09, 0.14))
        for y in (-0.45, 0.45):
            plate("Cyan chamber edge", teal, (x, y, 0), (0.045, 0.045, 0.92))
    for z in (-0.46, 0.46):
        for y in (-0.45, 0.45):
            plate("Chamber rail", metal, (0, y, z), (0.96, 0.055, 0.058))


def graphite():
    feet()
    turned("Graphite rod", carbon, [(-0.41, 0.29), (-0.34, 0.36), (0.32, 0.36), (0.40, 0.28)], sides=12)
    for y in (-0.32, 0.34):
        turned("Rod clamp", trim, [(y-0.032, 0.40), (y+0.032, 0.40)], sides=12)
    turned("Activation indicator", yellow, [(0.402, 0.27), (0.446, 0.22)], sides=12)


def dosimeter():
    turned("Probe mount", metal, [(-1.04, 0.46), (-0.93, 0.46), (-0.81, 0.28), (-0.46, 0.20)], sides=16)
    turned("Probe collar", trim, [(-0.53, 0.26), (-0.41, 0.31), (-0.37, 0.31)], sides=16)
    profile = [(-0.499, 0.008)]
    for index in range(1, 20):
        angle = -math.pi / 2 + math.pi * index / 20
        profile.append((0.5 * math.sin(angle), 0.5 * math.cos(angle)))
    profile.append((0.499, 0.008))
    globe = turned("DoseLens", teal, profile, sides=32)
    for polygon in globe.data.polygons:
        polygon.use_smooth = True


def emitter():
    feet()
    plate("Generator chassis", metal, (-0.135, -0.26, 0), (0.66, 0.33, 0.67), 0.09)
    turned("Emitter housing", trim, [(-0.49, 0.23), (-0.38, 0.36), (0.16, 0.36),
            (0.33, 0.275), (0.46, 0.275)], axis="x", sides=16)
    for x in (-0.28, -0.15, -0.02, 0.11):
        turned("Cooling ring", metal, [(x, 0.37), (x+0.044, 0.37)], axis="x", sides=16)
    turned("Emitter face", metal, [(0.456, 0.264), (0.494, 0.26)], axis="x", sides=16)
    turned("Emitter aperture", teal, [(0.495, 0.147), (0.505, 0.13)], axis="x", sides=24)


def lid():
    for x in (-0.46, 0.46):
        plate("Lid frame crossbar", trim, (x, 0, 0), (0.075, 0.85, 0.99))
    for z in (-0.46, 0.0, 0.46):
        plate("Lid frame rail", trim, (0, 0, z), (0.98, 0.75, 0.063))


for name, build in [
    ("emitter", emitter), ("wall", wall), ("shield", shield), ("mirror", reflector),
    ("magnet", magnet), ("gas", gas), ("graphite", graphite),
    ("dosimeter", dosimeter), ("lid", lid),
]:
    export(name, build)
