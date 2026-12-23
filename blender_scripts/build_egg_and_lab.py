"""
Erzeugt Ei (2 Hälften) und das gemütliche Garten-Labor-Diorama für 'Mendels Kreaturen':
- egg.glb        (Child-Nodes egg_bottom und egg_top mit gezackter Bruchkante)
- lab_stage.glb  (Abgerundete Wiesen-/Labor-Plattform mit Holzgehege, Brutnest-Podest,
                  2 hervorgehobenen Elterntier-Standplätzen + Deko & Slot-Empties)
"""

import math
import bmesh
from mathutils import Vector

from common_helpers import (
    bm_add_box,
    bm_add_cone,
    bm_add_icosphere,
    bm_add_uv_sphere,
    clear_scene,
    create_empty,
    create_mesh_obj,
    export_glb,
    make_material,
)


def _build_egg_half_bm(is_top: bool, crack_z: float = 0.28) -> bmesh.types.BMesh:
    """Erzeugt untere oder obere Ei-Hälfte mit gezacktem Bruchrand."""
    bm = bmesh.new()
    segs = 14
    rings = 5
    height = 0.60
    max_r = 0.235

    def egg_radius(z_val: float) -> float:
        t = max(0.0, min(1.0, z_val / height))
        # Typische sanfte Ei-Kontur (unten voller, oben etwas schlanker)
        return max_r * math.sin(math.pi * t) * (1.06 - 0.18 * t)

    ring_verts = []
    if not is_top:
        # Unten: von Pol z=0.0 bis gezackter Bruchkante um crack_z
        bottom_v = bm.verts.new((0.0, 0.0, 0.0))
        for r_idx in range(1, rings + 1):
            frac = r_idx / rings
            cur = []
            for s in range(segs):
                ang = 2.0 * math.pi * s / segs
                if r_idx == rings:
                    z = crack_z + (0.022 if s % 2 == 0 else -0.022)
                else:
                    z = crack_z * frac
                rad = egg_radius(z)
                cur.append(bm.verts.new((rad * math.cos(ang), rad * math.sin(ang), z)))
            ring_verts.append(cur)

        # Bodenfächer
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((bottom_v, ring_verts[0][s_next], ring_verts[0][s]))
            f.material_index = 0
        # Ringe verbinden
        for r_idx in range(len(ring_verts) - 1):
            for s in range(segs):
                s_next = (s + 1) % segs
                f = bm.faces.new(
                    (
                        ring_verts[r_idx][s],
                        ring_verts[r_idx][s_next],
                        ring_verts[r_idx + 1][s_next],
                        ring_verts[r_idx + 1][s],
                    )
                )
                f.material_index = 0
        # Innere Deckel-Schale leicht abgesenkt (damit man beim Aufspringen innen ein sauberes Nest sieht)
        inner_center = bm.verts.new((0.0, 0.0, crack_z - 0.05))
        top_ring = ring_verts[-1]
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((inner_center, top_ring[s], top_ring[s_next]))
            f.material_index = 1
    else:
        # Oben: lokal relativ zu Pivot (0, 0, crack_z)
        top_v = bm.verts.new((0.0, 0.0, height - crack_z))
        for r_idx in range(0, rings):
            frac = r_idx / rings
            cur = []
            for s in range(segs):
                ang = 2.0 * math.pi * s / segs
                if r_idx == 0:
                    z_world = crack_z + (0.022 if s % 2 == 0 else -0.022)
                else:
                    z_world = crack_z + (height - crack_z) * frac
                rad = egg_radius(z_world)
                cur.append(
                    bm.verts.new((rad * math.cos(ang), rad * math.sin(ang), z_world - crack_z))
                )
            ring_verts.append(cur)

        for r_idx in range(len(ring_verts) - 1):
            for s in range(segs):
                s_next = (s + 1) % segs
                f = bm.faces.new(
                    (
                        ring_verts[r_idx][s],
                        ring_verts[r_idx][s_next],
                        ring_verts[r_idx + 1][s_next],
                        ring_verts[r_idx + 1][s],
                    )
                )
                f.material_index = 0
        last_ring = ring_verts[-1]
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((last_ring[s], last_ring[s_next], top_v))
            f.material_index = 0
        # Schalen-Innenseite des Deckels
        inner_cap = bm.verts.new((0.0, 0.0, 0.04))
        bot_ring = ring_verts[0]
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((inner_cap, bot_ring[s_next], bot_ring[s]))
            f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def build_egg() -> str:
    clear_scene()
    mat_shell = make_material("egg_shell_material", "#FAF1DC", roughness=0.58, specular=0.35)
    mat_inner = make_material("egg_inner_material", "#EBD8B5", roughness=0.88, specular=0.12)
    materials = [mat_shell, mat_inner]

    root = create_empty("EggRoot", (0.0, 0.0, 0.0))

    bm_bot = _build_egg_half_bm(is_top=False, crack_z=0.28)
    create_mesh_obj("egg_bottom", bm_bot, materials, location=(0.0, 0.0, 0.0), parent=root, smooth=True)

    bm_top = _build_egg_half_bm(is_top=True, crack_z=0.28)
    create_mesh_obj("egg_top", bm_top, materials, location=(0.0, 0.0, 0.28), parent=root, smooth=True)

    return export_glb("egg.glb", [root])


def build_lab_stage() -> str:
    """Baut das helle Garten-Labor-Diorama inkl. Brutnest, 2 Eltern-Podesten & Labor-Deko."""
    clear_scene()

    # Farbpalette: Helles, freundliches Garten-Labor-Diorama
    mat_grass = make_material("grass_meadow", "#7BC66B", roughness=0.92, specular=0.10)
    mat_grass_light = make_material("grass_sunlit", "#91D67C", roughness=0.92, specular=0.10)
    mat_earth = make_material("earth_rim", "#A87C55", roughness=0.94, specular=0.08)
    mat_stone = make_material("stone_path", "#D8CDB8", roughness=0.88, specular=0.15)
    mat_wood = make_material("wood_warm", "#B88452", roughness=0.86, specular=0.14)
    mat_wood_dark = make_material("wood_dark", "#875C36", roughness=0.88, specular=0.12)
    mat_straw = make_material("nest_straw", "#E5C168", roughness=0.93, specular=0.08)
    mat_pad_a = make_material(
        "parent_pad_a_ring", "#3A8CE0", roughness=0.72, specular=0.20, emission_hex="#3A8CE0", emission_strength=0.12
    )
    mat_pad_b = make_material(
        "parent_pad_b_ring", "#E88B3A", roughness=0.72, specular=0.20, emission_hex="#E88B3A", emission_strength=0.12
    )
    mat_cushion = make_material("cushion_cream", "#F7E7C8", roughness=0.92, specular=0.10)
    mat_bush = make_material("bush_leaf", "#56A856", roughness=0.90, specular=0.10)
    mat_flower_w = make_material("flower_white", "#FFFDF5", roughness=0.85, specular=0.15)
    mat_flower_y = make_material("flower_yellow", "#F7C948", roughness=0.82, specular=0.15)
    mat_flower_p = make_material("flower_lavender", "#C39CE8", roughness=0.85, specular=0.15)
    mat_glass = make_material("lab_glass", "#DDF3FF", roughness=0.22, specular=0.65)
    mat_liq_blue = make_material("lab_liquid_blue", "#2D7DD2", roughness=0.35, specular=0.40)
    mat_liq_yellow = make_material("lab_liquid_yellow", "#F4C430", roughness=0.35, specular=0.40)

    mats = [
        mat_grass,        # 0
        mat_grass_light,  # 1
        mat_earth,        # 2
        mat_stone,        # 3
        mat_wood,         # 4
        mat_wood_dark,    # 5
        mat_straw,        # 6
        mat_pad_a,        # 7
        mat_pad_b,        # 8
        mat_cushion,      # 9
        mat_bush,         # 10
        mat_flower_w,     # 11
        mat_flower_y,     # 12
        mat_flower_p,     # 13
        mat_glass,        # 14
        mat_liq_blue,     # 15
        mat_liq_yellow,   # 16
    ]

    root = create_empty("LabStage", (0.0, 0.0, 0.0))

    # --- 1. Basis-Insel (Runde Wiesen-Plattform, Oberseite bei Z = 0.0) ---
    bm_base = bmesh.new()
    # Oberer grüner Rasen-Zylinder (Z = -0.14 .. 0.00)
    bm_add_cone(bm_base, radius1=5.25, radius2=5.15, depth=0.14, segments=28, center=(0.0, 0.0, -0.07), mat_idx=0)
    # Erd-Sockel darunter (Z = -0.62 .. -0.14)
    bm_add_cone(bm_base, radius1=4.45, radius2=5.20, depth=0.48, segments=28, center=(0.0, 0.0, -0.38), mat_idx=2)
    # Hellerer zentraler Wiesenbereich (Z = +0.004)
    bm_add_cone(bm_base, radius1=3.75, radius2=3.70, depth=0.012, segments=24, center=(0.0, 0.10, 0.004), mat_idx=1)
    create_mesh_obj("stage_ground", bm_base, mats, parent=root, smooth=False)

    # --- 2. Brutnest-Podest & 2 Elterntier-Standplätze + Trittsteine ---
    bm_pads = bmesh.new()

    # Zentrales Brutnest-Podest bei Blender (0.0, -0.55, 0.0) -> Godot (0.0, 0.0, +0.55)
    nest_x, nest_y = 0.0, -0.55
    bm_add_cone(bm_pads, radius1=0.92, radius2=0.86, depth=0.10, segments=18, center=(nest_x, nest_y, 0.05), mat_idx=4)
    # Weiches Stroh-Nest darauf
    bm_add_cone(bm_pads, radius1=0.72, radius2=0.78, depth=0.09, segments=16, center=(nest_x, nest_y, 0.135), mat_idx=6)
    bm_add_cone(bm_pads, radius1=0.54, radius2=0.56, depth=0.03, segments=14, center=(nest_x, nest_y, 0.150), mat_idx=9)

    # Elterntier-Podest 1 (links hinten) & 2 (rechts hinten)
    parent_positions = [
        (-1.45, 0.55, 7),  # Elternteil 1 (blauer Akzentring)
        (1.45, 0.55, 8),   # Elternteil 2 (warmer orange-goldener Akzentring)
    ]
    for px, py, ring_mat in parent_positions:
        # Holzbasis
        bm_add_cone(bm_pads, radius1=0.82, radius2=0.78, depth=0.09, segments=16, center=(px, py, 0.045), mat_idx=4)
        # Farbiger Markierungsring
        bm_add_cone(bm_pads, radius1=0.74, radius2=0.71, depth=0.04, segments=16, center=(px, py, 0.105), mat_idx=ring_mat)
        # Gemütliches helles Standkissen
        bm_add_cone(bm_pads, radius1=0.58, radius2=0.55, depth=0.03, segments=16, center=(px, py, 0.125), mat_idx=9)

    # Trittsteine verbinden Eltern-Podeste mit dem Brutnest
    stepping_stones = [
        (-0.85, 0.10, 0.24),
        (-0.48, -0.18, 0.20),
        (0.85, 0.10, 0.24),
        (0.48, -0.18, 0.20),
        (0.0, 0.55, 0.26),
    ]
    for sx, sy, sr in stepping_stones:
        bm_add_cone(bm_pads, radius1=sr, radius2=sr * 0.92, depth=0.035, segments=8, center=(sx, sy, 0.018), mat_idx=3)

    create_mesh_obj("stage_pedestals", bm_pads, mats, parent=root, smooth=False)

    # --- 3. Holzgehege (Halbkreis hinten/seitlich, vorne offen für Kamera) ---
    bm_fence = bmesh.new()
    fence_r = 4.60
    # Winkel in Blender: -Y ist vorne (-90°). Wir setzen den Zaun von -25° über +90° (hinten) bis +205°
    post_angles_deg = [a for a in range(-25, 210, 18)]
    post_coords = []
    for deg in post_angles_deg:
        rad = math.radians(deg)
        x = fence_r * math.cos(rad)
        y = fence_r * math.sin(rad)
        post_coords.append((x, y, deg))
        bm_add_box(bm_fence, size=(0.13, 0.13, 0.62), center=(x, y, 0.31), rot_deg=(0.0, 0.0, deg), mat_idx=5)
        # Kleiner abgerundeter Pfostenkopf
        bm_add_cone(bm_fence, radius1=0.085, radius2=0.03, depth=0.07, segments=6, center=(x, y, 0.65), mat_idx=4)

    # Doppelte Quer-Latten zwischen den Pfosten
    for i in range(len(post_coords) - 1):
        x1, y1, _ = post_coords[i]
        x2, y2, _ = post_coords[i + 1]
        mx, my = (x1 + x2) * 0.5, (y1 + y2) * 0.5
        dx, dy = x2 - x1, y2 - y1
        seg_len = math.hypot(dx, dy)
        yaw = math.degrees(math.atan2(dy, dx))
        for rz in (0.24, 0.48):
            bm_add_box(bm_fence, size=(seg_len, 0.06, 0.075), center=(mx, my, rz), rot_deg=(0.0, 0.0, yaw), mat_idx=4)

    create_mesh_obj("stage_fence", bm_fence, mats, parent=root, smooth=False)

    # --- 4. Gemütliche Labor- & Wiesen-Deko am hinteren Rand ---
    bm_deco = bmesh.new()

    # Kleiner Labor-Holztisch / Kiste links hinten bei (-3.05, 2.75)
    tx, ty = -3.05, 2.75
    bm_add_box(bm_deco, size=(1.10, 0.62, 0.56), center=(tx, ty, 0.28), rot_deg=(0.0, 0.0, -28.0), mat_idx=4)
    bm_add_box(bm_deco, size=(1.18, 0.70, 0.07), center=(tx, ty, 0.58), rot_deg=(0.0, 0.0, -28.0), mat_idx=5)

    # Zwei stilisierte Labor-Bechergläser (Blau & Gelb) auf dem Tisch
    for bx, by, liq_mat in ((tx - 0.22, ty + 0.08, 15), (tx + 0.14, ty - 0.10, 16)):
        bm_add_cone(bm_deco, radius1=0.11, radius2=0.11, depth=0.28, segments=10, center=(bx, by, 0.76), mat_idx=14)
        bm_add_cone(bm_deco, radius1=0.095, radius2=0.095, depth=0.16, segments=10, center=(bx, by, 0.71), mat_idx=liq_mat)

    # Kleines Forschungs-Klemmbrett/Notizbuch auf dem Tisch
    bm_add_box(bm_deco, size=(0.28, 0.22, 0.03), center=(tx + 0.34, ty - 0.22, 0.63), rot_deg=(0.0, 0.0, -14.0), mat_idx=9)

    # Gemütliches Plüsch-Kissen rechts hinten bei (3.15, 2.50)
    bm_add_uv_sphere(
        bm_deco,
        radius=1.0,
        u_segments=10,
        v_segments=6,
        scale=(0.52, 0.44, 0.16),
        center=(3.15, 2.50, 0.12),
        rot_deg=(0.0, 0.0, 22.0),
        mat_idx=9,
    )
    # Holzkiste daneben
    bm_add_box(bm_deco, size=(0.55, 0.55, 0.42), center=(3.55, 1.75, 0.21), rot_deg=(0.0, 0.0, 18.0), mat_idx=4)

    # 3 abgerundete Deko-Büsche am hinteren Zaunrand
    bushes = [
        (-1.40, 3.85, 0.52),
        (-0.85, 4.05, 0.38),
        (1.55, 3.80, 0.50),
        (2.15, 3.60, 0.36),
        (-3.85, 1.35, 0.44),
    ]
    for bx, by, br in bushes:
        bm_add_icosphere(bm_deco, radius=br, subdivisions=2, scale=(1.1, 1.0, 0.85), center=(bx, by, br * 0.62), mat_idx=10)

    # Kleine Steinchen am Rand
    pebbles = [(-3.45, -1.65, 0.22), (3.45, -1.70, 0.25), (3.85, -1.35, 0.15), (-3.80, -1.25, 0.16)]
    for px, py, pr in pebbles:
        bm_add_icosphere(bm_deco, radius=pr, subdivisions=1, scale=(1.2, 0.9, 0.55), center=(px, py, pr * 0.35), mat_idx=3)

    # Freundliche Wiesenblumen (außerhalb des Zucht-Innenkreises)
    flowers = [
        (-3.30, -0.40, 11),
        (-3.55, -0.05, 13),
        (3.40, -0.35, 11),
        (3.70, 0.15, 13),
        (-2.25, 3.35, 11),
        (0.35, 3.85, 13),
        (2.65, 3.15, 11),
        (-2.60, -2.55, 13),
        (2.55, -2.65, 11),
    ]
    for fx, fy, petal_mat in flowers:
        # Stiel
        bm_add_cone(bm_deco, radius1=0.018, radius2=0.015, depth=0.18, segments=5, center=(fx, fy, 0.09), mat_idx=10)
        # Blütenmitte
        bm_add_icosphere(bm_deco, radius=0.055, subdivisions=1, scale=(1.0, 1.0, 0.55), center=(fx, fy, 0.19), mat_idx=12)
        # 4 einfache Blütenblätter
        for p_i in range(4):
            pa = p_i * math.pi * 0.5
            bm_add_icosphere(
                bm_deco,
                radius=0.052,
                subdivisions=1,
                scale=(1.15, 0.75, 0.40),
                center=(fx + 0.075 * math.cos(pa), fy + 0.075 * math.sin(pa), 0.185),
                rot_deg=(0.0, 0.0, math.degrees(pa)),
                mat_idx=petal_mat,
            )

    create_mesh_obj("stage_deco", bm_deco, mats, parent=root, smooth=False)

    # --- 5. Exportierte Slot-Empties für Godot ---
    create_empty("slot_parent_a", (-1.45, 0.55, 0.14), parent=root)
    create_empty("slot_parent_b", (1.45, 0.55, 0.14), parent=root)
    create_empty("slot_nest", (0.0, -0.55, 0.165), parent=root)

    return export_glb("lab_stage.glb", [root])


def build_all_egg_and_lab() -> None:
    build_egg()
    build_lab_stage()


if __name__ == "__main__":
    build_all_egg_and_lab()
