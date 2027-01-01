"""
Erzeugt Ei (2 Hälften) und das gemütliche Animal-Crossing-Garten-Labor-Diorama:
- Sanfte, entsättigte Pastell-Wiesenfarben (nicht mehr grell / überbelichtet!)
- Matte Filz-/Holz-/Keramik-Materialien (Roughness 0.85 - 0.94)
- Weiche abgerundete Kanten und Smooth-Shading
"""

import math
import bmesh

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
    bm = bmesh.new()
    segs = 18
    rings = 6
    height = 0.60
    max_r = 0.235

    def egg_radius(z_val: float) -> float:
        t = max(0.0, min(1.0, z_val / height))
        return max_r * math.sin(math.pi * t) * (1.06 - 0.18 * t)

    ring_verts = []
    if not is_top:
        bottom_v = bm.verts.new((0.0, 0.0, 0.0))
        for r_idx in range(1, rings + 1):
            frac = r_idx / rings
            cur = []
            for s in range(segs):
                ang = 2.0 * math.pi * s / segs
                if r_idx == rings:
                    z = crack_z + (0.020 if s % 2 == 0 else -0.020)
                else:
                    z = crack_z * frac
                rad = egg_radius(z)
                cur.append(bm.verts.new((rad * math.cos(ang), rad * math.sin(ang), z)))
            ring_verts.append(cur)

        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((bottom_v, ring_verts[0][s_next], ring_verts[0][s]))
            f.material_index = 0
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
        inner_center = bm.verts.new((0.0, 0.0, crack_z - 0.05))
        top_ring = ring_verts[-1]
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((inner_center, top_ring[s], top_ring[s_next]))
            f.material_index = 1
    else:
        top_v = bm.verts.new((0.0, 0.0, height - crack_z))
        for r_idx in range(0, rings):
            frac = r_idx / rings
            cur = []
            for s in range(segs):
                ang = 2.0 * math.pi * s / segs
                if r_idx == 0:
                    z_world = crack_z + (0.020 if s % 2 == 0 else -0.020)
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
    mat_shell = make_material("egg_shell_material", "#F4EAD3", roughness=0.78, specular=0.14)
    mat_inner = make_material("egg_inner_material", "#DFCCA8", roughness=0.90, specular=0.06)
    materials = [mat_shell, mat_inner]

    root = create_empty("EggRoot", (0.0, 0.0, 0.0))
    bm_bot = _build_egg_half_bm(is_top=False, crack_z=0.28)
    create_mesh_obj("egg_bottom", bm_bot, materials, location=(0.0, 0.0, 0.0), parent=root, smooth=True)
    bm_top = _build_egg_half_bm(is_top=True, crack_z=0.28)
    create_mesh_obj("egg_top", bm_top, materials, location=(0.0, 0.0, 0.28), parent=root, smooth=True)

    return export_glb("egg.glb", [root])


def build_lab_stage() -> str:
    """Gemütliches Animal-Crossing-Garten-Diorama mit entsättigten Pastelltönen."""
    clear_scene()

    # Entspannter, nicht überstrahlender Animal-Crossing-Pastell-Look:
    mat_grass = make_material("grass_meadow", "#5A8F56", roughness=0.94, specular=0.04)
    mat_grass_light = make_material("grass_sunlit", "#689E60", roughness=0.94, specular=0.04)
    mat_earth = make_material("earth_rim", "#8C6848", roughness=0.95, specular=0.04)
    mat_stone = make_material("stone_path", "#C7BCA6", roughness=0.90, specular=0.08)
    mat_wood = make_material("wood_warm", "#A3744A", roughness=0.88, specular=0.08)
    mat_wood_dark = make_material("wood_dark", "#754F30", roughness=0.90, specular=0.06)
    mat_straw = make_material("nest_straw", "#CFA957", roughness=0.94, specular=0.04)
    mat_pad_a = make_material("parent_pad_a_ring", "#3F7FC2", roughness=0.82, specular=0.10)
    mat_pad_b = make_material("parent_pad_b_ring", "#D47F3E", roughness=0.82, specular=0.10)
    mat_cushion = make_material("cushion_cream", "#E8D9BC", roughness=0.92, specular=0.05)
    mat_bush = make_material("bush_leaf", "#497E4B", roughness=0.92, specular=0.05)
    mat_flower_w = make_material("flower_white", "#F2ECE0", roughness=0.88, specular=0.08)
    mat_flower_y = make_material("flower_yellow", "#E0B642", roughness=0.86, specular=0.08)
    mat_flower_p = make_material("flower_lavender", "#AE8AD1", roughness=0.88, specular=0.08)
    mat_glass = make_material("lab_glass", "#C8E4F0", roughness=0.35, specular=0.35)
    mat_liq_blue = make_material("lab_liquid_blue", "#2D7DD2", roughness=0.55, specular=0.20)
    mat_liq_yellow = make_material("lab_liquid_yellow", "#DFB234", roughness=0.55, specular=0.20)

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

    # Basis-Insel (runder Rasenteppich, weich schattiert)
    bm_base = bmesh.new()
    bm_add_cone(bm_base, radius1=5.25, radius2=5.15, depth=0.14, segments=32, center=(0.0, 0.0, -0.07), mat_idx=0)
    bm_add_cone(bm_base, radius1=4.45, radius2=5.20, depth=0.48, segments=32, center=(0.0, 0.0, -0.38), mat_idx=2)
    bm_add_cone(bm_base, radius1=3.75, radius2=3.70, depth=0.012, segments=28, center=(0.0, 0.10, 0.004), mat_idx=1)
    create_mesh_obj("stage_ground", bm_base, mats, parent=root, smooth=True)

    # Brutnest & Elterntier-Podeste (abgerundete Kanten)
    bm_pads = bmesh.new()
    nest_x, nest_y = 0.0, -0.55
    bm_add_cone(bm_pads, radius1=0.92, radius2=0.86, depth=0.10, segments=24, center=(nest_x, nest_y, 0.05), mat_idx=4)
    bm_add_cone(bm_pads, radius1=0.72, radius2=0.78, depth=0.09, segments=22, center=(nest_x, nest_y, 0.135), mat_idx=6)
    bm_add_cone(bm_pads, radius1=0.54, radius2=0.56, depth=0.03, segments=20, center=(nest_x, nest_y, 0.150), mat_idx=9)

    for px, py, ring_mat in ((-1.45, 0.55, 7), (1.45, 0.55, 8)):
        bm_add_cone(bm_pads, radius1=0.82, radius2=0.78, depth=0.09, segments=22, center=(px, py, 0.045), mat_idx=4)
        bm_add_cone(bm_pads, radius1=0.74, radius2=0.71, depth=0.04, segments=22, center=(px, py, 0.105), mat_idx=ring_mat)
        bm_add_cone(bm_pads, radius1=0.58, radius2=0.55, depth=0.03, segments=22, center=(px, py, 0.125), mat_idx=9)

    for sx, sy, sr in ((-0.85, 0.10, 0.24), (-0.48, -0.18, 0.20), (0.85, 0.10, 0.24), (0.48, -0.18, 0.20), (0.0, 0.55, 0.26)):
        bm_add_cone(bm_pads, radius1=sr, radius2=sr * 0.92, depth=0.035, segments=14, center=(sx, sy, 0.018), mat_idx=3)

    create_mesh_obj("stage_pedestals", bm_pads, mats, parent=root, smooth=True)

    # Rundliches Holzgehege im Animal-Crossing-Stil
    bm_fence = bmesh.new()
    fence_r = 4.60
    post_angles_deg = [a for a in range(-25, 210, 18)]
    post_coords = []
    for deg in post_angles_deg:
        rad = math.radians(deg)
        x = fence_r * math.cos(rad)
        y = fence_r * math.sin(rad)
        post_coords.append((x, y, deg))
        bm_add_cone(bm_fence, radius1=0.075, radius2=0.070, depth=0.60, segments=10, center=(x, y, 0.30), mat_idx=5)
        bm_add_uv_sphere(bm_fence, radius=0.076, u_segments=8, v_segments=5, center=(x, y, 0.61), mat_idx=4)

    for i in range(len(post_coords) - 1):
        x1, y1, _ = post_coords[i]
        x2, y2, _ = post_coords[i + 1]
        mx, my = (x1 + x2) * 0.5, (y1 + y2) * 0.5
        dx, dy = x2 - x1, y2 - y1
        seg_len = math.hypot(dx, dy)
        yaw = math.degrees(math.atan2(dy, dx))
        for rz in (0.24, 0.47):
            bm_add_box(bm_fence, size=(seg_len, 0.065, 0.080), center=(mx, my, rz), rot_deg=(0.0, 0.0, yaw), mat_idx=4, bevel=0.015)

    create_mesh_obj("stage_fence", bm_fence, mats, parent=root, smooth=True)

    # Gemütliche Deko (abgerundete Büsche, Blumen, Tisch mit Bechergläsern)
    bm_deco = bmesh.new()
    tx, ty = -3.05, 2.75
    bm_add_box(bm_deco, size=(1.10, 0.62, 0.56), center=(tx, ty, 0.28), rot_deg=(0.0, 0.0, -28.0), mat_idx=4, bevel=0.025)
    bm_add_box(bm_deco, size=(1.18, 0.70, 0.07), center=(tx, ty, 0.58), rot_deg=(0.0, 0.0, -28.0), mat_idx=5, bevel=0.02)

    for bx, by, liq_mat in ((tx - 0.22, ty + 0.08, 15), (tx + 0.14, ty - 0.10, 16)):
        bm_add_cone(bm_deco, radius1=0.11, radius2=0.11, depth=0.28, segments=14, center=(bx, by, 0.76), mat_idx=14)
        bm_add_cone(bm_deco, radius1=0.095, radius2=0.095, depth=0.16, segments=14, center=(bx, by, 0.71), mat_idx=liq_mat)

    bm_add_box(bm_deco, size=(0.28, 0.22, 0.03), center=(tx + 0.34, ty - 0.22, 0.63), rot_deg=(0.0, 0.0, -14.0), mat_idx=9, bevel=0.008)
    bm_add_uv_sphere(bm_deco, radius=1.0, u_segments=12, v_segments=7, scale=(0.52, 0.44, 0.16), center=(3.15, 2.50, 0.12), rot_deg=(0.0, 0.0, 22.0), mat_idx=9)
    bm_add_box(bm_deco, size=(0.55, 0.55, 0.42), center=(3.55, 1.75, 0.21), rot_deg=(0.0, 0.0, 18.0), mat_idx=4, bevel=0.025)

    for bx, by, br in ((-1.40, 3.85, 0.52), (-0.85, 4.05, 0.38), (1.55, 3.80, 0.50), (2.15, 3.60, 0.36), (-3.85, 1.35, 0.44)):
        bm_add_icosphere(bm_deco, radius=br, subdivisions=2, scale=(1.1, 1.0, 0.85), center=(bx, by, br * 0.62), mat_idx=10)

    for px, py, pr in ((-3.45, -1.65, 0.22), (3.45, -1.70, 0.25), (3.85, -1.35, 0.15), (-3.80, -1.25, 0.16)):
        bm_add_icosphere(bm_deco, radius=pr, subdivisions=2, scale=(1.2, 0.9, 0.55), center=(px, py, pr * 0.35), mat_idx=3)

    for fx, fy, petal_mat in (
        (-3.30, -0.40, 11), (-3.55, -0.05, 13), (3.40, -0.35, 11), (3.70, 0.15, 13),
        (-2.25, 3.35, 11), (0.35, 3.85, 13), (2.65, 3.15, 11), (-2.60, -2.55, 13), (2.55, -2.65, 11),
    ):
        bm_add_cone(bm_deco, radius1=0.018, radius2=0.015, depth=0.18, segments=6, center=(fx, fy, 0.09), mat_idx=10)
        bm_add_icosphere(bm_deco, radius=0.055, subdivisions=1, scale=(1.0, 1.0, 0.55), center=(fx, fy, 0.19), mat_idx=12)
        for p_i in range(4):
            pa = p_i * math.pi * 0.5
            bm_add_icosphere(
                bm_deco, radius=0.052, subdivisions=1, scale=(1.15, 0.75, 0.40),
                center=(fx + 0.075 * math.cos(pa), fy + 0.075 * math.sin(pa), 0.185),
                rot_deg=(0.0, 0.0, math.degrees(pa)), mat_idx=petal_mat,
            )

    create_mesh_obj("stage_deco", bm_deco, mats, parent=root, smooth=True)

    create_empty("slot_parent_a", (-1.45, 0.55, 0.14), parent=root)
    create_empty("slot_parent_b", (1.45, 0.55, 0.14), parent=root)
    create_empty("slot_nest", (0.0, -0.55, 0.165), parent=root)

    return export_glb("lab_stage.glb", [root])


def build_all_egg_and_lab() -> None:
    build_egg()
    build_lab_stage()


if __name__ == "__main__":
    build_all_egg_and_lab()
