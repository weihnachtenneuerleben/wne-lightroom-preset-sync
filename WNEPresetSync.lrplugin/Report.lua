--[[----------------------------------------------------------------------------
Report.lua
Macht aus dem Ergebnis von Sync.run Symbole und Texte für das Fenster.
------------------------------------------------------------------------------]]

local PresetLogic = require 'PresetLogic'

local Report = {}

--- Anzahl Presets, die installiert oder aktualisiert würden
function Report.pending(out)
	local n = 0
	for _, r in ipairs(out.results) do
		if PresetLogic.PENDING[r.state] then n = n + 1 end
	end
	return n
end

-- Darstellung im Fenster: je Zustand ein Symbol und ein kurzer Text
local STATE = {
	current = { 'ok', 'aktuell' },
	installed = { 'ok', 'installiert' },
	updated = { 'ok', 'aktualisiert, alte Fassung gesichert' },
	install = { 'warn', 'fehlt, wird installiert' },
	update = { 'warn', 'veraltet, wird aktualisiert' },
	move = { 'warn', 'liegt an anderer Stelle, wird nach WNE verschoben (alte Datei gesichert)' },
	moved = { 'ok', 'nach WNE verschoben, alte Datei gesichert' },
	missing = { 'error', 'fehlt im Paket' },
	error = { 'error', 'Fehler' },
}

--- Zeile für ein Preset: Symbol (ok, warn, error, wait), Text, Zusatzzeile
function Report.row(r, nameMissing)
	if nameMissing and r.item.kind == 'export' then
		return 'wait', 'wartet auf deinen Namen', ''
	end
	local st = STATE[r.state] or { 'error', tostring(r.state) }
	local detail = (r.elsewhere and ('vorhanden: ' .. r.elsewhere)) or (r.error and tostring(r.error)) or ''
	return st[1], st[2], detail
end

--- Überschrift über allem: Symbol, Satz, Unterzeile
function Report.headline(out, applied, nameMissing)
	local errors = 0
	for _, r in ipairs(out.results) do
		if r.state == 'error' or r.state == 'missing' then errors = errors + 1 end
	end
	local n = Report.pending(out)
	if errors > 0 then
		return 'error', 'Es gab ein Problem', 'Details stehen bei den Presets.'
	elseif applied and out.changedDevelop then
		return 'ok', 'Fertig installiert', 'Bitte Lightroom neu starten, damit die Entwicklungs-Presets erscheinen.'
	elseif applied and out.changed then
		return 'ok', 'Fertig installiert', 'Die Export-Presets sind sofort da, kein Neustart nötig.'
	elseif nameMissing then
		return 'warn', 'Bitte deinen Namen eintragen', 'Er kommt in jeden exportierten Dateinamen.'
	elseif n > 0 then
		return 'warn', n == 1 and '1 Preset fehlt oder ist veraltet' or (n .. ' Presets fehlen oder sind veraltet'),
			'Mit „Installieren“ bringst du alles auf den Stand des Pakets.'
	end
	return 'ok', 'Alles aktuell', 'Dieser Rechner hat den Stand des Pakets ' .. out.packageVersion .. '.'
end

--- Woher das Paket kommt, für den Fuß des Fensters
function Report.source(pkg)
	if not pkg then return 'kein Paket' end
	local where = ({
		github = 'von GitHub',
		cache = 'zwischengespeichert',
		bundled = 'im Plugin mitgeliefert',
	})[pkg.source] or pkg.source
	local text = 'Paket ' .. tostring(pkg.version) .. ' ' .. where
	if pkg.note then text = text .. ' (' .. pkg.note .. ')' end
	return text
end

return Report
