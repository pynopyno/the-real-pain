extends "res://tests/meccaniche.gd"
## Raccolte e avvisi con le icone: somma, zaino pieno, messaggi di rete col simbolo; con --foto=1 anche le immagini.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; g.hud._black = 0.0; var H = g.hud; await w(0.3); H._got.clear(); H._msgs.clear()
	Net.granted.emit("piton", 2, -1); Net.granted.emit("piton", 1, -1); ok("si sommano", H._got.size() == 1 and H._got[0].n == 3, H._got)
	Net.granted.emit("cloth", 2, -1); Net.granted.emit("L0", 1, -1); Net.granted.emit("battery", 1, -1); ok("una riga per oggetto", H._got.size() == 4, H._got.size())
	H.say("Finite", "rope", true); Net.message.emit("heart|Bruna ha rianimato Tullio"); Net.message.emit("Testo | normale"); ok("simbolo dalla rete", H._msgs[-2][2] == "heart" and H._msgs[-2][0] == "Bruna ha rianimato Tullio"); ok("testo comune intatto", H._msgs[-1][2] == "" and H._msgs[-1][0] == "Testo | normale", H._msgs[-1])
	await w(0.5); if dev.a.has("foto"): await dev.shot("av_raccolto")
	await w(4.2); ok("poi spariscono", H._got.is_empty(), H._got.size()); H._msgs.clear()
	var had = p.have("wood"); Net.granted.emit("wood", 6000, -1); var yes = 0; var no = 0
	for r in H._got: if r.k == "wood": yes += 0 if r.no else r.n; no += r.n if r.no else 0
	ok("il resto a terra in rosso", yes + no == 6000 and no > 0 and yes == p.have("wood") - had, [yes, no, p.have("wood"), had])
	Net.place("drop", {"pos": g.gen.drop(p.global_position + p.global_basis * Vector3(0, 1, -1.3), 5.0), "items": {"piton": 3}, "dur": {}}); await w(0.3)
	for id in Net.objs: if Net.objs[id].data.get("items", {}).has("piton"): await aim(Net.objs[id].data.pos)
	await w(0.3); ok("nome e quanti", p.target.get("name", "") == "Picchetto ×3", p.target); if dev.a.has("foto"): await dev.shot("av_pieno")
	H._msgs.clear(); H._got.clear(); var i = 0
	for k in ["skull", "heart", "man", "door", "quiet", "up", "alert", "scroll", "lungs", "crate"]:
		H._msgs.append([k, 9.0, k, i % 3 == 2]); i += 1
	await w(0.2); if dev.a.has("foto"): await dev.shot("av_simboli")
	print("FALLITI ", fails); get_tree().quit()
