"""
Animal-Crossing-Chibi-Baukasten für 'Mendels Kreaturen':
- Weiche, organische Proportionen (großer rundlicher Kopf ~1:1.5, stummelartige Pfoten & Ärmchen)
- Einheitliche Subdivision Surface (Level 1) + Shade Smooth über ALLE modularen Teile
- Samtiges Fell-Material (Roughness = 0.85 + feine Noise-Normal-Map, kein Plastikglanz)
- Gesicht (Augen, Nase, Wangen, geschwungenes U-/W-Lächeln) exakt auf der
  gekrümmten Kopfoberfläche (Ellipsoid-Projektion + Surface Normal) versenkt!
"""

import math
import bmesh
from mathutils import Matrix, Vector

from common_helpers import (
    bm_add_cone,
    bm_add_uv_sphere,
    clear_scene,
    create_empty,
    create_mesh_obj,
    export_glb,
    make_fur_material,
    make_material,
)

# Exakte Kopf-Geometrie-Konstanten für die Ellipsoid-Projektion des Gesichts
HEAD_CENTER = Vector((0.0, -0.010, 0.545))
HEAD_RADII = Vector((0.300, 0.270, 0.240))


def _sculpt_head_local(co: Vector) -> Vector:
    """Wendet exakt dieselbe Chibi-Formung auf einen lokalen Kopfpunkt an."""
    x, y, z = co.x, co.y, co.z
    nz = max(-1.0, min(1.0, z / HEAD_RADII.z))
    cheek = 1.0 + 0.12 * max(0.0, -nz) * (1.0 - abs(nz) * 0.5)
    x *= cheek
    if y < -0.10:
        y *= 0.93
    return Vector((x, y, z))


def _head_surface_point(yaw_deg: float, elev_deg: float) -> Vector:
    """Berechnet einen Punkt exakt auf der geformten Kopfoberfläche (Weltkoordinaten).
    yaw_deg = 0 -> geradeaus (-Y), positiv -> rechts (+X).
    elev_deg = 0 -> Kopfmitte (Z), positiv -> nach oben (+Z).
    """
    yaw = math.radians(yaw_deg)
    elev = math.radians(elev_deg)
    ux = math.sin(yaw) * math.cos(elev)
    uy = -math.cos(yaw) * math.cos(elev)
    uz = math.sin(elev)
    raw = Vector((ux * HEAD_RADII.x, uy * HEAD_RADII.y, uz * HEAD_RADII.z))
    # Zweiter kleiner Iterationsschritt für konsistente Winkel auf der gesculpteten Fläche
    sculpted = _sculpt_head_local(raw)
    return HEAD_CENTER + sculpted


def _head_surface_point_and_normal(yaw_deg: float, elev_deg: float) -> tuple[Vector, Vector]:
    """Liefert Oberflächenpunkt und exakte nach außen zeigende Normale."""
    p = _head_surface_point(yaw_deg, elev_deg)
    eps = 0.5
    py_plus = _head_surface_point(yaw_deg + eps, elev_deg)
    py_minus = _head_surface_point(yaw_deg - eps, elev_deg)
    pe_plus = _head_surface_point(yaw_deg, elev_deg + eps)
    pe_minus = _head_surface_point(yaw_deg, elev_deg - eps)
    t_yaw = py_plus - py_minus
    t_elev = pe_plus - pe_minus
    n = t_yaw.cross(t_elev)
    if n.length < 1e-8:
        n = (p - HEAD_CENTER)
    n.normalize()
    # Sicherstellen, dass Normale nach außen zeigt
    if n.dot(p - HEAD_CENTER) < 0.0:
        n = -n
    return p, n


def _add_normal_aligned_ellipsoid(
    bm: bmesh.types.BMesh,
    pos: Vector,
    normal: Vector,
    scale: tuple[float, float, float],
    mat_idx: int,
    u_segments: int = 10,
    v_segments: int = 6,
) -> list:
    """Erstellt ein abgeflachtes Ellipsoid, dessen lokale -Y-Achse exakt entlang `normal` zeigt."""
    existing = set(bm.faces)
    rot_q = Vector((0.0, -1.0, 0.0)).rotation_difference(normal.normalized())
    mat = (
        Matrix.Translation(pos)
        @ rot_q.to_matrix().to_4x4()
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    )
    ret = bmesh.ops.create_uvsphere(
        bm,
        u_segments=u_segments,
        v_segments=v_segments,
        radius=1.0,
        matrix=mat,
    )
    for f in bm.faces:
        if f.is_valid and f not in existing:
            f.material_index = mat_idx
    return ret["verts"]


def _add_curved_smile_tube(
    bm: bmesh.types.BMesh,
    mat_idx: int,
    tube_radius: float = 0.0085,
    sink: float = 0.006,
    samples: int = 15,
    ring_segs: int = 8,
) -> None:
    """Zeichnet ein kleines, freundliches, nach oben geschwungenes U-/W-Lächeln,
    das Punkt für Punkt eng in die runde Kopfoberfläche eingebettet wird."""
    centers: list[Vector] = []
    normals: list[Vector] = []
    # Sanfte niedliche w-/Lächel-Kurve (links nach rechts: -11.5° .. +11.5°)
    for i in range(samples):
        t = -1.0 + 2.0 * float(i) / float(samples - 1)  # -1 .. +1
        yaw = t * 11.5
        # Dezentes nach oben geschwungenes Lächeln (leichtes freundliches w-Grinsen)
        u_curve = (t * t) * 4.8
        w_dip = -1.2 * math.cos(t * math.pi * 2.0) if abs(t) < 0.72 else 0.0
        elev = -16.5 + u_curve + (w_dip * 0.35)
        p, n = _head_surface_point_and_normal(yaw, elev)
        # Bündig in den Kopf versenken (keine Lücke im Profil!)
        centers.append(p - n * sink)
        normals.append(n)

    rings: list[list[bmesh.types.BMVert]] = []
    for i in range(samples):
        if i == 0:
            tangent = (centers[1] - centers[0]).normalized()
        elif i == samples - 1:
            tangent = (centers[-1] - centers[-2]).normalized()
        else:
            tangent = (centers[i + 1] - centers[i - 1]).normalized()
        n = normals[i]
        binorm = tangent.cross(n).normalized()
        n_ortho = binorm.cross(tangent).normalized()

        # Enden leicht spitz/rund zulaufen lassen
        t_end = abs(-1.0 + 2.0 * float(i) / float(samples - 1))
        r_loc = tube_radius * (0.65 + 0.35 * math.sqrt(max(0.0, 1.0 - t_end * t_end * 0.85)))

        ring = []
        for s in range(ring_segs):
            ang = 2.0 * math.pi * float(s) / float(ring_segs)
            # Entlang der Normalen leicht flacher (0.68), damit es sich eng anschmiegt
            offset = binorm * (math.cos(ang) * r_loc) + n_ortho * (math.sin(ang) * r_loc * 0.68)
            ring.append(bm.verts.new(centers[i] + offset))
        rings.append(ring)

    for i in range(samples - 1):
        for s in range(ring_segs):
            s_next = (s + 1) % ring_segs
            f = bm.faces.new((rings[i][s], rings[i + 1][s], rings[i + 1][s_next], rings[i][s_next]))
            f.material_index = mat_idx

    # Endkappen schließen
    f_start = bm.faces.new(rings[0][::-1])
    f_start.material_index = mat_idx
    f_end = bm.faces.new(rings[-1])
    f_end.material_index = mat_idx


def _sculpt_chibi_body(body_verts: list) -> None:
    for v in body_verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        nz = max(-1.0, min(1.0, z / 0.195))
        belly = 1.0 + 0.15 * (1.0 - nz) * 0.45
        v.co = Vector((x * belly, y * belly, z))


def build_creature_body() -> str:
    clear_scene()

    mat_fur = make_fur_material()
    mat_eye_white = make_material("eye_sclera", "#F4EFE6", roughness=0.45, specular=0.18)
    mat_iris = make_material("eye_iris", "#4A3228", roughness=0.28, specular=0.26)
    mat_pupil = make_material("eye_pupil", "#141017", roughness=0.20, specular=0.38)
    mat_shine = make_material(
        "eye_shine", "#FFFFFF", roughness=0.18, specular=0.18, emission_hex="#FFFFFF", emission_strength=0.14
    )
    mat_nose = make_material("nose_plush", "#D97570", roughness=0.80, specular=0.12)
    mat_cheek = make_material("cheek_blush", "#EDA09A", roughness=0.88, specular=0.05)
    mat_smile = make_material("smile_thread", "#332530", roughness=0.85, specular=0.06)
    mat_paw_pad = make_material("paw_pad", "#F2DACB", roughness=0.88, specular=0.06)

    materials = [
        mat_fur,        # 0
        mat_eye_white,  # 1
        mat_iris,       # 2
        mat_pupil,      # 3
        mat_shine,      # 4
        mat_nose,       # 5
        mat_cheek,      # 6
        mat_smile,      # 7
        mat_paw_pad,    # 8
    ]

    root = create_empty("CreatureBody", (0.0, 0.0, 0.0))

    # 1. Kompakter Bauch + großer runder Chibi-Kopf (Subsurf Level 1)
    bm_fur = bmesh.new()
    body_verts = bm_add_uv_sphere(
        bm_fur,
        radius=1.0,
        u_segments=10,
        v_segments=6,
        scale=(0.245, 0.225, 0.195),
        center=(0.0, 0.0, 0.0),
        mat_idx=0,
    )
    _sculpt_chibi_body(body_verts)
    for v in body_verts:
        v.co += Vector((0.0, 0.015, 0.265))

    head_verts = bm_add_uv_sphere(
        bm_fur,
        radius=1.0,
        u_segments=14,
        v_segments=9,
        scale=(HEAD_RADII.x, HEAD_RADII.y, HEAD_RADII.z),
        center=(0.0, 0.0, 0.0),
        mat_idx=0,
    )
    for v in head_verts:
        v.co = _sculpt_head_local(v.co) + HEAD_CENTER

    # Stummel-Füßchen (Standfläche auf Z = 0.0)
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm_fur,
            radius=1.0,
            u_segments=8,
            v_segments=5,
            scale=(0.092, 0.118, 0.068),
            center=(sx * 0.125, -0.025, 0.068),
            mat_idx=0,
        )

    create_mesh_obj("body_mesh", bm_fur, [mat_fur], parent=root, smooth=True, subsurf_levels=1)

    # 1b. LeftArm & RightArm als eigene Child-Nodes mit Pivot exakt im Schultergelenk!
    for arm_name, sx in (("LeftArm", -1.0), ("RightArm", 1.0)):
        bm_arm = bmesh.new()
        bm_add_uv_sphere(
            bm_arm,
            radius=1.0,
            u_segments=8,
            v_segments=5,
            scale=(0.068, 0.074, 0.102),
            center=(sx * 0.048, -0.018, -0.048),
            rot_deg=(16.0, sx * -32.0, sx * 10.0),
            mat_idx=0,
        )
        create_mesh_obj(
            arm_name,
            bm_arm,
            [mat_fur],
            location=(sx * 0.212, -0.032, 0.345),
            parent=root,
            smooth=True,
            subsurf_levels=1,
        )

    # 2. LeftEye & RightEye als eigene Child-Nodes (Pivot exakt im Augenmittelpunkt zum Blinzeln!)
    for eye_name, sx in (("LeftEye", -1.0), ("RightEye", 1.0)):
        bm_eye = bmesh.new()
        eye_p, eye_n = _head_surface_point_and_normal(sx * 24.5, 4.0)
        # Alle Augenschichten lokal um (0,0,0) = eye_p aufbauen!
        _add_normal_aligned_ellipsoid(
            bm_eye, -eye_n * 0.010, eye_n, (0.053, 0.015, 0.058), mat_idx=1, u_segments=12, v_segments=6
        )
        _add_normal_aligned_ellipsoid(
            bm_eye, -eye_n * 0.006, eye_n, (0.048, 0.014, 0.053), mat_idx=2, u_segments=12, v_segments=6
        )
        _add_normal_aligned_ellipsoid(
            bm_eye, -eye_n * 0.003, eye_n, (0.039, 0.012, 0.043), mat_idx=3, u_segments=12, v_segments=6
        )
        shine_p, shine_n = _head_surface_point_and_normal(sx * 24.5 - 3.6, 8.2)
        _add_normal_aligned_ellipsoid(
            bm_eye, (shine_p - eye_p) + shine_n * 0.003, shine_n, (0.014, 0.006, 0.015), mat_idx=4, u_segments=8, v_segments=4
        )
        create_mesh_obj(
            eye_name,
            bm_eye,
            materials,
            location=(eye_p.x, eye_p.y, eye_p.z),
            parent=root,
            smooth=True,
            subsurf_levels=0,
        )

    # 3. Übrige Gesichtsteile & Pfotenkissen (Wangen, Nase, geschwungenes Lächeln)
    bm_face = bmesh.new()

    for sx in (-1.0, 1.0):
        # Weiches Pfotenkissen vorne an den Füßen
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.048, 0.040, 0.026),
            center=(sx * 0.125, -0.104, 0.052),
            mat_idx=8,
        )

        # Wangen: sehr flach & eng an der Kopffläche nach außen gedreht!
        cheek_p, cheek_n = _head_surface_point_and_normal(sx * 39.5, -13.5)
        _add_normal_aligned_ellipsoid(
            bm_face, cheek_p - cheek_n * 0.008, cheek_n, (0.046, 0.009, 0.027), mat_idx=6, u_segments=10, v_segments=5
        )

    # Niedliche runde Stupsnase: bündig in der Gesichtsmitte versenkt
    nose_p, nose_n = _head_surface_point_and_normal(0.0, -7.5)
    _add_normal_aligned_ellipsoid(
        bm_face, nose_p - nose_n * 0.012, nose_n, (0.033, 0.022, 0.024), mat_idx=5, u_segments=10, v_segments=6
    )

    # Kleines, freundliches, nach oben geschwungenes Lächeln (eng im Gesicht eingebettet)
    _add_curved_smile_tube(bm_face, mat_idx=7, tube_radius=0.0085, sink=0.004, samples=15, ring_segs=8)

    create_mesh_obj("face_details", bm_face, materials, parent=root, smooth=True, subsurf_levels=0)

    # 3. Saubere Empty-Sockets passend zur Kopfhöhe
    create_empty("socket_ears", (0.0, -0.015, 0.725), parent=root)
    create_empty("socket_tail", (0.0, 0.220, 0.255), parent=root)
    create_empty("socket_head_top", (0.0, -0.015, 0.875), parent=root)

    return export_glb("creature_body.glb", [root])


def build_ears_pointy() -> str:
    """Spitze, weich abgerundete Ohren (Subsurf Level 1, identische fur_material)."""
    clear_scene()
    mat_fur = make_fur_material()
    mat_inner = make_material("ear_inner_plush", "#F2CFC6", roughness=0.88, specular=0.06)

    root = create_empty("EarsPointy", (0.0, 0.0, 0.0))

    for side_name, sx in (("ear_left", -1.0), ("ear_right", 1.0)):
        bm = bmesh.new()
        bm_add_cone(
            bm,
            radius1=0.098,
            radius2=0.028,
            depth=0.275,
            segments=10,
            center=(sx * 0.045, 0.0, 0.125),
            rot_deg=(4.0, sx * 20.0, sx * -8.0),
            scale=(0.95, 0.60, 1.0),
            mat_idx=0,
        )
        bm_add_uv_sphere(
            bm,
            radius=0.028,
            u_segments=8,
            v_segments=5,
            center=(sx * 0.092, -0.008, 0.258),
            mat_idx=0,
        )
        bm_add_cone(
            bm,
            radius1=0.056,
            radius2=0.014,
            depth=0.175,
            segments=8,
            center=(sx * 0.045, -0.036, 0.112),
            rot_deg=(5.0, sx * 20.0, sx * -8.0),
            scale=(0.82, 0.34, 1.0),
            mat_idx=1,
        )
        create_mesh_obj(
            side_name,
            bm,
            [mat_fur, mat_inner],
            location=(sx * 0.155, 0.0, -0.030),
            parent=root,
            smooth=True,
            subsurf_levels=1,
        )

    return export_glb("ears_pointy.glb", [root])


def build_ears_round() -> str:
    """Runde, knuffige Bären-/Knopf-Ohren (Subsurf Level 1, identische fur_material)."""
    clear_scene()
    mat_fur = make_fur_material()
    mat_inner = make_material("ear_inner_plush", "#F2CFC6", roughness=0.88, specular=0.06)

    root = create_empty("EarsRound", (0.0, 0.0, 0.0))

    for side_name, sx in (("ear_left", -1.0), ("ear_right", 1.0)):
        bm = bmesh.new()
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=10,
            v_segments=6,
            scale=(0.115, 0.062, 0.110),
            center=(sx * 0.025, 0.0, 0.072),
            rot_deg=(0.0, sx * 16.0, sx * -10.0),
            mat_idx=0,
        )
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=8,
            v_segments=5,
            scale=(0.068, 0.034, 0.065),
            center=(sx * 0.028, -0.042, 0.072),
            rot_deg=(0.0, sx * 16.0, sx * -10.0),
            mat_idx=1,
        )
        create_mesh_obj(
            side_name,
            bm,
            [mat_fur, mat_inner],
            location=(sx * 0.175, 0.0, -0.038),
            parent=root,
            smooth=True,
            subsurf_levels=1,
        )

    return export_glb("ears_round.glb", [root])


def build_tail_bushy() -> str:
    """Buschiger, weicher Plüsch-Schwanz (Subsurf Level 1, identische fur_material)."""
    clear_scene()
    mat_fur = make_fur_material()
    root = create_empty("TailBushy", (0.0, 0.0, 0.0))

    bm = bmesh.new()
    bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=8,
        v_segments=5,
        scale=(0.078, 0.095, 0.078),
        center=(0.0, 0.055, 0.015),
        rot_deg=(-18.0, 0.0, 0.0),
        mat_idx=0,
    )
    bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=9,
        v_segments=6,
        scale=(0.140, 0.152, 0.148),
        center=(0.0, 0.172, 0.105),
        rot_deg=(-34.0, 0.0, 0.0),
        mat_idx=0,
    )
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=7,
            v_segments=4,
            scale=(0.090, 0.102, 0.095),
            center=(sx * 0.088, 0.222, 0.162),
            rot_deg=(-38.0, sx * -18.0, 0.0),
            mat_idx=0,
        )
    bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=7,
        v_segments=4,
        scale=(0.085, 0.092, 0.098),
        center=(0.0, 0.242, 0.232),
        rot_deg=(-25.0, 0.0, 0.0),
        mat_idx=0,
    )

    create_mesh_obj("tail_mesh", bm, [mat_fur], parent=root, smooth=True, subsurf_levels=1)
    return export_glb("tail_bushy.glb", [root])


def build_tail_smooth() -> str:
    """Glatter, weich gerundeter Schwanz (Subsurf Level 1, identische fur_material)."""
    clear_scene()
    mat_fur = make_fur_material()
    root = create_empty("TailSmooth", (0.0, 0.0, 0.0))

    bm = bmesh.new()
    bm_add_cone(
        bm,
        radius1=0.062,
        radius2=0.028,
        depth=0.255,
        segments=10,
        center=(0.0, 0.115, 0.020),
        rot_deg=(-82.0, 0.0, 0.0),
        mat_idx=0,
    )
    bm_add_uv_sphere(
        bm,
        radius=0.030,
        u_segments=8,
        v_segments=5,
        center=(0.0, 0.238, 0.038),
        mat_idx=0,
    )

    create_mesh_obj("tail_mesh", bm, [mat_fur], parent=root, smooth=True, subsurf_levels=1)
    return export_glb("tail_smooth.glb", [root])


def build_all_creatures() -> None:
    build_creature_body()
    build_ears_pointy()
    build_ears_round()
    build_tail_bushy()
    build_tail_smooth()


if __name__ == "__main__":
    build_all_creatures()
