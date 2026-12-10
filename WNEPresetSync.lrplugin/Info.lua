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

	VERSION = { major = 0, minor = 7, revision = 3, build = 0 },
}
