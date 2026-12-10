--[[----------------------------------------------------------------------------
ExifTool.lua
Mitgelieferte ExifTool (Ordner exiftool/, Phil Harvey, exiftool.org) über das
Perl von macOS aufrufen. Nur macOS.
Vorbild: Capture Time Sync (github.com/t0bn1k/lightroom-capture-time-sync, MIT).
------------------------------------------------------------------------------]]

local LrFileUtils = import 'LrFileUtils'
local LrPathUtils = import 'LrPathUtils'
local LrTasks = import 'LrTasks'

local PresetLogic = require 'PresetLogic'

local ExifTool = {}

local PERL = '/usr/bin/perl'

local function script()
	return LrPathUtils.child(LrPathUtils.child(_PLUGIN.path, 'exiftool'), 'exiftool')
end

local function shellQuote(s)
	return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

function ExifTool.available()
	return MAC_ENV and LrFileUtils.exists(PERL) == 'file' and LrFileUtils.exists(script()) == 'file'
end

function ExifTool.version()
	local v = LrFileUtils.readFile(LrPathUtils.child(LrPathUtils.child(_PLUGIN.path, 'exiftool'), 'VERSION'))
	return v and v:match('[%d%.]+') or '?'
end

-- ExifTool mit einer Argumentdatei ausführen (keine Pfade in der Shell);
-- gibt ok und die Ausgabe zurück. Im Async-Task aufrufen.
local function run(lines)
	local temp = LrPathUtils.getStandardFilePath('temp')
	local base = LrPathUtils.child(temp, 'WNEPresetSync-exiftool-' .. tostring(math.random(1, 1e9)))
	local argFile, outFile = base .. '.args', base .. '.out'
	local fh = io.open(argFile, 'w')
	if not fh then return false, 'Argumentdatei nicht anlegbar' end
	fh:write(table.concat(lines, '\n'), '\n')
	fh:close()
	local cmd = shellQuote(PERL) .. ' ' .. shellQuote(script()) .. ' -@ ' .. shellQuote(argFile)
		.. ' > ' .. shellQuote(outFile) .. ' 2>&1'
	local status = LrTasks.execute(cmd)
	local output = ''
	local oh = io.open(outFile, 'r')
	if oh then output = oh:read('*a') or ''; oh:close() end
	LrFileUtils.delete(argFile)
	LrFileUtils.delete(outFile)
	return status == 0, output
end

--- Stichwort in eine Datei schreiben (ergänzend, ohne Doppel)
function ExifTool.addKeyword(path, keyword)
	if not ExifTool.available() then return false, 'ExifTool nicht verfügbar (nur macOS)' end
	local lines = PresetLogic.keywordArgs(keyword, path)
	if not lines then return false, 'ungültiges Stichwort oder ungültiger Pfad' end
	local ok, output = run(lines)
	if not ok then return false, (output:gsub('%s+$', '')):sub(1, 200) end
	return true
end

return ExifTool
