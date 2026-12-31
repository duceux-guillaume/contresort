extends SceneTree
## Synthétise les effets sonores et les musiques (compositions originales).
## Lancement : ./contresort.sh dessiner-sons   (ffmpeg convertit ensuite les musiques en ogg)

const SR := 32000
const TABLE := 2048
var tables := {}
var cache := {}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 7
	tables.violon = _table([1.0, 0.55, 0.4, 0.25, 0.18, 0.12, 0.08, 0.05])
	tables.pad = _table([1.0, 0.35, 0.2, 0.08, 0.05])
	tables.basse = _table([1.0, 0.7, 0.45, 0.3, 0.2, 0.12, 0.08])
	tables.pur = _table([1.0])
	if "--accord" in OS.get_cmdline_user_args():
		_check_tuning()
		quit()
		return
	_effects()
	_arena_effects()
	_survival_effects()
	_move_effects()
	if _wanted("res://assets/musique/combat.ogg"):
		_combat()
	if _wanted("res://assets/musique/menu.ogg"):
		_menu()
	quit()


## Mesure la hauteur réelle des instruments par autocorrélation. Écart en centièmes de demi-ton.
func _check_tuning() -> void:
	for inst: String in ["harpe", "violon", "basse", "cloche"]:
		for midi: int in [50, 69, 81, 89]:
			var f := 440.0 * pow(2.0, (midi - 69.0) / 12.0)
			var s := _render(inst, f, 0.5)
			var best := -INF
			var at := 0.0
			for cents in range(-100, 101, 4):
				var lag := 6.0 * SR / (f * pow(2.0, cents / 1200.0))
				var sum := 0.0
				var e0 := 0.0
				var e1 := 0.0
				for i in 3000:
					var x := 2000 + i + lag
					var y := lerpf(s[int(x)], s[int(x) + 1], x - int(x))
					sum += s[2000 + i] * y
					e0 += s[2000 + i] * s[2000 + i]
					e1 += y * y
				sum /= sqrt(e0 * e1)   # sans quoi l'extinction de la note fausse la mesure
				if sum > best:
					best = sum
					at = cents
			print("%s %d : %+d centièmes" % [inst, midi, at])


func _table(harmonics: Array) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(TABLE)
	for i in TABLE:
		var v := 0.0
		for h in harmonics.size():
			v += harmonics[h] * sin(TAU * (h + 1) * i / TABLE)
		t[i] = v * 0.5
	return t


# --- Effets sonores -------------------------------------------------------

## Couche de son : sinus glissant de f0 à f1, plus du bruit filtré.
## o : dur, f0, f1, vol, noise, cut (0..1, douceur du bruit), wave, vib, att, pow (vitesse d'extinction), fm, at (début)
func _layer(out: PackedFloat32Array, o: Dictionary) -> void:
	var dur: float = o.get("dur", 0.3)
	var n := int(dur * SR)
	var start := int(o.get("at", 0.0) * SR)
	if out.size() < start + n:
		out.resize(start + n)
	var f0: float = o.get("f0", 0.0)
	var f1: float = o.get("f1", f0)
	var vol: float = o.get("vol", 0.5)
	var noise: float = o.get("noise", 0.0)
	var cut: float = o.get("cut", 0.5)
	var vib: float = o.get("vib", 0.0)
	var att: float = o.get("att", 0.003)
	var power: float = o.get("pow", 2.0)
	var fm: float = o.get("fm", 0.0)
	var ratio: float = o.get("ratio", 1.41)
	var tab: PackedFloat32Array = tables[o.get("wave", "pur")]
	var ph := 0.0
	var low := 0.0
	for i in n:
		var k := float(i) / n
		var sec := float(i) / SR
		var env := pow(1.0 - k, power) * minf(1.0, sec / att)
		var v := 0.0
		if f0 > 0.0:
			var f := f0 * pow(f1 / f0, k) * (1.0 + vib * sin(sec * 60.0))
			ph = fposmod(ph + f / SR, 1.0)
			var p := ph
			if fm > 0.0:
				p = fposmod(ph + fm * (1.0 - k) * sin(TAU * f0 * ratio * sec) / TAU, 1.0)
			v = tab[int(p * TABLE)]
		if noise > 0.0:
			low += (rng.randf_range(-1.0, 1.0) - low) * cut
			v += low * noise
		out[start + i] += v * env * vol


## Un son existant n'est refait qu'avec --tout : tes remplacements sont à l'abri.
func _wanted(path: String) -> bool:
	return "--tout" in OS.get_cmdline_user_args() or not FileAccess.file_exists(path)


func _sfx(name: String, layers: Array, peak := 0.8) -> void:
	if not _wanted("res://assets/sons/%s.wav" % name):
		return
	var out := PackedFloat32Array()
	for l: Dictionary in layers:
		_layer(out, l)
	_save("res://assets/sons/%s.wav" % name, out, out, peak, false)


func _effects() -> void:
	_sfx("mortel", [{"dur": 0.42, "f0": 1900, "f1": 160, "wave": "basse", "vol": 0.5, "fm": 1.5},
		{"dur": 0.3, "noise": 1.0, "cut": 0.7, "vol": 0.6, "pow": 3.0}, {"dur": 0.25, "f0": 140, "f1": 50, "vol": 0.8}])
	_sfx("nuisance", [{"dur": 0.2, "f0": 620, "f1": 1050, "vib": 0.05, "vol": 0.5}, {"dur": 0.18, "noise": 1.0, "cut": 0.3, "vol": 0.4}], 0.5)
	_sfx("renvoi", [{"dur": 0.9, "f0": 1318, "fm": 2.0, "ratio": 2.76, "vol": 0.6}, {"dur": 0.8, "f0": 1976, "fm": 1.0, "ratio": 3.5, "vol": 0.35, "at": 0.03},
		{"dur": 0.3, "f0": 300, "f1": 2400, "wave": "basse", "vol": 0.35}, {"dur": 0.15, "noise": 1.0, "cut": 0.8, "vol": 0.6, "pow": 4.0}, {"dur": 0.25, "f0": 180, "f1": 60, "vol": 0.7}], 0.9)
	_sfx("protection", [{"dur": 0.18, "f0": 520, "f1": 880, "vol": 0.4, "att": 0.02}, {"dur": 0.18, "f0": 780, "f1": 1320, "vol": 0.25, "att": 0.03}], 0.35)
	_sfx("blocage", [{"dur": 0.28, "f0": 340, "f1": 250, "fm": 3.0, "ratio": 1.73, "vol": 0.6}, {"dur": 0.1, "noise": 1.0, "cut": 0.4, "vol": 0.7}], 0.7)
	_sfx("impact", [{"dur": 0.22, "noise": 1.0, "cut": 0.25, "vol": 0.9, "pow": 3.0}, {"dur": 0.18, "f0": 160, "f1": 60, "vol": 0.6}], 0.55)
	_sfx("impact_leger", [{"dur": 0.09, "noise": 1.0, "cut": 0.35, "vol": 0.8, "pow": 3.0}], 0.25)
	_sfx("collision", [{"dur": 1.1, "noise": 1.0, "cut": 0.12, "vol": 1.6, "pow": 2.5}, {"dur": 0.9, "f0": 110, "f1": 32, "vol": 1.0}, {"dur": 0.8, "f0": 880, "f1": 220, "fm": 4.0, "vol": 0.3}], 0.95)
	_sfx("explosion", [{"dur": 0.9, "noise": 1.0, "cut": 0.18, "vol": 1.5, "pow": 2.5}, {"dur": 0.6, "f0": 130, "f1": 35, "vol": 1.0}], 0.95)
	_sfx("mort", [{"dur": 0.7, "f0": 740, "f1": 70, "wave": "basse", "vib": 0.06, "vol": 0.5}, {"dur": 0.35, "noise": 1.0, "cut": 0.4, "vol": 0.8, "pow": 3.0},
		{"dur": 1.0, "f0": 146.8, "fm": 2.5, "ratio": 1.4, "vol": 0.5}], 0.9)
	_sfx("saut", [{"dur": 0.12, "f0": 260, "f1": 560, "vol": 0.5}], 0.25)
	_sfx("saut_mural", [{"dur": 0.13, "f0": 330, "f1": 700, "vol": 0.5}, {"dur": 0.05, "noise": 1.0, "cut": 0.4, "vol": 0.4}], 0.28)
	_sfx("atterrit", [{"dur": 0.08, "f0": 130, "f1": 70, "vol": 0.6}, {"dur": 0.05, "noise": 1.0, "cut": 0.15, "vol": 0.6}], 0.22)
	_sfx("dash", [{"dur": 0.22, "noise": 1.0, "cut": 0.3, "vol": 0.9, "att": 0.03}, {"dur": 0.2, "f0": 240, "f1": 620, "vol": 0.25, "att": 0.02}], 0.45)
	_sfx("choc", [{"dur": 0.16, "f0": 240, "f1": 95, "vol": 0.8, "vib": 0.1}, {"dur": 0.05, "noise": 1.0, "cut": 0.3, "vol": 0.5}], 0.55)
	_sfx("contre", [{"dur": 0.35, "f0": 420, "fm": 3.0, "ratio": 1.93, "vol": 0.6}, {"dur": 0.2, "f0": 170, "f1": 70, "vol": 0.7}, {"dur": 0.08, "noise": 1.0, "cut": 0.5, "vol": 0.5}], 0.7)
	_sfx("contre_parfait", [{"dur": 0.7, "f0": 988, "fm": 2.5, "ratio": 2.4, "vol": 0.6}, {"dur": 0.35, "f0": 200, "f1": 50, "vol": 0.9}, {"dur": 0.25, "noise": 1.0, "cut": 0.5, "vol": 0.7, "pow": 3.0}], 0.9)
	_sfx("othisi", [{"dur": 0.28, "noise": 1.0, "cut": 0.2, "vol": 1.0, "att": 0.02}, {"dur": 0.2, "f0": 300, "f1": 110, "vol": 0.4}], 0.5)
	var ice := []
	for f: float in [2093.0, 2637.0, 3136.0, 3951.0]:
		ice.append({"dur": 0.55, "f0": f, "fm": 0.8, "ratio": 2.9, "vol": 0.25, "at": ice.size() * 0.025})
	_sfx("pagos", ice, 0.5)
	_sfx("degel", [{"dur": 0.2, "noise": 1.0, "cut": 0.9, "vol": 0.6, "pow": 4.0}, {"dur": 0.15, "f0": 2400, "f1": 1200, "fm": 2.0, "vol": 0.3}], 0.4)
	_sfx("recharge", [{"dur": 0.12, "f0": 988, "vol": 0.4}, {"dur": 0.25, "f0": 1480, "vol": 0.4, "at": 0.06}], 0.22)
	_sfx("aigis_brise", [{"dur": 0.6, "f0": 1568, "fm": 4.0, "ratio": 1.37, "vol": 0.5}, {"dur": 0.4, "noise": 1.0, "cut": 0.8, "vol": 0.7, "pow": 3.0}], 0.75)
	_sfx("echange", [{"dur": 0.4, "f0": 400, "f1": 1400, "vib": 0.12, "vol": 0.5}, {"dur": 0.4, "f0": 1400, "f1": 400, "vib": 0.12, "vol": 0.5}], 0.6)
	_sfx("portail", [{"dur": 0.35, "f0": 220, "f1": 660, "fm": 3.0, "ratio": 0.5, "vol": 0.5, "att": 0.03}], 0.4)
	_sfx("rebond", [{"dur": 0.16, "f0": 880, "f1": 1100, "fm": 1.5, "vol": 0.5}], 0.5)
	_sfx("coffre", [{"dur": 0.4, "f0": 784, "fm": 0.7, "ratio": 3.0, "vol": 0.4}, {"dur": 0.5, "f0": 1175, "fm": 0.7, "ratio": 3.0, "vol": 0.4, "at": 0.09}], 0.4)
	var gift := []
	for f: float in [587.3, 740.0, 880.0, 1174.7]:
		gift.append({"dur": 0.4, "f0": f, "fm": 0.8, "ratio": 2.0, "vol": 0.4, "at": gift.size() * 0.06})
	_sfx("coffre_ouvert", gift, 0.6)
	_sfx("manche", [{"dur": 1.6, "f0": 146.8, "fm": 3.0, "ratio": 1.4, "vol": 0.6}, {"dur": 1.2, "f0": 220, "fm": 2.0, "ratio": 1.4, "vol": 0.3}], 0.6)
	_sfx("debut", [{"dur": 0.6, "f0": 293.7, "wave": "violon", "vol": 0.4}, {"dur": 0.6, "f0": 440, "wave": "violon", "vol": 0.4}, {"dur": 0.6, "f0": 587.3, "wave": "violon", "vol": 0.4}, {"dur": 0.3, "f0": 120, "f1": 45, "vol": 1.0}], 0.8)
	_sfx("fin_manche", [{"dur": 0.5, "f0": 440, "wave": "violon", "vol": 0.35}, {"dur": 0.8, "f0": 587.3, "wave": "violon", "vol": 0.35, "at": 0.14}, {"dur": 0.8, "f0": 740, "wave": "violon", "vol": 0.3, "at": 0.14}], 0.6)
	var win := []
	for nt: Array in [[293.7, 0.0], [370.0, 0.13], [440.0, 0.26], [587.3, 0.39], [440.0, 0.65], [587.3, 0.78], [740.0, 0.78], [880.0, 0.78], [146.8, 0.78]]:
		win.append({"dur": 1.6 if nt[1] > 0.7 else 0.35, "f0": nt[0], "wave": "violon", "vol": 0.35, "at": nt[1], "pow": 1.3})
	_sfx("victoire", win, 0.8)
	_sfx("menu", [{"dur": 0.05, "f0": 880, "vol": 0.4}], 0.2)
	_sfx("valider", [{"dur": 0.08, "f0": 740, "vol": 0.4}, {"dur": 0.16, "f0": 1108.7, "vol": 0.4, "at": 0.06}], 0.3)
	_sfx("retour", [{"dur": 0.08, "f0": 660, "vol": 0.4}, {"dur": 0.14, "f0": 440, "vol": 0.4, "at": 0.06}], 0.3)
	_sfx("bug", [{"dur": 0.1, "f0": 1000, "vol": 0.4}, {"dur": 0.1, "f0": 1000, "vol": 0.4, "at": 0.14}], 0.35)


func _move_effects() -> void:
	_sfx("rebord", [{"dur": 0.07, "f0": 300, "f1": 190, "vol": 0.5}, {"dur": 0.05, "noise": 1.0, "cut": 0.3, "vol": 0.7}], 0.35)
	_sfx("plongeon", [{"dur": 0.25, "f0": 120, "f1": 45, "vol": 1.0}, {"dur": 0.15, "noise": 1.0, "cut": 0.15, "vol": 1.0}], 0.6)
	_sfx("glissade", [{"dur": 0.32, "noise": 1.0, "cut": 0.45, "vol": 0.8, "att": 0.03, "pow": 1.3}, {"dur": 0.25, "f0": 420, "f1": 200, "vol": 0.2}], 0.42)


func _arena_effects() -> void:
	_sfx("assomme", [{"dur": 0.35, "f0": 150, "f1": 42, "vol": 1.0}, {"dur": 0.16, "noise": 1.0, "cut": 0.3, "vol": 1.1, "pow": 3.0}, {"dur": 0.5, "f0": 1250, "f1": 1180, "fm": 1.2, "ratio": 2.7, "vib": 0.03, "vol": 0.2, "at": 0.05}], 0.85)
	_sfx("perte", [{"dur": 0.4, "f0": 1100, "f1": 260, "fm": 1.0, "ratio": 2.0, "vol": 0.5}, {"dur": 0.15, "noise": 1.0, "cut": 0.7, "vol": 0.4}], 0.45)
	_sfx("battement", [{"dur": 0.2, "noise": 1.0, "cut": 0.22, "vol": 1.0, "att": 0.05, "pow": 1.6}, {"dur": 0.16, "f0": 190, "f1": 330, "vol": 0.25, "att": 0.03}], 0.4)
	_sfx("seisme", [{"dur": 0.6, "noise": 1.0, "cut": 0.1, "vol": 1.6, "pow": 2.5}, {"dur": 0.5, "f0": 105, "f1": 30, "vol": 1.0}, {"dur": 0.12, "noise": 1.0, "cut": 0.4, "vol": 0.6, "pow": 3.0}], 0.85)
	_sfx("extinction", [{"dur": 0.45, "f0": 900, "f1": 180, "vib": 0.06, "vol": 0.35, "att": 0.02}, {"dur": 0.4, "noise": 1.0, "cut": 0.5, "vol": 0.5, "att": 0.05, "pow": 1.5}], 0.4)
	_sfx("ressort", [{"dur": 0.35, "f0": 170, "f1": 620, "vib": 0.18, "vol": 0.6}, {"dur": 0.1, "noise": 1.0, "cut": 0.2, "vol": 0.5}], 0.5)
	_sfx("fissure", [{"dur": 0.06, "noise": 1.0, "cut": 0.5, "vol": 0.8, "pow": 4.0}, {"dur": 0.05, "noise": 1.0, "cut": 0.6, "vol": 0.6, "at": 0.08}], 0.35)
	_sfx("casse", [{"dur": 0.3, "noise": 1.0, "cut": 0.2, "vol": 1.2, "pow": 2.5}, {"dur": 0.2, "f0": 150, "f1": 60, "vol": 0.6}], 0.5)


func _survival_effects() -> void:
	var glass := [{"dur": 0.25, "noise": 1.0, "cut": 0.95, "vol": 0.9, "pow": 3.0}]
	for f: float in [2793.0, 3520.0, 4186.0, 2349.0, 3136.0]:
		glass.append({"dur": 0.45, "f0": f, "fm": 1.8, "ratio": 2.3, "vol": 0.3, "at": glass.size() * 0.035})
	_sfx("bris", glass, 0.85)
	_sfx("ennemi_mort", [{"dur": 0.3, "f0": 520, "f1": 90, "wave": "basse", "vib": 0.1, "vol": 0.5}, {"dur": 0.2, "noise": 1.0, "cut": 0.4, "vol": 0.8, "pow": 3.0}], 0.65)
	_sfx("ennemi", [{"dur": 0.5, "f0": 90, "f1": 260, "fm": 3.0, "ratio": 0.5, "vol": 0.5, "att": 0.15}], 0.3)
	_sfx("ennemi_vise", [{"dur": 0.5, "f0": 330, "f1": 760, "vib": 0.08, "vol": 0.4, "att": 0.2, "pow": 0.8}], 0.35)
	_sfx("chef_touche", [{"dur": 0.3, "f0": 170, "f1": 80, "wave": "basse", "fm": 3.0, "vol": 0.8}, {"dur": 0.12, "noise": 1.0, "cut": 0.3, "vol": 0.8}], 0.75)
	_sfx("chef", [{"dur": 1.4, "f0": 95, "f1": 48, "wave": "basse", "fm": 5.0, "ratio": 0.31, "vib": 0.12, "vol": 0.9, "att": 0.08, "pow": 1.2},
		{"dur": 1.2, "noise": 1.0, "cut": 0.15, "vol": 1.0, "att": 0.1}], 0.9)
	_sfx("vague", [{"dur": 0.5, "f0": 146.8, "f1": 146.8, "wave": "violon", "vol": 0.5, "att": 0.04}, {"dur": 0.9, "f0": 220, "wave": "violon", "vol": 0.5, "att": 0.04, "at": 0.25}, {"dur": 0.4, "f0": 90, "f1": 40, "vol": 0.9}], 0.65)
	var ok := []
	for f: float in [440.0, 587.3, 740.0, 880.0]:
		ok.append({"dur": 0.6, "f0": f, "wave": "violon", "vol": 0.3, "at": ok.size() * 0.09})
	_sfx("vague_finie", ok, 0.55)
	_sfx("releve", [{"dur": 0.6, "f0": 440, "f1": 880, "fm": 0.8, "ratio": 2.0, "vol": 0.4, "att": 0.1}, {"dur": 0.6, "f0": 660, "f1": 1320, "fm": 0.8, "ratio": 2.0, "vol": 0.3, "att": 0.15}], 0.45)
	_sfx("levitation", [{"dur": 1.4, "f0": 110, "f1": 220, "fm": 1.2, "ratio": 2.0, "vol": 0.35, "att": 0.4}, {"dur": 1.4, "f0": 330, "f1": 660, "fm": 0.6, "ratio": 3.0, "vol": 0.2, "att": 0.6}, {"dur": 1.4, "f0": 220, "f1": 440, "wave": "violon", "vol": 0.18, "att": 0.5}], 0.4)
	_sfx("defaite", [{"dur": 0.7, "f0": 293.7, "wave": "violon", "vol": 0.4}, {"dur": 0.7, "f0": 277.2, "wave": "violon", "vol": 0.4, "at": 0.35}, {"dur": 1.8, "f0": 220, "wave": "violon", "vol": 0.4, "at": 0.7}, {"dur": 1.8, "f0": 146.8, "fm": 3.0, "ratio": 1.4, "vol": 0.6, "at": 0.7}], 0.75)


# --- Musique ---------------------------------------------------------------

var left: PackedFloat32Array
var right: PackedFloat32Array
var beat := 0.4


func _song(beats: int, bpm: float) -> void:
	beat = 60.0 / bpm
	left = PackedFloat32Array()
	left.resize(int(beats * beat * SR))
	right = left.duplicate()


func _note(inst: String, midi: float, at: float, beats: float, vol: float, pan := 0.0) -> void:
	var key := "%s/%.2f/%.3f" % [inst, midi, beats]
	if not cache.has(key):
		cache[key] = _render(inst, 440.0 * pow(2.0, (midi - 69.0) / 12.0), beats * beat)
	var s: PackedFloat32Array = cache[key]
	var start := int(at * beat * SR)
	var l := vol * sqrt(0.5 * (1.0 - pan))
	var r := vol * sqrt(0.5 * (1.0 + pan))
	var size := left.size()
	for i in s.size():
		var j := (start + i) % size   # les résonances débordent sur le début : boucle sans coupure
		left[j] += s[i] * l
		right[j] += s[i] * r


func _render(inst: String, f: float, sec: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	match inst:
		"harpe": # corde pincée (Karplus-Strong)
			var n := int(minf(sec + 0.9, 1.6) * SR)
			out.resize(n)
			var size := maxi(2, int(SR / f))
			# La corde vibre sur size - 0,5 échantillon : on relit à la vitesse qui donne la note juste.
			var ratio := f * (size - 0.5) / SR
			var raw := PackedFloat32Array()
			raw.resize(int(n * ratio) + 2)
			var buf := PackedFloat32Array()
			buf.resize(size)
			for i in size:
				buf[i] = rng.randf_range(-1.0, 1.0)
			for i in range(1, size):
				buf[i] = (buf[i] + buf[i - 1]) * 0.5
			var p := 0
			for i in raw.size():
				var q := (p + 1) % size
				raw[i] = buf[p]
				buf[p] = (buf[p] + buf[q]) * 0.4985
				p = q
			for i in n:
				var x := i * ratio
				out[i] = lerpf(raw[int(x)], raw[int(x) + 1], x - int(x)) * minf(1.0, float(n - i) / 2000.0)
		"cloche":
			_layer(out, {"dur": sec + 1.2, "f0": f, "fm": 1.6, "ratio": 3.0, "vol": 0.6, "pow": 3.0})
		"violon", "pad", "basse":
			var tab: PackedFloat32Array = tables[inst]
			var att: float = {"violon": 0.05, "pad": 0.25, "basse": 0.006}[inst]
			var rel: float = {"violon": 0.15, "pad": 0.5, "basse": 0.05}[inst]
			var n := int((sec + rel) * SR)
			out.resize(n)
			var a := 0.0
			var b := 0.33
			for i in n:
				var t := float(i) / SR
				var vib := 1.0 + (0.006 * sin(TAU * 5.5 * t) * minf(1.0, t * 3.0) if inst == "violon" else 0.0)
				a = fposmod(a + f * vib / SR, 1.0)
				b = fposmod(b + f * vib * 1.006 / SR, 1.0)
				var env := minf(1.0, t / att) * minf(1.0, float(n - i) / (rel * SR))
				if inst == "basse":
					env *= exp(-t * 5.0) * 0.8 + 0.2
				out[i] = (tab[int(a * TABLE)] + tab[int(b * TABLE)]) * 0.5 * env
		"caisse":
			_layer(out, {"dur": 0.35, "f0": 130, "f1": 42, "vol": 1.0, "pow": 2.5})
			_layer(out, {"dur": 0.02, "noise": 1.0, "cut": 0.5, "vol": 0.5})
		"tambour":
			_layer(out, {"dur": 0.6, "f0": f, "f1": f * 0.6, "vol": 1.0, "pow": 3.0})
			_layer(out, {"dur": 0.12, "noise": 1.0, "cut": 0.12, "vol": 1.0})
		"claire":
			_layer(out, {"dur": 0.2, "noise": 1.0, "cut": 0.7, "vol": 0.9, "pow": 3.0})
			_layer(out, {"dur": 0.12, "f0": 220, "f1": 150, "vol": 0.5})
		"charley":
			var hat := PackedFloat32Array()
			_layer(hat, {"dur": 0.05, "noise": 1.0, "cut": 1.0, "vol": 0.8, "pow": 3.0})
			out.resize(hat.size())
			for i in range(1, hat.size()):
				out[i] = hat[i] - hat[i - 1]
	return out


func _melody(inst: String, at: float, notes: Array, vol: float, pan := 0.0, shift := 0.0) -> void:
	var t := at
	for n: Array in notes:
		if n[0] > 0:
			_note(inst, n[0] + shift, t, n[1], vol, pan)
		t += n[1]


## Combat : ré mineur, couleur orientale (mi bémol, do dièse), 152 à la noire, 40 mesures.
func _combat() -> void:
	_song(160, 152.0)
	var dm := [50, 57, 62, 65, 69]
	var bb := [46, 58, 62, 65, 70]
	var am := [45, 57, 61, 64, 69]
	var gm := [43, 55, 62, 67, 70]
	var eb := [51, 55, 63, 67, 70]
	var c := [48, 55, 64, 67, 72]
	var a_part := [dm, dm, bb, am, dm, gm, eb, am]
	var b_part := [bb, c, dm, dm, gm, am, dm, am]
	var chords: Array = a_part + a_part + b_part + a_part + b_part
	var theme := [[74, 1.5], [77, .5], [76, 1], [74, 1], [69, 2], [74, 1], [77, 1], [82, 1.5], [81, .5], [77, 1], [74, 1], [73, 2], [76, 1], [79, 1],
		[81, 1.5], [79, .5], [77, 1], [76, 1], [79, 1.5], [77, .5], [74, 1], [70, 1], [75, 1], [79, 1], [82, 1.5], [79, .5], [81, 1], [79, .5], [76, .5], [73, 2]]
	var lift := [[86, 3], [84, 1], [84, 2], [79, 2], [81, 3], [77, 1], [81, 1], [84, 1], [86, 2], [87, 2], [86, 1], [82, 1], [85, 2], [81, 2],
		[86, 1], [81, 1], [77, 1], [81, 1], [76, 1], [79, 1], [85, 2]]
	for bar in 40:
		var ch: Array = chords[bar]
		var at := bar * 4.0
		var part := bar / 8
		var calm := part == 3   # respiration avant le dernier refrain
		# Arpège de harpe en doubles croches.
		for i in 16:
			var k: int = [1, 2, 3, 4, 3, 2, 3, 4, 1, 2, 4, 3, 2, 3, 4, 2][i]
			_note("harpe", ch[k] + (12 if part % 2 == 1 or calm else 0), at + i * 0.25, 0.25, 0.42 if i % 4 == 0 else 0.28, -0.45)
		# Basse au galop.
		if not calm:
			for i in 8:
				_note("basse", ch[0] - 12 + (12 if i == 5 else 0), at + i * 0.5, 0.42, 0.5)
				if i % 2 == 1:
					_note("basse", ch[0] - 12, at + i * 0.5 + 0.25, 0.2, 0.36)
		else:
			_note("basse", ch[0] - 12, at, 3.8, 0.45)
		for k in range(1, 4):
			_note("pad", ch[k], at, 3.9, 0.13 if part < 2 else 0.17, 0.35 * (k - 2))
		# Percussions.
		if calm:
			_note("tambour", 38, at, 1, 0.6)
			_note("tambour", 43, at + 2.5, 1, 0.4, 0.3)
			if bar % 8 == 7:   # roulement
				for i in 16:
					_note("claire", 60, at + i * 0.25, 0.25, 0.08 + i * 0.02)
		else:
			for b: float in [0.0, 1.5, 2.0] if bar % 2 == 0 else [0.0, 0.75, 2.0, 2.5]:
				_note("caisse", 36, at + b, 0.5, 0.75)
			_note("claire", 60, at + 1.0, 0.5, 0.34)
			_note("claire", 60, at + 3.0, 0.5, 0.36)
			for i in 8:
				_note("charley", 80, at + i * 0.5, 0.25, 0.24 if i % 2 == 1 else 0.12, 0.3)
			if bar % 4 == 3:
				for i in 4:
					_note("tambour", 48 - i * 3, at + 3.0 + i * 0.25, 0.5, 0.5, -0.4 + i * 0.25)
	_melody("violon", 32, theme, 0.30, 0.15)
	_melody("violon", 64, lift, 0.30, 0.15)
	_melody("violon", 64, lift, 0.16, -0.25, -12)
	_melody("cloche", 96, theme, 0.30, 0.3, 12)
	_melody("violon", 128, lift, 0.32, 0.15)
	_melody("cloche", 128, lift, 0.16, -0.3)
	_save("res://assets/musique/combat.wav", left, right, 0.85, true)


## Menu : même tonalité, lente et mystérieuse. 88 à la noire, 16 mesures.
func _menu() -> void:
	cache.clear()
	_song(64, 88.0)
	var chords := [[50, 57, 62, 65, 69], [46, 58, 62, 65, 70], [43, 55, 62, 67, 70], [45, 57, 61, 64, 69],
		[50, 57, 62, 65, 69], [51, 55, 63, 67, 70], [43, 55, 62, 67, 70], [45, 57, 61, 64, 69]]
	for bar in 16:
		var ch: Array = chords[bar % 8]
		var at := bar * 4.0
		for i in 8:
			_note("harpe", ch[[1, 2, 3, 4, 3, 4, 3, 2][i]] + (12 if bar >= 8 else 0), at + i * 0.5, 0.5, 0.42, -0.35)
		_note("basse", ch[0] - 12, at, 3.8, 0.34)
		for k in range(1, 4):
			_note("pad", ch[k], at, 3.9, 0.17, 0.35 * (k - 2))
		_note("tambour", 36, at, 1, 0.28)
	var song := [[81, 2], [77, 1], [76, 1], [74, 3], [70, 1], [79, 2], [77, 1], [74, 1], [73, 3], [0, 1],
		[81, 2], [86, 1], [84, 1], [82, 3], [79, 1], [77, 1], [79, 1], [82, 1], [79, 1], [81, 3], [0, 1]]
	_melody("cloche", 0, song, 0.34, 0.25)
	_melody("violon", 32, song, 0.22, 0.1, -12)
	_melody("cloche", 32, song, 0.2, 0.35, 12)
	_save("res://assets/musique/menu.wav", left, right, 0.7, true)


func _save(path: String, l: PackedFloat32Array, r: PackedFloat32Array, peak: float, stereo: bool) -> void:
	var top := 0.001
	for i in l.size():
		top = maxf(top, maxf(absf(l[i]), absf(r[i])))
	# Un peu de saturation douce sur la musique : plus dense, sans écrêtage.
	var drive := 1.8 if stereo else 1.0
	var bytes := PackedByteArray()
	var ch := 2 if stereo else 1
	bytes.resize(l.size() * 2 * ch)
	for i in l.size():
		var a := l[i] / top
		var b := r[i] / top
		if stereo:
			a = tanh(a * drive) / tanh(drive)
			b = tanh(b * drive) / tanh(drive)
			bytes.encode_s16(i * 4, int(a * peak * 32000))
			bytes.encode_s16(i * 4 + 2, int(b * peak * 32000))
		else:
			bytes.encode_s16(i * 2, int(a * peak * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = stereo
	w.data = bytes
	w.save_to_wav(path)
	print("%s  %.1f s" % [path.get_file(), float(l.size()) / SR])
