--[[----------------------------------------------------------------------------
IsoDialog.lua
Bibliothek/Datei > Zusatzmoduloptionen > WNE Rauschreduzierung nach ISO...
Setzt für die ausgewählten Raw-Fotos die Rauschreduzierung nach den
Team-Regeln (iso-regeln.txt aus dem Preset-Paket). Ersetzt "Bulk Develop"
von Jeffrey Friedl. Zeigt vorher, was sich ändert; ein Rückgängig-Schritt.
------------------------------------------------------------------------------]]

local LrApplication = import 'LrApplication'
local LrDialogs = import 'LrDialogs'
local LrFunctionContext = import 'LrFunctionContext'
local LrView = import 'LrView'

local IsoRules = require 'IsoRules'
local Source = require 'Source'

local TITLE = 'WNE Rauschreduzierung nach ISO'
local MAX_CAMERAS = 12
local MAX_DETAILS = 10

-- Zahl mit Komma, ohne überflüssige Nullen (0,7 / 1 / -0,35)
local function num(v)
	v = tonumber(v) or 0
	local s = string.format('%.2f', v):gsub('0+$', ''):gsub('%.$', '')
	if v > 0 then s = '+' .. s end
	return (s:gsub('%.', ','))
end

-- eine Zeile je geändertem Foto: Name, Ausgangslage, alt -> neu
local function detail(e)
	local d = e.info
	local parts = {}
	if e.plan.lum then parts[#parts + 1] = 'Luminanz ' .. (tonumber(d.lum) or 0) .. ' → ' .. e.plan.lum end
	if e.plan.color then parts[#parts + 1] = 'Farbe ' .. (tonumber(d.color) or 25) .. ' → ' .. e.plan.color end
	return d.name .. ' (ISO ' .. tostring(d.iso) .. ', Belichtung ' .. num(d.exposure) .. ', Tiefen ' .. num(d.shadows) .. '): '
		.. table.concat(parts, ', ')
end

local function plural(n, one, many) return n .. ' ' .. (n == 1 and one or many) end

-- welche Regeln greifen, z. B. Luminanz „Nikon Z6_3“ (Modell), Farbe unverändert
local function rulesText(used)
	local parts = {}
	for _, a in ipairs(IsoRules.ARTS) do
		local u = used[a.key]
		if u then
			parts[#parts + 1] = a.name .. ' „' .. u.rule.name .. '“' .. (u.how == 'Standard' and '' or ' (' .. u.how .. ')')
		else
			parts[#parts + 1] = a.name .. ' unverändert'
		end
	end
	return table.concat(parts, ', ')
end

-- Fotos prüfen; gibt Liste { photo, plan } und Kamera-Übersicht zurück
local function inspect(catalog, photos, rules, progress)
	local raw = catalog:batchGetRawMetadata(photos, { 'isoSpeedRating', 'fileFormat', 'path' })
	local fmt = catalog:batchGetFormattedMetadata(photos, { 'cameraMake', 'cameraModel' })
	local list, cameras, order, skipped = {}, {}, {}, {}
	for i, photo in ipairs(photos) do
		if progress:isCanceled() then return nil end
		local r, f = raw[photo] or {}, fmt[photo] or {}
		local ds = photo:getDevelopSettings() or {}
		local info = {
			fileFormat = r.fileFormat, path = r.path, iso = r.isoSpeedRating,
			make = f.cameraMake, model = f.cameraModel,
			lum = ds.LuminanceSmoothing, color = ds.ColorNoiseReduction,
			exposure = ds.Exposure2012, shadows = ds.Shadows2012,
		}
		info.name = type(r.path) == 'string' and (r.path:match('([^/\\]+)$') or r.path) or '?'
		if photo:getRawMetadata('isVirtualCopy') then
			info.name = info.name .. ' (' .. (photo:getFormattedMetadata('copyName') or 'Kopie') .. ')'
		end
		local p = IsoRules.plan(rules, info)
		list[#list + 1] = { photo = photo, plan = p, info = info }
		if p.state == 'skip' then
			skipped[p.reason] = (skipped[p.reason] or 0) + 1
		else
			local key = (f.cameraMake or '?') .. ' / ' .. (f.cameraModel or '?')
			local c = cameras[key]
			if not c then
				c = { name = key, rules = rulesText(p.used), count = 0, change = 0 }
				cameras[key] = c
				order[#order + 1] = c
			end
			c.count = c.count + 1
			if p.state == 'change' then c.change = c.change + 1 end
		end
		progress:setPortionComplete(i, #photos)
	end
	table.sort(order, function(a, b) return a.count > b.count end)
	return list, order, skipped
end

local function summary(list, cameras, skipped, cfg, origin)
	local change, same, skip = 0, 0, 0
	for _, e in ipairs(list) do
		if e.plan.state == 'change' then change = change + 1
		elseif e.plan.state == 'same' then same = same + 1
		else skip = skip + 1 end
	end
	local parts = { change .. (change == 1 and ' wird' or ' werden') .. ' geändert' }
	if same > 0 then parts[#parts + 1] = same .. (same == 1 and ' bleibt' or ' bleiben') .. ' unverändert' end
	if skip > 0 then parts[#parts + 1] = skip .. ' übersprungen' end
	local lines = {
		plural(#list, 'Foto', 'Fotos') .. ' ausgewählt: ' .. table.concat(parts, ', ') .. '.',
	}
	if skip > 0 then
		local why = {}
		for reason, n in pairs(skipped) do why[#why + 1] = reason .. ': ' .. n end
		table.sort(why)
		lines[#lines + 1] = 'Übersprungen (' .. table.concat(why, ', ') .. ')'
	end
	lines[#lines + 1] = ''
	for i, c in ipairs(cameras) do
		if i > MAX_CAMERAS then
			lines[#lines + 1] = '… und ' .. (#cameras - MAX_CAMERAS) .. ' weitere Kameras'
			break
		end
		lines[#lines + 1] = c.name .. ': ' .. plural(c.count, 'Foto', 'Fotos') .. ', ' .. c.change
			.. ' ändern – ' .. c.rules
	end
	local details = {}
	for _, e in ipairs(list) do
		if e.plan.state == 'change' then details[#details + 1] = detail(e) end
	end
	local foot = { 'Regeln: ' .. origin .. '.' }
	if cfg.keyword then
		foot[#foot + 1] = 'Geänderte Fotos bekommen das Stichwort „' .. cfg.keyword .. '“.'
	end
	foot[#foot + 1] = 'Rückgängig in einem Schritt mit Bearbeiten > Rückgängig.'
	return { head = lines, details = details, foot = foot }, change
end

-- Fensterinhalt: wenige Änderungen direkt, viele in einem Feld zum Scrollen
-- und Kopieren (⌘A, ⌘C)
local function contents(f, s)
	local function text(lines)
		return f:static_text { title = table.concat(lines, '\n'), width_in_chars = 90, height_in_lines = #lines }
	end
	local items = { spacing = f:control_spacing(), text(s.head) }
	if #s.details > 0 and #s.details <= MAX_DETAILS then
		items[#items + 1] = text(s.details)
	elseif #s.details > MAX_DETAILS then
		items[#items + 1] = f:static_text { title = 'Änderungen je Foto (zum Kopieren: hineinklicken, ⌘A, ⌘C):' }
		items[#items + 1] = f:edit_field {
			value = table.concat(s.details, '\n'), width_in_chars = 90, height_in_lines = 12,
		}
	end
	items[#items + 1] = text(s.foot)
	return f:column(items)
end

local function apply(catalog, list, cfg)
	local n = 0
	catalog:withWriteAccessDo(TITLE, function()
		local keyword = cfg.keyword and catalog:createKeyword(cfg.keyword, {}, false, nil, true)
		for _, e in ipairs(list) do
			if e.plan.state == 'change' then
				local settings = {}
				if e.plan.lum then settings.LuminanceSmoothing = e.plan.lum end
				if e.plan.color then settings.ColorNoiseReduction = e.plan.color end
				e.photo:applyDevelopSettings(settings, TITLE)
				if keyword then e.photo:addKeyword(keyword) end
				n = n + 1
			end
		end
	end, { timeout = 300 })
	return n
end

LrFunctionContext.postAsyncTaskWithContext(TITLE, function(context)
	LrDialogs.attachErrorDialogToFunctionContext(context)
	local catalog = LrApplication.activeCatalog()
	local photos = catalog:getTargetPhotos()
	if #photos == 0 then
		LrDialogs.message(TITLE, 'Bitte zuerst Fotos auswählen.', 'info')
		return
	end

	local progress = LrDialogs.showModalProgressDialog {
		title = TITLE, caption = 'Regeln laden …', functionContext = context,
	}
	local text, origin = Source.isoRules(Source.load())
	if not text then
		progress:done()
		LrDialogs.message(TITLE, 'Im Preset-Paket gibt es noch keine ISO-Regeln. Bitte im Fenster WNE Preset Sync die Presets aktualisieren und das Plugin auf den neuesten Stand bringen.', 'warning')
		return
	end
	local cfg, err = IsoRules.parse(text)
	if not cfg then
		progress:done()
		LrDialogs.message(TITLE, 'Die ISO-Regeln sind fehlerhaft (' .. origin .. '):\n' .. err, 'critical')
		return
	end
	progress:setCaption('Fotos prüfen …')
	local list, cameras, skipped = inspect(catalog, photos, cfg.rules, progress)
	progress:done()
	if not list then return end

	local s, change = summary(list, cameras, skipped, cfg, origin)
	local f = LrView.osFactory()
	if change == 0 then
		LrDialogs.presentModalDialog {
			title = TITLE,
			contents = contents(f, s),
			cancelVerb = '< exclude >',
			actionVerb = 'OK',
		}
		return
	end
	local result = LrDialogs.presentModalDialog {
		title = TITLE,
		contents = contents(f, s),
		actionVerb = plural(change, 'Foto', 'Fotos') .. ' ändern',
	}
	if result ~= 'ok' then return end
	local done = apply(catalog, list, cfg)
	LrDialogs.showBezel(plural(done, 'Foto', 'Fotos') .. ' angepasst')
end)
