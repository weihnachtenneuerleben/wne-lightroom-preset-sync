--[[----------------------------------------------------------------------------
PresetLogic.lua
Reine Hilfsfunktionen ohne Lightroom-Abhängigkeit (testbar mit lua):
Kennung eines Presets lesen, Zielordner beschreiben, Aktion entscheiden.
------------------------------------------------------------------------------]]

local PresetLogic = {}

-- Ordner relativ zu ~/Library/Application Support (Mac) bzw. %APPDATA% (Windows)
PresetLogic.TARGET = {
	develop = { 'Adobe', 'CameraRaw', 'Settings', 'WNE' },
	export = { 'Adobe', 'Lightroom', 'Export Presets', 'WNE' },
	filter = { 'Adobe', 'Lightroom', 'Filter Presets', 'WNE' },
}

-- wo Lightroom Presets dieser Art sonst noch ablegt (Suche nach Doppelten)
PresetLogic.SCAN = {
	develop = { { 'Adobe', 'CameraRaw', 'Settings' }, { 'Adobe', 'CameraRaw', 'ImportedSettings' } },
	export = { { 'Adobe', 'Lightroom', 'Export Presets' } },
	filter = { { 'Adobe', 'Lightroom', 'Filter Presets' } },
}

PresetLogic.EXTENSION = { develop = 'xmp', export = 'lrtemplate', filter = 'lrtemplate' }

PresetLogic.BACKUP = { 'Adobe', 'Lightroom', 'WNE Preset Sync', 'Backup' }
PresetLogic.CACHE = { 'Adobe', 'Lightroom', 'WNE Preset Sync', 'Paket' }
PresetLogic.MODULES = { 'Adobe', 'Lightroom', 'Modules' }

--- eindeutige Kennung eines Presets aus dem Dateiinhalt
--- .xmp: crs:UUID="..."; .lrtemplate: id = "..." (oberste Ebene)
function PresetLogic.presetId(kind, content)
	if type(content) ~= 'string' then return nil end
	if kind == 'develop' then
		return content:match('crs:UUID="([%w%-]+)"')
	end
	return content:match('%sid%s*=%s*"([^"]+)"')
end

--- Was mit einem Preset passiert.
--- existing: Inhalt der Datei am Zielort oder nil
--- elsewhere: Pfad eines Presets mit gleicher Kennung an anderem Ort oder nil
function PresetLogic.decide(content, existing, elsewhere)
	if existing then
		if existing == content then return 'current' end
		return 'update'
	end
	if elsewhere then return 'elsewhere' end
	return 'install'
end

PresetLogic.LABEL = {
	current = 'aktuell',
	update = 'wird aktualisiert (alte Fassung wird gesichert)',
	updated = 'aktualisiert, alte Fassung gesichert',
	install = 'wird installiert',
	installed = 'installiert',
	elsewhere = 'schon vorhanden an anderer Stelle, übersprungen',
	missing = 'fehlt im Paket',
	error = 'Fehler',
}

--- Friedl-Plugins anhand der Ordnernamen im Modules-Ordner erkennen
function PresetLogic.findFriedl(names)
	local found = { wrangler = false, bulk = false }
	for _, n in ipairs(names or {}) do
		local l = n:lower()
		if l:find('metadatawrangler', 1, true) then found.wrangler = true end
		if l:find('bulk%-develop') then found.bulk = true end
	end
	return found
end

--- Name im Dateinamen: "Erika", "Mustermann" -> "ErikaMustermann"
--- Umlaute werden umschrieben, Leer- und Sonderzeichen entfernt
local UMLAUT = { ['ä'] = 'ae', ['ö'] = 'oe', ['ü'] = 'ue', ['Ä'] = 'Ae', ['Ö'] = 'Oe', ['Ü'] = 'Ue', ['ß'] = 'ss' }
function PresetLogic.fileName(first, last)
	local s = (first or '') .. (last or '')
	for k, v in pairs(UMLAUT) do s = s:gsub(k, v) end
	return (s:gsub('[^%w%-]', ''))
end

--- Name aus einem Export-Preset lesen (tokenCustomString)
function PresetLogic.nameFromPreset(content)
	if type(content) ~= 'string' then return nil end
	local n = content:match('tokenCustomString%s*=%s*"([^"]*)"')
	if n and n ~= '' then return n end
	return nil
end

--- Namen in ein Export-Preset einsetzen
function PresetLogic.personalize(content, name)
	if type(content) ~= 'string' or not name or name == '' then return content end
	local out = content:gsub('(tokenCustomString%s*=%s*)"[^"]*"', '%1"' .. name .. '"', 1)
	return out
end

-- Versionsnummer als Text ("0.2.3") aus dem Inhalt von Info.lua
function PresetLogic.versionOfInfo(text)
	if type(text) ~= 'string' then return nil end
	local major = text:match('major%s*=%s*(%d+)')
	local minor = text:match('minor%s*=%s*(%d+)')
	local revision = text:match('revision%s*=%s*(%d+)')
	if not (major and minor and revision) then return nil end
	return major .. '.' .. minor .. '.' .. revision
end

--------------------------------------------------------------------------------
-- Paket von GitHub

local function trim(v) return (v:gsub('^%s+', ''):gsub('%s+$', '')) end

--- manifest.txt lesen: eine Zeile je Preset "Art | Datei | Anzeigename",
--- Kommentare mit #. Gibt die Liste zurück oder nil und eine Fehlermeldung.
--- Dateipfade müssen im Ordner der Art liegen (kein "..", kein Unterordner),
--- damit ein Paket nichts außerhalb seines Ordners schreiben kann.
function PresetLogic.parseManifest(text)
	if type(text) ~= 'string' then return nil, 'manifest.txt fehlt' end
	local items, n = {}, 0
	for line in (text .. '\n'):gmatch('([^\r\n]*)\r?\n') do
		n = n + 1
		local l = trim(line)
		if l ~= '' and l:sub(1, 1) ~= '#' then
			local kind, file, name = l:match('^([^|]+)|([^|]+)|([^|]+)$')
			if not kind then return nil, 'manifest.txt Zeile ' .. n .. ' unlesbar' end
			kind, file, name = trim(kind), trim(file), trim(name)
			local ext = PresetLogic.EXTENSION[kind]
			if not ext then return nil, 'manifest.txt Zeile ' .. n .. ': unbekannte Art ' .. kind end
			local folder, leaf = file:match('^([%w]+)/([^/\\]+)$')
			if folder ~= kind or leaf:find('..', 1, true) or leaf:sub(-#ext - 1):lower() ~= '.' .. ext then
				return nil, 'manifest.txt Zeile ' .. n .. ': ungültiger Pfad ' .. file
			end
			items[#items + 1] = { kind = kind, file = file, name = name }
		end
	end
	if #items == 0 then return nil, 'manifest.txt ist leer' end
	return items
end

--- Tag des neuesten Releases aus der Antwort der GitHub-API.
--- Lightroom hat keinen JSON-Parser; das Feld ist ein einfacher Text.
function PresetLogic.releaseTag(json)
	if type(json) ~= 'string' then return nil end
	local tag = json:match('"tag_name"%s*:%s*"([^"]+)"')
	if tag and tag:match('^[%w%._%-]+$') then return tag end
	return nil
end

--- Pfad für eine URL kodieren: "develop/WNE b&w.xmp" -> "develop/WNE%20b%26w.xmp"
function PresetLogic.urlPath(path)
	return (path:gsub('[^%w%-%._~/]', function(c) return string.format('%%%02X', c:byte()) end))
end

--- Paketordner und Anzeigenamen gleich? (Fenster zeigt feste Zeilen)
function PresetLogic.sameItems(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do
		if a[i].kind ~= b[i].kind or a[i].name ~= b[i].name then return false end
	end
	return true
end

return PresetLogic
