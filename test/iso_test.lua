-- Tests für IsoRules (Rauschreduzierung nach ISO): lua test/iso_test.lua
package.path = 'WNEPresetSync.lrplugin/?.lua;' .. package.path
local R = require 'IsoRules'

local n = 0
local function eq(a, b, what)
	n = n + 1
	if a ~= b then error(what .. ': erwartet ' .. tostring(b) .. ', bekommen ' .. tostring(a), 2) end
end

local text = [[
# Kommentar
Kamera | ISO von-bis | Luminanz von-bis | je +1 EV | je +10 Tiefen | höchstens | Farbe
]]
eq(R.parse(text), nil, 'Kopfzeile ist keine Regel')

text = [[
# Kamera | ISO von-bis | Luminanz von-bis | je +1 EV | je +10 Tiefen | höchstens | Farbe
Standard    | 1600-3200 | 0-40 | +10 | +10% | 50 | 25 | nein
Olympus     |  800-1600 | 0-40 | +10 | +10% | 50 | 25 | nein
Nikon Z 6_2 | 1600-3200 | 0-30 | +5  | 0%   | 40 | - | nein
Stichwort   | auto-iso-update
]]
local cfg, err = R.parse(text)
eq(err, nil, 'gültige Datei')
eq(#cfg.rules, 3, 'drei Regeln')
eq(cfg.keyword, 'auto-iso-update', 'Stichwort')
eq(cfg.rules[3].color, nil, 'Farbe - bleibt unverändert')
eq(cfg.rules[2].isoLow, 800, 'ISO von')

-- Fehler mit Zeilennummer
local _, e = R.parse('Standard | 3200-1600 | 0-40 | +10 | +10% | 50 | 25 | nein')
eq(e:find('Zeile 1', 1, true) ~= nil, true, 'ISO verkehrt herum')
_, e = R.parse('Standard | 1600-3200 | 0-140 | +10 | +10% | 50 | 25 | nein')
eq(e:find('Luminanz', 1, true) ~= nil, true, 'Luminanz über 100')
_, e = R.parse('Standard | 1600-3200 | 0-40 | +10 | +10% | 50 | 25')
eq(e:find('8 Felder', 1, true) ~= nil, true, 'zu wenig Felder')
_, e = R.parse('Standard | 1600-3200 | 0-40 | +10 | +10% | 50 | 25 | nein\nstandard | 100-200 | 0-1 | 0 | 0 | 1 | 1 | nein')
eq(e:find('doppelt', 1, true) ~= nil, true, 'doppelte Kamera')
_, e = R.parse('Stichwort | a;b')
eq(e:find('Stichwort', 1, true) ~= nil, true, 'Stichwort mit Sonderzeichen')
eq(select(2, R.parse('')), 'iso-regeln.txt enthält keine Regel', 'leere Datei')
eq(select(2, R.parse(nil)), 'iso-regeln.txt fehlt', 'keine Datei')

-- Zuordnung: Modell vor Hersteller vor Standard
local r, how = R.match(cfg.rules, 'NIKON CORPORATION', 'NIKON Z 6_2')
eq(r.name, 'Nikon Z 6_2', 'Modell')
eq(how, 'Modell', 'wie genau')
r, how = R.match(cfg.rules, 'OLYMPUS CORPORATION', 'E-M1MarkIII')
eq(r.name, 'Olympus', 'Hersteller als erstes Wort')
r = R.match(cfg.rules, 'OM Digital Solutions', 'OM-1')
eq(r.name, 'Olympus', 'OM System zählt als Olympus')
r = R.match(cfg.rules, 'OLYMPUS', 'E-M10')
eq(r.name, 'Olympus', 'Hersteller genau')
r, how = R.match(cfg.rules, 'Canon', 'Canon EOS R6')
eq(r.name, 'Standard', 'unbekannte Kamera nimmt Standard')
eq(how, 'Standard', 'wie genau: Standard')
local sonyRules = R.parse('Sony ILCE-7M3 | 100-200 | 0-1 | 0 | 0 | 1 | 1 | nein')
eq(R.match(sonyRules.rules, 'SONY', 'ILCE-7M3').name, 'Sony ILCE-7M3', 'Hersteller plus Modell')
eq(R.match(sonyRules.rules, 'SONY', 'ILCE-7M4'), nil, 'ohne Standard keine Regel')
eq(R.match(cfg.rules, 'OLYMPUSX', 'A'), R.match(cfg.rules, 'X', 'A'), 'kein Teilwort-Treffer')

-- Werte wie im Bulk-Develop-Beispiel (Nikon, 1600-3200 -> 0-40, +10/EV, +10%/+10 Tiefen, max 50)
local std = cfg.rules[1]
eq(R.luminance(std, 400, 0, 0), 0, 'unter dem Bereich')
eq(R.luminance(std, 1600, 0, 0), 0, 'untere Grenze')
eq(R.luminance(std, 3200, 0, 0), 40, 'obere Grenze')
eq(R.luminance(std, 6400, 0, 0), 40, 'über dem Bereich')
eq(R.luminance(std, 2263, 0, 0), 20, 'logarithmische Mitte')
eq(R.luminance(std, 2000, 0, 0), 13, 'ISO 2000')
eq(R.luminance(std, 3200, 1, 0), 50, '+1 EV')
eq(R.luminance(std, 1600, 1.5, 0), 15, '+1,5 EV')
eq(R.luminance(std, 1600, -1, 0), 0, 'abgesenkte Belichtung zählt nicht')
eq(R.luminance(std, 2263, 0, 20), 24, '+20 Tiefen: +20 %')
eq(R.luminance(std, 2263, 0, -30), 20, 'abgesenkte Tiefen zählen nicht')
eq(R.luminance(std, 3200, 2, 50), 50, 'Obergrenze')

-- Fotos
eq(R.isRaw('RAW', '/a/b.NEF'), true, 'NEF')
eq(R.isRaw('DNG', '/a/b.dng'), true, 'DNG')
eq(R.isRaw('DNG', '/a/b-HDR.dng'), false, 'HDR-DNG')
eq(R.isRaw('DNG', '/a/b-HDR-2.dng'), false, 'HDR-DNG mit Nummer')
eq(R.isRaw('DNG', '/a/b-Pano.dng'), false, 'Pano-DNG')
eq(R.isRaw('JPG', '/a/b.jpg'), false, 'JPEG')

local base = { fileFormat = 'RAW', path = '/a.NEF', make = 'NIKON CORPORATION', model = 'NIKON Z 7', iso = 3200, lum = 0, color = 25, exposure = 0, shadows = 0 }
local p = R.plan(cfg.rules, base)
eq(p.state, 'change', 'Luminanz 0 -> 40')
eq(p.lum, 40, 'Zielwert')
eq(p.color, nil, 'Farbe stimmt schon, bleibt')
base.lum = 40
eq(R.plan(cfg.rules, base).state, 'same', 'schon richtig')
base.color = 10
eq(R.plan(cfg.rules, base).state, 'change', 'Farbe weicht ab')
eq(R.plan(cfg.rules, { fileFormat = 'JPG', iso = 3200 }).reason, 'kein Raw', 'JPEG übersprungen')
eq(R.plan(cfg.rules, { fileFormat = 'RAW', path = '/a.NEF' }).reason, 'keine ISO', 'ohne ISO')
local z = R.plan(cfg.rules, { fileFormat = 'RAW', path = '/a.NEF', make = 'NIKON CORPORATION', model = 'NIKON Z 6_2', iso = 3200, lum = 30, color = 5 })
eq(z.state, 'same', 'Farbe - wird nicht verglichen')
eq(z.color, nil, 'Farbe bleibt')

-- nur bei 0 (Werte wie Bulk Develop fuer die Canon EOS 5D Mark IV)
local canon = R.parse('Standard | 1600-16000 | 0-30 | +10 | +10% | 50 | - | ja').rules
eq(canon[1].onlyDefault, true, 'nur bei 0 gelesen')
eq(select(2, R.parse('Standard | 1600-16000 | 0-30 | +10 | +10% | 50 | - | vielleicht')):find('ja oder nein', 1, true) ~= nil, true, 'nur bei 0 ungueltig')
local c = { fileFormat = 'RAW', path = '/a.CR2', make = 'Canon', model = 'Canon EOS 5D Mark IV', iso = 16000, lum = 0, color = 25 }
eq(R.plan(canon, c).lum, 30, 'ISO 16000 -> 30')
eq(R.plan(canon, c).color, nil, 'Farbe wird nicht angefasst')
c.iso = 5060
eq(R.plan(canon, c).lum, 15, 'logarithmische Mitte -> 15')
c.lum = 12
eq(R.plan(canon, c).state, 'same', 'von Hand gesetzt bleibt')
c.lum = nil
eq(R.plan(canon, c).lum, 15, 'fehlender Wert zaehlt als 0')
c.iso, c.lum = 800, 0
eq(R.plan(canon, c).state, 'same', 'unter dem Bereich bleibt 0')
c.iso, c.exposure = 1600, 1
eq(R.plan(canon, c).lum, 10, '+1 EV bei ISO 1600')

print('OK, ' .. n .. ' Tests')
