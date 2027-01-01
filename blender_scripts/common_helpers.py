"""
Gemeinsame Blender-5.3-Hilfsfunktionen für 'Mendels Kreaturen' (Animal-Crossing-Chibi-Stil).
- Weiche Subdivision-Surface- & Shade-Smooth-Helfer für einheitlichen Detailgrad
- Prozedurale samtige Noise-Bump-Map (als eingebettete Textur im GLB, kein Plastikglanz)
- Einheitliche Roughness (0.85) für alle modularen Fell- & Körperteile
- Saubere Empty-Sockets, Scale=(1,1,1)-Prüfung & glTF/GLB-Export (Y-up)
"""

import math
import os
import random
import struct
import zlib
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

MODELS_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "godot_project", "assets", "models")
)
TEX_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "_generated_tex"))


def clear_scene() -> None:
    """Leert die Blender-Szene vollständig auf Factory-Empty-Zustand."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if bpy.context.scene.collection is None:
        col = bpy.data.collections.new("Collection")
        bpy.context.scene.collection.children.link(col)


def srgb_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_color: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = hex_color.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, alpha)


def _write_png_rgb(path: str, width: int, height: int, rgb_bytes: bytes) -> None:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        c = ctype + data
        return struct.pack("!I", len(data)) + c + struct.pack("!I", zlib.crc32(c) & 0xFFFFFFFF)

    raw = bytearray()
    stride = width * 3
    for y in range(height):
        raw.append(0)
        raw.extend(rgb_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def ensure_velvet_normal_png(size: int = 128) -> str:
    """Erzeugt eine feine, nahtlose samtige Noise-Normal-Map für Plüsch-Oberflächen."""
    path = os.path.join(TEX_DIR, "plush_velvet_normal.png")
    if os.path.isfile(path):
        return path

    rng = random.Random(2027)
    # Feine Höhentextur mit 2x2-Glättung (nahtlos)
    h = [[rng.random() for _ in range(size)] for _ in range(size)]
    smooth = [[0.0 for _ in range(size)] for _ in range(size)]
    for y in range(size):
        for x in range(size):
            acc = 0.0
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    acc += h[(y + dy) % size][(x + dx) % size]
            smooth[y][x] = acc / 9.0

    # Normalen aus Höhenfeld berechnen (sehr fein & samtig, kein grobes Rauschen)
    strength = 1.6
    out = bytearray(size * size * 3)
    idx = 0
    for y in range(size):
        for x in range(size):
            dx = (smooth[y][(x + 1) % size] - smooth[y][(x - 1) % size]) * strength
            dy = (smooth[(y + 1) % size][x] - smooth[(y - 1) % size][x]) * strength
            nx, ny, nz = -dx, -dy, 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            out[idx] = int((nx * inv * 0.5 + 0.5) * 255.0)
            out[idx + 1] = int((ny * inv * 0.5 + 0.5) * 255.0)
            out[idx + 2] = int((nz * inv * 0.5 + 0.5) * 255.0)
            idx += 3
    _write_png_rgb(path, size, size, bytes(out))
    return path


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.85,
    metallic: float = 0.0,
    specular: float = 0.12,
    alpha: float = 1.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
    velvet_bump: bool = False,
) -> bpy.types.Material:
    """Blender-5.3-kompatibles Principled-BSDF-Material ohne Plastikglanz."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Sheen Weight" in bsdf.inputs and velvet_bump:
        bsdf.inputs["Sheen Weight"].default_value = 0.35
    if "Sheen Roughness" in bsdf.inputs and velvet_bump:
        bsdf.inputs["Sheen Roughness"].default_value = 0.80
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission_hex and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    if velvet_bump:
        # Prozedurale Noise-Bump-Verbindung für Blender + eingebettete Normal-Map für glTF/Godot
        nrm_path = ensure_velvet_normal_png(128)
        tex_img = nt.nodes.new("ShaderNodeTexImage")
        img = bpy.data.images.load(nrm_path, check_existing=True)
        img.colorspace_settings.name = "Non-Color"
        tex_img.image = img
        nrm_node = nt.nodes.new("ShaderNodeNormalMap")
        nrm_node.inputs["Strength"].default_value = 0.38
        nt.links.new(tex_img.outputs["Color"], nrm_node.inputs["Color"])
        nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_fur_material() -> bpy.types.Material:
    """Einheitliches samtiges Fell-Material (Roughness 0.85 + Noise-Normal) für alle modularen Teile."""
    return make_material(
        "fur_material",
        "#DCE8F5",
        roughness=0.85,
        metallic=0.0,
        specular=0.10,
        velvet_bump=True,
    )


def apply_subsurf_and_smooth(obj: bpy.types.Object, levels: int = 1) -> None:
    """Weiche Subdivision Surface + Shade Smooth für den Animal-Crossing-Look."""
    if obj.type != "MESH" or obj.data is None:
        return
    if levels > 0:
        mod = obj.modifiers.new(name="Subsurf", type="SUBSURF")
        mod.levels = levels
        mod.render_levels = levels
        # Modifier sofort auf Mesh anwenden für sauberen Export & einheitlichen Detailgrad
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    mesh = obj.data
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def set_shading(obj: bpy.types.Object, smooth: bool = True) -> None:
    if obj.type != "MESH" or obj.data is None:
        return
    mesh = obj.data
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    mesh.update()


def ensure_box_uvs(mesh: bpy.types.Mesh) -> None:
    """Erzeugt einfache konsistente UV-Koordinaten, damit die samtige Normal-Map sauber liegt."""
    if len(mesh.uv_layers) == 0:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    verts = mesh.vertices
    scale = 2.6
    for poly in mesh.polygons:
        nx, ny, nz = abs(poly.normal.x), abs(poly.normal.y), abs(poly.normal.z)
        for li in poly.loop_indices:
            v = verts[mesh.loops[li].vertex_index].co
            if nz >= nx and nz >= ny:
                uv_layer[li].uv = (v.x * scale, v.y * scale)
            elif nx >= ny:
                uv_layer[li].uv = (v.y * scale, v.z * scale)
            else:
                uv_layer[li].uv = (v.x * scale, v.z * scale)


def create_empty(
    name: str,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    emp = bpy.data.objects.new(name, None)
    emp.empty_display_type = "PLAIN_AXES"
    emp.empty_display_size = 0.12
    bpy.context.scene.collection.objects.link(emp)
    if parent is not None:
        emp.parent = parent
    emp.location = Vector(location)
    emp.rotation_euler = (0.0, 0.0, 0.0)
    emp.scale = (1.0, 1.0, 1.0)
    return emp


def create_mesh_obj(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list[bpy.types.Material],
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
    smooth: bool = True,
    subsurf_levels: int = 0,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    ensure_box_uvs(mesh)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    obj.location = Vector(location)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)

    for mat in materials:
        obj.data.materials.append(mat)

    if subsurf_levels > 0:
        apply_subsurf_and_smooth(obj, levels=subsurf_levels)
        ensure_box_uvs(obj.data)
    else:
        set_shading(obj, smooth=smooth)
    return obj


def _xform(
    center: tuple[float, float, float],
    rot_deg: tuple[float, float, float],
    scale: tuple[float, float, float],
) -> Matrix:
    return (
        Matrix.Translation(Vector(center))
        @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    )


def bm_add_uv_sphere(
    bm: bmesh.types.BMesh,
    radius: float = 0.5,
    u_segments: int = 12,
    v_segments: int = 8,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> list:
    existing = set(bm.faces)
    ret = bmesh.ops.create_uvsphere(
        bm,
        u_segments=u_segments,
        v_segments=v_segments,
        radius=radius,
        matrix=_xform(center, rot_deg, scale),
    )
    for f in bm.faces:
        if f.is_valid and f not in existing:
            f.material_index = mat_idx
    return ret["verts"]


def bm_add_icosphere(
    bm: bmesh.types.BMesh,
    radius: float = 0.5,
    subdivisions: int = 1,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> list:
    existing = set(bm.faces)
    ret = bmesh.ops.create_icosphere(
        bm,
        subdivisions=subdivisions,
        radius=radius,
        matrix=_xform(center, rot_deg, scale),
    )
    for f in bm.faces:
        if f.is_valid and f not in existing:
            f.material_index = mat_idx
    return ret["verts"]


def bm_add_cone(
    bm: bmesh.types.BMesh,
    radius1: float,
    radius2: float,
    depth: float,
    segments: int = 10,
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
    mat_idx: int = 0,
    cap_ends: bool = True,
) -> list:
    existing = set(bm.faces)
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=_xform(center, rot_deg, scale),
    )
    for f in bm.faces:
        if f.is_valid and f not in existing:
            f.material_index = mat_idx
    return ret["verts"]


def bm_add_box(
    bm: bmesh.types.BMesh,
    size: tuple[float, float, float],
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
    bevel: float = 0.0,
) -> list:
    existing = set(bm.faces)
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=_xform(center, rot_deg, size))
    verts = ret["verts"]
    if bevel > 0.0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    for f in bm.faces:
        if f.is_valid and f not in existing:
            f.material_index = mat_idx
    return verts


def get_hierarchy_bounds_z(root_objects: list[bpy.types.Object]) -> tuple[float, float]:
    bpy.context.view_layer.update()
    min_z = float("inf")
    max_z = float("-inf")
    for r in root_objects:
        for obj in [r] + list(r.children_recursive):
            if obj.type != "MESH" or obj.data is None:
                continue
            mw = obj.matrix_world
            for v in obj.data.vertices:
                wz = (mw @ v.co).z
                min_z = min(min_z, wz)
                max_z = max(max_z, wz)
    return min_z, max_z


def count_tris(root_objects: list[bpy.types.Object]) -> int:
    total = 0
    seen = set()
    for r in root_objects:
        for obj in [r] + list(r.children_recursive):
            if obj.name in seen or obj.type != "MESH" or obj.data is None:
                continue
            seen.add(obj.name)
            obj.data.calc_loop_triangles()
            total += len(obj.data.loop_triangles)
    return total


def export_glb(filename: str, root_objects: list[bpy.types.Object] | None = None) -> str:
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_path = os.path.join(MODELS_DIR, filename)

    if root_objects is None:
        root_objects = [o for o in bpy.context.scene.objects if o.parent is None]

    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")

    export_objs = []
    for r in root_objects:
        export_objs.append(r)
        export_objs.extend(r.children_recursive)

    for obj in export_objs:
        assert all(abs(s - 1.0) < 1e-4 for s in obj.scale), (
            f"Objekt {obj.name} hat nicht-unit Scale: {obj.scale}"
        )
        obj.select_set(True)

    if export_objs:
        bpy.context.view_layer.objects.active = export_objs[0]

    tris = count_tris(root_objects)
    min_z, max_z = get_hierarchy_bounds_z(root_objects)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )

    size_kb = os.path.getsize(out_path) / 1024.0
    print(
        f"[glb] {filename:20s} | {tris:4d} Tris | Z=[{min_z:+.3f}, {max_z:+.3f}] | {size_kb:6.1f} KB"
    )
    for obj in export_objs:
        if obj.type == "EMPTY" and (
            obj.name.startswith("socket_")
            or obj.name.startswith("slot_")
            or obj.name.startswith("ear_")
        ):
            w = obj.matrix_world.translation
            print(
                f"      -> {obj.name:16s} Blender=({w.x:+.3f}, {w.y:+.3f}, {w.z:+.3f}) "
                f"| Godot=({w.x:+.3f}, {w.z:+.3f}, {-w.y:+.3f})"
            )
    return out_path
