--[[----------------------------------------------------------------------------
Sync.lua
Prüft und installiert die Presets eines Pakets (siehe Source.lua).
Überschreibt nur Dateien im Unterordner WNE; eigene Presets bleiben unberührt.
------------------------------------------------------------------------------]]

local LrDate = import 'LrDate'
local LrFileUtils = import 'LrFileUtils'
local LrPathUtils = import 'LrPathUtils'

local Files = require 'Files'
local PresetLogic = require 'PresetLogic'

local Sync = {}

local join, readAll, writeAll = Files.join, Files.readAll, Files.writeAll
Sync.appData = Files.appData

--- Kennung -> Pfad für alle vorhandenen Presets einer Art
local function indexExisting(kind, base)
	local index = {}
	local ext = PresetLogic.EXTENSION[kind]
	for _, parts in ipairs(PresetLogic.SCAN[kind]) do
		local root = join(base, parts)
		if LrFileUtils.exists(root) == 'directory' then
			for file in LrFileUtils.recursiveFiles(root) do
				if LrPathUtils.extension(file):lower() == ext then
					local id = PresetLogic.presetId(kind, readAll(file))
					if id and not index[id] then index[id] = file end
				end
			end
		end
	end
	return index
end

local function friedlStatus(base)
	local names = {}
	local modules = join(base, PresetLogic.MODULES)
	if LrFileUtils.exists(modules) == 'directory' then
		for entry in LrFileUtils.directoryEntries(modules) do
			names[#names + 1] = LrPathUtils.leafName(entry)
		end
	end
	return PresetLogic.findFriedl(names), modules
end

--- apply = false: nur prüfen. name: Name für den Dateinamen (Export-Presets).
--- pkg: Paket aus Source.load(). Gibt eine Liste von Ergebnissen zurück.
function Sync.run(apply, name, pkg)
	local base = Sync.appData()
	local indexes, results = {}, {}
	local stamp = LrDate.timeToUserFormat(LrDate.currentTime(), '%Y%m%d-%H%M%S')
	local backupDir = LrPathUtils.child(join(base, PresetLogic.BACKUP), stamp)
	local changed, changedDevelop = false, false

	for _, item in ipairs(pkg.items) do
		local r = { item = item }
		local src = Files.childPath(pkg.base, item.file)
		local content = readAll(src)
		if content and item.kind == 'export' then content = PresetLogic.personalize(content, name) end
		if not content then
			r.state = 'missing'
		else
			local targetDir = join(base, PresetLogic.TARGET[item.kind])
			local dst = LrPathUtils.child(targetDir, LrPathUtils.leafName(item.file))
			r.path = dst
			indexes[item.kind] = indexes[item.kind] or indexExisting(item.kind, base)
			local id = PresetLogic.presetId(item.kind, content)
			local other = id and indexes[item.kind][id]
			if other == dst then other = nil end
			r.elsewhere = other
			r.state = PresetLogic.decide(content, readAll(dst), other)

			if apply and (r.state == 'install' or r.state == 'update') then
				LrFileUtils.createAllDirectories(targetDir)
				if r.state == 'update' then
					LrFileUtils.createAllDirectories(backupDir)
					writeAll(LrPathUtils.child(backupDir, LrPathUtils.leafName(dst)), readAll(dst))
				end
				local ok, err = writeAll(dst, content)
				if ok then
					r.state = (r.state == 'update') and 'updated' or 'installed'
					changed = true
					if item.kind == 'develop' then changedDevelop = true end
				else
					r.state = 'error'
					r.error = err
				end
			end
		end
		results[#results + 1] = r
	end

	local friedl, modules = friedlStatus(base)
	return {
		results = results,
		friedl = friedl,
		modulesDir = modules,
		changed = changed,
		changedDevelop = changedDevelop,
		packageVersion = pkg.version,
		backupDir = backupDir,
	}
end

return Sync
