extends RefCounted
## Bilanciamento delle pattuglie, solo host. Dati di Hero letti, mai alterati.
const JOBS := ["guerriero","veterano","sciamano","bardo","medico","cuoco"]
const SOCIAL := ["hostile","trade","yield","friend","flee"]
const KIT := {
	"guerriero":["bandage","p_vigor","p_stone","ration"],
	"veterano":["bullets","shells","battery","bandage"],
	"sciamano":["p_mana","p_mana","p_life","exotic"],
	"bardo":["p_mana","p_vigor","bandage","ration"],
	"medico":["p_life","bandage","serum","bandage"],
	"cuoco":["meat","ration","ration","p_vigor"]
}
const ARMS := ["pistol","shotgun","staff","bow","crossbow","club","blade","spear","axe"]
const TRADE_CHANCE := 0.05
const FEUD_CHANCE := 0.055
const WEAPON_CHANCE := 0.025
const COATS := [Color("64483c"),Color("404e52"),Color("3c5650"),Color("564357"),Color("565a43"),Color("574736")]

static func roster(r:RandomNumberGenerator, n:int) -> Array:
	var jobs := []
	if n >= 3 and r.randf() < .72:
		jobs = ["guerriero","veterano","sciamano"]
		if n >= 6: jobs.append("medico")
	# Preferire reparti misti, ma lasciare spazio a coppie e bande insolite.
	while jobs.size() < n: jobs.append(JOBS[r.randi_range(0,JOBS.size()-1)])
	for i in range(jobs.size()-1,0,-1):
		var j := r.randi_range(0,i)
		var a: String = jobs[i]
		jobs[i] = jobs[j]
		jobs[j] = a
	return jobs

static func weapon(job:String, r:RandomNumberGenerator) -> String:
	match job:
		"guerriero": return ["club","spear","axe"][r.randi_range(0,2)]
		"veterano": return "pistol" if r.randf() < .65 else "shotgun"
		"sciamano": return "staff"
		"medico": return "pistol" if r.randf()<.65 else "bow"
		"bardo": return "bow" if r.randf()<.65 else "blade"
		_: return "blade" if r.randf()<.80 else "crossbow"

static func player_level(players: Dictionary) -> int:
	var total := 0
	var count := 0
	for p in players.values():
		if p.get("status","") in ["dead","out"]: continue
		var lv := clampi(int(p.get("pack",{}).get("lv",0)),0,900)
		total += lv if lv>0 else Bal.NOBODY
		count += 1
	return maxi(1,roundi(float(total)/count)) if count>0 else Bal.NOBODY

static func stats(m:Dictionary, progress:float, party:int) -> void:
	var f := clampf(progress,0,1)
	var race:Dictionary=Hero.race_at(m.race).fx
	m.level = maxi(1,roundi(lerpf(.42,1.0,f)*party))
	var experience := 1.0-exp(-float(m.level)/38.0)
	var base := Bal.SHAMAN_HP if m.wpn=="staff" else Bal.RAIDER_HP
	m.max_hp = roundf((base + race.get("hp",0.0)*.55 + (10.0 if m.job=="guerriero" else 0.0)) * (.68 + .34*f + .23*experience) * (1.09 if m.leader else 1.0))
	m.hp = m.max_hp
	m.ratio = lerpf(.36,.91,f)
	m.accuracy = lerpf(.76,1.07,f) + .08*experience
	m.speed = 1.0+race.get("speed",0.0)
	m.bands = 2 if m.job=="medico" else 1 if m.job in ["bardo","cuoco"] else 0
	m.aid = 0.0
	m.pressure = 0.0
	m.swing = 0.0
	m.flank = -1 if m.slot%2==1 else 1

static func damage(m:Dictionary,distance:float,spell:=-1) -> float:
	var k:String=m.wpn
	var raw:float
	if spell>=0:
		raw = [Bal.RUNES.r_fire.dmg,Bal.HEX_DMG[1],Bal.RUNES.r_slide.dmg][spell]
	elif Bal.MELEE.has(k):
		raw = Bal.MELEE[k].dmg
	elif Bal.RAIDER_ARROW.has(k):
		raw = Bal.RAIDER_ARROW[k] * 1.5      # le nostre frecce sono molto piu' forti: con una squadra intera si moriva in due colpi
	else:
		var w:Dictionary = Bal.WEAPONS[k]
		raw = w.dmg*w.pellets*(Player.falloff(w,distance) if w.has("full") else 1.0)
	var skill := clampf(1.0-exp(-float(m.get("level",1))/60.0),0,1)
	var share := float(m.get("ratio",.5))
	# Le armi pesanti non devono abbattere un esploratore sano in un colpo casuale.
	return minf(82.0,raw * share * lerpf(.88,1.0,skill))

static func loot(m:Dictionary,r:RandomNumberGenerator) -> Dictionary:
	var bag := {}
	var roll := r.randf()
	if roll < WEAPON_CHANCE: return {m.wpn:1}
	if roll < .20: return bag
	var stock:Array=KIT[m.job]
	var item:String=stock[r.randi_range(0,stock.size()-1)]
	if item in ["bullets","shells"]: item = "bullets" if m.wpn=="pistol" else "shells"
	if item=="bandage" and m.bands==0: item="ration"
	bag[item] = r.randi_range(2,4) if item=="bullets" else 1
	if m.leader and r.randf()<.28: bag["p_life"]=1
	return bag

static func last_stand(roll:float) -> String:
	if roll < .20: return "friend"
	if roll < .48: return "yield"
	if roll < .80: return "flee"
	return "hostile"

## 8 float come prima. Campo 7 contiene anche ruolo, capo, atteggiamento e livello.
static func pack(m:Dictionary) -> int:
	return ARMS.find(m.wpn) | (JOBS.find(m.job)<<4) | (int(m.leader)<<7) | (SOCIAL.find(m.g.social)<<8) | (clampi(m.level,1,900)<<11)

static func unpack(bits:int) -> Dictionary:
	return {"wpn":ARMS[clampi(bits&15,0,ARMS.size()-1)],"job":JOBS[clampi((bits>>4)&7,0,JOBS.size()-1)],
		"leader":bool(bits&128),"social":SOCIAL[clampi((bits>>8)&7,0,SOCIAL.size()-1)],"level":(bits>>11)&1023}
