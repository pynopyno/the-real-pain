extends "res://tests/meccaniche.gd"
## Con finestra: schermata Tab con le sole tasche e con lo zaino, campo base con la nube spenta. --dove=cartella
func snap(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dev.a.dove + "/" + n + ".png")
func _ready():
	await get_tree().process_frame; main.profile.cloud = 3; main._do_host(); await w(0.4); await snap("za_campo"); Net.cloud = 3; Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0; await w(1); p.bag.add("cloth", 3); p.bag.add("wood", 1); g.hud.ui.toggle(); await w(0.3); await snap("za_tasche")
	p.craft(Bal.RECIPES.find_custom(func(r): return r.out == "pack")); p.bag.add("metal", 9); await w(0.3); await snap("za_zaino")
	p.doff(); g.hud.ui.toggle(); await w(0.4); for k in Net.objs: await aim(Net.objs[k].data.pos + Vector3.UP * 0.2)
	await w(0.5); await snap("za_terra"); get_tree().quit()
