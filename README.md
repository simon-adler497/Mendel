# 🧬 Mendels Kreaturen

Interaktives 3D-Genetik- und Zuchtspiel für den Biologieunterricht der **Klasse 8–10 (Realschule, deutschsprachige UI)**.

## Features
- **Modulares 3D-Plüsch-Monster-System** (Blender 5.3.1 → `.glb` + Godot 4.8 Compatibility-Renderer `gl_compatibility`)
  - Körper (`creature_body.glb`) mit Empty-Sockets (`socket_ears`, `socket_tail`, `socket_head_top`), austauschbaren Ohren (`ears_pointy`, `ears_round`), Schwänzen (`tail_bushy`, `tail_smooth`), 2-teiligem Ei (`egg.glb`) und Garten-Labor-Diorama (`lab_stage.glb`).
  - Prozeduraler **Plüsch-/Muster-Shader** (`shaders/plush_fur.gdshader`): Einfarbig (Blau `#2D7DD2` / Gelb `#F4C430`), Intermediär (Grün `#39A96B`) und Kodominant (Blau-Gelb gefleckt) mit barrierefreien Symbol-Badges (`●`, `★`, `◆`, `◐`, `▲`, `◯`, `✿`, `—`).
- **3 Kapitel & 12 kuratierte Aufträge** (+ Freies Labor mit eigenem Starttier-Builder):
  1. **Dominant-Rezessiv** (`F`/`f`, 6 Aufträge inkl. 1.–3. Mendelsche Regel & 2 Geheimnis-Tieren mit Testkreuzungs-Diagnose)
  2. **Intermediär** (`F¹`/`F²`, 3 Aufträge, freischaltbar nach 3 Aufträgen in Kap. 1)
  3. **Kodominant** (`Fᴮ`/`Fᴳ`, 3 Aufträge, freischaltbar nach 2 Aufträgen in Kap. 2)
  - Lehrkraft-Schalter *„Alle Kapitel freischalten (Lehrkraft)“* & *„Fortschritt zurücksetzen“* im Einstellungs-Popover (`⚙`).
- **Didaktische Module:**
  - Differenzierungsschalter **„Entdecker“** vs. **„Forscher“** in der Kopfzeile
  - 5 sympathische Bestellkunden-Avatare (2D-Vektor-Porträts) & 1–3 Sterne pro Auftrag
  - Wurfgrößen-Umschalter (`1 Ei`, `4er-Wurf`, `+20 Schnell`) & Performance-Archiv (max. 15 aktive 3D-Kreaturen)
  - Interaktives **Kreuzungsquadrat** (4 Felder & 16 Felder)
  - **Vorhersage-Frage** vor neuen Paarungen (inkl. Testkreuzungs-Hypothese bei Geheimnis-Tieren)
  - Grafischer **Stammbaum** (`P → F1 → F2`) mit Generationen-Übersprung-Erkennung
  - **Live-Statistik** (Erwartung vs. Realität)
  - **Reflexions- & Auswertungskarte** mit Desktop- & Browser-PNG-Export (`JavaScriptBridge`)
  - Prozedurale WAV-Sounds + 1-Klick-Mute-Button (`🔊`/`🔇`)

## Befehle

```powershell
# 1. Audio neu erzeugen
& "C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe" audio_scripts\generate_audio.py

# 2. Alle 7 Blender-GLBs neu exportieren
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python blender_scripts\build_all.py

# 3. Automatisierte Prüfungen ausführen
& "C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe" tests\verify_game_logic.py
& "F:\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path godot_project -- --smoke-test

# 4. Single-Threaded Web-Export bauen (für Browser, iPad & GitHub Pages)
& "F:\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path godot_project --export-release "Web" "../build/web/index.html"
```
