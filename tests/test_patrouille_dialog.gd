extends SceneTree
## godot --headless --path . -s res://tests/test_patrouille_dialog.gd
var failed := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ui = load("res://scripts/patrouille_dialog.gd").new()
	var g := {"men":[], "awake":true, "social":"trade", "mood":0}
	var m := {"g":g,"id":10001,"hp":70.0,"job":"medico","race":1,"leader":true}
	g.men.append(m)
	check(ui.decide(1,m,"buy",0,0.0,true).has("error"),"niente acquisto senza colloquio")
	check(ui.decide(1,m,"ask",0,0.0,false).has("error"),"troppo lontano o fuori vista")
	var a: Dictionary = ui.decide(1,m,"ask",0,1.0,true)
	check(a.stock == ["p_life",1] and a.kin==1 and a.chief,"offerta specializzata")
	check(ui.decide(2,m,"ask",0,2.0,true).has("error"),"interlocutore occupato")
	check(ui.decide(2,m,"buy",a.ticket,2.0,true).has("error"),"un altro peer non può comprare")
	check(ui.decide(1,m,"buy",a.ticket,2.0,false).has("error"),"si ricontrolla la distanza")
	g.social="hostile"
	check(ui.decide(1,m,"buy",a.ticket,2.0,true).has("error"),"aggressione durante l'offerta")
	g.social="trade"
	check(ui.decide(1,m,"buy",a.ticket,26.0,true).has("error"),"offerta scaduta")
	a=ui.decide(2,m,"ask",0,27.0,true)
	check(ui.decide(2,m,"buy",a.ticket,28.0,true).paid,"acquisto confermato")
	check(ui.decide(2,m,"buy",a.ticket,28.0,true).has("error"),"nessun doppio invio")
	check(ui.decide(1,m,"ask",0,32.0,true).sold,"un solo acquisto nel gruppo")
	g.social="yield"
	g.sold=false
	a=ui.decide(1,m,"ask",0,33.0,true)
	check(ui.decide(1,m,"buy",a.ticket,34.0,true).has("error"),"non si compra da chi si arrende")
	check(ui.decide(1,m,"spare",a.ticket,34.0,true).state=="friend","tregua")
	check(ui.decide(1,m,"buy",a.ticket,35.0,true).paid,"commercia dopo la tregua")
	m.hp=0
	check(ui.decide(1,m,"ask",0,36.0,true).has("error"),"nessun dialogo con cadaveri")
	m.hp=80
	m.foe={"id":7}
	check(ui.decide(1,m,"ask",0,37.0,true).has("error"),"nessun dialogo in combattimento")
	m.foe={}
	g.sold=false
	a=ui.decide(1,m,"ask",0,38.0,true)
	g.chat_until=0.0
	check(ui.decide(1,m,"buy",a.ticket,39.0,true).has("error") and not g.sold,"revoca prima del prossimo frame")
	g.men.clear()
	ui.free()
	print("PARLEY checks=",checks," failed=",failed)
	quit(1 if failed else 0)
