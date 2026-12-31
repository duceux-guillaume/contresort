class_name InputHub extends Node
## Traduit clavier et manettes en intentions. Un appareil = "clavier1", "clavier2" ou "manette<N>".
## Les touches sont des positions physiques : ZQSD en AZERTY = WASD en QWERTY.

const KEYS := {
	"clavier1": {
		KEY_A: Intent.LEFT, KEY_D: Intent.RIGHT, KEY_W: Intent.UP, KEY_S: Intent.DOWN,
		KEY_SPACE: Intent.JUMP, KEY_J: Intent.SPELL, KEY_K: Intent.PROTECT, KEY_L: Intent.DASH,
		KEY_SHIFT: Intent.DASH,
	},
	"clavier2": {
		KEY_LEFT: Intent.LEFT, KEY_RIGHT: Intent.RIGHT, KEY_UP: Intent.UP, KEY_DOWN: Intent.DOWN,
		KEY_KP_0: Intent.JUMP, KEY_KP_1: Intent.SPELL, KEY_KP_2: Intent.PROTECT, KEY_KP_3: Intent.DASH,
		KEY_ENTER: Intent.JUMP,
	},
}
const BUTTONS := {
	JOY_BUTTON_DPAD_LEFT: Intent.LEFT, JOY_BUTTON_DPAD_RIGHT: Intent.RIGHT,
	JOY_BUTTON_DPAD_UP: Intent.UP, JOY_BUTTON_DPAD_DOWN: Intent.DOWN,
	JOY_BUTTON_A: Intent.JUMP, JOY_BUTTON_X: Intent.SPELL,
	JOY_BUTTON_B: Intent.PROTECT, JOY_BUTTON_LEFT_SHOULDER: Intent.PROTECT,
	JOY_BUTTON_Y: Intent.DASH, JOY_BUTTON_RIGHT_SHOULDER: Intent.DASH,
}

signal pressed(device: String, mask: int)   ## nouvel appui, pour les menus
signal pause_pressed
signal capture_pressed                      ## F9, Select : capture d'écran
signal extra_pressed                        ## Tab, stick droit enfoncé : écrans de test

## Tests : n'écoute que les événements du robot, pas les manettes branchées sur la machine.
static var robot_only := false

var _focused := true
var _down := {}      # appareil -> {source: bits}
var _latched := {}   # appuis trop brefs pour être vus par un tick


static func joy_name(id: int) -> String:
	return "manette%d" % (id + 1)


func mask_of(device: String) -> int:
	var m := 0
	for bits: int in _down.get(device, {}).values():
		m |= bits
	return m


## Commandes à donner à la simulation pour ce tick.
func sample(device: String) -> int:
	var m: int = mask_of(device) | int(_latched.get(device, 0))
	_latched[device] = 0
	return m


func clear() -> void:
	_down.clear()
	_latched.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		clear()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _input(e: InputEvent) -> void:
	# Une manette continue d'émettre quand on joue à autre chose à côté.
	if not _focused or (robot_only and not e.has_meta("robot")):
		return
	if e is InputEventKey:
		if e.echo:
			return
		if e.pressed and e.physical_keycode in [KEY_ESCAPE, KEY_P]:   # Échap quitte aussi le plein écran d'un navigateur
			pause_pressed.emit()
		elif e.pressed and e.physical_keycode == KEY_F9:
			capture_pressed.emit()
		elif e.pressed and e.physical_keycode == KEY_TAB:
			extra_pressed.emit()
		elif e.pressed and e.physical_keycode == KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		for device: String in KEYS:
			if KEYS[device].has(e.physical_keycode):
				_apply(device, e.physical_keycode, KEYS[device][e.physical_keycode] if e.pressed else 0)
	elif e is InputEventJoypadButton:
		if e.pressed and e.button_index == JOY_BUTTON_START:
			pause_pressed.emit()
		elif e.pressed and e.button_index == JOY_BUTTON_BACK:
			capture_pressed.emit()
		elif e.pressed and e.button_index == JOY_BUTTON_RIGHT_STICK:
			extra_pressed.emit()
		elif BUTTONS.has(e.button_index):
			_apply(joy_name(e.device), e.button_index, BUTTONS[e.button_index] if e.pressed else 0)
	elif e is InputEventJoypadMotion:
		var device := joy_name(e.device)
		if e.axis == JOY_AXIS_TRIGGER_RIGHT or e.axis == JOY_AXIS_TRIGGER_LEFT:
			var bit := Intent.DASH if e.axis == JOY_AXIS_TRIGGER_RIGHT else Intent.PROTECT
			_apply(device, "axe%d" % e.axis, bit if e.axis_value > 0.4 else 0)
		elif e.axis == JOY_AXIS_LEFT_X or e.axis == JOY_AXIS_LEFT_Y:
			var stick: Vector2 = get_meta(device, Vector2.ZERO)
			if e.axis == JOY_AXIS_LEFT_X:
				stick.x = e.axis_value
			else:
				stick.y = e.axis_value
			set_meta(device, stick)
			_apply(device, "stick", Intent.from_stick(stick))


func _apply(device: String, source: Variant, bits: int) -> void:
	var before := mask_of(device)
	if not _down.has(device):
		_down[device] = {}
	_down[device][source] = bits
	var fresh := mask_of(device) & ~before
	if fresh:
		_latched[device] = int(_latched.get(device, 0)) | fresh
		pressed.emit(device, fresh)
