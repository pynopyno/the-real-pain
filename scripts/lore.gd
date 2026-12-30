class_name Lore
extends RefCounted
## Oggetti da identificare (0.37, dal concept: Intelletto). Un'ampolla o un reperto si studia, e solo allora si sa cos'e'.
## Decide chi studia, sul suo PC: agli altri non serve saperlo.

## wit: effetto "lore" di chi studia. Restituisce {oggetto: quanti}.
static func reveal(k: String, wit: float, r := -1.0) -> Dictionary:
	if r < 0.0: r = randf()
	if k == "odd_brew":      # con piu' Intelletto se ne salvano due dosi
		var all: Array = Bal.POTIONS.keys() + ["acid", "acid"]
		return {all[randi() % all.size()]: 2 if r + wit > 0.85 else 1}
	r += wit
	if r < 0.25: return {"exotic": 1}      # si sbriciola
	if r < 0.60: return {Bal.WEAR_RARE[randi() % Bal.WEAR_RARE.size()]: 1}
	return {Bal.RELICS[randi() % Bal.RELICS.size()]: 1}

## Quanto ci vuole. Accanto al fuoco si vede meglio.
static func time(p: Player) -> float:
	return Bal.STUDY / (1.0 + p.hero.v("lore")) / (Bal.STUDY_LIT if p.can_cook() else 1.0)
