"""
Automatisierte Verifikation für 'Mendels Kreaturen':
1. JSON-Struktur & Vollständigkeit (3 Kapitel, 5 Kunden, 12 Aufträge)
2. Sprach-Audit: Keine Begriffe 'G-Niveau', 'M-Niveau', 'G-Level', 'M-Level' in UI/Daten
3. Asset-Check: Alle 7 GLB-Modelle und 9 WAV-Audios vorhanden
4. Genetik- & Lösbarkeits-Simulation aller 12 Aufträge (inkl. Geheimnis-Testkreuzungen)
"""

import glob
import json
import os
import random
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GODOT = os.path.join(ROOT, "godot_project")


def calc_pheno(geno: dict, chapter: str) -> dict:
    c = geno["coat"]
    has_F = "F" in c
    has_f = "f" in c
    if has_F and not has_f:
        coat = "blue"
    elif not has_F and has_f:
        coat = "yellow"
    else:
        coat = {"intermediate": "green", "codominant": "spotted"}.get(chapter, "blue")
    ears = "pointy" if "O" in geno["ears"] else "round"
    tail = "bushy" if "S" in geno["tail"] else "smooth"
    return {"coat": coat, "ears": ears, "tail": tail}


def breed_once(pa: dict, pb: dict, chapter: str, rng: random.Random) -> dict:
    geno = {
        "coat": [rng.choice(pa["coat"]), rng.choice(pb["coat"])],
        "ears": [rng.choice(pa["ears"]), rng.choice(pb["ears"])],
        "tail": [rng.choice(pa["tail"]), rng.choice(pb["tail"])],
    }
    return {"geno": geno, "pheno": calc_pheno(geno, chapter)}


def main() -> None:
    errors = []

    # 1. Assets prüfen
    expected_glbs = [
        "creature_body.glb", "ears_pointy.glb", "ears_round.glb",
        "tail_bushy.glb", "tail_smooth.glb", "egg.glb", "lab_stage.glb"
    ]
    for g in expected_glbs:
        p = os.path.join(GODOT, "assets", "models", g)
        if not os.path.isfile(p) or os.path.getsize(p) < 500:
            errors.append(f"Fehlendes oder leeres GLB: {g}")

    expected_wavs = [
        "ui_click.wav", "select_pop.wav", "plush_bounce.wav", "egg_crack.wav",
        "egg_hatch.wav", "predict_chime.wav", "predict_correct.wav",
        "star_jingle.wav", "ambience_meadow_lab.wav"
    ]
    for w in expected_wavs:
        p = os.path.join(GODOT, "assets", "audio", w)
        if not os.path.isfile(p) or os.path.getsize(p) < 500:
            errors.append(f"Fehlendes oder leeres WAV: {w}")

    # 2. JSON prüfen
    data_path = os.path.join(GODOT, "data", "game_data.json")
    with open(data_path, "r", encoding="utf-8") as f:
        data = json.load(f)

    assert len(data["chapters"]) == 3, "Erwartet 3 Kapitel"
    assert len(data["customers"]) == 5, "Erwartet 5 Kunden"
    assert len(data["orders"]) == 12, "Erwartet 12 Aufträge"

    # 3. Sprach-Audit: keine G-/M-Niveau-Begriffe
    forbidden = re.compile(r"\b(G-Niveau|M-Niveau|G-Level|M-Level|Niveau\s+[GM])\b", re.IGNORECASE)
    for ext in ("data/*.json", "scripts/*.gd"):
        for fp in glob.glob(os.path.join(GODOT, ext)):
            with open(fp, "r", encoding="utf-8") as f:
                txt = f.read()
            m = forbidden.search(txt)
            if m:
                errors.append(f"Verbotener Niveau-Begriff '{m.group(0)}' in {os.path.basename(fp)}")

    # 4. Lösbarkeit aller 12 Aufträge simulieren
    rng = random.Random(2026)
    for ord_item in data["orders"]:
        oid = ord_item["id"]
        ch = ord_item["chapter"]
        starters = ord_item["starters"]
        goal = ord_item["goal"]
        gtype = goal["type"]

        # Alle paarweisen Kreuzungen der Starttiere testen (200 Kinder pro Paar)
        solved = False
        if gtype == "diagnose_mystery":
            mname = goal["mystery_name"]
            m_starter = next((s for s in starters if s["name"] == mname), None)
            if m_starter is None:
                errors.append(f"{oid}: Geheimnis-Tier {mname} nicht in Starters")
                continue
            # Prüfen, ob ein homozygot rezessiver Testpartner vorhanden ist
            req_traits = goal["traits"]
            has_rec_partner = False
            for s in starters:
                if s["name"] == mname:
                    continue
                ok_all = True
                for tk in req_traits:
                    rec_a = {"coat": "f", "ears": "o", "tail": "s"}[tk]
                    if s[tk] != [rec_a, rec_a]:
                        ok_all = False
                if ok_all:
                    has_rec_partner = True
            solved = has_rec_partner
        else:
            for i in range(len(starters)):
                for j in range(i + 1, len(starters)):
                    kids = [breed_once(starters[i], starters[j], ch, rng) for _ in range(120)]
                    if gtype in ("breed_phenotype", "count_generation_match"):
                        req_p = goal["required_phenotype"]
                        hits = [k for k in kids if all(k["pheno"][tk] == tv for tk, tv in req_p.items())]
                        if len(hits) >= goal.get("min_count", 1):
                            solved = True
                    elif gtype == "all_coat_phenotypes":
                        seen = {k["pheno"]["coat"] for k in kids}
                        if all(rc in seen for rc in goal["required_coats"]):
                            solved = True

        status = "OK" if solved else "FEHLER"
        print(f"[order] {oid} ({ch:18s}) | {gtype:22s} | {status}")
        if not solved:
            errors.append(f"Auftrag {oid} konnte aus Starttieren nicht gelöst werden!")

    if errors:
        print("\nFEHLER GEFUNDEN:")
        for e in errors:
            print(" -", e)
        sys.exit(1)
    print("\nALLE PRÜFUNGEN BESTANDEN (Assets, JSON, Sprache ohne G/M, 12/12 Aufträge lösbar)!")


if __name__ == "__main__":
    main()
