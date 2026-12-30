extends Node
## Test automatici: attivi solo con argomenti dopo "--". Escluso dalla versione esportata.
var main: Node
var a := {}
var t := 0.0
var shots := 0
func _ready():
	for s in OS.get_cmdline_user_args():
		var kv = s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if a.has("name"): main.profile.name = a.name
	if a.has("color"): main.profile.color = int(a.color)
	if a.has("host"):
		main._do_host()
		if a.has("start"):
			await get_tree().create_timer(float(a.start)).timeout
			Net.start_expedition(int(a.get("seed", "1000")))
	elif a.has("join"): main._do_join(a.join)
	if a.has("script"):
		main.hero = Hero.new()      # le prove partono neutre; quello salvato nel profilo non si tocca
		var s = load(a.script).new(); s.main = main; s.dev = self; add_child(s)
func shot(n):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://%s.png" % n)
	print("shot ", n)
