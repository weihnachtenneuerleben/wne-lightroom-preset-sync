--[[----------------------------------------------------------------------------
IsoRules.lua
Rauschreduzierung nach ISO (Ersatz für "Bulk Develop" von Jeffrey Friedl).
Reine Funktionen ohne Lightroom-Abhängigkeit (testbar mit lua).

Regeln kommen als Datei iso-regeln.txt mit dem Preset-Paket. Eine Zeile je
Kamera, Felder mit | getrennt:

  Kamera | ISO von-bis | Luminanz von-bis | je +1 EV | je +10 Tiefen | höchstens | Farbe | nur bei 0
  Standard | 1600-16000 | 0-30 | +10 | +10% | 50 | - | ja
  Stichwort | auto-iso-update

Kamera: "Standard", ein Hersteller (z. B. "Olympus") oder ein Modell
(z. B. "Nikon Z 6_2"); Groß/klein egal. Es gilt die genaueste Zeile:
Modell vor Hersteller vor Standard. Farbe "-" lässt die Farb-Rauschreduzierung
unverändert. "nur bei 0" = ja: Luminanz nur setzen, solange sie noch auf 0
steht (von Hand gesetzte Werte bleiben, ein zweiter Lauf ändert nichts).
------------------------------------------------------------------------------]]

local IsoRules = {}

local function trim(s) return (s:gsub('^%s+', ''):gsub('%s+$', '')) end

--- Kamera- und Herstellernamen vergleichbar machen
function IsoRules.norm(s)
	if type(s) ~= 'string' then return '' end
	return (trim(s):lower():gsub('%s+', ' '))
end

local function range(s, maxValue)
	local a, b = s:match('^(%d+)%s*%-%s*(%d+)$')
	a, b = tonumber(a), tonumber(b)
	if not a or a > maxValue or b > maxValue then return nil end
	return a, b
end

local function plain(s, maxValue)
	local n = tonumber(s:match('^%+?(%d+)$') or '')
	if not n or n > maxValue then return nil end
	return n
end

--- Text der Regeldatei lesen. Gibt { rules = {...}, keyword = '...' } zurück
--- oder nil und eine Fehlermeldung (mit Zeilennummer).
function IsoRules.parse(text)
	if type(text) ~= 'string' then return nil, 'iso-regeln.txt fehlt' end
	local out, n, seen = { rules = {}, keyword = nil }, 0, {}
	for line in (text .. '\n'):gmatch('([^\r\n]*)\r?\n') do
		n = n + 1
		local l = trim(line)
		if l ~= '' and l:sub(1, 1) ~= '#' then
			local f = {}
			for part in (l .. '|'):gmatch('([^|]*)|') do f[#f + 1] = trim(part) end
			local where = 'iso-regeln.txt Zeile ' .. n .. ': '
			if #f == 2 and IsoRules.norm(f[1]) == 'stichwort' then
				if not f[2]:match('^[%w%-_ ]+$') then return nil, where .. 'Stichwort nur aus Buchstaben, Ziffern, - und _' end
				out.keyword = f[2]
			elseif #f == 8 then
				local r = { name = f[1], key = IsoRules.norm(f[1]) }
				if r.key == '' then return nil, where .. 'Kamera fehlt' end
				if seen[r.key] then return nil, where .. f[1] .. ' steht doppelt' end
				seen[r.key] = true
				r.isoLow, r.isoHigh = range(f[2], 1000000)
				if not r.isoLow or r.isoLow < 1 or r.isoLow >= r.isoHigh then return nil, where .. 'ISO von-bis ungültig (z. B. 1600-3200)' end
				r.lumLow, r.lumHigh = range(f[3], 100)
				if not r.lumLow then return nil, where .. 'Luminanz von-bis ungültig (0 bis 100, z. B. 0-40)' end
				r.perEv = plain(f[4], 100)
				if not r.perEv then return nil, where .. 'je +1 EV ungültig (z. B. +10)' end
				r.shadowPct = tonumber(f[5]:match('^%+?(%d+)%s*%%?$') or '')
				if not r.shadowPct or r.shadowPct > 100 then return nil, where .. 'je +10 Tiefen ungültig (z. B. +10%)' end
				r.max = plain(f[6], 100)
				if not r.max then return nil, where .. 'höchstens ungültig (0 bis 100)' end
				if f[7] == '-' then
					r.color = nil
				else
					r.color = plain(f[7], 100)
					if not r.color then return nil, where .. 'Farbe ungültig (0 bis 100 oder -)' end
				end
				local only = IsoRules.norm(f[8])
				if only ~= 'ja' and only ~= 'nein' then return nil, where .. 'nur bei 0 muss ja oder nein sein' end
				r.onlyDefault = only == 'ja'
				out.rules[#out.rules + 1] = r
			else
				return nil, where .. 'braucht 8 Felder (oder "Stichwort | …")'
			end
		end
	end
	if #out.rules == 0 then return nil, 'iso-regeln.txt enthält keine Regel' end
	return out
end

--- passende Regel für Hersteller und Modell, und wie genau sie passt
--- ('Modell', 'Hersteller', 'Standard'); nil wenn keine passt
-- Hersteller, die unter einem anderen Namen weiterlaufen
local MAKE_ALIAS = { ['om digital solutions'] = 'olympus' }

function IsoRules.match(rules, make, model)
	local mk, md = IsoRules.norm(make), IsoRules.norm(model)
	local alias = MAKE_ALIAS[mk]
	local best, level, how
	for _, r in ipairs(rules) do
		local l, h
		if md ~= '' and (r.key == md or r.key == mk .. ' ' .. md) then
			l, h = 3, 'Modell'
		elseif mk ~= '' and (r.key == mk or mk:sub(1, #r.key + 1) == r.key .. ' ' or r.key == alias) then
			l, h = 2, 'Hersteller'
		elseif r.key == 'standard' then
			l, h = 1, 'Standard'
		end
		if l and (not level or l > level) then best, level, how = r, l, h end
	end
	return best, how
end

--- Luminanz-Rauschreduzierung nach Regel: ISO (logarithmisch zwischen den
--- Grenzen), plus Zuschlag je +1 EV angehobener Belichtung, dann Prozent je
--- +10 angehobener Tiefen, höchstens max, ganzzahlig
function IsoRules.luminance(rule, iso, exposure, shadows)
	local v
	if iso <= rule.isoLow then
		v = rule.lumLow
	elseif iso >= rule.isoHigh then
		v = rule.lumHigh
	else
		local t = (math.log(iso) - math.log(rule.isoLow)) / (math.log(rule.isoHigh) - math.log(rule.isoLow))
		v = rule.lumLow + (rule.lumHigh - rule.lumLow) * t
	end
	exposure, shadows = tonumber(exposure) or 0, tonumber(shadows) or 0
	if exposure > 0 then v = v + rule.perEv * exposure end
	if shadows > 0 then v = v * (1 + rule.shadowPct / 100 * shadows / 10) end
	if v > rule.max then v = rule.max end
	if v < 0 then v = 0 end
	return math.floor(v + 0.5)
end

--- Raw-Foto, für das die Regeln gelten? (keine zusammengefügten HDR-/Pano-DNGs)
function IsoRules.isRaw(fileFormat, path)
	if fileFormat ~= 'RAW' and fileFormat ~= 'DNG' then return false end
	if fileFormat == 'DNG' and type(path) == 'string' then
		local name = (path:match('([^/\\]+)$') or path):lower()
		if name:find('%-hdr') or name:find('%-pano') then return false end
	end
	return true
end

--- Was mit einem Foto passiert. p: { fileFormat, path, iso, make, model,
--- lum, color, exposure, shadows } (aktuelle Werte aus Lightroom).
--- Gibt eine Tabelle { state = 'change'|'same'|'skip', reason, rule, how,
--- lum, color } zurück; lum/color nil = nicht ändern.
function IsoRules.plan(rules, p)
	if not IsoRules.isRaw(p.fileFormat, p.path) then return { state = 'skip', reason = 'kein Raw' } end
	local iso = tonumber(p.iso)
	if not iso or iso <= 0 then return { state = 'skip', reason = 'keine ISO' } end
	local rule, how = IsoRules.match(rules, p.make, p.model)
	if not rule then return { state = 'skip', reason = 'keine Regel' } end
	local current = tonumber(p.lum) or 0
	local lum = IsoRules.luminance(rule, iso, p.exposure, p.shadows)
	if lum == current or (rule.onlyDefault and current ~= 0) then lum = nil end
	local color = rule.color
	if color ~= nil and tonumber(p.color) == color then color = nil end
	return { rule = rule, how = how, lum = lum, color = color, state = (lum or color) and 'change' or 'same' }
end

return IsoRules
