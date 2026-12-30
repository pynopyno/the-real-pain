class_name Junk
## Tutto cio' che sta in terra e si rompe: modelli a pochi pezzi, cosa contengono, che rumore fanno.
## Nessun pezzo supera i 60 cm: lamiere e assi lunghe finivano dentro la roccia.

const T := Color(0, 0, 0, 0)            ## "colore da scegliere": ogni tipo ha le sue varianti
const STEEL := Color(0.36, 0.37, 0.39)
const DARK := Color(0.05, 0.05, 0.055)
const WOOD := Color(0.30, 0.20, 0.11)
const PALE := Color(0.62, 0.58, 0.48)

## tipo: [nome, rumore, colpi, raggio, {materiale: peso}, varianti di colore, pezzi]
## pezzo: [b scatola | c cilindro (raggio su, raggio giu', altezza) | s sfera (diametri), misure, posizione, giri in gradi, colore]
const KINDS := {
	# --- cantiere ---
	"bricks": ["Mattoni", "stone", 2, 0.30, {"metal": 1}, [Color(0.42, 0.17, 0.10), Color(0.36, 0.20, 0.14), Color(0.45, 0.26, 0.17)], [
		["b", Vector3(0.24, 0.08, 0.12), Vector3(-0.10, 0.04, 0.05), Vector3(0, 12, 0), T], ["b", Vector3(0.24, 0.08, 0.12), Vector3(0.14, 0.04, -0.06), Vector3(0, 70, 0), T],
		["b", Vector3(0.24, 0.08, 0.12), Vector3(0.0, 0.12, 0.0), Vector3(0, -28, 0), T], ["b", Vector3(0.13, 0.08, 0.12), Vector3(-0.16, 0.05, -0.17), Vector3(8, 40, 14), T]]],
	"block": ["Blocco forato", "stone", 2, 0.28, {"metal": 2, "powder": 1}, [Color(0.36, 0.36, 0.35), Color(0.30, 0.30, 0.31)], [
		["b", Vector3(0.40, 0.19, 0.035), Vector3(0, 0.095, 0.08), Vector3.ZERO, T], ["b", Vector3(0.40, 0.19, 0.035), Vector3(0, 0.095, -0.08), Vector3.ZERO, T],
		["b", Vector3(0.035, 0.19, 0.13), Vector3(-0.18, 0.095, 0), Vector3.ZERO, T], ["b", Vector3(0.035, 0.19, 0.13), Vector3(0, 0.095, 0), Vector3.ZERO, T], ["b", Vector3(0.035, 0.19, 0.13), Vector3(0.18, 0.095, 0), Vector3.ZERO, T]]],
	"cement": ["Sacco di cemento", "soft", 2, 0.34, {"cloth": 2, "powder": 2}, [Color(0.40, 0.36, 0.29), Color(0.34, 0.35, 0.36)], [
		["s", Vector3(0.56, 0.24, 0.38), Vector3(0, 0.10, 0), Vector3.ZERO, T], ["b", Vector3(0.10, 0.10, 0.34), Vector3(0.25, 0.09, 0), Vector3(0, 0, 12), T],
		["b", Vector3(0.24, 0.012, 0.20), Vector3(-0.02, 0.216, 0), Vector3.ZERO, Color(0.30, 0.08, 0.05)]]],
	"paint": ["Barattolo di vernice", "metal", 1, 0.2, {"metal": 3, "powder": 1}, [Color(0.55, 0.12, 0.06), Color(0.10, 0.26, 0.42), Color(0.62, 0.48, 0.10), Color(0.16, 0.36, 0.18)], [
		["c", Vector3(0.10, 0.10, 0.20), Vector3(0, 0.10, 0), Vector3.ZERO, STEEL], ["c", Vector3(0.104, 0.104, 0.09), Vector3(0, 0.10, 0), Vector3.ZERO, T],
		["c", Vector3(0.085, 0.085, 0.01), Vector3(0, 0.204, 0), Vector3.ZERO, T], ["s", Vector3(0.24, 0.03, 0.18), Vector3(0.14, 0.01, 0.05), Vector3.ZERO, T]]],
	"toolbox": ["Cassetta degli attrezzi", "metal", 2, 0.28, {"metal": 4, "parts": 3, "battery": 1}, [Color(0.50, 0.08, 0.05), Color(0.12, 0.20, 0.34), Color(0.50, 0.36, 0.06)], [
		["b", Vector3(0.44, 0.16, 0.20), Vector3(0, 0.08, 0), Vector3.ZERO, T], ["b", Vector3(0.46, 0.05, 0.22), Vector3(0, 0.185, 0), Vector3.ZERO, T],
		["b", Vector3(0.20, 0.025, 0.03), Vector3(0, 0.26, 0), Vector3.ZERO, DARK], ["b", Vector3(0.02, 0.06, 0.03), Vector3(0.09, 0.235, 0), Vector3.ZERO, DARK], ["b", Vector3(0.02, 0.06, 0.03), Vector3(-0.09, 0.235, 0), Vector3.ZERO, DARK],
		["b", Vector3(0.05, 0.05, 0.015), Vector3(0.12, 0.155, 0.108), Vector3.ZERO, STEEL], ["b", Vector3(0.05, 0.05, 0.015), Vector3(-0.12, 0.155, 0.108), Vector3.ZERO, STEEL]]],
	"spool": ["Bobina di cavo", "wood", 2, 0.28, {"parts": 3, "rubber": 2, "wood": 2}, [Color(0.55, 0.20, 0.05), Color(0.08, 0.08, 0.09), Color(0.10, 0.24, 0.42)], [
		["c", Vector3(0.23, 0.23, 0.035), Vector3(0, 0.018, 0), Vector3.ZERO, WOOD], ["c", Vector3(0.15, 0.15, 0.20), Vector3(0, 0.13, 0), Vector3.ZERO, T], ["c", Vector3(0.23, 0.23, 0.035), Vector3(0, 0.245, 0), Vector3.ZERO, WOOD],
		["c", Vector3(0.04, 0.04, 0.01), Vector3(0, 0.266, 0), Vector3.ZERO, DARK]]],
	"cone": ["Cono stradale", "plastic", 1, 0.22, {"rubber": 1}, [Color(0.75, 0.22, 0.04), Color(0.62, 0.15, 0.05)], [
		["b", Vector3(0.34, 0.03, 0.34), Vector3(0, 0.015, 0), Vector3.ZERO, T], ["c", Vector3(0.085, 0.13, 0.17), Vector3(0, 0.115, 0), Vector3.ZERO, T],
		["c", Vector3(0.055, 0.085, 0.11), Vector3(0, 0.255, 0), Vector3.ZERO, PALE], ["c", Vector3(0.022, 0.055, 0.13), Vector3(0, 0.375, 0), Vector3.ZERO, T]]],
	"helmet": ["Elmetto", "plastic", 1, 0.2, {"rubber": 2, "cloth": 1, "battery": 1}, [Color(0.68, 0.48, 0.06), Color(0.55, 0.55, 0.52), Color(0.56, 0.12, 0.06)], [
		["s", Vector3(0.28, 0.30, 0.32), Vector3(0, 0.03, 0), Vector3.ZERO, T], ["c", Vector3(0.16, 0.17, 0.02), Vector3(0, 0.03, -0.03), Vector3.ZERO, T], ["b", Vector3(0.03, 0.03, 0.26), Vector3(0, 0.175, 0), Vector3.ZERO, T],
		["c", Vector3(0.03, 0.03, 0.03), Vector3(0, 0.12, -0.15), Vector3(75, 0, 0), STEEL]]],
	"crate": ["Cassetta di legno", "wood", 2, 0.32, {"wood": 5, "metal": 1}, [Color(0.36, 0.24, 0.13), Color(0.28, 0.20, 0.13), Color(0.42, 0.30, 0.17)], [
		["b", Vector3(0.46, 0.02, 0.32), Vector3(0, 0.02, 0), Vector3.ZERO, T], ["b", Vector3(0.46, 0.08, 0.018), Vector3(0, 0.07, 0.155), Vector3.ZERO, T], ["b", Vector3(0.46, 0.08, 0.018), Vector3(0, 0.17, 0.155), Vector3(0, 0, 2), T],
		["b", Vector3(0.46, 0.08, 0.018), Vector3(0, 0.07, -0.155), Vector3.ZERO, T], ["b", Vector3(0.46, 0.08, 0.018), Vector3(0, 0.17, -0.155), Vector3(0, 0, -3), T],
		["b", Vector3(0.018, 0.20, 0.30), Vector3(0.22, 0.11, 0), Vector3.ZERO, T], ["b", Vector3(0.018, 0.20, 0.30), Vector3(-0.22, 0.11, 0), Vector3.ZERO, T]]],
	"boards": ["Tavolette spezzate", "wood", 1, 0.3, {"wood": 1}, [Color(0.34, 0.24, 0.14), Color(0.26, 0.21, 0.16), Color(0.40, 0.27, 0.14)], [
		["b", Vector3(0.44, 0.022, 0.09), Vector3(0, 0.012, 0.04), Vector3(0, 10, 0), T], ["b", Vector3(0.36, 0.022, 0.08), Vector3(0.03, 0.034, -0.03), Vector3(0, -34, 0), T], ["b", Vector3(0.28, 0.022, 0.09), Vector3(-0.06, 0.058, 0.02), Vector3(0, 64, 3), T]]],
	"elbow": ["Raccordi", "metal", 1, 0.24, {"metal": 1}, [Color(0.32, 0.17, 0.10), Color(0.34, 0.35, 0.36), Color(0.36, 0.24, 0.12)], [
		["c", Vector3(0.045, 0.045, 0.26), Vector3(0, 0.05, 0), Vector3(90, 30, 0), T], ["c", Vector3(0.06, 0.06, 0.05), Vector3(0.06, 0.06, 0.10), Vector3(90, 30, 0), T],
		["c", Vector3(0.045, 0.045, 0.16), Vector3(-0.06, 0.12, -0.11), Vector3.ZERO, T], ["c", Vector3(0.06, 0.06, 0.04), Vector3(-0.06, 0.20, -0.11), Vector3.ZERO, T], ["c", Vector3(0.05, 0.05, 0.05), Vector3(0.17, 0.028, -0.06), Vector3.ZERO, STEEL]]],
	"gas": ["Bombola", "metal", 2, 0.22, {"powder": 3, "metal": 2}, [Color(0.18, 0.30, 0.40), Color(0.50, 0.14, 0.07), Color(0.42, 0.42, 0.40)], [
		["c", Vector3(0.15, 0.15, 0.34), Vector3(0, 0.21, 0), Vector3.ZERO, T], ["c", Vector3(0.07, 0.15, 0.07), Vector3(0, 0.415, 0), Vector3.ZERO, T], ["c", Vector3(0.12, 0.14, 0.05), Vector3(0, 0.025, 0), Vector3.ZERO, DARK],
		["c", Vector3(0.03, 0.035, 0.05), Vector3(0, 0.47, 0), Vector3.ZERO, STEEL], ["b", Vector3(0.12, 0.02, 0.02), Vector3(0, 0.50, 0), Vector3.ZERO, STEEL]]],
	"ext": ["Estintore", "metal", 2, 0.2, {"powder": 3, "metal": 1, "rubber": 1}, [Color(0.55, 0.05, 0.03)], [
		["c", Vector3(0.085, 0.09, 0.36), Vector3(0, 0.09, 0), Vector3(90, 0, 0), T], ["s", Vector3(0.17, 0.17, 0.12), Vector3(0, 0.09, 0.18), Vector3.ZERO, T], ["b", Vector3(0.03, 0.05, 0.10), Vector3(0, 0.11, 0.27), Vector3.ZERO, DARK],
		["c", Vector3(0.018, 0.024, 0.24), Vector3(0.11, 0.03, 0.12), Vector3(90, 10, 0), DARK], ["b", Vector3(0.10, 0.012, 0.12), Vector3(0, 0.178, 0), Vector3.ZERO, PALE]]],
	"tiles": ["Piastrelle", "glass", 1, 0.24, {"powder": 1}, [Color(0.50, 0.52, 0.50), Color(0.20, 0.36, 0.40), Color(0.48, 0.40, 0.28)], [
		["b", Vector3(0.20, 0.016, 0.20), Vector3(0, 0.008, 0), Vector3(0, 8, 0), T], ["b", Vector3(0.20, 0.016, 0.20), Vector3(0.01, 0.025, 0), Vector3(0, 2, 0), T], ["b", Vector3(0.20, 0.016, 0.20), Vector3(-0.01, 0.042, 0.01), Vector3(0, 17, 0), T],
		["b", Vector3(0.12, 0.016, 0.16), Vector3(0.19, 0.012, 0.06), Vector3(4, 50, 0), T], ["b", Vector3(0.08, 0.016, 0.10), Vector3(-0.17, 0.010, -0.08), Vector3(0, 28, 5), T]]],
	# --- casa e plastica ---
	"bucket": ["Secchio di plastica", "plastic", 1, 0.2, {"rubber": 1}, [Color(0.08, 0.26, 0.50), Color(0.58, 0.10, 0.06), Color(0.10, 0.36, 0.20), Color(0.60, 0.46, 0.08)], [
		["c", Vector3(0.15, 0.11, 0.26), Vector3(0, 0.13, 0), Vector3.ZERO, T], ["c", Vector3(0.165, 0.165, 0.025), Vector3(0, 0.255, 0), Vector3.ZERO, T], ["c", Vector3(0.135, 0.135, 0.008), Vector3(0, 0.268, 0), Vector3.ZERO, DARK],
		["b", Vector3(0.012, 0.012, 0.20), Vector3(0.16, 0.17, 0), Vector3(35, 0, 0), STEEL]]],
	"jerry": ["Tanica", "plastic", 1, 0.22, {"rubber": 3, "powder": 1}, [Color(0.16, 0.24, 0.12), Color(0.52, 0.10, 0.05), Color(0.50, 0.48, 0.42)], [
		["b", Vector3(0.30, 0.32, 0.15), Vector3(0, 0.16, 0), Vector3.ZERO, T], ["b", Vector3(0.20, 0.03, 0.04), Vector3(0.03, 0.375, 0), Vector3.ZERO, T], ["b", Vector3(0.03, 0.06, 0.04), Vector3(0.11, 0.345, 0), Vector3.ZERO, T],
		["b", Vector3(0.03, 0.06, 0.04), Vector3(-0.05, 0.345, 0), Vector3.ZERO, T], ["c", Vector3(0.03, 0.03, 0.05), Vector3(-0.11, 0.345, 0), Vector3(0, 0, 20), DARK], ["b", Vector3(0.20, 0.20, 0.012), Vector3(0, 0.16, 0.078), Vector3(0, 0, 45), T]]],
	"basin": ["Bacinella", "plastic", 1, 0.26, {"rubber": 1}, [Color(0.55, 0.26, 0.38), Color(0.20, 0.42, 0.46), Color(0.56, 0.54, 0.48)], [
		["c", Vector3(0.24, 0.17, 0.13), Vector3(0, 0.065, 0), Vector3.ZERO, T], ["c", Vector3(0.255, 0.255, 0.02), Vector3(0, 0.13, 0), Vector3.ZERO, T], ["c", Vector3(0.215, 0.215, 0.006), Vector3(0, 0.142, 0), Vector3.ZERO, DARK]]],
	"suitcase": ["Valigia", "soft", 2, 0.32, {"cloth": 4, "clothes": 2, "bandage": 1}, [Color(0.28, 0.15, 0.07), Color(0.14, 0.18, 0.24), Color(0.30, 0.08, 0.08)], [
		["b", Vector3(0.52, 0.15, 0.36), Vector3(0, 0.075, 0), Vector3.ZERO, T], ["b", Vector3(0.53, 0.012, 0.37), Vector3(0, 0.085, 0), Vector3.ZERO, DARK], ["b", Vector3(0.04, 0.156, 0.366), Vector3(0.15, 0.075, 0), Vector3.ZERO, PALE],
		["b", Vector3(0.04, 0.156, 0.366), Vector3(-0.15, 0.075, 0), Vector3.ZERO, PALE], ["b", Vector3(0.14, 0.03, 0.03), Vector3(0, 0.075, 0.20), Vector3.ZERO, DARK]]],
	"radio": ["Radio", "plastic", 1, 0.22, {"parts": 4, "battery": 1}, [Color(0.10, 0.10, 0.11), Color(0.46, 0.09, 0.06), Color(0.42, 0.40, 0.34)], [
		["b", Vector3(0.36, 0.20, 0.11), Vector3(0, 0.10, 0), Vector3.ZERO, T], ["c", Vector3(0.065, 0.065, 0.02), Vector3(-0.10, 0.09, 0.056), Vector3(90, 0, 0), STEEL], ["c", Vector3(0.065, 0.065, 0.02), Vector3(0.10, 0.09, 0.056), Vector3(90, 0, 0), STEEL],
		["b", Vector3(0.18, 0.03, 0.01), Vector3(0, 0.172, 0.057), Vector3.ZERO, PALE], ["b", Vector3(0.24, 0.02, 0.03), Vector3(0, 0.245, 0), Vector3.ZERO, DARK], ["b", Vector3(0.008, 0.26, 0.008), Vector3(0.15, 0.32, -0.03), Vector3(0, 0, -24), STEEL]]],
	"tv": ["Televisore", "glass", 2, 0.32, {"parts": 5, "metal": 1}, [Color(0.09, 0.08, 0.08), Color(0.28, 0.18, 0.10)], [
		["b", Vector3(0.46, 0.36, 0.20), Vector3(0, 0.19, 0.06), Vector3.ZERO, T], ["b", Vector3(0.32, 0.26, 0.18), Vector3(0, 0.17, -0.12), Vector3.ZERO, T], ["b", Vector3(0.32, 0.26, 0.012), Vector3(-0.04, 0.20, 0.165), Vector3.ZERO, Color(0.10, 0.14, 0.14)],
		["c", Vector3(0.02, 0.02, 0.02), Vector3(0.18, 0.28, 0.165), Vector3(90, 0, 0), STEEL], ["c", Vector3(0.02, 0.02, 0.02), Vector3(0.18, 0.21, 0.165), Vector3(90, 0, 0), STEEL]]],
	"pot": ["Pentola", "metal", 1, 0.22, {"metal": 1}, [Color(0.36, 0.37, 0.38), Color(0.40, 0.12, 0.08), Color(0.10, 0.10, 0.11)], [
		["c", Vector3(0.15, 0.14, 0.15), Vector3(0, 0.075, 0), Vector3.ZERO, T], ["c", Vector3(0.158, 0.158, 0.012), Vector3(0, 0.15, 0), Vector3.ZERO, STEEL], ["c", Vector3(0.135, 0.135, 0.006), Vector3(0, 0.157, 0), Vector3.ZERO, DARK], ["b", Vector3(0.20, 0.018, 0.03), Vector3(0.24, 0.12, 0), Vector3(0, 0, 6), DARK]]],
	"boot": ["Scarpone", "soft", 1, 0.18, {"rubber": 3, "cloth": 2}, [Color(0.18, 0.11, 0.06), Color(0.08, 0.08, 0.09), Color(0.24, 0.24, 0.14)], [
		["b", Vector3(0.10, 0.03, 0.29), Vector3(0, 0.015, 0), Vector3.ZERO, DARK], ["b", Vector3(0.095, 0.075, 0.26), Vector3(0, 0.065, 0.01), Vector3.ZERO, T], ["b", Vector3(0.095, 0.16, 0.12), Vector3(0, 0.17, -0.07), Vector3.ZERO, T],
		["b", Vector3(0.06, 0.012, 0.09), Vector3(0, 0.107, 0.05), Vector3(-10, 0, 0), PALE]]],
	"chair": ["Sedia sfasciata", "wood", 2, 0.32, {"wood": 4, "cloth": 1}, [Color(0.30, 0.18, 0.09), Color(0.40, 0.31, 0.20)], [
		["b", Vector3(0.38, 0.03, 0.38), Vector3(0, 0.24, 0), Vector3(0, 0, 9), T], ["b", Vector3(0.035, 0.26, 0.035), Vector3(0.16, 0.13, 0.16), Vector3.ZERO, T], ["b", Vector3(0.035, 0.20, 0.035), Vector3(-0.16, 0.10, 0.16), Vector3.ZERO, T], ["b", Vector3(0.035, 0.26, 0.035), Vector3(0.16, 0.13, -0.16), Vector3.ZERO, T],
		["b", Vector3(0.035, 0.20, 0.035), Vector3(-0.16, 0.10, -0.16), Vector3.ZERO, T], ["b", Vector3(0.035, 0.28, 0.035), Vector3(0.17, 0.39, -0.17), Vector3(-7, 0, 0), T], ["b", Vector3(0.36, 0.07, 0.02), Vector3(0.02, 0.46, -0.19), Vector3(-7, 0, 14), T]]],
	"cushion": ["Cuscino", "soft", 1, 0.26, {"cloth": 1}, [Color(0.34, 0.10, 0.12), Color(0.14, 0.24, 0.26), Color(0.42, 0.34, 0.20)], [
		["s", Vector3(0.46, 0.17, 0.40), Vector3(0, 0.07, 0), Vector3.ZERO, T], ["b", Vector3(0.36, 0.05, 0.32), Vector3(0, 0.07, 0), Vector3.ZERO, T], ["b", Vector3(0.08, 0.10, 0.015), Vector3(0.10, 0.12, 0.07), Vector3(70, 30, 0), PALE]]],
	"umbrella": ["Lampada da tavolo", "glass", 1, 0.2, {"parts": 3, "cloth": 2}, [Color(0.50, 0.40, 0.24), Color(0.30, 0.42, 0.30), Color(0.46, 0.18, 0.12)], [
		["c", Vector3(0.09, 0.11, 0.03), Vector3(0, 0.015, 0), Vector3.ZERO, DARK], ["c", Vector3(0.014, 0.014, 0.20), Vector3(0.01, 0.12, 0), Vector3(0, 0, -6), STEEL], ["c", Vector3(0.08, 0.15, 0.15), Vector3(0.035, 0.28, 0), Vector3(0, 0, -14), T]]],
	# --- giocattoli ---
	"bear": ["Orsetto di pezza", "soft", 1, 0.2, {"cloth": 1}, [Color(0.36, 0.22, 0.11), Color(0.42, 0.34, 0.24), Color(0.44, 0.20, 0.24)], [
		["s", Vector3(0.20, 0.22, 0.17), Vector3(0, 0.12, 0), Vector3.ZERO, T], ["s", Vector3(0.18, 0.17, 0.16), Vector3(0.01, 0.28, 0.02), Vector3(0, 0, 8), T], ["s", Vector3(0.07, 0.07, 0.04), Vector3(0.08, 0.36, 0), Vector3.ZERO, T], ["s", Vector3(0.07, 0.07, 0.04), Vector3(-0.07, 0.365, 0), Vector3.ZERO, T],
		["s", Vector3(0.08, 0.06, 0.06), Vector3(0.01, 0.26, 0.10), Vector3.ZERO, PALE], ["b", Vector3(0.02, 0.02, 0.02), Vector3(0.045, 0.30, 0.095), Vector3.ZERO, DARK], ["b", Vector3(0.02, 0.02, 0.02), Vector3(-0.03, 0.30, 0.095), Vector3.ZERO, DARK],
		["s", Vector3(0.09, 0.08, 0.18), Vector3(0.09, 0.04, 0.11), Vector3(0, 20, 0), T], ["s", Vector3(0.09, 0.08, 0.18), Vector3(-0.09, 0.04, 0.11), Vector3(0, -20, 0), T], ["s", Vector3(0.07, 0.15, 0.07), Vector3(0.13, 0.15, 0.04), Vector3(-30, 0, 25), T], ["s", Vector3(0.07, 0.15, 0.07), Vector3(-0.13, 0.15, 0.04), Vector3(-30, 0, -25), T]]],
	"duck": ["Paperella", "plastic", 1, 0.16, {"rubber": 1}, [Color(0.72, 0.54, 0.06), Color(0.60, 0.44, 0.10)], [
		["s", Vector3(0.18, 0.13, 0.24), Vector3(0, 0.065, 0), Vector3.ZERO, T], ["s", Vector3(0.13, 0.13, 0.13), Vector3(0, 0.17, 0.06), Vector3.ZERO, T], ["b", Vector3(0.06, 0.02, 0.06), Vector3(0, 0.16, 0.135), Vector3.ZERO, Color(0.62, 0.20, 0.03)],
		["b", Vector3(0.018, 0.018, 0.018), Vector3(0.045, 0.195, 0.11), Vector3.ZERO, DARK], ["b", Vector3(0.018, 0.018, 0.018), Vector3(-0.045, 0.195, 0.11), Vector3.ZERO, DARK], ["s", Vector3(0.06, 0.06, 0.08), Vector3(0, 0.11, -0.12), Vector3(-35, 0, 0), T]]],
	"doll": ["Bambola", "plastic", 1, 0.2, {"cloth": 2, "rubber": 1}, [Color(0.42, 0.12, 0.20), Color(0.16, 0.26, 0.42), Color(0.36, 0.38, 0.16)], [
		["c", Vector3(0.045, 0.12, 0.17), Vector3(0, 0.05, 0.02), Vector3(82, 0, 0), T], ["s", Vector3(0.11, 0.11, 0.12), Vector3(0, 0.055, -0.13), Vector3.ZERO, Color(0.58, 0.44, 0.36)], ["s", Vector3(0.13, 0.08, 0.10), Vector3(0, 0.055, -0.17), Vector3.ZERO, Color(0.30, 0.18, 0.06)],
		["b", Vector3(0.03, 0.03, 0.13), Vector3(0.05, 0.025, 0.16), Vector3(0, 8, 0), Color(0.58, 0.44, 0.36)], ["b", Vector3(0.03, 0.03, 0.13), Vector3(-0.05, 0.025, 0.16), Vector3(0, -22, 0), Color(0.58, 0.44, 0.36)], ["b", Vector3(0.13, 0.025, 0.028), Vector3(0.11, 0.03, -0.04), Vector3(0, 25, 0), Color(0.58, 0.44, 0.36)],
		["b", Vector3(0.016, 0.012, 0.016), Vector3(0.025, 0.108, -0.115), Vector3.ZERO, DARK], ["b", Vector3(0.016, 0.012, 0.016), Vector3(-0.025, 0.108, -0.115), Vector3.ZERO, DARK]]],
	"robot": ["Robottino", "metal", 1, 0.18, {"parts": 3, "metal": 2}, [Color(0.38, 0.40, 0.42), Color(0.50, 0.12, 0.06), Color(0.14, 0.34, 0.38)], [
		["b", Vector3(0.05, 0.10, 0.07), Vector3(0.045, 0.05, 0), Vector3.ZERO, DARK], ["b", Vector3(0.05, 0.10, 0.07), Vector3(-0.045, 0.05, 0), Vector3.ZERO, DARK], ["b", Vector3(0.17, 0.15, 0.11), Vector3(0, 0.175, 0), Vector3.ZERO, T], ["b", Vector3(0.12, 0.09, 0.09), Vector3(0, 0.30, 0), Vector3(0, 14, 0), T],
		["b", Vector3(0.03, 0.025, 0.012), Vector3(0.04, 0.31, 0.045), Vector3(0, 14, 0), Color(0.70, 0.55, 0.12)], ["b", Vector3(0.03, 0.025, 0.012), Vector3(-0.02, 0.31, 0.058), Vector3(0, 14, 0), Color(0.70, 0.55, 0.12)], ["b", Vector3(0.035, 0.13, 0.04), Vector3(0.11, 0.18, 0.03), Vector3(-40, 0, 0), STEEL], ["b", Vector3(0.035, 0.13, 0.04), Vector3(-0.11, 0.17, 0), Vector3.ZERO, STEEL], ["c", Vector3(0.005, 0.005, 0.07), Vector3(0, 0.375, 0), Vector3.ZERO, STEEL]]],
	"truck": ["Camioncino", "wood", 1, 0.2, {"wood": 2, "metal": 1, "rubber": 1}, [Color(0.52, 0.12, 0.05), Color(0.10, 0.28, 0.44), Color(0.55, 0.42, 0.08)], [
		["b", Vector3(0.13, 0.03, 0.32), Vector3(0, 0.055, 0), Vector3.ZERO, DARK], ["b", Vector3(0.13, 0.11, 0.10), Vector3(0, 0.12, 0.11), Vector3.ZERO, T], ["b", Vector3(0.14, 0.08, 0.19), Vector3(0, 0.115, -0.05), Vector3(6, 0, 0), PALE], ["b", Vector3(0.11, 0.04, 0.012), Vector3(0, 0.145, 0.162), Vector3.ZERO, Color(0.12, 0.18, 0.20)],
		["c", Vector3(0.04, 0.04, 0.17), Vector3(0, 0.04, 0.10), Vector3(0, 0, 90), DARK], ["c", Vector3(0.04, 0.04, 0.17), Vector3(0, 0.04, -0.09), Vector3(0, 0, 90), DARK]]],
	"cubes": ["Cubi di legno", "wood", 1, 0.2, {"wood": 1}, [Color(0.48, 0.14, 0.08), Color(0.12, 0.30, 0.42)], [
		["b", Vector3(0.10, 0.10, 0.10), Vector3(0, 0.05, 0), Vector3(0, 20, 0), T], ["b", Vector3(0.10, 0.10, 0.10), Vector3(0.13, 0.05, 0.03), Vector3(0, -12, 0), Color(0.56, 0.44, 0.12)], ["b", Vector3(0.10, 0.10, 0.10), Vector3(0.05, 0.15, 0.01), Vector3(0, 38, 0), Color(0.16, 0.36, 0.18)], ["b", Vector3(0.10, 0.10, 0.10), Vector3(-0.10, 0.05, 0.15), Vector3(0, 55, 0), PALE]]],
	"ball": ["Pallone", "soft", 1, 0.16, {"rubber": 1}, [Color(0.50, 0.12, 0.06), Color(0.55, 0.53, 0.48), Color(0.12, 0.32, 0.42)], [
		["s", Vector3(0.24, 0.20, 0.24), Vector3(0, 0.09, 0), Vector3.ZERO, T], ["c", Vector3(0.121, 0.121, 0.025), Vector3(0, 0.09, 0), Vector3(20, 0, 14), PALE]]],
	# --- scorte: rare ---
	"aid": ["Cassetta medica", "plastic", 1, 0.22, {"bandage": 4, "cloth": 2}, [Color(0.60, 0.58, 0.52)], [
		["b", Vector3(0.32, 0.20, 0.13), Vector3(0, 0.10, 0), Vector3.ZERO, T], ["b", Vector3(0.12, 0.035, 0.012), Vector3(0, 0.10, 0.066), Vector3.ZERO, Color(0.60, 0.03, 0.02)], ["b", Vector3(0.035, 0.12, 0.012), Vector3(0, 0.10, 0.066), Vector3.ZERO, Color(0.60, 0.03, 0.02)], ["b", Vector3(0.12, 0.02, 0.03), Vector3(0, 0.215, 0), Vector3.ZERO, DARK]]],
	"ammo": ["Cassetta di munizioni", "metal", 2, 0.22, {"bullets": 3, "shells": 2, "powder": 2}, [Color(0.16, 0.19, 0.10)], [
		["b", Vector3(0.30, 0.17, 0.15), Vector3(0, 0.085, 0), Vector3.ZERO, T], ["b", Vector3(0.31, 0.03, 0.16), Vector3(0, 0.18, 0), Vector3.ZERO, T], ["b", Vector3(0.14, 0.02, 0.025), Vector3(0, 0.215, 0), Vector3.ZERO, STEEL], ["b", Vector3(0.16, 0.035, 0.008), Vector3(0, 0.10, 0.077), Vector3.ZERO, Color(0.58, 0.46, 0.10)]]],
	"fuse": ["Quadro elettrico", "metal", 2, 0.26, {"parts": 5, "battery": 1}, [Color(0.32, 0.34, 0.34), Color(0.24, 0.28, 0.22)], [
		["b", Vector3(0.34, 0.12, 0.44), Vector3(0, 0.06, 0), Vector3.ZERO, T], ["b", Vector3(0.28, 0.012, 0.36), Vector3(0, 0.122, 0), Vector3.ZERO, DARK], ["b", Vector3(0.04, 0.03, 0.10), Vector3(0.07, 0.135, 0.06), Vector3.ZERO, Color(0.56, 0.12, 0.05)], ["b", Vector3(0.04, 0.03, 0.10), Vector3(0, 0.135, 0.06), Vector3.ZERO, PALE],
		["b", Vector3(0.04, 0.03, 0.10), Vector3(-0.07, 0.135, 0.06), Vector3.ZERO, PALE], ["b", Vector3(0.18, 0.05, 0.10), Vector3(0, 0.03, -0.24), Vector3.ZERO, DARK]]],
	# --- pezzi piccoli, solo nei cumuli ---
	"can": ["", "metal", 1, 0.08, {}, [Color(0.45, 0.12, 0.08), Color(0.42, 0.41, 0.39), Color(0.12, 0.25, 0.32), Color(0.35, 0.18, 0.08)], [["c", Vector3(0.035, 0.035, 0.12), Vector3(0, 0.035, 0), Vector3(90, 0, 0), T], ["c", Vector3(0.030, 0.030, 0.124), Vector3(0, 0.035, 0), Vector3(90, 0, 0), STEEL]]],
	"bottle": ["", "glass", 1, 0.1, {}, [Color(0.08, 0.18, 0.09), Color(0.22, 0.13, 0.05), Color(0.35, 0.40, 0.38)], [["c", Vector3(0.042, 0.042, 0.17), Vector3(0, 0.042, 0), Vector3(90, 0, 0), T], ["c", Vector3(0.042, 0.016, 0.05), Vector3(0, 0.042, -0.11), Vector3(90, 0, 0), T], ["c", Vector3(0.016, 0.016, 0.07), Vector3(0, 0.042, -0.165), Vector3(90, 0, 0), T]]],
	"flask": ["", "plastic", 1, 0.1, {}, [Color(0.52, 0.30, 0.06), Color(0.14, 0.32, 0.46), Color(0.50, 0.50, 0.48)], [["b", Vector3(0.12, 0.17, 0.07), Vector3(0, 0.085, 0), Vector3.ZERO, T], ["c", Vector3(0.022, 0.03, 0.05), Vector3(0.02, 0.19, 0), Vector3.ZERO, PALE]]],
	"carton": ["", "soft", 1, 0.2, {}, [Color(0.32, 0.23, 0.14), Color(0.24, 0.18, 0.12)], [["b", Vector3(0.34, 0.20, 0.26), Vector3(0, 0.10, 0), Vector3.ZERO, T], ["b", Vector3(0.05, 0.004, 0.262), Vector3(0, 0.202, 0), Vector3.ZERO, PALE], ["b", Vector3(0.14, 0.008, 0.26), Vector3(0.21, 0.17, 0), Vector3(0, 0, -38), T]]],
	"bag": ["", "soft", 1, 0.26, {}, [Color(0.03, 0.03, 0.035), Color(0.05, 0.055, 0.06), Color(0.26, 0.26, 0.24), Color(0.06, 0.10, 0.16)], [["s", Vector3(0.50, 0.42, 0.46), Vector3(0, 0.15, 0), Vector3.ZERO, T], ["c", Vector3(0.09, 0.05, 0.10), Vector3(0.03, 0.39, 0), Vector3(0, 0, -14), T]]],
	"brick": ["", "stone", 1, 0.12, {}, [Color(0.42, 0.17, 0.10), Color(0.36, 0.20, 0.14), Color(0.40, 0.38, 0.35)], [["b", Vector3(0.22, 0.08, 0.11), Vector3(0, 0.04, 0), Vector3.ZERO, T]]],
	"rubble": ["", "stone", 1, 0.14, {}, [Color(0.34, 0.33, 0.31), Color(0.42, 0.38, 0.32)], [["b", Vector3(0.16, 0.10, 0.13), Vector3(0, 0.045, 0), Vector3(12, 20, 9), T], ["b", Vector3(0.09, 0.07, 0.08), Vector3(0.12, 0.03, 0.05), Vector3(0, 50, 20), T]]],
	"tire": ["", "soft", 1, 0.3, {}, [Color(0.03, 0.03, 0.03)], []],
}
## Assortimenti: ogni cumulo ne prende uno, cosi' due mucchi vicini non si somigliano.
const THEMES := [
	["brick", "brick", "rubble", "rubble", "boards", "cement", "block", "paint", "tiles", "elbow", "bucket", "helmet", "cone"],
	["bag", "bag", "carton", "carton", "can", "bottle", "flask", "pot", "boot", "cushion", "basin", "umbrella", "chair"],
	["bag", "can", "can", "bottle", "bottle", "flask", "jerry", "bucket", "tire", "crate", "boards", "carton"],
	["carton", "carton", "bag", "cubes", "ball", "duck", "truck", "doll", "cushion", "flask", "bear", "can"],
	["elbow", "elbow", "spool", "gas", "can", "radio", "tv", "boards", "rubble", "tire", "paint", "jerry"],
]
## Oggetti che stanno da soli: [tipo, peso]
const ALONE := {"bricks": 3, "block": 3, "cement": 3, "paint": 4, "toolbox": 2, "spool": 2, "cone": 3, "helmet": 3, "crate": 4, "boards": 4, "elbow": 3, "gas": 2, "ext": 2, "tiles": 2,
	"bucket": 5, "jerry": 3, "basin": 3, "suitcase": 3, "radio": 2, "tv": 2, "pot": 3, "boot": 3, "chair": 3, "cushion": 2, "umbrella": 2,
	"bear": 2, "duck": 2, "doll": 2, "robot": 2, "truck": 2, "cubes": 2, "ball": 2, "aid": 0.7, "ammo": 0.7, "fuse": 1}

static var PD := {}        ## tipo -> [vertici, normali, [colori per variante]], gia' srotolati per i thread

const PICK := ["stone", "shroom", "root"]      ## si raccolgono con E, non si rompono

static func info(k: String) -> Array:
	match k:
		"heap": return ["Rifiuti", "plastic", 2, 0.9, Bal.JUNK]
		"grass": return ["Erba alta", "leaf", 1, 0.7, {}]
		"bush": return ["Cespuglio", "leaf", 1, 0.5, {"cloth": 5, "wood": 1}]
		"stone": return ["Pietra", "stone", 1, 0.3, {"stone": 1}]
		"shroom": return ["Funghi di grotta", "leaf", 1, 0.35, {"fungus": 1}]
		"root": return ["Radici amare", "leaf", 1, 0.35, {"root": 1}]
	return KINDS[k]

static func bake() -> void:
	if not PD.is_empty(): return
	var out := {}
	for k in KINDS:
		var parts: Array = KINDS[k][6]
		var v := PackedVector3Array(); var n := PackedVector3Array()
		var spans := []
		if k == "tire":
			var t := ViewModel.torus(0.16, 0.29); t.rings = 11; t.ring_segments = 5
			spans.append([_add(t, Transform3D(Basis(), Vector3(0, 0.06, 0)), v, n), T])
		for p in parts:
			var r: Vector3 = p[3] * (PI / 180.0)
			var b := Basis.from_euler(r)
			var m: Mesh
			var q: Vector3 = p[1]
			match p[0]:
				"b": m = ViewModel.box(q)
				"c":
					var c := CylinderMesh.new(); c.top_radius = q.x; c.bottom_radius = q.y; c.height = q.z; c.radial_segments = 8; c.rings = 0
					m = c
				_:
					var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 7; s.rings = 3
					m = s
					b = b * Basis.from_scale(q)
			spans.append([_add(m, Transform3D(b, p[2]), v, n), p[4]])
		var cols := []
		for c: Color in KINDS[k][5]:
			var a := PackedColorArray(); a.resize(v.size())
			for s in spans:
				var x: Color = c if s[1] == T else s[1]
				for i in range(s[0].x, s[0].y): a[i] = Color(x.r, x.g, x.b, 0.0)
			cols.append(a)
		out[k] = [v, n, cols]
	PD = out

static func _add(m: Mesh, t: Transform3D, v: PackedVector3Array, n: PackedVector3Array) -> Vector2i:
	var from := v.size()
	var a := m.surface_get_arrays(0)
	var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for j in range(0, ix.size(), 3):      # facce piane, come il resto del gioco
		var q := [t * pv[ix[j]], t * pv[ix[j + 1]], t * pv[ix[j + 2]]]
		var c: Vector3 = (q[2] - q[0]).cross(q[1] - q[0])
		if c.length_squared() < 1e-14: continue
		c = c.normalized()
		for x: Vector3 in q: v.append(Vector3(x.x, maxf(x.y, 0.0), x.z)); n.append(c)      # niente sotto il pavimento
	return Vector2i(from, v.size())

## Che cosa esce da un oggetto fortunato. Uguale su ogni PC.
static func loot(D: Dictionary) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = hash([Net.seed_v, Net.level, "scavo", D.id])
	var tab: Dictionary = info(D.kind)[4]
	var tot := 0.0
	for k in tab: tot += tab[k]
	var x := g.randf() * tot
	for k in tab:
		x -= tab[k]
		if x <= 0.0: return {k: {"bullets": g.randi_range(6, 14), "shells": g.randi_range(3, 6), "fungus": g.randi_range(1, 3), "root": g.randi_range(1, 2)}.get(k, 1)}
	return {}

static func lucky(g: CaveGen, id: int, kind: String) -> bool:
	if kind in PICK: return true
	if info(kind)[4].is_empty(): return false
	return (hash([g.seed_v, g.level, id]) & 0xffff) / 65536.0 < Bal.LOOTS[Net.loot]
