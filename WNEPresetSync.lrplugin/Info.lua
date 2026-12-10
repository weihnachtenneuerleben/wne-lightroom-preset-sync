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

	-- Hauptfenster und Rauschreduzierung nach ISO (ersetzt Bulk Develop)
	LrLibraryMenuItems = {
		{ title = 'Presets synchronisieren...', file = 'MainDialog.lua' },
		{ title = 'Rauschreduzierung nach ISO...', file = 'IsoDialog.lua' },
	},
	LrExportMenuItems = {
		{ title = 'Presets synchronisieren...', file = 'MainDialog.lua' },
		{ title = 'Rauschreduzierung nach ISO...', file = 'IsoDialog.lua' },
	},

	-- Nachbearbeitungsaktion im Export-Dialog (ersetzt den Metadata Wrangler)
	LrExportFilterProvider = {
		{ title = 'WNE Datumsstichwort', file = 'DateKeywordFilter.lua', id = 'datumsstichwort' },
	},

	VERSION = { major = 0, minor = 9, revision = 1, build = 0 },
}
