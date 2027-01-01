class_name Segni
extends RefCounted
## Segni sulle pareti (tasto Y), dal disegno del committente: una sagoma per razza e mestiere, il colore dalla razza.
## Servono a ricordare dove si e' passati. Riflettono la luce che ricevono e non ne fanno: al buio non si vedono.
## Un Decal sulla roccia vera, senza urti. assets/segni.png = 24 sagome, 6 mestieri per 4 razze.

const ROW := [0, 2, 1, 3]                  ## razza (Body.NAMES: umano, goblin, troll, talpa) -> riga del foglio
## Oltre 1 apposta: rimandano la luce piu' della roccia, come un catarifrangente. Senza luce restano neri.
## Tinte scelte passando da palette() di post.gdshader, che sposta i verdi e spegne i rossi.
const TINT := [Color(1.15, 0.012, 0.012), Color(0.24, 0.90, 0.05), Color(0.90, 0.08, 0.70), Color(1.20, 0.60, 0.03)]
const STEPS := 6                           ## la mano lo stende un pezzo per volta, dall'alto
const DEEP := 0.7                          ## quanto entra nella parete: le facce della roccia non sono piane
static var _sheet: Image
static var _skins := {}                    ## sagoma -> {"color": [uno per passo], "normal", "orm"}

static func index(race: int, job: String) -> int:
	return ROW[Body.fix(race)] * 6 + maxi(0, Hero.JOBS.keys().find(job))

static func _skin(i: int) -> Dictionary:
	if _skins.has(i): return _skins[i]
	if _sheet == null: _sheet = (load("res://assets/segni.png") as Texture2D).get_image()
	if _sheet.is_compressed(): _sheet.decompress()
	var s := _sheet.get_width() / 6
	var grain := FastNoiseLite.new()
	grain.noise_type = FastNoiseLite.TYPE_CELLULAR
	grain.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	grain.frequency = 0.085
	grain.seed = i + 7
	var high := PackedFloat32Array()      # impasto in rilievo, a scaglie come nel disegno
	var cover := PackedFloat32Array()
	high.resize(s * s)
	cover.resize(s * s)
	for y in s:
		for x in s:
			var m := _sheet.get_pixel((i % 6) * s + x, (i / 6) * s + y).r
			var g := clampf(grain.get_noise_2d(x, y * 0.8) + 1.0, 0.0, 1.0)
			cover[y * s + x] = m
			high[y * s + x] = m * (0.35 + 0.65 * g)
	var full := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var bump := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var orm := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var k := y * s + x
			var h := high[k]
			var dx := high[y * s + mini(x + 1, s - 1)] - high[y * s + maxi(x - 1, 0)]
			var dy := high[mini(y + 1, s - 1) * s + x] - high[maxi(y - 1, 0) * s + x]
			var n := Vector3(-dx * 1.6, dy * 1.6, 1.0).normalized()
			var c := 0.62 + 0.38 * h
			full.set_pixel(x, y, Color(c, c, c, cover[k]))
			bump.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, cover[k]))
			orm.set_pixel(x, y, Color(1.0, 0.24 + 0.22 * (1.0 - h), 0.0, cover[k]))      # lucido: con la torcia manda riflessi
	var out := {"color": [], "normal": _tex(bump), "orm": _tex(orm)}
	for p in range(1, STEPS + 1):
		var part := full.duplicate() as Image
		if p < STEPS:
			for y in s:
				for x in s:
					var at := float(y) / s + 0.05 * sin(x * 0.11)
					var c := part.get_pixel(x, y)
					c.a *= 1.0 - smoothstep(float(p) / STEPS - 0.05, float(p) / STEPS + 0.03, at)
					part.set_pixel(x, y, c)
		out.color.append(_tex(part))
	_skins[i] = out
	return out

static func _tex(m: Image) -> ImageTexture:
	m.generate_mipmaps()
	return ImageTexture.create_from_image(m)

## d: {pos, n, race, job}. fresh: lo stanno facendo adesso, compare sotto la mano.
static func node(d: Dictionary, fresh: bool) -> Decal:
	var skin := _skin(index(d.race, d.job))
	var v := Decal.new()
	v.size = Vector3(Bal.TAG_SIZE, DEEP, Bal.TAG_SIZE)
	v.transform = Transform3D(frame(d.n), d.pos)
	v.texture_normal = skin.normal
	v.texture_orm = skin.orm
	v.modulate = TINT[Body.fix(d.race)]
	v.normal_fade = 0.25
	v.upper_fade = 0.6
	v.lower_fade = 0.6
	v.cull_mask = 1      # non le mani in prima persona
	v.distance_fade_enabled = true
	v.distance_fade_begin = 38.0
	v.distance_fade_length = 10.0
	v.texture_albedo = skin.color[0 if fresh else STEPS - 1]
	if fresh:
		v.ready.connect(func():
			var tw := v.create_tween()
			for i in range(1, STEPS):
				tw.tween_interval(Bal.TAG_TIME / STEPS)
				tw.tween_callback(func(): v.texture_albedo = skin.color[i]))
	return v

## Assi del segno su una parete: x a destra di chi guarda, y fuori dalla roccia, z in basso.
static func frame(n: Vector3) -> Basis:
	var up := Vector3.UP - n * n.y
	up = up.normalized() if up.length() > 0.05 else Vector3.FORWARD
	return Basis(up.cross(n), n, -up)

## Dove sta la mano al momento t (0..1): tre passate da un lato all'altro, scendendo.
static func stroke(t: float) -> Vector2:
	return Vector2(sin(t * PI * 3.0 - PI * 0.5), lerpf(0.42, -0.42, t)) * Vector2(0.34, 1.0) * Bal.TAG_SIZE
