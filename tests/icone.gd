extends "res://tests/magia.gd"
## Le icone vengono dai modelli: si fa in una finestra, non --headless. Salva il foglio in user://icone.png.
func _ready():
	var t0 = Time.get_ticks_msec(); while ItemIcon.sheet == null and Time.get_ticks_msec() - t0 < 8000: await get_tree().process_frame
	ok("foglio pronto", ItemIcon.sheet != null, Time.get_ticks_msec() - t0); if ItemIcon.sheet == null: print("FALLITI ", fails); get_tree().quit(); return
	var im = ItemIcon.sheet.get_image(); var bad = []; im.save_png("user://icone.png")
	for k in ItemIcon.cells:
		var r = ItemIcon.cells[k]; var n = 0; var lum = 0.0
		for y in range(0, 128, 4): for x in range(0, 128, 4): var c = im.get_pixel(r.position.x + x, r.position.y + y); if c.a > 0.5: n += 1; lum += c.get_luminance()
		if n < 40 or lum / maxi(n, 1) < 0.10: bad.append([k, n, snappedf(lum / maxi(n, 1), 0.01)])
	ok("ogni icona e' piena e si legge", bad.is_empty(), bad); print("FALLITI ", fails); get_tree().quit()
