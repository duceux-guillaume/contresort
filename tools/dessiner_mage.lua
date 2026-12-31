-- Dessine le mage dans un seul fichier Aseprite : un groupe par couche, un calque par pièce, une étiquette par animation.
-- Lancé par ./contresort.sh dessiner-skins, et seulement si le fichier n'existe pas : il remplacerait tes retouches.
--
-- Le mage est vu de profil, tourné vers la droite : un seul œil, le nez devant, la cape au dos,
-- un bras et une jambe proches (clairs), un bras et une jambe lointains (sombres).
-- Pieds sur la ligne 29. Hitbox du jeu : x 12 à 19, y 16 à 29.

local S = 32
local C = {}
for name, hex in pairs({
	SKIN = "f2c9a0", SKIN_D = "d39a72", EYE = "1b1630", SUIT = "3a3f5c", SUIT_L = "565d80", SUIT_D = "272b42",
	BOOT = "5a4150", BOOT_D = "3d2c3c", HAIR = "5a3a28", HAIR_L = "7d5638", WOOD = "a86b3c", TIP = "fff6c8",
	G1 = "ffffff", G2 = "c4c4c4", G3 = "8a8a8a", G4 = "5e5e5e" }) do
	C[name] = app.pixelColor.rgba(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16), 255)
end
local INKS = { ["1"] = C.G1, ["2"] = C.G2, ["3"] = C.G3, ["4"] = C.G4, s = C.SKIN, d = C.SKIN_D, e = C.EYE, h = C.HAIR, l = C.HAIR_L, t = C.TIP }

-- nom, cases, images par seconde (pour l'aperçu dans Aseprite), boucle
local MOVES = {
	{ "repos", 8, 6, true }, { "course", 8, 18, true }, { "saut", 4, 14 }, { "chute", 4, 10, true }, { "mur", 3, 8, true },
	{ "rebord", 4, 5, true }, { "baisse", 4, 5, true }, { "glissade", 3, 16, true }, { "dash", 4, 24 }, { "dash_haut", 3, 16, true },
	{ "dash_bas", 3, 16, true }, { "vise", 4, 12, true }, { "mortel", 6, 20 }, { "nuisance", 5, 21 }, { "protection", 4, 15 },
	{ "renvoi", 6, 20 }, { "fige", 1, 1, true }, { "repousse", 4, 12, true }, { "mort", 7, 14 }, { "victoire", 8, 12, true }, { "releve", 8, 3 } }
-- de l'arrière vers l'avant
local PIECES = {
	{ "cape", { "longue", "courte", "dechiree", "echarpe" } },
	{ "corps", { "costume", "robe", "manteau", "armure" } },
	{ "visage", { "profil" } },                -- un seul pour tous les mages
	{ "bras", { "manche", "armure" } },        -- le bras proche, qui passe devant le visage
	{ "cape_devant", { "longue", "courte", "dechiree", "echarpe" } },
	{ "tete", { "court", "long", "barbe", "masque" } },
	{ "chapeau", { "pointu", "capuche", "haut", "crete", "melon", "couronne", "casquette", "cornes", "turban", "sorciere" } },
	{ "baguette", { "droite", "tordue", "baton" } } }

local sin, cos, pi, floor, abs, max, min = math.sin, math.cos, math.pi, math.floor, math.abs, math.max, math.min
local function V(x, y) return { x = x, y = y } end
local function add(a, b) return V(a.x + b.x, a.y + b.y) end
local function sub(a, b) return V(a.x - b.x, a.y - b.y) end
local function mul(a, k) return V(a.x * k, a.y * k) end
local function len(a) return math.sqrt(a.x * a.x + a.y * a.y) end
local function mix(a, b, u) return V(a.x + (b.x - a.x) * u, a.y + (b.y - a.y) * u) end
local function clamp(v, a, b) return max(a, min(b, v)) end
local function round(v) return floor(v + 0.5) end

-- Dessin -----------------------------------------------------------------

local img, lowest_row = nil, S - 1
local function dot(x, y, c)
	x, y = round(x), round(y)
	if x >= 0 and y >= 0 and x < S and y <= lowest_row then img:drawPixel(x, y, c) end
end
-- Trait d'un pixel, sans marche en double.
local function line(a, b, c)
	local x0, y0, x1, y1 = round(a.x), round(a.y), round(b.x), round(b.y)
	local dx, dy = abs(x1 - x0), -abs(y1 - y0)
	local sx, sy, e = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1, dx + dy
	while true do
		dot(x0, y0, c)
		if x0 == x1 and y0 == y1 then return end
		local e2 = 2 * e
		if e2 >= dy then e = e + dy; x0 = x0 + sx end
		if e2 <= dx then e = e + dx; y0 = y0 + sy end
	end
end
-- Polygone plein : un pixel est pris si son centre est dedans.
local function poly(pts, c, lowest)
	for y = 0, min(S - 1, lowest or S) do
		for x = 0, S - 1 do
			local inside, j = false, #pts
			for i = 1, #pts do
				local a, b = pts[i], pts[j]
				if (a.y > y) ~= (b.y > y) and x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x then inside = not inside end
				j = i
			end
			if inside then dot(x, y, c) end
		end
	end
end
-- Coude ou genou : deux os de même longueur, pliés du côté voulu.
local function joint(a, b, bone, side)
	local d = sub(b, a)
	local l = len(d)
	if l > bone * 2 then b = add(a, mul(d, bone * 2 / l)); d = sub(b, a); l = bone * 2 end
	if l < 0.01 then return a, b end
	local h = math.sqrt(max(0, bone * bone - l * l / 4))
	return add(mix(a, b, 0.5), V(d.y / l * h * side, -d.x / l * h * side)), b
end

-- Poses --------------------------------------------------------------------

-- Pied d'une foulée : appui qui recule, puis retour levé vers l'avant.
local function step(ph)
	local a = ph % (2 * pi)
	if a < pi then return V(15 - cos(a) * 5, 29 - sin(a) * 4), (a < pi * 0.55) and 1 or 0 end
	return V(15 + cos(a - pi) * 5, 29), 0
end

-- hip : bassin ; neck : base du cou ; head : décalage de la tête ; f1/f2 : pied lointain/proche ; toe : pointe vers le bas ;
-- arm/arm2 : main proche/lointaine depuis l'épaule ; wand : baguette depuis la main ; wind : souffle sur le tissu.
local function pose(move, i, n)
	local p = { hip = V(15, 23), neck = V(15, 18), head = V(1, -3), f1 = V(13, 29), f2 = V(17, 29), toe1 = 0, toe2 = 0,
		arm = V(3, 3), arm2 = V(1, 5), wand = V(4, -3), wind = V(-0.3, 0), flip = 0, ground = 29 }
	local ph, k = 2 * pi * i / n, i / max(1, n - 1)
	local function at(t) return t[i + 1] end
	if move == "repos" then
		-- La poitrine se soulève, la tête suit une image plus tard, puis la main et la baguette.
		local up = at { 0, 0, 1, 1, 1, 1, 0, 0 }
		local nod = at { 0, 0, 0, 1, 1, 1, 0, 0 }
		p.neck.y = 19 - up
		p.head.y = -3 + up - nod
		p.arm = V(3, at { 4, 4, 4, 3, 3, 3, 4, 4 } )
		p.arm2 = V(1, 4)
		p.wand = V(4, at { -2, -2, -3, -3, -4, -4, -3, -3 })
		p.wind = V(-0.45 - sin(ph) * 0.35, 0)
		p.shut = i == 6
	elseif move == "course" then
		local up = at { 0, 1, 1, 0, 0, 1, 1, 0 }
		p.hip = V(15, 23 - up)
		p.neck = V(17, 18 - up)
		p.head = V(2, -3)
		p.f1, p.toe1 = step(ph + pi)
		p.f2, p.toe2 = step(ph)
		p.arm = V(1.5 + cos(ph) * 3.5, 3.5 - abs(cos(ph)))
		p.arm2 = V(0.5 - cos(ph) * 4, 3.5 - abs(cos(ph)))
		p.wand = V(4, -1 - round(cos(ph)))
		p.wind = V(-3.6, -0.5 + sin(ph * 2) * 1.1)
	elseif move == "saut" then
		-- Extension, puis un genou monte.
		p.hip.y = at { 23, 22, 22, 22 }
		p.neck = V(at { 16, 16, 15, 15 }, at { 18, 17, 17, 17 })
		p.f1 = V(at { 12, 12, 12, 11 }, at { 29, 29, 28, 27 })
		p.f2 = V(at { 16, 17, 18, 18 }, at { 29, 27, 26, 26 })
		p.toe1, p.toe2 = 1, at { 0, 1, 1, 0 }
		p.arm = at { V(3, 3), V(5, 0), V(5, -2), V(5, -3) }
		p.arm2 = at { V(1, 4), V(3, 3), V(4, 1), V(5, 0) }
		p.wand = at { V(3, -2), V(3, -3), V(2, -4), V(2, -4) }
		p.wind = V(-1, 2.6)
		p.ground = 30
	elseif move == "chute" then
		p.f1 = V(12 + at { 0, 0, -1, 0 }, 27)
		p.f2 = V(18, at { 27, 28, 28, 27 })
		p.toe1 = 1
		p.arm = V(5, at { -2, -3, -3, -2 })
		p.arm2 = V(-5, at { -3, -2, -2, -3 })
		p.wand = V(2, -4)
		p.wind = V(-0.9 + cos(ph) * 0.4, -4.2 + sin(ph) * 1.2)
		p.ground = 30
	elseif move == "mur" then
		-- La main lointaine et un pied freinent contre le mur, à droite.
		p.hip = V(14, 23)
		p.neck = V(15, 18)
		p.f1 = V(17, 25 + at { 0, 1, 0 })
		p.f2 = V(17, 29)
		p.arm = V(2, 4)
		p.arm2 = V(5, -3 + at { 0, 0, 1 })
		p.wand = V(3, 2)
		p.wind = V(-1.2, -2.4 + sin(ph) * 1.2)
	elseif move == "rebord" then
		-- Suspendu par la main lointaine, jambes qui balancent l'une après l'autre.
		p.hip = V(14, 24)
		p.neck = V(15, 19)
		p.head = V(1, -3)
		p.f1 = V(at { 13, 14, 15, 14 }, 30)
		p.f2 = V(at { 15, 16, 16, 15 }, 29)
		p.toe1, p.toe2 = 1, 1
		p.arm = V(at { 1, 1, 2, 2 }, 5)
		p.arm2 = V(5, -4)
		p.wand = V(3, 2)
		p.wind = V(-0.6 - sin(ph) * 0.6, 0)
		p.ground = 31
	elseif move == "baisse" then
		local up = at { 0, 1, 1, 0 }
		p.hip = V(12, 26)
		p.neck = V(15, 24 - up)
		p.head = V(2, -2)
		p.f1, p.f2 = V(13, 29), V(17, 29)
		p.arm = V(4, 1 + up)
		p.arm2 = V(2, 4)
		p.wand = V(4, -2)
		p.wind = V(-0.6 - sin(ph) * 0.4, 0)
	elseif move == "glissade" then
		-- Jambe tendue devant, buste rejeté en arrière.
		p.hip = V(16, 27)
		p.neck = V(13, 23)
		p.head = V(1, -3)
		p.f1 = V(20, 29)
		p.f2 = V(23, 29)
		p.arm = V(5, 1)
		p.arm2 = V(-3, 4)
		p.wand = V(4, -1)
		p.wind = V(-3.5, -1.2 + sin(ph) * 1.4)
	elseif move == "dash" then
		p.hip = V(at { 14, 13, 13, 14 }, at { 23, 22, 22, 23 })
		p.neck = V(at { 17, 18, 18, 17 }, at { 19, 20, 20, 19 })
		p.head = V(3, -2)
		p.f1 = at { V(10, 29), V(7, 25), V(7, 24), V(10, 28) }
		p.f2 = at { V(17, 27), V(8, 28), V(8, 27), V(15, 29) }
		p.toe1, p.toe2 = 1, at { 0, 1, 1, 0 }
		p.arm = V(6, 0)
		p.arm2 = V(-5, 0)
		p.wand = V(4, 0)
		p.wind = V(-6, -0.4)
	elseif move == "dash_haut" then
		p.hip.y, p.neck.y = 22, 17
		p.arm = V(5, -4)
		p.arm2 = V(0, 5)
		p.wand = V(1, -5)
		p.f1 = V(13, 29 + at { 0, 1, 0 })
		p.f2 = V(15, 30 - at { 0, 1, 0 })
		p.toe1, p.toe2 = 1, 1
		p.wind = V(-0.8 + sin(ph) * 0.6, 5)
		p.ground = 31
	elseif move == "dash_bas" then
		-- Pieds joints vers le bas, bras et cape au-dessus.
		p.hip.y = 22
		p.arm = V(5, -3)
		p.arm2 = V(-4, -4)
		p.wand = V(2, -4)
		p.f1, p.f2 = V(14, 29), V(15, 30)
		p.toe1, p.toe2 = 1, 1
		p.wind = V(-1.1 + sin(ph) * 0.8, -6)
		p.ground = 31
	elseif move == "vise" then
		p.hip.x = 14
		p.neck.x = 13
		p.arm = V(5, -3)
		p.arm2 = V(4, 2)
		p.wand = at { V(2, -5), V(1, -5), V(2, -5), V(3, -5) }
		p.f1, p.f2 = V(10, 29), V(18, 29)
		p.wind = V(-1 + sin(ph) * 0.9, -1.4)
	elseif move == "mortel" then
		-- Armé loin derrière, fente en avant, bras tendu, retour.
		p.hip = V(at { 13, 14, 16, 16, 15, 15 }, at { 23, 23, 24, 24, 23, 23 })
		p.neck = V(at { 12, 15, 18, 18, 17, 16 }, at { 18, 18, 19, 19, 18, 18 })
		p.head = V(at { 1, 1, 2, 2, 2, 1 }, -3)
		p.arm = at { V(-4, -4), V(4, -4), V(6, -1), V(6, 0), V(6, 0), V(4, 2) }
		p.wand = at { V(-4, -2), V(0, -5), V(5, 0), V(5, 0), V(5, 0), V(4, -2) }
		p.arm2 = at { V(5, 0), V(4, 1), V(-4, 2), V(-5, 1), V(-4, 3), V(-2, 4) }
		p.f1 = V(at { 11, 11, 10, 10, 11, 12 }, 29)
		p.f2 = V(at { 16, 18, 21, 21, 20, 18 }, 29)
		p.wind = at { V(-0.5, 0), V(-1.5, 0), V(-5, -2.5), V(-4.5, -2), V(-3, -0.5), V(-1.2, 0) }
		p.smear = ({ [3] = { V(-1, -11), V(4, -11), V(9, -7), V(11, -2) }, [4] = { V(8, -7), V(11, -3) } })[i + 1]
	elseif move == "nuisance" then
		-- Petit coup de poignet : le corps bouge peu.
		p.neck.x = at { 15, 15, 16, 16, 15 }
		p.arm = at { V(4, -2), V(5, -3), V(6, 0), V(5, 2), V(4, 3) }
		p.wand = at { V(1, -5), V(3, -4), V(4, 1), V(4, 2), V(4, -2) }
		p.arm2 = V(-2, 4)
		p.f1, p.f2 = V(12, 29), V(18, 29)
		p.wind = at { V(-0.5, 0), V(-1.4, 0), V(-2.6, 0), V(-1.6, 0), V(-0.8, 0) }
	elseif move == "protection" then
		p.hip = V(14, at { 23, 24, 24, 24 })
		p.neck = V(at { 15, 16, 16, 15 }, at { 18, 19, 19, 19 })
		p.arm = at { V(4, 0), V(5, -2), V(5, -3), V(5, -2) }
		p.wand = at { V(2, -3), V(0, -5), V(1, -5), V(0, -5) }
		p.arm2 = V(5, 1)
		p.f1, p.f2 = V(10, 29), V(19, 29)
		p.wind = V(-2.4 + i * 0.5, -0.5)
	elseif move == "renvoi" then
		-- Grand revers, de derrière la tête jusqu'en bas.
		p.hip = V(at { 14, 14, 16, 16, 15, 15 }, at { 23, 23, 24, 24, 23, 23 })
		p.neck = V(at { 13, 15, 18, 18, 17, 15 }, at { 18, 18, 19, 19, 18, 18 })
		p.arm = at { V(-4, -4), V(4, -4), V(6, -2), V(6, 2), V(4, 4), V(3, 3) }
		p.wand = at { V(-4, -2), V(0, -5), V(4, -3), V(4, 2), V(3, 3), V(4, -1) }
		p.arm2 = at { V(5, 0), V(4, 1), V(-4, 1), V(-5, 1), V(-4, 3), V(-1, 5) }
		p.f1 = V(at { 11, 11, 10, 10, 11, 12 }, 29)
		p.f2 = V(at { 17, 18, 20, 21, 19, 18 }, 29)
		p.wind = at { V(0.4, 0), V(-1.5, -1), V(-4.5, -3), V(-4.5, -2), V(-2.6, 0), V(-1, 0) }
		p.smear = ({ [3] = { V(-4, -8), V(0, -12), V(6, -10), V(10, -6) }, [4] = { V(10, -6), V(12, -1), V(11, 4) } })[i + 1]
	elseif move == "fige" then
		p.arm, p.arm2, p.wand = V(4, -3), V(-4, -2), V(2, -4)
		p.f1, p.f2, p.toe1 = V(12, 27), V(18, 27), 1
		p.wind = V(-2, -1.5)
	elseif move == "repousse" then
		-- Plié en deux, bras et jambes traînent vers l'avant.
		p.hip = V(13, 24)
		p.neck = V(13, 19)
		p.head = V(2, -2)
		p.arm = V(5, at { -1, 0, 1, 0 })
		p.arm2 = V(5, at { 2, 1, 0, 1 })
		p.f1, p.f2 = V(17, 28 + at { 0, 0, 1, 1 }), V(18, 27 + at { 0, 1, 1, 0 })
		p.wind = V(0.4, 0)
		p.shut = true
	elseif move == "mort" then
		p.flip = -({ 0, 0.25, 0.6, 0.95, 1.05, 1, 1 })[i + 1] * pi / 2
		p.shut = true
		p.arm = at { V(5, -3), V(5, -3), V(4, -4), V(5, -2), V(5, 0), V(4, 2), V(3, 3) }
		p.arm2 = at { V(-3, -4), V(-3, -4), V(-3, -3), V(-3, 0), V(-2, 3), V(-1, 4), V(-1, 4) }
		p.wand = at { V(3, -3), V(3, -3), V(4, -1), V(3, 2), V(2, 3), V(1, 4), V(1, 4) }
		p.f1 = V(at { 13, 14, 15, 15, 14, 14, 14 }, at { 27, 27, 28, 29, 29, 29, 29 })
		p.f2 = V(at { 18, 19, 19, 18, 17, 16, 16 }, at { 26, 26, 27, 27, 28, 29, 29 })
		p.wind = V(0.4 - i * 0.3, -0.6)
	elseif move == "victoire" then
		-- Accroupi, saut bras levé, réception.
		local hop = at { 0, 2, 4, 4, 2, 0, 0, 0 }
		local bend = at { 1, 0, 0, 0, 0, 1, 1, 0 }
		p.hip.y = 23 - hop + bend
		p.neck.y = 18 - hop + bend
		p.f1 = V(hop > 2 and 12 or 13, 29 - max(0, hop - 1))
		p.f2 = V(17, 29 - hop)
		p.toe1 = hop > 1 and 1 or 0
		p.arm = V(at { 5, 5, 4, 4, 5, 5, 5, 5 }, at { -1, -3, -5, -5, -4, -3, -3, -3 })
		p.arm2 = V(-3, at { 3, 0, -3, -4, -2, 2, 3, 3 })
		p.wand = V(at { 2, 1, 0, -1, 0, 2, 3, 3 }, -4)
		p.wind = V(-0.8, at { 0, 2.4, 1.5, -0.6, -1.6, -0.8, 0, 0 })
	end
	if move == "releve" then
		-- Le corps monte à plat, membres pendants, puis bascule debout, bras ouverts. Le jeu le soulève en plus.
		p.flip = -at { 1, 1, 1, 1, 1, 0.4, 0.12, 0 } * pi / 2
		p.shut = i < 7
		p.f1, p.f2 = V(14, 29), V(16, 29)
		p.toe1, p.toe2 = 1, 1
		p.wind = V(0, i < 5 and 0 or 0.6)
	end
	p.head = add(p.neck, p.head)
	-- À terre : le squelette pivote, les pièces de la tête tournent d'un quart de tour net.
	p.quarter = p.flip < -pi / 4
	if p.flip ~= 0 then
		local c, s = cos(p.flip), sin(p.flip)
		local function turn(v, lowest)
			local x, y = v.x - 16, v.y - 28
			return V(16 + x * c - y * s + 6 * abs(p.flip), min(lowest, 28 + x * s + y * c))
		end
		local shoulder = V(p.neck.x, p.neck.y + 1)
		local hand, hand2 = turn(add(shoulder, p.arm), 29), turn(add(shoulder, p.arm2), 29)
		local tip = turn(add(add(shoulder, p.arm), p.wand), 29)
		p.hip, p.neck, p.head = turn(p.hip, 28), turn(p.neck, 28), turn(p.head, 27)
		p.f1, p.f2 = turn(p.f1, 29), turn(p.f2, 28)
		p.shoulder = V(p.neck.x + 1, p.neck.y)
		p.arm, p.arm2, p.wand = sub(hand, p.shoulder), sub(hand2, p.shoulder), sub(tip, hand)
	else
		p.shoulder = V(p.neck.x, p.neck.y + 1)
	end
	if move == "releve" and p.quarter then
		-- Dos cambré : le bassin porte, la tête, les bras et les jambes retombent.
		local sway = at { 0, 0, 1, 1, 0, 0, 0, 0 }
		p.hip = V(18, 21)
		p.neck = V(14, 21)
		p.shoulder = V(14, 21)
		p.head = V(11, 22)
		p.f1, p.f2 = V(22 + sway, 25), V(24, 24 + sway)
		p.arm, p.arm2 = V(1 + sway, 5), V(-1 + sway, 5)
		p.wand = V(1, 3)
	elseif move == "releve" then
		p.arm = at { 0, 0, 0, 0, 0, V(3, 4), V(5, 1), V(5, -1) }
		p.arm2 = at { 0, 0, 0, 0, 0, V(-3, 4), V(-5, 0), V(-5, -2) }
		p.wand = at { 0, 0, 0, 0, 0, V(2, 3), V(3, -1), V(2, -4) }
	end
	return p
end

-- Tissu de la cape : une corde accrochée au dos de l'épaule. Rejoué jusqu'à ce que la boucle soit stable.
local LINKS, LINK = 5, 1.7
local function cloth(p, neck, rope, speed)
	rope[0] = V(neck.x - 1, neck.y + 0.5)
	local along = sub(p.hip, p.neck)
	for k = 1, LINKS do
		local before = rope[k]
		speed[k] = mul(add(speed[k], V(p.wind.x * (0.06 + k * 0.012), 0.2 + p.wind.y * (0.06 + k * 0.012))), 0.82)
		local q = add(before, speed[k])
		-- Le tissu reste derrière le dos et ne touche jamais le sol.
		if p.wind.x <= 0.5 and not p.quarter then
			local u = clamp((q.y - neck.y) / max(1, along.y), 0, 1.2)
			q.x = min(q.x, neck.x + along.x * u - 1.5)
		end
		local d = sub(q, rope[k - 1])
		local l = len(d)
		q = l > 0.01 and add(rope[k - 1], mul(d, LINK / l)) or add(rope[k - 1], V(0, LINK))
		q.y = min(q.y, p.ground - 2)
		speed[k] = mul(sub(q, before), 0.9)
		rope[k] = q
	end
end

local function poses(move)
	local n, out = move[2], {}
	for i = 0, n - 1 do out[i] = pose(move[1], i, n) end
	local rope, speed = {}, {}
	for k = 0, LINKS do rope[k] = V(out[0].neck.x - 2 - k * 0.3, out[0].neck.y + k * LINK); speed[k] = V(0, 0) end
	local tip, tip_v = -2, 0      -- balancement de la pointe des chapeaux, en pixels
	for _ = 1, 60 do cloth(out[0], out[0].neck, rope, speed) end
	for _ = 1, move[4] and 8 or 1 do
		for i = 0, n - 1 do
			local p = out[i]
			local last = (i > 0 or move[4]) and out[(i - 1) % n] or p
			for s = 1, 6 do
				cloth(p, mix(last.neck, p.neck, s / 6), rope, speed)
				local pull = -2 + p.wind.x * 0.5 - (p.head.x - last.head.x) * 0.7
				tip_v = (tip_v + (pull - tip) * 0.16) * 0.78
				tip = tip + tip_v
			end
			p.rope = {}
			for k = 0, LINKS do p.rope[k] = V(rope[k].x, rope[k].y) end
			p.tip = clamp(tip, -5, 3)
		end
	end
	return out
end

-- Pièces -------------------------------------------------------------------

-- Pixel dans le repère de la tête (0,0 au centre du crâne, x vers le nez).
local function headdot(p, x, y, c)
	if p.quarter then x, y = y, -x end
	dot(round(p.head.x) + x, round(p.head.y) + y, c)
end
-- Motif en texte : une ligne par rangée, "." = vide.
local function stamp(p, x0, y0, rows, shift)
	for r, row in ipairs(rows) do
		for i = 1, #row do
			local c = INKS[row:sub(i, i)]
			if c then headdot(p, x0 + i - 1 + (shift and shift(y0 + r - 1) or 0), y0 + r - 1, c) end
		end
	end
end

local draw = {}

local function boot(at, toe, c)
	if toe == 1 then
		dot(at.x, at.y - 1, c); dot(at.x + 1, at.y - 1, c); dot(at.x + 1, at.y, c)
	else
		dot(at.x, at.y - 1, c)
		for x = 0, 2 do dot(at.x + x, at.y, c) end
	end
end
local function leg(p, foot, toe, c, sole)
	local ankle = V(foot.x, foot.y - 1)
	local knee, tip = joint(p.hip, ankle, 3, 1)
	line(p.hip, knee, c)
	line(knee, tip, c)
	if p.quarter then
		dot(tip.x, tip.y, sole); dot(tip.x + 1, tip.y, sole); dot(tip.x + 1, tip.y - 1, sole)
	else
		boot(V(tip.x, tip.y + 1), toe, sole)
	end
	return knee
end
local function arm(p, to, c, skin)
	local elbow, hand = joint(p.shoulder, add(p.shoulder, to), 3.1, -1)
	line(p.shoulder, elbow, c)
	line(elbow, hand, c)
	dot(hand.x, hand.y, skin)
	return hand
end
-- Bande de trois pixels, à plat ou debout selon la pente : dos sombre, milieu, devant clair.
local function trunk(a, b, back, mid, front)
	local flat = abs(a.x - b.x) > abs(a.y - b.y)
	local function side(k) return flat and V(0, k) or V(k, 0) end
	line(add(a, side(-1)), add(b, side(-1)), back)
	line(add(a, side(1)), add(b, side(1)), front)
	line(a, b, mid)
end

function draw.corps(piece, p)
	-- La main lointaine passe derrière la cape quand le bras part vers le dos.
	local hidden = p.arm2.x < -1 and p.arm2.y > -1 and not p.quarter
	arm(p, p.arm2, C.SUIT_D, hidden and C.SUIT_D or C.SKIN_D)
	local knee1 = leg(p, p.f1, p.toe1, C.SUIT_D, C.BOOT_D)
	local knee2 = leg(p, p.f2, p.toe2, piece == "robe" and C.SUIT or C.SUIT_L, C.BOOT)
	local chest = V(p.neck.x, p.neck.y)
	local air = clamp(p.wind.x * 0.4, -2, 1)
	if piece == "costume" then
		trunk(chest, p.hip, C.SUIT_D, C.SUIT, C.SUIT_L)
	elseif piece == "robe" then
		if p.quarter then
			trunk(chest, p.hip, C.SUIT_D, C.SUIT, C.SUIT_L)
			trunk(p.hip, mix(p.hip, p.f2, 0.7), C.SUIT_D, C.SUIT, C.SUIT_L)
		else
			-- La jupe suit les genoux et laisse voir les bottes.
			local hem = min(27, p.hip.y + 4)
			local front = max(p.hip.x + 1, knee1.x, knee2.x) + 1
			local back = min(p.hip.x - 1, knee1.x, knee2.x, (p.f1.x + p.hip.x) * 0.5) - 1 + air
			poly({ V(p.hip.x - 1.5, p.hip.y - 1), V(p.hip.x + 1.6, p.hip.y - 1), V(front + 0.1, hem + 0.5), V(back - 0.5, hem + 0.5) }, C.SUIT)
			line(V(p.hip.x - 1, p.hip.y), V(back, hem), C.SUIT_D)
			line(V(p.hip.x + 1, p.hip.y), V(front, hem), C.SUIT_L)
			line(V(p.hip.x, p.hip.y + 1), V((front + back) * 0.5, hem), C.SUIT_D)
			trunk(chest, p.hip, C.SUIT_D, C.SUIT, C.SUIT_L)
			line(V(p.hip.x - 1, p.hip.y - 1), V(p.hip.x + 1, p.hip.y - 1), C.WOOD)
		end
	elseif piece == "manteau" then
		trunk(chest, p.hip, C.SUIT_D, C.SUIT, C.SUIT_L)
		if not p.quarter then      -- le pan du manteau tombe derrière la jambe
			local low = min(p.hip.y + 4, 27)
			line(V(p.hip.x - 1, p.hip.y), V(p.hip.x - 2 + air, low), C.SUIT_D)
			line(V(p.hip.x, p.hip.y + 1), V(p.hip.x - 1 + air, low), C.SUIT)
			dot(p.hip.x + 1, p.hip.y + 1, C.SUIT)
		end
		line(mix(chest, p.hip, 0.7), mix(chest, p.hip, 0.7), C.TIP)
	elseif piece == "armure" then
		trunk(chest, p.hip, C.SUIT_D, C.SUIT_L, C.SUIT_L)
		local waist = mix(chest, p.hip, 0.75)
		line(V(waist.x - 1, waist.y), V(waist.x + 1, waist.y), C.SUIT_D)
		dot(knee2.x, knee2.y, C.TIP)
	end
end

function draw.visage(piece, p)
	-- De profil : crâne, oreille, œil, nez, mâchoire.
	stamp(p, -2, -2, { ".sss.", "sssss", "sdssss", "sssss", ".dss." })
	if p.shut then headdot(p, 1, 0, C.SKIN_D); headdot(p, 2, 0, C.SKIN_D)
	else headdot(p, 1, -1, C.EYE); headdot(p, 1, 0, C.EYE) end
end

function draw.bras(piece, p)
	arm(p, p.arm, C.SUIT_L, C.SKIN)
	if piece == "armure" then
		local s = p.shoulder
		for x = -1, 1 do dot(s.x + x, s.y - 1, C.SUIT_L) end
		dot(s.x - 1, s.y, C.SUIT_L); dot(s.x, s.y, C.SUIT); dot(s.x + 1, s.y, C.SUIT)
	end
end

function draw.cape(piece, p)
	local r, lowest = p.rope, p.ground - 2
	if piece == "echarpe" then
		for k = 0, 3 do
			line(r[k], r[k + 1], k % 2 == 0 and C.G2 or C.G3)
			line(add(r[k], V(0, 1)), add(r[k + 1], V(0, 1)), k % 2 == 0 and C.G1 or C.G2)
		end
		return
	end
	local last = piece == "courte" and 3 or LINKS
	local back, front = {}, {}
	for k = 0, last do
		local way = sub(r[min(k + 1, last)], r[max(k - 1, 0)])
		local l = max(0.01, len(way))
		local out = V(-way.y / l, way.x / l)      -- vers l'extérieur du dos
		back[k] = add(r[k], mul(out, 1 + k * (piece == "courte" and 0.5 or 0.36)))
		front[k] = add(r[k], mul(out, -1.7 - k * 0.1))
	end
	for k = 0, last - 1 do poly({ back[k], back[k + 1], front[k + 1], front[k] }, C.G2, lowest) end
	-- Arête éclairée au dos, plis sombres qui partent de l'épaule.
	for k = 0, last - 1 do
		local a, b = mix(back[k], front[k], 0.62), mix(back[k + 1], front[k + 1], 0.62)
		line(V(a.x, min(a.y, lowest)), V(b.x, min(b.y, lowest)), C.G3)
		line(V(back[k].x, min(back[k].y, lowest)), V(back[k + 1].x, min(back[k + 1].y, lowest)), k < 2 and C.G1 or C.G2)
	end
	line(V(back[last].x, min(back[last].y, lowest)), V(front[last].x, min(front[last].y, lowest)), C.G4)
	if piece == "dechiree" then
		for _, q in ipairs({ 0.3, 0.8 }) do
			local a = mix(back[last], front[last], q)
			local b = mix(back[last - 1], front[last - 1], q)
			a.y = min(a.y, lowest)
			line(a, mix(a, b, q == 0.3 and 0.9 or 0.5), 0)
		end
	end
end

-- Partie de la cape portée devant : col, et tissu qui couvre l'épaule proche.
function draw.cape_devant(piece, p)
	local n = p.neck
	if p.quarter then
		for y = -1, 0 do dot(n.x - 1, n.y + y, C.G1); dot(n.x, n.y + y, C.G2) end
		return
	end
	if piece == "echarpe" then
		for x = -1, 2 do dot(n.x + x, n.y - 0, x % 2 == 0 and C.G1 or C.G3) end
		dot(n.x + 2, n.y + 1, C.G2)
		return
	end
	for x = -2, 1 do dot(n.x + x, n.y, C.G1) end
	dot(n.x + 2, n.y, C.TIP)      -- agrafe
	dot(n.x - 2, n.y + 1, C.G2); dot(n.x - 1, n.y + 1, C.G2); dot(n.x, n.y + 1, C.G2)
	dot(n.x - 2, n.y + 2, C.G2); dot(n.x - 1, n.y + 2, C.G3)
end

function draw.tete(piece, p)
	local drag = clamp(p.wind.x * 0.5, -3, 2)
	local lift = clamp(p.wind.y * 0.6, -3, 0)
	if piece == "court" then
		stamp(p, -3, -3, { "..hhh.", ".hlhhh", "hhh...", ".h....", ".h...." })
	elseif piece == "long" then
		stamp(p, -3, -3, { "..hhh.", ".hlhhh", "hlh..." })
		for y = 0, 6 do
			local x = -3 + round(drag * y / 6)
			local up = p.quarter and 0 or round(lift * y / 6)
			headdot(p, x, y + up, y % 3 == 1 and C.HAIR_L or C.HAIR)
			if y < 6 then headdot(p, x + 1, y + up, C.HAIR) end
		end
	elseif piece == "barbe" then
		stamp(p, -2, -1, { "h....", "h....", "h.hhh", ".hhlhh" })
		for y = 3, 6 do
			local x = 1 + round(drag * 0.6 * (y - 2) / 4)
			headdot(p, x, y, C.HAIR)
			if y < 6 then headdot(p, x + 1, y, C.HAIR_L) end
			if y < 5 then headdot(p, x + 2, y, C.HAIR) end
		end
	elseif piece == "masque" then
		stamp(p, -2, -2, { "..lll.", "hhllll", "..ltll", "..llll", "...hl." })
	end
end

function draw.chapeau(piece, p)
	local function bend(base, height, k)      -- la pointe penche, la base tient
		return function(y) return round((p.tip * (k or 1) + 2 * (k or 1)) * ((base - y) / height) ^ 1.6) end
	end
	if piece == "pointu" then
		stamp(p, -4, -10, { ".1.......", ".12......", "..12.....", "..122....", "..1223...", "..1223...", "..12223..", "..44444.." }, bend(-3, 7))
		stamp(p, -4, -2, { "111111112" })
	elseif piece == "sorciere" then
		stamp(p, -5, -10, { "11.........", ".122.......", "..122......", "...122.....", "...1223....", "...12223...", "...12223...", "...11111..." }, bend(-3, 7))
		stamp(p, -6, -2, { ".22222222222.", "3...........3" })
	elseif piece == "capuche" then
		stamp(p, -5, -4, { "...1112..", "..122222.", ".1222..33", "12223....", "2223.....", "..23.....", "..223....", "...222..." })
		stamp(p, -7, -1, { "12", ".3" }, function() return round(p.tip * 0.4 + 0.8) end)
	elseif piece == "haut" then
		stamp(p, -3, -9, { ".11112", ".12223", ".12223", ".12223", ".12223", ".12223", ".44444" }, bend(-3, 6, 0.3))
		stamp(p, -4, -2, { "111111112" })
	elseif piece == "melon" then
		stamp(p, -4, -6, { "...112...", "..12223..", "..12223..", "..44444..", "111111112" })
	elseif piece == "crete" then
		stamp(p, -4, -8, { "1..1.....", "1.12.1...", "12122.1..", ".2122122.", "..222222.", "..33333.." }, bend(-3, 5, 0.7))
	elseif piece == "couronne" then
		stamp(p, -2, -6, { "1.1.1", "1.1.1", "12t22", "33333" })
	elseif piece == "casquette" then
		stamp(p, -3, -5, { "..112...", ".12223..", ".12223..", "..33311111" })
	elseif piece == "cornes" then
		-- Casque de profil : la corne proche devant, la lointaine derrière.
		stamp(p, -3, -7, { ".1....3", "11....3", "12...3.", ".12.33.", ".12223.", ".33333." })
	elseif piece == "turban" then
		stamp(p, -3, -6, { "..112..", ".12231.", "1223122", "2231223", ".33333." })
		for y = 0, 5 do
			local x = -3 + round(clamp(p.wind.x * 0.5, -3, 2) * y / 5)
			headdot(p, x, -1 + y, y % 2 == 0 and C.G2 or C.G1)
		end
	end
end

function draw.baguette(piece, p)
	if p.smear then      -- traînée du geste
		for k = 1, #p.smear - 1 do line(add(p.neck, p.smear[k]), add(p.neck, p.smear[k + 1]), C.TIP) end
	end
	local _, hand = joint(p.shoulder, add(p.shoulder, p.arm), 3.1, -1)
	hand = V(round(hand.x), round(hand.y))
	local w = p.wand
	local l = max(0.01, len(w))
	local d = V(w.x / l, w.y / l)
	local tip = add(hand, w)
	if piece == "baton" then
		local low = add(hand, mul(d, -5))
		low.y = min(low.y, p.ground)
		line(low, add(hand, mul(d, -1)), C.WOOD)
		line(add(hand, d), tip, C.WOOD)
		dot(tip.x + d.y, tip.y - d.x, C.WOOD); dot(tip.x - d.y, tip.y + d.x, C.WOOD)
	elseif piece == "tordue" then
		local bend = add(add(hand, mul(w, 0.5)), V(-d.y, d.x))
		line(add(hand, d), bend, C.WOOD)
		line(bend, tip, C.WOOD)
	else
		line(add(hand, d), tip, C.WOOD)
	end
	dot(tip.x, tip.y, C.TIP)
end

-- Fichier --------------------------------------------------------------------

local spr = Sprite(S, S, ColorMode.RGB)
spr.gridBounds = Rectangle(0, 0, S, S)
local total, frames = 0, {}
for _, m in ipairs(MOVES) do
	local list = poses(m)
	for i = 0, m[2] - 1 do
		total = total + 1
		frames[total] = { list[i], m }
	end
end
while #spr.frames < total do spr:newEmptyFrame() end
for f = 1, total do spr.frames[f].duration = 1 / frames[f][2][3] end
local f = 1
for _, m in ipairs(MOVES) do
	local tag = spr:newTag(f, f + m[2] - 1)
	tag.name = m[1]
	f = f + m[2]
end
local first = spr.layers[1]
for _, g in ipairs(PIECES) do
	local group = spr:newGroup()
	group.name = g[1]
	for n, piece in ipairs(g[2]) do
		local layer = spr:newLayer()
		layer.name = piece
		layer.parent = group
		layer.isVisible = n == 1      -- à l'ouverture, on voit un mage complet
		for i = 1, total do
			img = Image(S, S, ColorMode.RGB)
			lowest_row = frames[i][1].quarter and 29 or S - 1      -- couché, rien ne passe sous le sol
			draw[g[1]](piece, frames[i][1])
			if not img:isEmpty() then spr:newCel(layer, i, img, Point(0, 0)) end
		end
	end
	group.isExpanded = false
end
-- Fond vert, pour voir les gris. Le jeu ne lit que les groupes.
first.name = "fond"
first.isContinuous = true
local green = Image(S, S, ColorMode.RGB)
green:clear(Color { r = 0x66, g = 0xbb, b = 0x77, a = 255 })
local all = {}
for i = 1, total do spr:newCel(first, i, green, Point(0, 0)); all[i] = i end
app.layer = first
app.range.layers = { first }
app.range.frames = all
app.command.LinkCels()
first.isEditable = false
local pal = Palette(16)
for i, name in ipairs({ "SKIN", "SKIN_D", "EYE", "SUIT", "SUIT_L", "SUIT_D", "BOOT", "BOOT_D", "HAIR", "HAIR_L", "WOOD", "TIP", "G1", "G2", "G3", "G4" }) do
	pal:setColor(i - 1, Color(C[name]))
end
spr:setPalette(pal)
spr:saveAs(app.params.sortie)
print(total .. " cases dessinées dans " .. app.params.sortie)
