-- Exporte skins/mage.aseprite vers les bandes lues par le jeu : skins/pieces/<groupe>/<calque>/<étiquette>.png.
-- Lancé par ./contresort.sh exporter-skins. N'écrit que les images qui ont changé.

local spr = app.open(app.params.source)
local S, made = spr.width, 0
for _, group in ipairs(spr.layers) do
	if group.isGroup then
		for _, layer in ipairs(group.layers) do
			local dir = app.fs.joinPath(app.params.pieces, group.name, layer.name)
			app.fs.makeAllDirectories(dir)
			for _, tag in ipairs(spr.tags) do
				local n = tag.toFrame.frameNumber - tag.fromFrame.frameNumber + 1
				local strip = Image(S * n, S, ColorMode.RGB)
				for i = 0, n - 1 do
					local cel = layer:cel(tag.fromFrame.frameNumber + i)
					if cel then
						local cell = Image(S, S, ColorMode.RGB)      -- rien ne déborde sur la case voisine
						cell:drawImage(cel.image, cel.position)
						strip:drawImage(cell, Point(i * S, 0))
					end
				end
				local path = app.fs.joinPath(dir, tag.name .. ".png")
				local old = app.fs.isFile(path) and Image { fromFile = path }
				if not old or old.colorMode ~= ColorMode.RGB or not old:isEqual(strip) then
					strip:saveAs(path)
					made = made + 1
				end
			end
		end
	end
end
print(made .. " images exportées")
