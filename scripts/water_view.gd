extends RefCounted
## Superfici continue indipendenti dallo streaming della roccia. UV.y in secondi di transito.
var lake_mat: ShaderMaterial
var wakes := PackedVector4Array()
var delay := 0.0
var cursor := 0

func _init(game: Game) -> void:
	var g := game.gen
	var mat := game.world.water_mat
	lake_mat = mat.duplicate()
	lake_mat.render_priority = -2
	mat.render_priority = -1
	lake_mat.set_shader_parameter("disc", true)
	for i in 4: wakes.append(Vector4(0,0,0,10))
	# le superfici si costruiscono avvicinandosi
	for l in g.lakes: game.later(l.pos, 90.0, _lake.bind(game, l))
	for r in g.flow.runs:
		var p: PackedVector3Array = r.p
		var pivot := p[p.size()/2]
		game.later(pivot, 82.0 + r.dist[-1], func(): _place(game, _sheet(r, pivot), mat, pivot, 82.0 + r.dist[-1]))
	var splash := ShaderMaterial.new()
	splash.render_priority = 1
	splash.shader = preload("res://shaders/impact_water.gdshader")
	splash.set_shader_parameter("tex", load("res://assets/tex/rock.png"))
	for h in g.flow.impacts:
		if h.v < 3.35: continue
		var up := Vector3.UP
		if h.hit == -2: up = g.normal(h.p,0.23)
		if up.length_squared() < 0.1: up = Vector3.UP
		game.later(h.p, 54.0, func(): _place(game, _splash(up, h.radius, h.v, h.hit >= 0), splash, h.p+up*0.035, 54))

func _lake(game: Game, l: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = l.rim.size()
	for i in count:
		for j in [-1, i, (i+1)%count]:
			var angle: float = TAU*j/count
			var p := Vector3.ZERO if j == -1 else Vector3(cos(angle),0,sin(angle))*float(l.rim[j])
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.0,1.0,0.0))
			st.set_uv(Vector2(p.x,p.z))
			st.set_uv2(Vector2(0.5, 0.0 if j == -1 else 1.0))
			st.add_vertex(p)
	_place(game, st.commit(), lake_mat, l.pos, 90)

static func _place(game: Game, mesh: Mesh, mat: Material, p: Vector3, limit: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = p
	m.extra_cull_margin = 1.5
	game.add_child(m)
	game._far.append([m,limit])

static func _sheet(r: Dictionary, origin: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: PackedVector3Array = r.p
	var lip: int = r.count-1
	var cols := 10 if r.push or r.spring else 6
	var time := 0.0
	for j in p.size():
		var a := p[maxi(j-1,0)]
		var b := p[mini(j+1,p.size()-1)]
		var across: Vector3 = r.side[j]
		var normal := across.cross(b-a).normalized()
		var width: Vector2 = r.banks[j]
		var dist: float = r.dist[j]
		if j > 0: time += 2.0 * (dist - r.dist[j-1]) / (r.speed[j] + r.speed[j-1])
		var flight := smoothstep(0.0,1.0,dist - r.dist[lip]) if r.drop else 0.0
		var fade := smoothstep(0.0,1.15,dist)
		if not r.drop: fade *= smoothstep(0.0,1.6,r.dist[-1]-dist)
		var froth := 1.0-smoothstep(0.05,1.3,r.dist[-1]-dist) if r.drop else 0.0
		for i in cols+1:
			var u := float(i)/cols
			var x := lerpf(-width.x, width.y, u)
			var curl := flight * (sin(u*18.0+time*2.0)*0.07 + sin(u*33.0-time)*0.048)
			var rel := p[j] - origin + across*x
			# L'orlo laterale scende verso la pietra, senza spigoli sospesi.
			var bank := width.x if x < 0.0 else width.y
			var edge := smoothstep(0.65,1.0,absf(x)/maxf(bank,0.01))
			rel.y -= (r.depth+0.12)*edge*(1.0-flight)
			rel += normal * curl
			st.set_normal(normal)
			st.set_uv(Vector2(u*(2.5 if r.push else 1.2),time))
			st.set_uv2(Vector2(u,froth))
			st.set_color(Color(clampf(r.speed[j]/5.0,0.1,1.0),fade,flight))
			st.add_vertex(rel)
			if i > 0 and j > 0:
				var k := j*(cols+1)+i
				for idx: int in [k-cols-2,k-cols-1,k,k-cols-2,k,k-1]: st.add_index(idx)
	return st.commit()

static func _splash(up: Vector3, radius: float, speed: float, lake: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var right := up.cross(Vector3.FORWARD if absf(up.z)<0.9 else Vector3.RIGHT).normalized()
	var along := up.cross(right)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(speed*1731)
	var power := clampf(speed/18.0,0.25,1.0)
	var span := radius * (2.7 if lake else 1.2)
	for i in range(-1,int(102*power)):
		var ang := rng.randf()*TAU
		var radial := Vector3(cos(ang),0,sin(ang))
		var phase := rng.randf()
		var rise := rng.randf_range(0.14,0.72)*power
		var size := rng.randf_range(0.006,0.026)
		for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var q := uv*2.0-Vector2.ONE
			st.set_uv(uv)
			if i < 0:
				st.set_color(Color(0,power,1.0 if lake else 0.0))
				st.set_uv2(Vector2.ZERO)
				st.set_normal(up)
				st.add_vertex((right*q.x+along*q.y)*span)
			else:
				st.set_color(Color(1,power,phase))
				st.set_uv2(Vector2(rise,radius*0.82))
				st.set_normal(radial)
				st.add_vertex((Vector3.UP*q.y*1.9+Vector3(-radial.z,0,radial.x)*q.x)*size)
	var mesh := st.commit()
	mesh.custom_aabb = mesh.get_aabb().grow(1.6)
	return mesh

# Quattro fronti circolari indipendenti. Restano nel punto di ingresso anche se il giocatore si muove.
func tick(dt: float, player: Player) -> void:
	var active := false
	for i in wakes.size():
		if wakes[i].w < 2.2:
			wakes[i].w += dt
			active = true
	delay -= dt
	if delay <= 0.0 and player != null and player.alive and player.water.x > 0.05:
		var v := player.velocity.length()
		if v > 0.32:
			var p := player.global_position
			wakes[cursor] = Vector4(p.x,p.y+player.water.x,p.z,0)
			cursor = (cursor+1)%4
			delay = clampf(0.9 / v,0.26,0.52)
			active = true
	if active:
		lake_mat.set_shader_parameter("waves",wakes)

