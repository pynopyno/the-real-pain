class_name PackView
extends Control
## Lo zaino di partenza di un giocatore, disegnato al campo: solo da guardare. Col mouse sopra si apre il riquadro (Tip).

var bag: Bag
var mine := false      ## il mio: ci si segna cio' che chiedono le mie missioni
var _z := 30.0
var _o := Vector2.ZERO

func _init(b: Bag, room: Vector2) -> void:
	bag = b
	custom_minimum_size = room
	mouse_filter = Control.MOUSE_FILTER_STOP
	Tip.on(self, _ask)
	if bag.cells.is_empty(): return
	var a := Vector2(INF, INF)
	var e := -a
	for c: Vector2i in bag.cells:
		a = a.min(Vector2(c))
		e = e.max(Vector2(c) + Vector2.ONE)
	_z = minf(46.0, minf(room.x / (e.x - a.x), room.y / (e.y - a.y)))
	_o = -a * _z

func _draw() -> void:
	var f: Font = get_theme_font("font", "Label")
	for c: Vector2i in bag.cells:
		var r := Rect2(_o + Vector2(c) * _z, Vector2.ONE * (_z - 2.0))
		draw_rect(r, Hud.NIGHT)
		draw_rect(r, Color(Hud.BONE, 0.22), false, 1.0)
	for s in bag.st.filter(func(q): return q.x != Bag.HELD):
		var r := Rect2(_o + Vector2(s.x, s.y) * _z, Vector2(Bag.size_of(s.k, s.r)) * _z - Vector2.ONE * 2.0)
		draw_rect(r, Hud.ROW)
		draw_rect(r, Color(Hud.BONE, 0.45), false, 1.0)
		Hud.draw_icon(self, s.k, r.get_center(), Bal.info(s.k).get("col", Hud.BONE), minf(r.size.x, r.size.y) / 52.0)
		if mine and Camp.asked(s.k): Hud.quest(self, r)
		if s.n > 1: draw_string(f, r.end - Vector2(_z * 2.0 + 3.0, 3.0), str(s.n), HORIZONTAL_ALIGNMENT_RIGHT, _z * 2.0, int(clampf(_z * 0.42, 11.0, 18.0)), Hud.BONE)

func _ask() -> Dictionary:
	var at := get_local_mouse_position()
	for s in bag.st.filter(func(q): return q.x != Bag.HELD):
		if Rect2(_o + Vector2(s.x, s.y) * _z, Vector2(Bag.size_of(s.k, s.r)) * _z).has_point(at): return {"k": s.k, "n": s.n, "d": s.d}
	return {}
