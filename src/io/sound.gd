class_name Sound extends Node
## Musique et effets sonores. Volumes de 0 à 10, gardés entre deux parties.

const FILE := "user://options.cfg"
const VOICES := 20
## Événement de la simulation -> [son, volume en dB, variation de hauteur]
const EVENTS := {
	"nuisance": ["nuisance", -3.0, 0.08], "mortel": ["mortel", 0.0, 0.06], "salve": ["mortel", -3.0, 0.06], "renvoi": ["renvoi", 1.0, 0.0],
	"protection": ["protection", -2.0, 0.04], "blocage": ["blocage", 0.0, 0.06], "collision": ["collision", 1.0, 0.05],
	"explosion": ["explosion", 1.0, 0.05], "mort": ["mort", 0.0, 0.06], "saut": ["saut", -4.0, 0.08],
	"saut_mural": ["saut_mural", -4.0, 0.08], "atterrit": ["atterrit", -5.0, 0.1], "dash": ["dash", -2.0, 0.08],
	"rebord": ["rebord", -3.0, 0.06], "plongeon": ["plongeon", -1.0, 0.06], "glissade": ["glissade", -2.0, 0.06],
	"choc": ["choc", -1.0, 0.1], "othisi": ["othisi", 0.0, 0.06], "souffle": ["othisi", -2.0, 0.06], "pagos": ["pagos", 0.0, 0.04], "degel": ["degel", -3.0, 0.05],
	"recharge": ["recharge", -4.0, 0.0], "aigis_brise": ["aigis_brise", 0.0, 0.03], "evasion": ["echange", 0.0, 0.03], "vol": ["echange", 0.0, 0.05], "battement": ["battement", -1.0, 0.08], "seisme": ["seisme", 0.0, 0.05], "protection_vaine": ["blocage", -8.0, 0.0], "bonus_chasse": ["perte", -5.0, 0.04], "assomme": ["assomme", 1.0, 0.06], "bonus_perdu": ["perte", -2.0, 0.04],
	"portail": ["portail", -2.0, 0.05], "rebond": ["rebond", -2.0, 0.1], "coffre": ["coffre", -3.0, 0.0],
	"coffre_ouvert": ["coffre_ouvert", 0.0, 0.0], "manche": ["manche", -3.0, 0.0], "debut": ["debut", -1.0, 0.0],
	"fin_manche": ["fin_manche", -2.0, 0.0], "victoire": ["victoire", 0.0, 0.0],
	"bris": ["bris", 0.0, 0.05], "ennemi": ["ennemi", -4.0, 0.1],
	"vise": ["ennemi_vise", -3.0, 0.04], "touche": ["chef_touche", 0.0, 0.06],
	"chef": ["chef", 0.0, 0.0], "vague": ["vague", -1.0, 0.0], "vague_finie": ["vague_finie", 0.0, 0.0],
	"ressort": ["ressort", -2.0, 0.06], "fissure": ["fissure", -5.0, 0.1], "casse": ["casse", -3.0, 0.08],
	"retour": ["releve", 0.0, 0.0], "levitation": ["levitation", -2.0, 0.0], "defaite": ["defaite", 0.0, 0.0],
}

static var me: Sound

var volumes := {"Musique": 6, "Effets": 8}
var played := {}               ## nombre de lectures par son, pour les tests
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _music := AudioStreamPlayer.new()
var _track := ""
var _streams := {}
var _rate := 1.0


func _ready() -> void:
	me = self
	for bus: String in volumes:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
			var reverb := AudioEffectReverb.new()
			reverb.room_size = 0.55
			reverb.damping = 0.5
			reverb.wet = 0.14 if bus == "Musique" else 0.1
			reverb.dry = 0.9
			AudioServer.add_bus_effect(i, reverb)
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Effets"
		add_child(p)
		_voices.append(p)
	_music.bus = "Musique"
	add_child(_music)
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		for bus: String in volumes:
			volumes[bus] = clampi(int(cfg.get_value("audio", bus, volumes[bus])), 0, 10)
	_apply()


func _exit_tree() -> void:
	if me == self:
		me = null


func _process(delta: float) -> void:
	_music.pitch_scale = move_toward(_music.pitch_scale, _rate, delta * 2.5)


func _apply() -> void:
	for bus: String in volumes:
		var i := AudioServer.get_bus_index(bus)
		var v: int = volumes[bus]
		AudioServer.set_bus_mute(i, v == 0)
		AudioServer.set_bus_volume_db(i, linear_to_db(pow(v / 10.0, 1.6)) - (8.0 if bus == "Musique" else 2.0))


func change_volume(bus: String, step: int) -> void:
	volumes[bus] = clampi(volumes[bus] + step, 0, 10)
	_apply()
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	for b: String in volumes:
		cfg.set_value("audio", b, volumes[b])
	cfg.save(FILE)
	play("menu")


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
		if _streams[path] == null:
			push_warning("Son introuvable : " + path)
	return _streams[path]


static func play(sound: String, db := 0.0, spread := 0.0, pitch := 1.0) -> void:
	if me:
		me._play(sound, db, spread, pitch)


func _play(sound: String, db: float, spread: float, pitch: float) -> void:
	var s := _stream("res://assets/sons/%s.wav" % sound)
	if s == null:
		return
	played[sound] = played.get(sound, 0) + 1
	var p := _voices[_next]
	_next = (_next + 1) % VOICES
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(1.0 - spread, 1.0 + spread)
	p.play()


static func music(track: String) -> void:
	if me and me._track != track:
		me._track = track
		me._rate = 1.0
		if track == "":
			me._music.stop()
			return
		var s := me._stream("res://assets/musique/%s.ogg" % track) as AudioStreamOggVorbis
		if s:
			s.loop = true
			me._music.stream = s
			me._music.pitch_scale = 1.0
			me._music.play()


## La musique ralentit avec l'action.
static func music_rate(rate: float) -> void:
	if me:
		me._rate = rate


## Son d'un événement de la simulation.
static func event(e: Dictionary) -> void:
	var kind: String = e.e
	var pitch := 1.0
	match kind:
		"tir":
			kind = "mortel" if e.mortel else "nuisance"
		"impact":
			play("impact" if e.mortel else "impact_leger", -2.0, 0.1)
			return
		"extinction":
			play("extinction", -3.0 if e.mortel else -10.0, 0.08)
			return
		"contre":
			play("contre_parfait" if e.parfait else "contre", 0.0, 0.04)
			return
		"dash":
			if e.glissade:
				kind = "glissade"
		"vague":
			if e.chef:
				kind = "chef"
		"mort":
			if e.adversaire:
				play("ennemi_mort", -1.0, 0.1)
				return
		"renvoi":
			pitch = 1.0 + 0.09 * mini(e.echange - 1, 8)   # monte à chaque échange
	if EVENTS.has(kind):
		var s: Array = EVENTS[kind]
		play(s[0], s[1], s[2], pitch)
