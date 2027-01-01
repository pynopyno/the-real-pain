extends "res://tests/meccaniche.gd"
## Eseguire esclusivamente su una copia di prova con profilo separato.
## godot --headless --path . -- --script=res://tests/test_patrouille_live.gd
class Lab:
	extends Node
	var player
	var enemies
	var hud
	var main
	var menu_open := false
	# Il display headless non cattura il puntatore.
	func input_ok() -> bool: return not menu_open

func _ready():
	await get_tree().process_frame
	if ProjectSettings.get_setting("application/config/name") == "The Real Pain":
		push_error("Usare la copia di collaudo con nome e profilo diversi.")
		get_tree().quit(1)
		return
	main.hero = Hero.new(Hero.create("Prova", "guerriero"))
	main.profile.credits = 100
	var net_err := Net.host(int(dev.a.get("port","51377")))
	if net_err != "":
		push_error(net_err)
		get_tree().quit(1)
		return
	Net.cloud = 3
	Net.start_expedition(1001, 0.25)
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player
	p.bot = {"x":1}
	p._safe = 1e6
	p.bag.grow(5)
	var lab := Lab.new()
	add_child(lab)
	lab.main = main
	lab.player = p
	lab.enemies = g.enemies
	lab.hud = g.hud
	var ui = g.parley
	ui.game = lab
	var a = g.enemies.raiders
	var npc := Node3D.new()
	add_child(npc)
	npc.global_position = p.global_position + Vector3.RIGHT * 1.4
	var id := 956001
	var group := {"awake":true,"social":"yield","men":[],"mood":1}
	var m := {"id":id,"pos":npc.global_position,"g":group,"hp":70.0,"job":"medico","race":1,"leader":true}
	group.men.append(m)
	npc.set_meta("social","yield")
	a.men[id] = m
	a.vis[id] = npc
	Net.send_state(p.state())
	var o: Vector3 = p.global_position + Vector3.UP*1.15
	p.target = ui.target(o,Vector3.RIGHT)
	ok("target di resa",p.target.get("id",0)==id,p.target)
	p._interact()
	ok("dialogo e autorità locale",ui._panel!=null and lab.menu_open and ui._data.get("state","")=="yield",ui._data)
	if ui._panel:
		ui._request("spare")
		ok("risparmiato e collaborativo",group.social=="friend" and group.mood==0)
		ui._show(true)
		ok("racconto del medico",ui._panel.find_children("*","Label",true,false).any(func(l): return "dita" in l.text))
		ui._show()
		var before = p.have("p_life")
		var price = main.camp.cost("p_life",1)
		var serial = ui._serial
		main.profile.credits=0
		ui._request("buy")
		ok("senza crediti niente prelievo",ui._serial==serial and not group.get("sold",false))
		main.profile.credits=100
		ui._request("buy")
		ok("credito addebitato, pozione ricevuta",main.profile.credits==100-price and p.have("p_life")==before+1)
		ui._result(id,ui._serial,{"stock":["p_life",1],"paid":true})
		ok("conferma duplicata ignorata",main.profile.credits==100-price and p.have("p_life")==before+1)
		ok("dialogo chiuso",not lab.menu_open and ui._panel==null)
		ui.open(id)
		ok("scorta esaurita",ui._data.get("sold",false))
		ui.close()
		group.sold=false
		ui.open(id)
		var old_ticket = ui._data.get("ticket",0)
		group.chat_until=0.0
		ui._process(0.0)
		ok("nuova minaccia chiude dialogo e sessione",not lab.menu_open and ui._id==0 and ui._sessions.is_empty())
		ui.open(id)
		ui._result(id,0,{"interrupted":old_ticket})
		ok("revoca tardiva non chiude altro dialogo",lab.menu_open and ui._id==id)
		group.social="hostile"
		ui._request("buy")
		ok("tregua spezzata blocca vendita",not group.sold and main.profile.credits==100-price)
		group.social="trade"
		m.pos+=Vector3.RIGHT*10
		ui.open(id)
		ok("fuori portata",ui._panel==null)
	a.men.erase(id)
	a.vis.erase(id)
	group.men.clear()
	ui.game = g
	npc.queue_free()
	lab.queue_free()
	Sfx.stop_loops()
	await get_tree().create_timer(.75).timeout
	main._drop_game()
	Net.leave()
	await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	print("PARLEY LIVE failed=",fails)
	get_tree().quit(1 if fails else 0)
