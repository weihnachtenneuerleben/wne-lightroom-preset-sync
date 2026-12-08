--[[----------------------------------------------------------------------------
PluginInfo.lua
Eigener Bereich im Zusatzmodul-Manager: Icon, Kurzbeschreibung, Version.
------------------------------------------------------------------------------]]

local LrFileUtils = import 'LrFileUtils'
local LrHttp = import 'LrHttp'
local LrPathUtils = import 'LrPathUtils'

local PresetLogic = require 'PresetLogic'

local function sectionsForTopOfDialog(f, _)
	local text = LrFileUtils.readFile(LrPathUtils.child(_PLUGIN.path, 'Info.lua'))
	local version = PresetLogic.versionOfInfo(text) or '?'
	return {
		{
			title = 'WNE Preset Sync',
			f:row {
				spacing = f:control_spacing() * 2,
				f:picture { value = _PLUGIN:resourceId('icon.png') },
				f:column {
					spacing = f:label_spacing(),
					fill_horizontal = 1,
					f:static_text {
						title = 'Presets des Fototeams von „Weihnachten neu erleben“ installieren und abgleichen.',
						font = '<system/bold>',
					},
					f:static_text {
						title = 'Start: Bibliothek > Zusatzmoduloptionen > WNE Preset Sync...',
						font = '<system/small>',
					},
					f:static_text { title = 'Version ' .. version, font = '<system/small>' },
					f:row {
						spacing = f:control_spacing(),
						f:push_button {
							title = 'weihnachten-neu-erleben.de',
							action = function() LrHttp.openUrlInBrowser('https://weihnachten-neu-erleben.de/') end,
						},
						f:push_button {
							title = 'Presets auf GitHub',
							action = function() LrHttp.openUrlInBrowser('https://github.com/weihnachtenneuerleben/wne-lightroom-presets') end,
						},
						f:push_button {
							title = 'Anleitung',
							action = function() LrHttp.openUrlInBrowser('https://github.com/weihnachtenneuerleben/wne-lightroom-preset-sync#readme') end,
						},
					},
				},
			},
		},
	}
end

return {
	sectionsForTopOfDialog = sectionsForTopOfDialog,
}
