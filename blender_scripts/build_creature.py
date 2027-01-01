"""
Animal-Crossing-Chibi-Baukasten für 'Mendels Kreaturen':
- Weiche, organische Proportionen (großer rundlicher Kopf ~1:1.5, stummelartige Pfoten & Ärmchen)
- Einheitliche Subdivision Surface (Level 1) + Shade Smooth über ALLE modularen Teile
- Samtiges Fell-Material (Roughness = 0.85 + feine Noise-Normal-Map, kein Plastikglanz)
- 3-teilige freundliche Knopfaugen: farbige Iris + dunkle Pupille + kleines weißes Glanzlicht
"""

import bmesh
from mathutils import Vector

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


def _sculpt_chibi_head_and_body(head_verts: list, body_verts: list) -> None:
    """Formt sanfte, niedliche Animal-Crossing-Proportionen ohne Kanten."""
    for v in head_verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        # Weiche Backen leicht voller machen
        nz = max(-1.0, min(1.0, z / 0.24))
        cheek = 1.0 + 0.12 * max(0.0, -nz) * (1.0 - abs(nz) * 0.5)
        x *= cheek
        # Gesicht vorne minimal abflachen, damit Augen/Nase harmonisch sitzen
        if y < -0.10:
            y *= 0.93
        v.co = Vector((x, y, z))

    for v in body_verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        nz = max(-1.0, min(1.0, z / 0.20))
        belly = 1.0 + 0.15 * (1.0 - nz) * 0.45
        x *= belly
        y *= belly
        v.co = Vector((x, y, z))


def build_creature_body() -> str:
    clear_scene()

    mat_fur = make_fur_material()
    mat_eye_white = make_material("eye_sclera", "#FAF7F2", roughness=0.42, specular=0.25)
    mat_iris = make_material("eye_iris", "#5C4033", roughness=0.26, specular=0.35)
    mat_pupil = make_material("eye_pupil", "#16131A", roughness=0.18, specular=0.50)
    mat_shine = make_material(
        "eye_shine", "#FFFFFF", roughness=0.15, specular=0.20, emission_hex="#FFFFFF", emission_strength=0.18
    )
    mat_nose = make_material("nose_plush", "#DF7A74", roughness=0.78, specular=0.14)
    mat_cheek = make_material("cheek_blush", "#F2A59E", roughness=0.88, specular=0.06)
    mat_smile = make_material("smile_thread", "#3B2D38", roughness=0.85, specular=0.08)
    mat_paw_pad = make_material("paw_pad", "#F2DACB", roughness=0.88, specular=0.08)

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

    # Separate Objekte für Körper (mit Subsurf Level 1) und feine Gesichtsteile
    bm_fur = bmesh.new()

    # 1. Kompakter, knuffiger Bauch/Torso (Z ca. 0.08 .. 0.44)
    body_verts = bm_add_uv_sphere(
        bm_fur,
        radius=1.0,
        u_segments=10,
        v_segments=6,
        scale=(0.245, 0.225, 0.195),
        center=(0.0, 0.015, 0.0),
        mat_idx=0,
    )
    # 2. Großer, freundlicher Chibi-Kopf (Kopf-zu-Körper ~1:1.5)
    head_verts = bm_add_uv_sphere(
        bm_fur,
        radius=1.0,
        u_segments=12,
        v_segments=7,
        scale=(0.300, 0.270, 0.240),
        center=(0.0, -0.010, 0.0),
        mat_idx=0,
    )
    _sculpt_chibi_head_and_body(head_verts, body_verts)
    for v in body_verts:
        v.co.z += 0.265
    for v in head_verts:
        v.co.z += 0.545

    # 3. Stummel-Füßchen (Standfläche bei Z = 0.0)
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

    # 4. Kurze, rundliche Animal-Crossing-Ärmchen
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm_fur,
            radius=1.0,
            u_segments=8,
            v_segments=5,
            scale=(0.068, 0.075, 0.098),
            center=(sx * 0.255, -0.050, 0.300),
            rot_deg=(18.0, sx * -32.0, sx * 10.0),
            mat_idx=0,
        )

    create_mesh_obj("body_mesh", bm_fur, [mat_fur], parent=root, smooth=True, subsurf_levels=1)

    # 5. Pfotenkissen & freundliches Chibi-Gesicht (separates Smooth-Mesh mit Subsurf)
    bm_face = bmesh.new()

    for sx in (-1.0, 1.0):
        # Weiches Pfotenkissen vorne
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.048, 0.042, 0.028),
            center=(sx * 0.125, -0.106, 0.052),
            mat_idx=8,
        )

        # 3-teiliges Animal-Crossing-Auge:
        # (a) Dezentes weißes Außenrund / Sclera
        eye_x = sx * 0.120
        eye_z = 0.562
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=8,
            v_segments=5,
            scale=(0.060, 0.026, 0.064),
            center=(eye_x, -0.236, eye_z),
            rot_deg=(-4.0, 0.0, sx * -16.0),
            mat_idx=1,
        )
        # (b) Warme, farbige Iris
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=8,
            v_segments=5,
            scale=(0.048, 0.022, 0.052),
            center=(eye_x, -0.252, eye_z),
            rot_deg=(-4.0, 0.0, sx * -16.0),
            mat_idx=2,
        )
        # (c) Dunkle Pupille in der Mitte
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=8,
            v_segments=5,
            scale=(0.032, 0.018, 0.035),
            center=(eye_x, -0.264, eye_z),
            rot_deg=(-4.0, 0.0, sx * -16.0),
            mat_idx=3,
        )
        # (d) Kleines weißes Glanzlicht oben links/rechts
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.015, 0.012, 0.016),
            center=(eye_x - 0.012 * sx + 0.012, -0.275, eye_z + 0.020),
            mat_idx=4,
        )

        # Sanfte Pausbäckchen
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.048, 0.020, 0.028),
            center=(sx * 0.185, -0.208, 0.492),
            rot_deg=(0.0, 0.0, sx * -28.0),
            mat_idx=6,
        )

    # Niedliche runde Stupsnase
    bm_add_uv_sphere(
        bm_face,
        radius=1.0,
        u_segments=8,
        v_segments=5,
        scale=(0.036, 0.028, 0.026),
        center=(0.0, -0.268, 0.502),
        mat_idx=5,
    )

    # Sanftes Lächeln (weiche runde Bögen)
    for px, py, pz, ry in (
        (-0.040, -0.258, 0.468, -26.0),
        (0.000, -0.266, 0.456, 0.0),
        (+0.040, -0.258, 0.468, 26.0),
    ):
        bm_add_uv_sphere(
            bm_face,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.026, 0.011, 0.011),
            center=(px, py, pz),
            rot_deg=(0.0, ry, 0.0),
            mat_idx=7,
        )

    create_mesh_obj("face_details", bm_face, materials, parent=root, smooth=True, subsurf_levels=0)

    # 6. Saubere Empty-Sockets passend zur neuen Kopfhöhe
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
