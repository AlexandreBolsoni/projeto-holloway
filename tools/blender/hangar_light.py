"""Bakes the workshop lighting from our own hangar model: one HDRI per era plus the sky seen through the door.

    blender -b --factory-startup --python tools/blender/hangar_light.py

Writes assets/hangar/hangar_era{1,2,3}.hdr (512x256, light and reflections) and sky_era{1,2,3}.jpg (1024x256).
Nothing is downloaded: the sky is Blender's physical sky with procedural clouds.
"""
import math
import os
import bpy

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
OUT = os.path.join(ROOT, "assets", "hangar")
# sun height and azimuth in degrees, cloud cover, exposure and tint of the sky, colour of the ceiling lamps
ERAS = {
    1: dict(sun=9.0, turn=-28.0, clouds=.50, expo=.085, tint=(1.0, .86, .68), lamp=(1.0, .80, .52)),
    2: dict(sun=34.0, turn=35.0, clouds=.42, expo=.050, tint=(1.0, .98, .94), lamp=(1.0, .94, .84)),
    3: dict(sun=3.5, turn=22.0, clouds=.46, expo=.085, tint=(.86, .92, 1.0), lamp=(.72, .90, 1.0)),
}


def node(tree, kind, **values):
    n = tree.nodes.new(kind)
    for key, value in values.items():
        n.inputs[key].default_value = value
    return n


def paint_material():
    """Vertex paint is stored in display space; UV.x is the surface kind (see lowpoly_kit.py)."""
    mat = bpy.data.materials.new("paint")
    mat.use_nodes = True
    t = mat.node_tree
    t.nodes.clear()
    col = t.nodes.new("ShaderNodeVertexColor")
    lin = node(t, "ShaderNodeGamma", Gamma=2.2)
    uv = t.nodes.new("ShaderNodeUVMap")
    sep = t.nodes.new("ShaderNodeSeparateXYZ")
    above = t.nodes.new("ShaderNodeMath")
    above.operation = "COMPARE"
    above.inputs[1].default_value = .625
    above.inputs[2].default_value = .12
    diff = node(t, "ShaderNodeBsdfDiffuse")
    lamp = node(t, "ShaderNodeEmission", Strength=16.0)
    lamp.name = "lamp"
    mix = t.nodes.new("ShaderNodeMixShader")
    out = t.nodes.new("ShaderNodeOutputMaterial")
    t.links.new(col.outputs["Color"], lin.inputs["Color"])
    t.links.new(lin.outputs[0], diff.inputs["Color"])
    t.links.new(uv.outputs[0], sep.inputs[0])
    t.links.new(sep.outputs[0], above.inputs[0])
    t.links.new(above.outputs[0], mix.inputs[0])
    t.links.new(diff.outputs[0], mix.inputs[1])
    t.links.new(lamp.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], out.inputs[0])
    return mat


def sky_world(era):
    w = bpy.data.worlds.new("sky%d" % era)
    w.use_nodes = True
    t = w.node_tree
    t.nodes.clear()
    c = ERAS[era]
    sky = t.nodes.new("ShaderNodeTexSky")
    kinds = [i.identifier for i in sky.bl_rna.properties["sky_type"].enum_items]
    sky.sky_type = next(k for k in ("MULTIPLE_SCATTERING", "NISHITA", "SINGLE_SCATTERING") if k in kinds)
    sky.sun_disc = False
    sky.sun_elevation = math.radians(c["sun"])
    sky.sun_rotation = math.radians(c["turn"])
    pos = t.nodes.new("ShaderNodeTexCoord")
    # Flat cloud layer: directions projected on a plane overhead
    sep = t.nodes.new("ShaderNodeSeparateXYZ")
    comb = t.nodes.new("ShaderNodeCombineXYZ")
    lift = t.nodes.new("ShaderNodeMath")
    lift.operation = "ADD"
    lift.inputs[1].default_value = .10
    t.links.new(pos.outputs["Generated"], sep.inputs[0])
    t.links.new(sep.outputs[2], lift.inputs[0])
    for axis in (0, 1):
        d = t.nodes.new("ShaderNodeMath")
        d.operation = "DIVIDE"
        t.links.new(sep.outputs[axis], d.inputs[0])
        t.links.new(lift.outputs[0], d.inputs[1])
        t.links.new(d.outputs[0], comb.inputs[axis])
    noise = node(t, "ShaderNodeTexNoise", Scale=1.15, Detail=9.0, Roughness=.56)
    t.links.new(comb.outputs[0], noise.inputs["Vector"])
    ramp = t.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 1.0 - c["clouds"] - .10
    ramp.color_ramp.elements[1].position = 1.0 - c["clouds"] + .16
    t.links.new(noise.outputs[0], ramp.inputs[0])
    # Clouds fade into the haze at the horizon
    haze = t.nodes.new("ShaderNodeMapRange")
    haze.inputs["From Min"].default_value = .0
    haze.inputs["From Max"].default_value = .22
    t.links.new(sep.outputs[2], haze.inputs[0])
    amount = t.nodes.new("ShaderNodeMath")
    amount.operation = "MULTIPLY"
    t.links.new(ramp.outputs[0], amount.inputs[0])
    t.links.new(haze.outputs[0], amount.inputs[1])
    tone = t.nodes.new("ShaderNodeMix")
    tone.data_type = "RGBA"
    tone.blend_type = "MULTIPLY"
    tone.inputs[0].default_value = 1.0
    tone.inputs[7].default_value = tuple(v * c["expo"] for v in c["tint"]) + (1,)
    t.links.new(sky.outputs[0], tone.inputs[6])
    cloud = t.nodes.new("ShaderNodeMix")
    cloud.data_type = "RGBA"
    white = {1: .92, 2: 1.0, 3: .40}[era]
    cloud.inputs[7].default_value = tuple(v * white for v in c["tint"]) + (1,)
    t.links.new(amount.outputs[0], cloud.inputs[0])
    t.links.new(tone.outputs[2], cloud.inputs[6])
    bg = node(t, "ShaderNodeBackground", Strength=1.0)
    bg.name = "strength"
    out = t.nodes.new("ShaderNodeOutputWorld")
    t.links.new(cloud.outputs[2], bg.inputs[0])
    t.links.new(bg.outputs[0], out.inputs[0])
    return w


def main():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", "hangar_bay.glb"))
    bay = [o for o in bpy.data.objects if o.type == "MESH"]
    mat = paint_material()
    for o in bay:
        o.data.materials.clear()
        o.data.materials.append(mat)
        # The flat sky panel is replaced by the real sky
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if (o.matrix_world @ f.calc_center_median()).y > 13.0], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for era, c in ERAS.items():
        sc.world = sky_world(era)
        mat.node_tree.nodes["lamp"].inputs["Color"].default_value = (*c["lamp"], 1)
        for o in bay:
            o.hide_render = False
        # Panorama from the middle of the bay. Its centre looks to Godot's +Z (Blender's -Y).
        cam.data.type = "PANO"
        cam.data.panorama_type = "EQUIRECTANGULAR"
        cam.location = (0, 0, .75)
        cam.rotation_euler = (math.pi / 2, 0, math.pi)
        sc.render.resolution_x, sc.render.resolution_y = 512, 256
        sc.cycles.samples = 64
        sc.world.node_tree.nodes["strength"].inputs["Strength"].default_value = 3.0
        sc.render.image_settings.file_format = "HDR"
        sc.render.filepath = os.path.join(OUT, "hangar_era%d.hdr" % era)
        bpy.ops.render.render(write_still=True)
        # Sky strip behind the runway
        for o in bay:
            o.hide_render = True
        cam.data.type = "PERSP"
        cam.data.angle = math.radians(88)
        cam.data.shift_y = .115
        cam.rotation_euler = (math.pi / 2, 0, 0)
        sc.render.resolution_x, sc.render.resolution_y = 1024, 256
        sc.cycles.samples = 8
        sc.world.node_tree.nodes["strength"].inputs["Strength"].default_value = 1.0
        sc.render.image_settings.file_format = "JPEG"
        sc.render.image_settings.quality = 92
        sc.render.filepath = os.path.join(OUT, "sky_era%d.jpg" % era)
        bpy.ops.render.render(write_still=True)
        cam.data.shift_y = 0
    print("HANGAR_LIGHT_OK")


main()
