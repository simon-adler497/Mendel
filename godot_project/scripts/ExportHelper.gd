class_name ExportHelper
extends RefCounted
## Speichert die Reflexions- & Auswertungskarte als PNG:
## - Desktop: direkt via Viewport/Image.save_png(...) nach user:// (mit Pfad-Meldung)
## - Web-Export (HTML5 / iPad / Tablet): echter Browser-Download über JavaScriptBridge!


static func export_control_as_png(viewport: Viewport, target_control: Control, filename: String = "mendels_kreaturen_auswertung.png") -> Dictionary:
	if viewport == null:
		return {"ok": false, "message": "Kein Viewport verfügbar."}

	var img := viewport.get_texture().get_image()
	if img == null or img.is_empty():
		return {"ok": false, "message": "Bild konnte nicht aufgenommen werden."}

	# Zuschneiden auf die Auswertungskarte, falls sichtbar & im Bildbereich
	if target_control != null and target_control.is_visible_in_tree():
		var gr := target_control.get_global_rect()
		var scale_x := float(img.get_width()) / maxf(1.0, viewport.get_visible_rect().size.x)
		var scale_y := float(img.get_height()) / maxf(1.0, viewport.get_visible_rect().size.y)
		var crop := Rect2i(
			maxi(0, int(gr.position.x * scale_x)),
			maxi(0, int(gr.position.y * scale_y)),
			mini(img.get_width(), int(gr.size.x * scale_x)),
			mini(img.get_height(), int(gr.size.y * scale_y))
		)
		crop.size.x = mini(crop.size.x, img.get_width() - crop.position.x)
		crop.size.y = mini(crop.size.y, img.get_height() - crop.position.y)
		if crop.size.x > 100 and crop.size.y > 100:
			img = img.get_region(crop)

	if OS.has_feature("web"):
		var png_bytes := img.save_png_to_buffer()
		var b64 := Marshalls.raw_to_base64(png_bytes)
		var safe_name := filename.replace("\"", "").replace("'", "")
		var js := """
			(function() {
				var a = document.createElement('a');
				a.href = 'data:image/png;base64,%s';
				a.download = '%s';
				document.body.appendChild(a);
				a.click();
				document.body.removeChild(a);
			})();
		""" % [b64, safe_name]
		JavaScriptBridge.eval(js)
		return {"ok": true, "message": "PNG-Download im Browser gestartet (%s)!" % safe_name}
	else:
		var save_path := "user://%s" % filename
		var err := img.save_png(save_path)
		if err != OK:
			return {"ok": false, "message": "Fehler beim Speichern (Code %d)." % err}
		var abs_path := ProjectSettings.globalize_path(save_path)
		return {"ok": true, "message": "Gespeichert als PNG: %s" % abs_path}
