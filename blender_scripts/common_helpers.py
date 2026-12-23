"""
Gemeinsame Blender-5.3-Hilfsfunktionen für 'Mendels Kreaturen'.
- Saubere Szene ohne veraltete API-Properties (kein use_auto_smooth, kein unnötiges mat.use_nodes)
- Matte Plüsch- und Diorama-Materialien (sRGB -> Linear, Roughness 0.85-0.95)
- Einheitliches 'fur_material' für Godot-ShaderMaterial-Override (Einfarbig / Intermediär / Kodominant)
- bmesh-Geometrie-Helfer, saubere Empty-Sockets, Scale=(1,1,1)-Prüfung & glTF/GLB-Export (Y-up)
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

MODELS_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "godot_project", "assets", "models")
)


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


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.90,
    metallic: float = 0.0,
    specular: float = 0.18,
    alpha: float = 1.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    """Erstellt oder wiederverwendet ein Blender-5.3-kompatibles Principled-BSDF-Material."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    # In Blender 5.3 ist mat.node_tree bereits aktiv; use_nodes nicht unnötig setzen (DeprecationWarning ab 5.x)
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission_hex and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_fur_material() -> bpy.types.Material:
    """Gemeinsames Fell-Material für Körper, Ohren und Schwanz (Godot Shader-Target)."""
    return make_material(
        "fur_material",
        "#DCE8F5",
        roughness=0.92,
        metallic=0.0,
        specular=0.14,
    )


def set_shading(obj: bpy.types.Object, smooth: bool = True) -> None:
    if obj.type != "MESH" or obj.data is None:
        return
    mesh = obj.data
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    mesh.update()


def create_empty(
    name: str,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Erstellt ein Empty-Objekt (wird in glTF sauber als Node3D-Socket exportiert)."""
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
) -> bpy.types.Object:
    """Erstellt ein Mesh-Objekt aus bmesh mit Scale=(1,1,1) und sauberem Pivot bei location."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    obj.location = Vector(location)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)

    for mat in materials:
        obj.data.materials.append(mat)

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
    """Exportiert Objekte als .glb (Y-up, Scale applied) und gibt Diagnosewerte aus."""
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
        # Sicherstellen, dass Scale=(1,1,1) ist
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
            # Blender (X, Y, Z) -> Godot Y-up (X, Z, -Y)
            print(
                f"      -> {obj.name:16s} Blender=({w.x:+.3f}, {w.y:+.3f}, {w.z:+.3f}) "
                f"| Godot=({w.x:+.3f}, {w.z:+.3f}, {-w.y:+.3f})"
            )
    return out_path
