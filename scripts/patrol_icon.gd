extends RefCounted
## Quattro immagini condivise tra tutte le pattuglie, senza font o file esterni.
const RES := 96
static var _images := {}

class Marker extends Sprite3D:
	var actor: Avatar
	var awake_at := 0.0
	var key := -1

	func _process(_dt:float) -> void:
		var size := actor._man.size
		var head := actor._body.transform * actor._man.head
		if actor._man.head.is_zero_approx():
			var bent := actor.ext.size() > 3 and int(actor.ext[3]) >= 20
			head = Vector3.UP * (1.14 if bent else 1.57) * size
		# La posizione dell'osso segue anche accovacciamento e arrampicata.
		position = head + Vector3.UP * (0.32 * size + 0.06)
		var cam := get_viewport().get_camera_3d()
		if cam:
			var h := maxf(get_viewport().get_visible_rect().size.y, 1.0)
			# Il disegno occupa circa 20 px, indipendente dalla distanza.
			pixel_size = 56.0 / (96.0 * h * cam.get_camera_projection().y.y)

	func _physics_process(dt:float) -> void:
		awake_at -= dt
		if awake_at > 0.0: return
		awake_at = 0.105 + (actor.pid % 5) * 0.009
		var cam := get_viewport().get_camera_3d()
		if cam == null or actor.down or not actor.is_visible_in_tree() or cam.global_position.distance_to(global_position) > Bal.ICON_FAR or not cam.is_position_in_frustum(global_position):
			visible = false
			return
		# Il test di profondità copre il simbolo. Questo raggio nasconde anche
		# il caso in cui solo il simbolo spunterebbe sopra una parete.
		var head := actor._eyes.global_position
		var query := PhysicsRayQueryParameters3D.create(cam.global_position, head, 1 | 4)
		visible = get_world_3d().direct_space_state.intersect_ray(query).is_empty()

static func update(v:Avatar, social:String, chief:bool) -> void:
	if v._tag: v._tag.hide()
	var icon := v.get_node_or_null("PatrolIcon") as Marker
	if not icon:
		icon = Marker.new()
		icon.name = "PatrolIcon"
		icon.actor = v
		icon.fixed_size = true
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.no_depth_test = false
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		icon.shaded = false
		icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.pixel_size = 0.0005
		icon.offset = Vector2(0, 43)
		icon.visible = false
		v.add_child(icon)
	var key := int(social in ["trade","yield","friend","flee"]) + 2 * int(chief)
	if key == icon.key: return
	if not _images.has(key):
		_images[key] = ImageTexture.create_from_image(_draw(bool(key & 1),chief))
	icon.key = key
	icon.texture = _images[key]

## Poligoni su una griglia da 32 unità, sovracampionati per i bordi.
static func _fill(img:Image, color:Color, points:Array) -> void:
	var shape := PackedVector2Array()
	for i in range(0,points.size(),2):
		shape.append(Vector2(points[i],points[i+1]) * 3.0)
	var rect := Rect2(shape[0],Vector2.ZERO)
	for p in shape: rect=rect.expand(p)
	for y in range(floori(rect.position.y),ceili(rect.end.y)):
		for x in range(floori(rect.position.x),ceili(rect.end.x)):
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),shape): img.set_pixel(x,y,color)

static func _draw(flag:bool, chief:bool) -> Image:
	var pic := Image.create(RES,RES,false,Image.FORMAT_RGBA8)
	var ink := Color("181313")
	if flag:
		_fill(pic,Color("a39c90"),[6,9,8,9,8,30,6,30])
		_fill(pic,Color("d3cfc4"),[7,10,14,8,21,10,27,9,27,21,21,22,14,20,7,22])
		_fill(pic,Color("a9aba4"),[15,8.3,21,10,21,22,15,20.3])
		_fill(pic,Color("bdbbb1"),[7,20,14,18,14,20,7,22])
	else:
		_fill(pic,Color("a8937f"),[6,16,8,11,12,8,20,8,24,11,26,16,25,22,21,24,21,29,11,29,11,24,7,22])
		_fill(pic,Color("c2b5a3"),[7,16,9,11,12,8,19,8,23,11,24,16,21,22,18,24,11,23,7,21])
		_fill(pic,ink,[8,15,15,17,14,20,10,21,8,19])
		_fill(pic,ink,[24,15,17,17,18,20,22,21,24,19])
		_fill(pic,ink,[16,20,18,24,14,24])
		for x in [13.5,17.0]: _fill(pic,ink,[x,25,x+1.5,25,x+1.5,30,x,30])
	if chief:
		_fill(pic,Color("b3884f"),[9,1.5,13,4,16,1,19,4,23,1.5,21,6,11,6])
	# Bordo sottile e scuro, anche su calcite chiara.
	var out := pic.duplicate() as Image
	for y in range(RES):
		for x in range(RES):
			if pic.get_pixel(x,y).a > 0: continue
			for d in [Vector2i(-3,0),Vector2i(3,0),Vector2i(0,-3),Vector2i(0,3),Vector2i(2,2),Vector2i(-2,-2),Vector2i(2,-2),Vector2i(-2,2)]:
				var p:Vector2i=Vector2i(x,y)+d
				if p.x>=0 and p.x<RES and p.y>=0 and p.y<RES and pic.get_pixelv(p).a>0:
					out.set_pixel(x,y,Color("130f0eed"))
					break
	out.generate_mipmaps()
	return out
