"""
Erzeugt den modularen Plüsch-Monster-Baukasten für 'Mendels Kreaturen':
- creature_body.glb  (Körper + Stummelpfoten + Knopfaugen + Nase/Lächeln + 3 Empty-Sockets)
- ears_pointy.glb    (spitze Luchs-/Monster-Ohren, Child-Nodes ear_left & ear_right)
- ears_round.glb     (runde Bären-/Knopf-Ohren, Child-Nodes ear_left & ear_right)
- tail_bushy.glb     (buschiger, fächerartiger Plüsch-Schwanz)
- tail_smooth.glb    (glatter, kurzer Schwanz)

Konvention:
- Gesicht zeigt in Blender nach -Y -> nach glTF Y-up Export nach +Z in Godot.
- Standfläche der Pfoten liegt exakt auf Z = 0.0.
- Alle austauschbaren Teile haben Pivot (0,0,0) exakt am jeweiligen Socket.
- Alle Fellflächen tragen exakt das Material 'fur_material'.
"""

import math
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


def _sculpt_chibi_body(verts: list) -> None:
    """Formt eine UV-Sphere zu einem rundlichen, niedlichen Plüsch-Körper (Birnen-Silhouette)."""
    for v in verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        # z liegt vor der Verschiebung etwa in [-0.34, +0.34]
        nz = max(-1.0, min(1.0, z / 0.34))
        # Unten leicht pummeliger (Bauch), oben angenehm rundlicher Kopf
        belly_factor = 1.0 + 0.14 * (1.0 - nz) * 0.5 - 0.08 * max(0.0, nz)
        x *= belly_factor
        y *= belly_factor
        # Gesichtsvorwölbung minimal abflachen, damit Augen/Nase schön sitzen
        if y < -0.15 and nz > 0.0:
            y *= 0.94
        # Unterseite leicht abflachen
        if nz < -0.7:
            z = -0.24 + (z + 0.24) * 0.55
        v.co = Vector((x, y, z))


def build_creature_body() -> str:
    clear_scene()

    mat_fur = make_fur_material()
    mat_eye = make_material("eye_button", "#1C1821", roughness=0.16, specular=0.65)
    mat_shine = make_material(
        "eye_shine", "#FFFFFF", roughness=0.12, specular=0.2, emission_hex="#FFFFFF", emission_strength=0.15
    )
    mat_nose = make_material("nose_plush", "#E57D78", roughness=0.72, specular=0.25)
    mat_cheek = make_material("cheek_blush", "#F5A8A0", roughness=0.92, specular=0.10)
    mat_smile = make_material("smile_thread", "#2D2433", roughness=0.80, specular=0.15)
    mat_paw_pad = make_material("paw_pad", "#F4DFD0", roughness=0.92, specular=0.10)

    materials = [mat_fur, mat_eye, mat_shine, mat_nose, mat_cheek, mat_smile, mat_paw_pad]

    root = create_empty("CreatureBody", (0.0, 0.0, 0.0))

    bm = bmesh.new()

    # 1. Kompakter Plüsch-Körper (Z ca. 0.08 bis 0.76)
    body_verts = bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=12,
        v_segments=7,
        scale=(0.285, 0.265, 0.340),
        center=(0.0, 0.0, 0.0),
        mat_idx=0,
    )
    _sculpt_chibi_body(body_verts)
    for v in body_verts:
        v.co.z += 0.425

    # 2. Zwei rundliche Stummelpfoten (Füße, Unterkante exakt bei Z = 0.0)
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.095, 0.115, 0.070),
            center=(sx * 0.135, -0.025, 0.070),
            mat_idx=0,
        )
        # Niedliches kleines Pfoten-Kissen vorne/unten
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=5,
            v_segments=3,
            scale=(0.050, 0.045, 0.030),
            center=(sx * 0.135, -0.105, 0.055),
            mat_idx=6,
        )

    # 3. Zwei kleine Plüsch-Ärmchen seitlich am Bauch
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.072, 0.082, 0.092),
            center=(sx * 0.275, -0.065, 0.355),
            rot_deg=(18.0, sx * -28.0, sx * 12.0),
            mat_idx=0,
        )

    # 4. Große freundliche Knopfaugen + weißer Glanzpunkt
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=6,
            v_segments=4,
            scale=(0.054, 0.036, 0.058),
            center=(sx * 0.108, -0.236, 0.515),
            rot_deg=(-6.0, 0.0, sx * -16.0),
            mat_idx=1,
        )
        # Glanzpunkt oben innen/rechts
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=4,
            v_segments=3,
            scale=(0.017, 0.014, 0.018),
            center=(sx * 0.094 + 0.010, -0.268, 0.535),
            mat_idx=2,
        )

    # 5. Kleine Plüsch-Nase
    bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=5,
        v_segments=3,
        scale=(0.034, 0.025, 0.023),
        center=(0.0, -0.268, 0.452),
        mat_idx=3,
    )

    # 6. Sanfte Pausbacken-Punkte
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=5,
            v_segments=3,
            scale=(0.042, 0.020, 0.024),
            center=(sx * 0.168, -0.214, 0.445),
            rot_deg=(0.0, 0.0, sx * -28.0),
            mat_idx=4,
        )

    # 7. Freundliches kleines Lächeln (3 winzige abgerundete Faden-Segmente)
    smile_pts = [
        (-0.040, -0.258, 0.415, -24.0),
        (0.000, -0.264, 0.402, 0.0),
        (+0.040, -0.258, 0.415, 24.0),
    ]
    for px, py, pz, r_y in smile_pts:
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=4,
            v_segments=2,
            scale=(0.025, 0.011, 0.011),
            center=(px, py, pz),
            rot_deg=(0.0, r_y, 0.0),
            mat_idx=5,
        )

    create_mesh_obj("body_mesh", bm, materials, location=(0.0, 0.0, 0.0), parent=root, smooth=True)

    # 8. Sauber platzierte Empty-Sockets
    create_empty("socket_ears", (0.0, -0.02, 0.70), parent=root)
    create_empty("socket_tail", (0.0, 0.25, 0.28), parent=root)
    create_empty("socket_head_top", (0.0, -0.02, 0.84), parent=root)

    return export_glb("creature_body.glb", [root])


def build_ears_pointy() -> str:
    """Spitze Luchs-/Monster-Ohren mit Child-Nodes ear_left und ear_right."""
    clear_scene()
    mat_fur = make_fur_material()
    mat_inner = make_material("ear_inner_plush", "#F5CFC6", roughness=0.92, specular=0.10)
    materials = [mat_fur, mat_inner]

    root = create_empty("EarsPointy", (0.0, 0.0, 0.0))

    for side_name, sx in (("ear_left", -1.0), ("ear_right", 1.0)):
        bm = bmesh.new()
        # Äußeres spitzes Plüsch-Ohr: Basis bei lokal (0,0,0), wächst schräg nach oben außen
        bm_add_cone(
            bm,
            radius1=0.095,
            radius2=0.022,
            depth=0.285,
            segments=6,
            center=(sx * 0.045, 0.0, 0.130),
            rot_deg=(4.0, sx * 19.0, sx * -8.0),
            scale=(0.95, 0.62, 1.0),
            mat_idx=0,
        )
        # Weiche kleine Plüsch-Spitze
        bm_add_uv_sphere(
            bm,
            radius=0.024,
            u_segments=5,
            v_segments=3,
            center=(sx * 0.092, -0.008, 0.268),
            mat_idx=0,
        )
        # Innenohr-Dreieck vorne für starke Lesbarkeit
        bm_add_cone(
            bm,
            radius1=0.052,
            radius2=0.010,
            depth=0.185,
            segments=5,
            center=(sx * 0.045, -0.035, 0.118),
            rot_deg=(5.0, sx * 19.0, sx * -8.0),
            scale=(0.85, 0.35, 1.0),
            mat_idx=1,
        )
        create_mesh_obj(
            side_name,
            bm,
            materials,
            location=(sx * 0.145, 0.0, -0.025),
            parent=root,
            smooth=True,
        )

    return export_glb("ears_pointy.glb", [root])


def build_ears_round() -> str:
    """Runde Bären-/Knopf-Ohren mit Child-Nodes ear_left und ear_right."""
    clear_scene()
    mat_fur = make_fur_material()
    mat_inner = make_material("ear_inner_plush", "#F5CFC6", roughness=0.92, specular=0.10)
    materials = [mat_fur, mat_inner]

    root = create_empty("EarsRound", (0.0, 0.0, 0.0))

    for side_name, sx in (("ear_left", -1.0), ("ear_right", 1.0)):
        bm = bmesh.new()
        # Plumpes rundes Bären-Ohr mit Pivot an der unteren Anschlusskante
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=7,
            v_segments=4,
            scale=(0.110, 0.058, 0.105),
            center=(sx * 0.025, 0.0, 0.075),
            rot_deg=(0.0, sx * 14.0, sx * -10.0),
            mat_idx=0,
        )
        # Helles rundes Innenohr-Kissen vorne
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=6,
            v_segments=3,
            scale=(0.065, 0.032, 0.062),
            center=(sx * 0.028, -0.038, 0.075),
            rot_deg=(0.0, sx * 14.0, sx * -10.0),
            mat_idx=1,
        )
        create_mesh_obj(
            side_name,
            bm,
            materials,
            location=(sx * 0.165, 0.0, -0.030),
            parent=root,
            smooth=True,
        )

    return export_glb("ears_round.glb", [root])


def build_tail_bushy() -> str:
    """Buschiger, fächerartiger Plüsch-Schwanz (Pivot exakt am Ansatz (0,0,0))."""
    clear_scene()
    mat_fur = make_fur_material()
    root = create_empty("TailBushy", (0.0, 0.0, 0.0))

    bm = bmesh.new()
    # Basis-Ansatz
    bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=6,
        v_segments=3,
        scale=(0.075, 0.095, 0.075),
        center=(0.0, 0.055, 0.015),
        rot_deg=(-18.0, 0.0, 0.0),
        mat_idx=0,
    )
    # Großer flauschiger Mittel-Bausch
    bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=7,
        v_segments=4,
        scale=(0.135, 0.150, 0.145),
        center=(0.0, 0.175, 0.105),
        rot_deg=(-35.0, 0.0, 0.0),
        mat_idx=0,
    )
    # Zwei seitliche Fächer-Fluff-Wolken + obere Plüsch-Spitze für unverwechselbare Silhouette
    for sx in (-1.0, 1.0):
        bm_add_uv_sphere(
            bm,
            radius=1.0,
            u_segments=5,
            v_segments=3,
            scale=(0.090, 0.105, 0.095),
            center=(sx * 0.085, 0.225, 0.165),
            rot_deg=(-40.0, sx * -18.0, 0.0),
            mat_idx=0,
        )
    bm_add_uv_sphere(
        bm,
        radius=1.0,
        u_segments=5,
        v_segments=3,
        scale=(0.085, 0.095, 0.100),
        center=(0.0, 0.245, 0.235),
        rot_deg=(-25.0, 0.0, 0.0),
        mat_idx=0,
    )

    create_mesh_obj("tail_mesh", bm, [mat_fur], location=(0.0, 0.0, 0.0), parent=root, smooth=True)
    return export_glb("tail_bushy.glb", [root])


def build_tail_smooth() -> str:
    """Glatter, kurzer Plüsch-Schwanz (Pivot exakt am Ansatz (0,0,0))."""
    clear_scene()
    mat_fur = make_fur_material()
    root = create_empty("TailSmooth", (0.0, 0.0, 0.0))

    bm = bmesh.new()
    # Schlanker, glatter, leicht zulaufender Schwanz nach hinten (+Y in Blender)
    bm_add_cone(
        bm,
        radius1=0.058,
        radius2=0.024,
        depth=0.250,
        segments=8,
        center=(0.0, 0.115, 0.020),
        rot_deg=(-82.0, 0.0, 0.0),
        mat_idx=0,
    )
    # Abgerundete Schwanzspitze
    bm_add_uv_sphere(
        bm,
        radius=0.025,
        u_segments=6,
        v_segments=4,
        center=(0.0, 0.238, 0.038),
        mat_idx=0,
    )

    create_mesh_obj("tail_mesh", bm, [mat_fur], location=(0.0, 0.0, 0.0), parent=root, smooth=True)
    return export_glb("tail_smooth.glb", [root])


def build_all_creatures() -> None:
    build_creature_body()
    build_ears_pointy()
    build_ears_round()
    build_tail_bushy()
    build_tail_smooth()


if __name__ == "__main__":
    build_all_creatures()
