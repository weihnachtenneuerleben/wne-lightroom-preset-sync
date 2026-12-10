--[[----------------------------------------------------------------------------
WNE Preset Sync - Lightroom Classic plug-in
Holt die Presets des Fototeams von "Weihnachten neu erleben" von GitHub,
legt sie an die richtigen Stellen und zeigt den Stand.
https://github.com/weihnachtenneuerleben/wne-lightroom-preset-sync
Lizenz: MIT
------------------------------------------------------------------------------]]

return {
	LrSdkVersion = 10.0,
	LrSdkMinimumVersion = 6.0,

	LrToolkitIdentifier = 'com.github.weihnachtenneuerleben.wnepresetsync',
	LrPluginName = 'WNE Preset Sync',
	LrPluginInfoProvider = 'PluginInfo.lua',
	LrPluginInfoUrl = 'https://github.com/weihnachtenneuerleben/wne-lightroom-preset-sync',

	-- ein Menüpunkt, alle Aktionen im Fenster
	LrLibraryMenuItems = {
		{ title = 'WNE Preset Sync...', file = 'MainDialog.lua' },
	},
	LrExportMenuItems = {
		{ title = 'WNE Preset Sync...', file = 'MainDialog.lua' },
	},

	-- Nachbearbeitungsaktion im Export-Dialog (ersetzt den Metadata Wrangler)
	LrExportFilterProvider = {
		{ title = 'WNE Datumsstichwort', file = 'DateKeywordFilter.lua', id = 'datumsstichwort' },
	},

	VERSION = { major = 0, minor = 8, revision = 1, build = 0 },
}
