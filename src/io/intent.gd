class_name Intent
## Commandes d'un joueur pour un tick, en champ de bits.
## Manettes, clavier, robots et rejeu produisent tous ce même entier.

const LEFT := 1
const RIGHT := 2
const UP := 4
const DOWN := 8
const JUMP := 16
const DASH := 32
const SPELL := 64
const PROTECT := 128


static func dir(mask: int) -> Vector2i:
	return Vector2i(
		int(mask & RIGHT != 0) - int(mask & LEFT != 0),
		int(mask & DOWN != 0) - int(mask & UP != 0))


static func from_dir(d: Vector2i) -> int:
	var m := 0
	if d.x < 0: m |= LEFT
	if d.x > 0: m |= RIGHT
	if d.y < 0: m |= UP
	if d.y > 0: m |= DOWN
	return m


## Stick analogique ramené à 8 directions.
static func from_stick(v: Vector2, deadzone := 0.4) -> int:
	if v.length() < deadzone:
		return 0
	var o := posmod(roundi(v.angle() / (PI / 4.0)), 8)
	return [RIGHT, RIGHT | DOWN, DOWN, DOWN | LEFT, LEFT, LEFT | UP, UP, UP | RIGHT][o]
