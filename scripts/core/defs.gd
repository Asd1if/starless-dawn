class_name Defs
extends RefCounted
## Общие константы игры: тайлы, оружие, враги, навыки, предметы, цвета.

static var font: Font

const DAY_LEN := 150.0
const NIGHT_LEN := 100.0

enum T {
	GRASS, GRASS2, TALLGRASS, FLOWERS, PATH, TREE, PINE, BUSH,
	SHALLOW, WATER, DEEP, SAND, BRIDGE, HILL, ROCK, BOULDER,
	PEBBLES, MOSS, RUIN_WALL, RUIN_FLOOR, WRECK, WRECK_FLOOR, HATCH, FIRE,
	BURNT, FLOOR, WALL, LADDER, CRATE, CRATE_OPEN, LAMP, PIPE,
	# интерактив бункеров
	GEN_OFF, GEN_ON, DOOR, DOOR_OPEN, TERM, TERM_DONE, MED, MED_USED,
	TRAP, TRAP_OFF, CRACK, BARREL, EGG, SHELF, BED, TABLE, SERVER, LAMP_OFF, SLIME,
	CLIFF, CRYSTAL,
	# планеты и сюжет
	ICE, STATION_OFF, STATION_ON, PAD, ROCKET, BASE,
	# здания над бункерами
	HWALL, HFLOOR, LIFTF,
	# ящики по содержимому (CRATE — припасы)
	CRATE_GUN, CRATE_MED, CRATE_ENG,
	HWALL_L,  # низкая стена здания: в разрезе, чтобы видеть комнаты
	# задания планет
	TOWER_OFF, TOWER_ON, VALVE_OFF, VALVE_ON, POD, POD_OPEN, DRILL, MIRROR, EMITTER, LOCK, LOCK_ON, ALTAR, SHROOM, MOTHER,
	FORGE     # станки комнаты апгрейдов: пройти нельзя, рисует их вид
}

const F_SOLID := 1    # нельзя пройти
const F_OPAQUE := 2   # останавливает пули
const F_FLAM := 4     # горит
const F_WATER := 8
const F_SWAY := 16    # колышется на ветру
const F_SHIMMER := 32 # переливается (вода)

# Анимации тайлов в шейдере
const A_NONE := 0
const A_SWAY := 1
const A_WATER := 2
const A_SHALLOW := 3
const A_FIRE := 4
const A_TREE := 5
const A_BLINK := 6
const A_BLOCK := 7
const A_BWALL := 8
const A_FLOWER := 9

# [глифы (до 4), цвет символа, цвет фона, флаги, множитель скорости, анимация, без размытия границ, отбрасывает тень]
const TILES := [
	[".,'`", Color(0.22, 0.42, 0.33), Color(0.030, 0.070, 0.058), F_SWAY, 1.0, A_SWAY, false, false],             # GRASS
	["',\";", Color(0.27, 0.50, 0.37), Color(0.036, 0.082, 0.064), F_SWAY, 1.0, A_SWAY, false, false],            # GRASS2
	["\"|'/", Color(0.33, 0.58, 0.40), Color(0.040, 0.090, 0.066), F_SWAY | F_FLAM, 0.85, A_SWAY, false, false],  # TALLGRASS
	["*°o'", Color(0.30, 0.52, 0.38), Color(0.036, 0.082, 0.064), F_SWAY | F_FLAM, 1.0, A_FLOWER, false, false],  # FLOWERS
	[".·:,", Color(0.50, 0.44, 0.32), Color(0.110, 0.095, 0.065), 0, 1.1, A_NONE, false, false],                  # PATH
	["&%@#", Color(0.20, 0.46, 0.36), Color(0.018, 0.050, 0.040), F_SOLID | F_OPAQUE | F_FLAM, 0.0, A_TREE, false, true], # TREE
	["♠&%#", Color(0.16, 0.40, 0.36), Color(0.014, 0.044, 0.040), F_SOLID | F_OPAQUE | F_FLAM, 0.0, A_TREE, false, true], # PINE
	["%&*o", Color(0.26, 0.50, 0.36), Color(0.030, 0.070, 0.052), F_FLAM | F_SWAY, 0.7, A_SWAY, false, false],     # BUSH
	["~-~.", Color(0.40, 0.62, 0.70), Color(0.050, 0.130, 0.160), F_SHIMMER, 0.6, A_SHALLOW, false, false],       # SHALLOW
	["≈~", Color(0.30, 0.48, 0.66), Color(0.020, 0.070, 0.115), F_SOLID | F_WATER | F_SHIMMER, 0.0, A_WATER, false, false], # WATER
	["≈", Color(0.22, 0.36, 0.58), Color(0.010, 0.040, 0.085), F_SOLID | F_WATER | F_SHIMMER, 0.0, A_WATER, false, false],  # DEEP
	[".,:", Color(0.62, 0.58, 0.44), Color(0.150, 0.135, 0.090), 0, 0.95, A_NONE, false, false],                  # SAND
	["=═", Color(0.62, 0.45, 0.28), Color(0.160, 0.100, 0.050), 0, 1.0, A_NONE, true, false],                     # BRIDGE
	["^n'", Color(0.36, 0.50, 0.36), Color(0.055, 0.080, 0.055), 0, 0.8, A_NONE, false, false],                   # HILL
	["▲#%^", Color(0.48, 0.50, 0.48), Color(0.090, 0.095, 0.090), F_SOLID | F_OPAQUE, 0.0, A_NONE, false, true],   # ROCK
	["●O@", Color(0.46, 0.49, 0.46), Color(0.050, 0.070, 0.058), F_SOLID | F_OPAQUE, 0.0, A_NONE, false, true],    # BOULDER
	[":.°", Color(0.40, 0.43, 0.40), Color(0.050, 0.068, 0.056), 0, 1.0, A_NONE, false, false],                   # PEBBLES
	[",'.", Color(0.30, 0.48, 0.34), Color(0.060, 0.072, 0.056), 0, 1.0, A_NONE, false, false],                   # MOSS
	["#▓", Color(0.50, 0.49, 0.45), Color(0.100, 0.100, 0.090), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, true],      # RUIN_WALL
	[".:", Color(0.36, 0.35, 0.32), Color(0.060, 0.062, 0.055), 0, 1.0, A_NONE, true, false],                     # RUIN_FLOOR
	["▓%#", Color(0.60, 0.63, 0.68), Color(0.110, 0.120, 0.140), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, true],     # WRECK
	["_.", Color(0.40, 0.41, 0.46), Color(0.060, 0.062, 0.075), 0, 1.0, A_NONE, true, false],                     # WRECK_FLOOR
	["▼", Color(1.0, 0.82, 0.25), Color(0.160, 0.140, 0.070), 0, 1.0, A_BLINK, true, false],                      # HATCH
	["^*\"", Color(1.0, 0.55, 0.1), Color(0.300, 0.070, 0.000), 0, 0.9, A_FIRE, false, false],                    # FIRE
	[".,`", Color(0.24, 0.22, 0.19), Color(0.040, 0.036, 0.030), 0, 1.0, A_NONE, false, false],                   # BURNT
	[".·", Color(0.40, 0.43, 0.47), Color(0.090, 0.095, 0.110), 0, 1.0, A_NONE, true, false],                     # FLOOR
	["▓", Color(0.30, 0.32, 0.38), Color(0.090, 0.095, 0.115), F_SOLID | F_OPAQUE, 0.0, A_BWALL, true, false],     # WALL
	["<", Color(1.0, 0.85, 0.3), Color(0.140, 0.120, 0.060), 0, 1.0, A_BLINK, true, false],                       # LADDER
	["■", Color(0.85, 0.62, 0.30), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false],      # CRATE
	["□", Color(0.50, 0.40, 0.26), Color(0.090, 0.095, 0.110), 0, 1.0, A_NONE, true, false],                      # CRATE_OPEN
	["☼", Color(1.0, 0.92, 0.55), Color(0.200, 0.180, 0.100), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false],       # LAMP
	["═", Color(0.40, 0.45, 0.50), Color(0.090, 0.095, 0.110), 0, 1.0, A_NONE, true, false],                      # PIPE
	["Ж", Color(0.9, 0.3, 0.2), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # GEN_OFF
	["Ж", Color(0.4, 1.0, 0.5), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # GEN_ON
	["▒", Color(0.95, 0.74, 0.2), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # DOOR
	[".", Color(0.4, 1.0, 0.5), Color(0.090, 0.095, 0.110), 0, 1.0, A_NONE, true, false], # DOOR_OPEN
	["T", Color(0.4, 1.0, 0.5), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # TERM
	["T", Color(0.4, 0.8, 1.0), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # TERM_DONE
	["+", Color(1.0, 0.3, 0.25), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # MED
	["+", Color(0.45, 0.45, 0.5), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # MED_USED
	["x", Color(1.0, 0.45, 0.2), Color(0.090, 0.095, 0.110), 0, 1.0, A_NONE, true, false], # TRAP
	["x", Color(0.3, 0.32, 0.36), Color(0.090, 0.095, 0.110), 0, 1.0, A_NONE, true, false], # TRAP_OFF
	["#", Color(0.42, 0.40, 0.38), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # CRACK
	["0", Color(0.9, 0.25, 0.15), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # BARREL
	["8", Color(0.8, 0.2, 0.3), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # EGG
	["H", Color(0.5, 0.5, 0.5), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # SHELF
	["=", Color(0.4, 0.55, 0.5), Color(0.090, 0.095, 0.110), F_SOLID, 0.0, A_NONE, true, false], # BED
	["=", Color(0.7, 0.75, 0.75), Color(0.090, 0.095, 0.110), F_SOLID, 0.0, A_NONE, true, false], # TABLE
	["H", Color(0.35, 0.5, 0.6), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # SERVER
	["o", Color(0.35, 0.35, 0.35), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # LAMP_OFF
	["~", Color(0.55, 0.12, 0.2), Color(0.090, 0.095, 0.110), 0, 0.7, A_NONE, true, false], # SLIME
	["▲", Color(0.60, 0.64, 0.66), Color(0.150, 0.165, 0.175), F_SOLID | F_OPAQUE, 0.0, A_NONE, false, true], # CLIFF
	["◆", Color(0.35, 0.95, 1.0), Color(0.060, 0.200, 0.220), F_SOLID | F_OPAQUE, 0.0, A_NONE, false, false], # CRYSTAL
	["-", Color(0.60, 0.74, 0.84), Color(0.250, 0.340, 0.420), F_SHIMMER, 1.0, A_NONE, false, false], # ICE
	["Y", Color(0.9, 0.4, 0.3), Color(0.1, 0.1, 0.1), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # STATION_OFF
	["Y", Color(0.4, 1.0, 0.6), Color(0.1, 0.1, 0.1), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # STATION_ON
	["+", Color(0.55, 0.58, 0.60), Color(0.150, 0.160, 0.170), 0, 1.1, A_NONE, true, false], # PAD
	["A", Color(0.95, 0.95, 1.0), Color(0.3, 0.3, 0.35), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # ROCKET
	["#", Color(0.5, 0.52, 0.5), Color(0.2, 0.2, 0.2), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # BASE
	["#", Color(0.62, 0.62, 0.58), Color(0.25, 0.25, 0.24), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # HWALL
	[".", Color(0.45, 0.45, 0.42), Color(0.16, 0.16, 0.15), 0, 1.0, A_NONE, true, false], # HFLOOR
	[".", Color(0.80, 0.62, 0.25), Color(0.20, 0.16, 0.08), 0, 1.0, A_NONE, true, false], # LIFTF
	["■", Color(0.55, 0.70, 0.40), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # CRATE_GUN
	["■", Color(0.95, 0.95, 0.95), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # CRATE_MED
	["■", Color(1.00, 0.80, 0.25), Color(0.090, 0.095, 0.110), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # CRATE_ENG
	["#", Color(0.62, 0.62, 0.58), Color(0.25, 0.25, 0.24), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # HWALL_L
	["i", Color(0.9, 0.4, 0.3), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # TOWER_OFF
	["i", Color(0.4, 1.0, 0.6), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # TOWER_ON
	["%", Color(0.9, 0.4, 0.2), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # VALVE_OFF
	["%", Color(0.3, 0.8, 1.0), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # VALVE_ON
	["0", Color(0.5, 0.9, 1.0), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # POD
	["0", Color(0.4, 0.5, 0.6), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # POD_OPEN
	["V", Color(0.95, 0.7, 0.2), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # DRILL
	["/", Color(0.8, 0.95, 1.0), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # MIRROR
	["*", Color(1.0, 0.6, 0.2), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # EMITTER
	["O", Color(0.8, 0.3, 0.2), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # LOCK
	["O", Color(1.0, 0.8, 0.3), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # LOCK_ON
	["n", Color(1.0, 0.5, 0.2), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # ALTAR
	["f", Color(0.8, 0.5, 1.0), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # SHROOM
	["F", Color(0.9, 0.6, 1.0), Color(0.1, 0.1, 0.12), F_SOLID | F_OPAQUE, 0.0, A_NONE, true, false], # MOTHER
	["F", Color(1.0, 0.6, 0.2), Color(0.090, 0.095, 0.110), F_SOLID, 0.0, A_NONE, true, false], # FORGE
]

# Фиксированные глифы в начале атласа (шейдер обращается к ним по номерам)


# Оружие. kind — вид снаряда/луча для отрисовки.
const WEAPONS := [
	{"name": "Бластер", "ammo": "", "per": 0.0, "dmg": 11.0, "rate": 4.0, "spd": 28.0, "spread": 0.03, "pel": 1, "life": 0.9, "kind": 0, "pierce": 0},
	{"name": "Автомат", "ammo": "light", "per": 1.0, "dmg": 8.0, "rate": 10.0, "spd": 32.0, "spread": 0.07, "pel": 1, "life": 0.8, "kind": 1, "pierce": 0},
	{"name": "Дробовик", "ammo": "shells", "per": 1.0, "dmg": 9.0, "rate": 1.3, "spd": 26.0, "spread": 0.38, "pel": 7, "life": 0.33, "kind": 2, "pierce": 0},
	{"name": "Огнемёт", "ammo": "fuel", "per": 1.0, "dmg": 3.5, "rate": 22.0, "spd": 11.0, "spread": 0.28, "pel": 1, "life": 0.55, "kind": 3, "pierce": 3, "ign": true},
	{"name": "Лазер", "ammo": "cells", "per": 0.3, "dmg": 3.4, "rate": 18.0, "hitscan": true, "range": 16.0, "kind": 4, "pierce": 2},
	{"name": "Рельсотрон", "ammo": "cells", "per": 6.0, "dmg": 140.0, "rate": 0.7, "hitscan": true, "range": 45.0, "kind": 5, "pierce": 99},
	{"name": "Револьвер", "ammo": "light", "per": 4.0, "dmg": 46.0, "rate": 2.1, "spd": 40.0, "spread": 0.015, "pel": 1, "life": 0.9, "kind": 1, "pierce": 1},
	{"name": "Гранатомёт", "ammo": "shells", "per": 3.0, "dmg": 75.0, "rate": 1.0, "spd": 15.0, "spread": 0.03, "pel": 1, "life": 0.95, "kind": 9, "pierce": 0, "blast": 2.7},
	{"name": "Тесла", "ammo": "cells", "per": 1.5, "dmg": 17.0, "rate": 4.0, "chain": 4, "range": 9.0, "kind": 10, "pierce": 0},
	{"name": "Снайперка", "ammo": "light", "per": 8.0, "dmg": 120.0, "rate": 0.85, "hitscan": true, "range": 50.0, "kind": 11, "pierce": 2},
	{"name": "Плазмопила", "ammo": "", "per": 0.0, "dmg": 27.0, "rate": 3.4, "melee": 2.3, "kind": 12, "pierce": 99},
	{"name": "Криопушка", "ammo": "fuel", "per": 1.0, "dmg": 3.2, "rate": 18.0, "spd": 13.0, "spread": 0.17, "pel": 1, "life": 0.65, "kind": 10, "pierce": 2, "cold": true},
	{"name": "Ройник", "ammo": "cells", "per": 4.0, "dmg": 30.0, "rate": 1.4, "spd": 13.0, "spread": 0.55, "pel": 3, "life": 1.9, "kind": 11, "pierce": 0, "blast": 1.3, "home": 5.0},
	{"name": "Миниган", "ammo": "light", "per": 1.0, "dmg": 9.0, "rate": 19.0, "spd": 34.0, "spread": 0.10, "pel": 1, "life": 0.85, "kind": 1, "pierce": 0, "heavy": true},
	{"name": "Бумеранг", "ammo": "", "per": 0.0, "dmg": 24.0, "rate": 1.25, "spd": 17.0, "spread": 0.0, "pel": 1, "life": 1.3, "kind": 15, "pierce": 99, "back": true},
	{"name": "Гарпун", "ammo": "light", "per": 5.0, "dmg": 58.0, "rate": 1.2, "spd": 34.0, "spread": 0.0, "pel": 1, "life": 0.5, "kind": 16, "pierce": 0, "hook": true},
	{"name": "Воронка", "ammo": "cells", "per": 14.0, "dmg": 95.0, "rate": 0.45, "spd": 9.0, "spread": 0.0, "pel": 1, "life": 1.0, "kind": 17, "pierce": 99, "blast": 3.4, "well": 5.5, "drop": 1.8},
	{"name": "Кислотник", "ammo": "fuel", "per": 9.0, "dmg": 16.0, "rate": 1.5, "spd": 15.0, "spread": 0.04, "pel": 1, "life": 0.9, "kind": 18, "pierce": 0, "pool": 2.1, "lob": true},
	{"name": "Рикошет", "ammo": "light", "per": 2.0, "dmg": 19.0, "rate": 4.6, "spd": 27.0, "spread": 0.03, "pel": 1, "life": 1.7, "kind": 19, "pierce": 1, "bounce": 4},
	{"name": "Минёр", "ammo": "shells", "per": 3.0, "dmg": 105.0, "rate": 1.1, "spd": 12.0, "spread": 0.0, "pel": 1, "life": 0.6, "kind": 20, "pierce": 0, "blast": 2.9, "drop": 45.0, "lob": true},
	{"name": "Рупор", "ammo": "cells", "per": 4.0, "dmg": 30.0, "rate": 1.15, "cone": 6.5, "kind": 21, "pierce": 99},
]
const WEAPON_BONUS := [0, 60, 12, 80, 30, 18, 60, 15, 30, 56, 0, 80, 32, 100, 0, 50, 42, 90, 60, 18, 40]
const MINES := 6                       # столько мин лежит у одного игрока

# Модули оружия: по одному на ствол, с земли на E сразу встают в то, что в руках. Предмет — MOD0 + номер
const MOD0 := 27
const MODS := [
	{"name": "Поджиг", "desc": "Враги горят после попадания"},
	{"name": "Лёд", "desc": "Попадание замедляет врага"},
	{"name": "Вампир", "desc": "Возвращает здоровьем 4% урона"},
	{"name": "Магазин", "desc": "35% выстрелов не тратят патроны"},
	{"name": "Затвор", "desc": "Стреляет на 25% быстрее"},
	{"name": "Оптика", "desc": "+15% урона, пули летят точнее и дальше"},
]
const CORE := 33                       # ядро босса: нужно для 4-го и 5-го уровня оружия
const UP_MAX := 5
const UP_COST := [10, 18, 28, 40, 55]
const BAG_MAX := 12                    # карман: модули, ядра и стимуляторы
# сколько за раз отсыпать другу или на землю


const AMMO_KEYS := ["light", "shells", "fuel", "cells"]
const AMMO_NAMES := ["патр.", "дроби", "топлива", "батарей-ячеек"]
const AMMO_MAX := {"light": 600.0, "shells": 120.0, "fuel": 600.0, "cells": 300.0}

# Предметы на земле
const ITEM_NAMES := ["Патроны", "Дробь", "Горючее", "Энергоячейки", "Еда", "Кислород", "Батарея", "Металлолом", "Аптечка", "Автомат", "Дробовик", "Огнемёт", "Лазер", "Рельсотрон", "Ключ-карта", "Деталь ракеты", "Топливо ракеты", "Бластер", "Стимулятор",
	"Револьвер", "Гранатомёт", "Тесла", "Снайперка", "Плазмопила", "Криопушка", "Ройник", "Миниган",
	"Модуль «Поджиг»", "Модуль «Лёд»", "Модуль «Вампир»", "Модуль «Магазин»", "Модуль «Затвор»", "Модуль «Оптика»", "Ядро босса",
	"Бумеранг", "Гарпун", "Воронка", "Кислотник", "Рикошет", "Минёр", "Рупор"]
const ITEM_COL := [
	Color(1.0, 0.9, 0.35), Color(1.0, 0.55, 0.3), Color(1.0, 0.45, 0.15), Color(0.4, 0.95, 1.0),
	Color(1.0, 0.45, 0.55), Color(0.6, 0.85, 1.0), Color(0.7, 1.0, 0.35), Color(0.7, 0.7, 0.75),
	Color(1.0, 0.25, 0.25), Color(1.0, 0.9, 0.35), Color(1.0, 0.55, 0.3), Color(1.0, 0.45, 0.15),
	Color(1.0, 0.3, 0.3), Color(0.4, 0.95, 1.0), Color(0.45, 1.0, 0.95),
	Color(1.0, 0.85, 0.35), Color(1.0, 0.55, 0.20), Color(0.5, 0.95, 1.0), Color(1.0, 0.45, 0.95),
	Color(1.0, 0.85, 0.55), Color(0.65, 0.85, 0.35), Color(0.65, 0.65, 1.0), Color(0.75, 0.95, 0.70), Color(0.45, 1.0, 0.75), Color(0.60, 0.90, 1.0), Color(1.0, 0.60, 0.45), Color(1.0, 0.80, 0.40),
	Color(1.0, 0.50, 0.15), Color(0.55, 0.90, 1.0), Color(1.0, 0.30, 0.45), Color(1.0, 0.90, 0.40), Color(0.75, 0.80, 0.90), Color(0.55, 1.0, 0.70), Color(1.0, 0.35, 0.85),
	Color(0.70, 0.95, 1.0), Color(0.90, 0.80, 0.55), Color(0.75, 0.45, 1.0), Color(0.70, 1.0, 0.25), Color(1.0, 0.95, 0.55), Color(1.0, 0.45, 0.30), Color(0.55, 0.85, 1.0),
]

# Враги
const ENEMIES := [
	{"name": "Рой", "g": "x", "c": Color(1.0, 0.35, 0.3), "hp": 14.0, "spd": 5.6, "dmg": 5.0, "r": 0.35, "xp": 3},
	{"name": "Танк", "g": "M", "c": Color(0.85, 0.55, 0.95), "hp": 170.0, "spd": 2.1, "dmg": 20.0, "r": 0.6, "xp": 22, "sdmg": 2.5},
	{"name": "Плевун", "g": "s", "c": Color(0.6, 1.0, 0.35), "hp": 30.0, "spd": 3.3, "dmg": 9.0, "r": 0.4, "xp": 8, "ranged": true},
	{"name": "Бомбер", "g": "o", "c": Color(1.0, 0.75, 0.2), "hp": 24.0, "spd": 4.3, "dmg": 35.0, "r": 0.4, "xp": 7, "boom": true},
	{"name": "Копатель", "g": "w", "c": Color(0.9, 0.68, 0.42), "hp": 45.0, "spd": 4.6, "dmg": 13.0, "r": 0.4, "xp": 12, "burrow": true},
	{"name": "Летун", "g": "v", "c": Color(0.5, 0.85, 1.0), "hp": 20.0, "spd": 5.0, "dmg": 7.0, "r": 0.35, "xp": 9, "fly": true},
	{"name": "Пожиратель", "g": "Ω", "c": Color(1.0, 0.2, 0.5), "hp": 1700.0, "spd": 2.2, "dmg": 20.0, "r": 1.4, "xp": 300, "boss": true, "atk": [["charge", 5.0], ["ring", 3.5], ["vortex", 9.0], ["summon", 9.0]], "bk": 7, "inf": ["slow", 0.6], "minion": 0},
	# Вердана
	{"name": "Корнехват", "g": "Y", "c": Color(0.45, 0.80, 0.30), "hp": 62.0, "spd": 2.6, "dmg": 9.0, "r": 0.45, "xp": 14, "inflict": ["root", 1.1]},
	{"name": "Вожак", "g": "W", "c": Color(1.0, 0.75, 0.25), "hp": 95.0, "spd": 3.4, "dmg": 14.0, "r": 0.5, "xp": 20, "aura": true},
	# Криос
	{"name": "Мерзляк", "g": "f", "c": Color(0.55, 0.85, 1.0), "hp": 40.0, "spd": 4.6, "dmg": 8.0, "r": 0.4, "xp": 11, "inflict": ["slow", 2.6]},
	{"name": "Осколочник", "g": "A", "c": Color(0.75, 0.95, 1.0), "hp": 85.0, "spd": 2.7, "dmg": 13.0, "r": 0.5, "xp": 18, "shards": true},
	# Пирос
	{"name": "Угольник", "g": "e", "c": Color(1.0, 0.50, 0.15), "hp": 34.0, "spd": 5.4, "dmg": 7.0, "r": 0.4, "xp": 11, "inflict": ["burn", 3.0]},
	{"name": "Магмовый голем", "g": "G", "c": Color(1.0, 0.40, 0.10), "hp": 230.0, "spd": 1.9, "dmg": 24.0, "r": 0.65, "xp": 30, "sdmg": 3.0, "heat": true},
	# Миазма
	{"name": "Споровик", "g": "p", "c": Color(0.70, 1.0, 0.50), "hp": 44.0, "spd": 3.0, "dmg": 6.0, "r": 0.4, "xp": 13, "ranged": true, "inflict": ["poison", 5.0]},
	{"name": "Матка", "g": "Q", "c": Color(0.90, 0.45, 1.0), "hp": 190.0, "spd": 1.8, "dmg": 16.0, "r": 0.65, "xp": 32, "brood": true},
	# боссы рейдов. atk: [приём, раз во сколько секунд]
	{"name": "Ледяной титан", "g": "Ω", "c": Color(0.60, 0.90, 1.0), "hp": 1750.0, "spd": 1.9, "dmg": 22.0, "r": 1.4, "xp": 320, "boss": true, "atk": [["slam", 5.0], ["ring", 4.5], ["fan", 3.0], ["summon", 13.0]], "bk": 8, "inf": ["slow", 2.0], "minion": 9},
	{"name": "Магмовый владыка", "g": "Ω", "c": Color(1.0, 0.45, 0.10), "hp": 1700.0, "spd": 2.1, "dmg": 22.0, "r": 1.4, "xp": 340, "boss": true, "atk": [["rain", 4.5], ["ring", 5.5], ["charge", 7.0], ["summon", 14.0]], "bk": 13, "inf": ["burn", 2.0], "minion": 11, "hot": true},
	{"name": "Споровая королева", "g": "Ω", "c": Color(0.75, 0.40, 1.0), "hp": 1650.0, "spd": 2.4, "dmg": 19.0, "r": 1.3, "xp": 360, "boss": true, "atk": [["homing", 4.0], ["spiral", 9.0], ["rain", 7.0], ["summon", 12.0]], "bk": 14, "inf": ["poison", 3.0], "minion": 13},
	# хозяева логовищ: спят на карте, пока их не потревожат
	{"name": "Древний корень", "g": "Ω", "c": Color(0.55, 0.85, 0.30), "hp": 1000.0, "spd": 0.0, "dmg": 18.0, "r": 1.2, "xp": 220, "boss": true, "atk": [["rain", 2.8], ["fan", 3.6], ["ring", 7.0], ["summon", 15.0]], "bk": 14, "inf": ["root", 0.9], "minion": 7},
	{"name": "Снежный охотник", "g": "Ω", "c": Color(0.85, 0.95, 1.0), "hp": 1050.0, "spd": 3.6, "dmg": 20.0, "r": 1.0, "xp": 240, "boss": true, "atk": [["blink", 5.0], ["charge", 3.6], ["fan", 4.2]], "bk": 8, "inf": ["slow", 1.6], "minion": 9},
	{"name": "Страж горнила", "g": "Ω", "c": Color(1.0, 0.65, 0.20), "hp": 1250.0, "spd": 1.5, "dmg": 20.0, "r": 1.3, "xp": 260, "boss": true, "atk": [["spiral", 7.0], ["slam", 5.5], ["homing", 6.0]], "bk": 13, "inf": ["burn", 1.5], "minion": 11, "hot": true},
	{"name": "Мыслящий гриб", "g": "Ω", "c": Color(1.0, 0.50, 0.85), "hp": 1200.0, "spd": 1.2, "dmg": 18.0, "r": 1.2, "xp": 280, "boss": true, "atk": [["blink", 8.0], ["homing", 3.6], ["spiral", 9.0], ["summon", 10.0]], "bk": 14, "inf": ["poison", 2.5], "minion": 0},
	# ещё по одному местному зверю на первые планеты
	{"name": "Шипострел", "g": "t", "c": Color(0.70, 0.90, 0.30), "hp": 48.0, "spd": 2.8, "dmg": 6.0, "r": 0.4, "xp": 13, "ranged": true, "volley": 3},
	{"name": "Снежный прыгун", "g": "j", "c": Color(0.85, 0.95, 1.0), "hp": 58.0, "spd": 3.8, "dmg": 15.0, "r": 0.45, "xp": 15, "leap": true, "inflict": ["slow", 1.6]},
	{"name": "Огнеплюй", "g": "u", "c": Color(1.0, 0.60, 0.20), "hp": 60.0, "spd": 2.6, "dmg": 17.0, "r": 0.45, "xp": 16, "ranged": true, "lob": 1.5, "inflict": ["burn", 2.2]},
	{"name": "Пузырник", "g": "O", "c": Color(0.85, 0.60, 1.0), "hp": 74.0, "spd": 3.0, "dmg": 10.0, "r": 0.5, "xp": 13, "split": 3},
	# Вольтара
	{"name": "Искровик", "g": "z", "c": Color(0.50, 0.90, 1.0), "hp": 34.0, "spd": 4.6, "dmg": 9.0, "r": 0.35, "xp": 13, "blink": true},
	{"name": "Громовержец", "g": "T", "c": Color(0.75, 0.70, 1.0), "hp": 62.0, "spd": 2.7, "dmg": 16.0, "r": 0.45, "xp": 18, "ranged": true, "lob": 1.2, "inflict": ["slow", 1.0]},
	{"name": "Конденсатор", "g": "B", "c": Color(0.95, 0.80, 0.35), "hp": 130.0, "spd": 2.4, "dmg": 12.0, "r": 0.55, "xp": 24, "ward": true},
	# Абиссаль
	{"name": "Скат", "g": "~", "c": Color(0.35, 0.90, 0.90), "hp": 32.0, "spd": 5.4, "dmg": 8.0, "r": 0.45, "xp": 13, "fly": true, "inflict": ["slow", 1.5]},
	{"name": "Удильщик", "g": "D", "c": Color(0.45, 1.0, 0.80), "hp": 85.0, "spd": 2.9, "dmg": 15.0, "r": 0.5, "xp": 19, "pull": true},
	{"name": "Панцирник", "g": "K", "c": Color(1.0, 0.50, 0.40), "hp": 135.0, "spd": 2.7, "dmg": 16.0, "r": 0.6, "xp": 24, "shell": true, "sdmg": 2.0},
	# Сангвина
	{"name": "Кровосос", "g": "y", "c": Color(1.0, 0.25, 0.35), "hp": 36.0, "spd": 5.9, "dmg": 8.0, "r": 0.35, "xp": 13, "leech": true},
	{"name": "Сшиватель", "g": "S", "c": Color(1.0, 0.70, 0.60), "hp": 72.0, "spd": 3.2, "dmg": 9.0, "r": 0.45, "xp": 24, "ranged": true, "raise": true},
	{"name": "Костолом", "g": "R", "c": Color(0.95, 0.88, 0.76), "hp": 220.0, "spd": 2.3, "dmg": 22.0, "r": 0.65, "xp": 30, "sdmg": 2.5, "ram": true},
	# боссы рейдов
	{"name": "Громовой пастырь", "g": "Ω", "c": Color(0.55, 0.75, 1.0), "hp": 1650.0, "spd": 2.0, "dmg": 20.0, "r": 1.3, "xp": 380, "boss": true, "atk": [["grid", 6.0], ["storm", 8.0], ["fan", 3.4], ["blink", 7.0], ["summon", 15.0]], "bk": 10, "inf": ["slow", 1.0], "minion": 26},
	{"name": "Левиафан", "g": "Ω", "c": Color(0.25, 0.80, 0.85), "hp": 1800.0, "spd": 2.3, "dmg": 22.0, "r": 1.4, "xp": 400, "boss": true, "atk": [["dive", 9.0], ["wall", 5.0], ["vortex", 8.0], ["summon", 14.0]], "bk": 8, "inf": ["slow", 1.4], "minion": 29},
	{"name": "Праматерь", "g": "Ω", "c": Color(1.0, 0.30, 0.40), "hp": 1700.0, "spd": 2.1, "dmg": 20.0, "r": 1.35, "xp": 420, "boss": true, "atk": [["drain", 5.0], ["homing", 4.6], ["slam", 6.0], ["summon", 11.0]], "bk": 13, "inf": ["poison", 2.0], "minion": 32, "twin": true},
	{"name": "Кукловод", "g": "Ω", "c": Color(0.95, 0.85, 0.55), "hp": 1450.0, "spd": 1.9, "dmg": 18.0, "r": 1.2, "xp": 420, "boss": true, "atk": [["totems", 14.0], ["clones", 12.0], ["fan", 3.0], ["ring", 6.0]], "bk": 7, "inf": ["root", 0.7], "minion": 0},
	# хозяева логовищ
	{"name": "Спящая катушка", "g": "Ω", "c": Color(0.60, 0.95, 1.0), "hp": 1250.0, "spd": 0.0, "dmg": 19.0, "r": 1.2, "xp": 300, "boss": true, "atk": [["grid", 4.6], ["spiral", 8.0], ["storm", 6.5], ["summon", 13.0]], "bk": 10, "inf": ["slow", 1.0], "minion": 26},
	{"name": "Кракен", "g": "Ω", "c": Color(0.80, 0.40, 0.75), "hp": 1350.0, "spd": 0.0, "dmg": 20.0, "r": 1.3, "xp": 320, "boss": true, "atk": [["vortex", 6.0], ["rain", 3.4], ["wall", 5.0], ["slam", 4.5]], "bk": 8, "inf": ["slow", 1.4], "minion": 29},
	{"name": "Сердцеед", "g": "Ω", "c": Color(1.0, 0.25, 0.30), "hp": 1300.0, "spd": 3.4, "dmg": 20.0, "r": 1.1, "xp": 340, "boss": true, "atk": [["charge", 3.4], ["drain", 5.0], ["fan", 4.4], ["slam", 6.0]], "bk": 13, "inf": ["poison", 1.6], "minion": 32},
	# неподвижные цели: тотем держит щит Кукловода, железа — задание Сангвины
	{"name": "Тотем", "g": "|", "c": Color(1.0, 0.85, 0.45), "hp": 90.0, "spd": 0.0, "dmg": 0.0, "r": 0.5, "xp": 4, "still": true},
	{"name": "Железа", "g": "8", "c": Color(1.0, 0.45, 0.45), "hp": 420.0, "spd": 0.0, "dmg": 0.0, "r": 0.8, "xp": 60, "still": true, "gland": true},
]
const RAID_BOSS := [6, 15, 16, 17, 35, 36, 37, 38]     # каждую пятую ночь приходит один из них, наугад
const LAIR_BOSS := [18, 19, 20, 21, 39, 40, 41]        # кто живёт в логове, по планетам
const TOTEM := 42
const GLAND := 43
# Местные виды, от слабых к сильным: чем дольше живёшь на планете, тем больше их в стае
const NATIVE := [[7, 22, 8], [9, 23, 10], [11, 24, 12], [13, 25, 14], [26, 27, 28], [29, 30, 31], [32, 33, 34]]
# Обычные звери (0..5) на каждой планете умеют своё:
# вердана — заживает, если не трогать; криос — удар морозит; пирос — огонь не берёт, труп жжётся; миазма — труп травит;
# вольтара — разряд при смерти; абиссаль — плавают; сангвина — пьют кровь
const TWIST := ["regen", "chill", "ember", "spore", "static", "swim", "thirst"]
# Кого из обычных больше: множители к весам Рой, Танк, Плевун, Бомбер, Копатель, Летун
const MIX := [[1.0, 1.0, 1.0, 1.0, 1.0, 1.0], [0.8, 1.8, 0.8, 0.6, 1.4, 0.6], [0.8, 1.0, 0.7, 2.4, 0.8, 0.8], [1.0, 0.7, 2.0, 1.2, 0.6, 1.0],
	[0.9, 0.7, 1.0, 0.8, 0.5, 2.4], [0.8, 1.2, 1.2, 0.5, 2.2, 0.8], [1.8, 1.2, 0.5, 0.8, 1.0, 0.8]]
# Усиленные особи: 1 быстрый, 2 бронированный, 3 вампир, 4 свирепый
const ELITE_COL := [Color.WHITE, Color(0.45, 0.95, 1.0), Color(0.85, 0.88, 0.95), Color(1.0, 0.25, 0.45), Color(1.0, 0.65, 0.15)]
# Состояния игрока: [ключ, подпись, цвет, полезное]
const STATUS := [
	["slow", "замедлен", Color(0.55, 0.85, 1.0), false], ["root", "опутан", Color(0.55, 0.85, 0.35), false],
	["burn", "горишь", Color(1.0, 0.50, 0.15), false], ["poison", "отравлен: не лечишься", Color(0.75, 1.0, 0.45), false],
	["haste", "скорость", Color(0.45, 0.95, 1.0), true], ["rage", "урон +40%", Color(1.0, 0.65, 0.20), true], ["guard", "защита 40%", Color(0.80, 0.85, 1.0), true],
]

const PART_NAMES := ["Двигатель", "Топливный бак", "Корпус", "Навигатор", "Носовой обтекатель"]

# Планеты кампании. climate — чем грозит поверхность, relief — что спасает.
const PLANETS := [
	{"name": "Вердана", "sub": "зелёная планета", "climate": "", "relief": "", "station": "Радар", "storm": "", "col": Color(0.45, 0.95, 0.55), "boss": "ПОЖИРАТЕЛЬ",
		"lore": "Корабль разбит, связи нет. Где-то в лесах осталась старая ракетная станция."},
	{"name": "Криос", "sub": "ледяная планета", "climate": "ТЕПЛО", "relief": "костры, котельные, бункеры", "station": "Котельная", "storm": "Надвигается буран! Ищи тепло.", "col": Color(0.55, 0.85, 1.0), "boss": "ЛЕДЯНОЙ ТИТАН",
		"lore": "Здесь замёрзли даже реки. Без огня скафандр держит полторы минуты."},
	{"name": "Пирос", "sub": "вулканическая планета", "climate": "ОХЛАЖДЕНИЕ", "relief": "кристаллы, охладители, бункеры", "station": "Охладитель", "storm": "Метеоритный дождь! Смотри на красные круги.", "col": Color(1.0, 0.50, 0.25), "boss": "МАГМОВЫЙ ВЛАДЫКА",
		"lore": "Днём плавится обшивка, ночью просыпаются они. Кристаллы вытягивают жар."},
	{"name": "Миазма", "sub": "грибная планета", "climate": "ФИЛЬТР", "relief": "очистители, бункеры", "station": "Очиститель", "storm": "Споровая буря! Фильтр забивается вдвое быстрее.", "col": Color(0.78, 0.50, 1.0), "boss": "СПОРОВАЯ КОРОЛЕВА",
		"lore": "Воздух здесь живой, и он поёт."},
	{"name": "Вольтара", "sub": "грозовая планета", "climate": "ИЗОЛЯЦИЯ", "relief": "громоотводы, бункеры", "station": "Громоотвод", "storm": "Грозовой фронт! Молнии бьют в красные круги и любят металл.", "col": Color(0.45, 0.70, 1.0), "boss": "ГРОМОВОЙ ПАСТЫРЬ",
		"lore": "Песок здесь сплавился в стекло. Гроза не кончалась тысячу лет."},
	{"name": "Абиссаль", "sub": "дно ушедшего моря", "climate": "ДАВЛЕНИЕ", "relief": "барокамеры, бункеры", "station": "Барокамера", "storm": "Мёртвый прилив! Течение сносит с ног.", "col": Color(0.20, 0.90, 0.80), "boss": "ЛЕВИАФАН",
		"lore": "Море ушло, а его жители остались ждать, когда оно вернётся."},
	{"name": "Сангвина", "sub": "живая планета", "climate": "ИММУНИТЕТ", "relief": "санпосты, бункеры", "station": "Санпост", "storm": "Лихорадка! Планета заметила тебя: твари бегут быстрее.", "col": Color(1.0, 0.32, 0.36), "boss": "ПРАМАТЕРЬ",
		"lore": "Это не планета, а зверь. Ты под его кожей. За ним — дом."},
]

# Древо навыков «Ясень». pos — место на древе (0..1 по ширине, 0 внизу), req — нужный узел, max — сколько раз качать.
const SKILLS := [
	{"id": "core", "tag": "начало", "req": "", "pos": Vector2(0.500, 0.150), "br": 3, "name": "Семя", "max": 1, "desc": "Начало древа", "lore": "Зерно земного ясеня в капсуле у сердца."},
	{"id": "dmg", "tag": "урон", "req": "core", "pos": Vector2(0.330, 0.292), "br": 0, "name": "Калибр", "max": 10, "desc": "+10% урона", "lore": "Каждая зарубка на стволе — чьё-то имя."},
	{"id": "rof", "tag": "темп огня", "req": "dmg", "pos": Vector2(0.200, 0.416), "br": 0, "name": "Горячий спуск", "max": 6, "desc": "+8% скорострельности", "lore": "Палец помнит то, что забыла голова."},
	{"id": "crit", "tag": "крит", "req": "dmg", "pos": Vector2(0.320, 0.478), "br": 0, "name": "Холодный глаз", "max": 5, "desc": "+7% шанс крита x2.5", "lore": "Дыши. Между ударами сердца тихо."},
	{"id": "pierce", "tag": "пробивание", "req": "rof", "pos": Vector2(0.080, 0.531), "br": 0, "name": "Бронебой", "max": 3, "desc": "Пули пробивают ещё 1 врага", "lore": "Сердечник из обшивки погибшего корабля."},
	{"id": "ammo", "tag": "экономия", "req": "rof", "pos": Vector2(0.190, 0.611), "br": 0, "name": "Бережливость", "max": 5, "desc": "+7% шанс не потратить патрон", "lore": "Последний патрон всегда предпоследний."},
	{"id": "leech", "tag": "вампиризм", "req": "crit", "pos": Vector2(0.300, 0.690), "br": 0, "name": "Жатва", "max": 4, "desc": "+1 HP за убийство", "lore": "Планета берёт. Ты берёшь обратно."},
	{"id": "boom", "tag": "взрывы", "req": "ammo", "pos": Vector2(0.140, 0.805), "br": 0, "name": "Цепная реакция", "max": 4, "desc": "+7% шанс, что враг взорвётся", "lore": "Одна искра — и роя нет."},
	{"id": "hp", "tag": "здоровье", "req": "core", "pos": Vector2(0.450, 0.336), "br": 1, "name": "Кора", "max": 10, "desc": "+15 к здоровью", "lore": "Дерево толстеет там, где его ранили."},
	{"id": "armor", "tag": "броня", "req": "hp", "pos": Vector2(0.430, 0.531), "br": 1, "name": "Годовые кольца", "max": 6, "desc": "-5% получаемого урона", "lore": "Слой за слоем, зима за зимой."},
	{"id": "food", "tag": "еда", "req": "hp", "pos": Vector2(0.530, 0.460), "br": 1, "name": "Соки земли", "max": 4, "desc": "Еда лечит на 25% больше", "lore": "Вкус дома в тюбике."},
	{"id": "lungs", "tag": "кислород", "req": "food", "pos": Vector2(0.520, 0.602), "br": 1, "name": "Глубокий вдох", "max": 4, "desc": "-15% расхода кислорода", "lore": "Задержи дыхание, считай звёзды."},
	{"id": "regen", "tag": "лечение", "req": "armor", "pos": Vector2(0.410, 0.752), "br": 1, "name": "Живица", "max": 4, "desc": "+0.5 HP в секунду", "lore": "Смола затягивает любую рану."},
	{"id": "thermal", "tag": "климат", "req": "lungs", "pos": Vector2(0.550, 0.752), "br": 1, "name": "Термокожух", "max": 5, "desc": "-16% вреда от климата планеты", "lore": "Криос, Пирос, Миазма: три слоя подкладки."},
	{"id": "wind", "tag": "воскрешение", "req": "regen", "pos": Vector2(0.480, 0.911), "br": 1, "name": "Второе дыхание", "max": 1, "desc": "Раз в день спасает от смерти", "lore": "Ясень горит. Ясень растёт снова."},
	{"id": "bat", "tag": "батарея", "req": "core", "pos": Vector2(0.670, 0.292), "br": 2, "name": "Аккумулятор", "max": 6, "desc": "+20 к батарее", "lore": "Гудит под ладонью, как улей."},
	{"id": "build", "tag": "постройки", "req": "bat", "pos": Vector2(0.680, 0.469), "br": 2, "name": "Инженер", "max": 4, "desc": "Постройки дешевле и крепче на 30%", "lore": "Изолента, молитва и сварка."},
	{"id": "shield", "tag": "щит", "req": "bat", "pos": Vector2(0.790, 0.398), "br": 2, "name": "Барьер", "max": 5, "desc": "Первое очко открывает щит. Дальше он дольше на 0.7 с и толкает сильнее", "lore": "Купол размером с одного упрямца."},
	{"id": "nest", "tag": "+турель", "req": "build", "pos": Vector2(0.597, 0.555), "br": 2, "name": "Гарнизон", "max": 4, "desc": "Можно держать ещё одну турель", "lore": "Одна сторожит. Пять держат оборону."},
	{"id": "hive", "tag": "турели", "req": "build", "pos": Vector2(0.650, 0.628), "br": 2, "name": "Улей", "max": 4, "desc": "Турели бьют на 20% сильнее и на 15% прочнее", "lore": "Они не спят, чтобы спал ты."},
	{"id": "drone", "tag": "дрон", "req": "shield", "pos": Vector2(0.770, 0.575), "br": 2, "name": "Светлячок", "max": 6, "desc": "Первое очко открывает дрона. Дальше он стреляет чаще и сильнее", "lore": "Он откликается на имя, но не говорит какое."},
	{"id": "rocket", "tag": "ракета", "req": "hive", "pos": Vector2(0.680, 0.788), "br": 2, "name": "Верфь", "max": 4, "desc": "+300 прочности ракеты, лучше ремонт", "lore": "Чертёж деда, нацарапанный на шлеме."},
	{"id": "speed", "tag": "скорость", "req": "core", "pos": Vector2(0.860, 0.265), "br": 3, "name": "Лёгкий шаг", "max": 10, "desc": "+3.5% скорости бега", "lore": "Беги, пока трава не успела примяться."},
	{"id": "dash", "tag": "рывок", "req": "speed", "pos": Vector2(0.930, 0.407), "br": 3, "name": "Сопло", "max": 5, "desc": "Рывок готов на 12% быстрее и перелетает на 1 м больше воды", "lore": "Полсекунды, когда ты снова летишь."},
	{"id": "magnet", "tag": "магнит", "req": "speed", "pos": Vector2(0.860, 0.522), "br": 3, "name": "Магнит", "max": 4, "desc": "Подбираешь вещи издалека", "lore": "Всё полезное само липнет к рукам."},
	{"id": "ram", "tag": "таран", "req": "dash", "pos": Vector2(0.940, 0.602), "br": 3, "name": "Таран", "max": 4, "desc": "Рывок бьёт врагов на 25", "lore": "Шлем крепче, чем кажется."},
	{"id": "luck", "tag": "удача", "req": "magnet", "pos": Vector2(0.830, 0.699), "br": 3, "name": "Чутьё", "max": 4, "desc": "+1 шанс на лишний предмет в ящике", "lore": "Ты знаешь, где бы сам это спрятал."},
	{"id": "scan", "tag": "разведка", "req": "luck", "pos": Vector2(0.880, 0.841), "br": 3, "name": "Следопыт", "max": 3, "desc": "Замечаешь цели дальше на 12 м", "lore": "Старая ракета ещё пахнет озоном."},
	{"id": "exec", "tag": "добивание", "req": "rof", "pos": Vector2(0.080, 0.363), "br": 0, "name": "Последнее слово", "max": 5, "desc": "+10% урона по врагам, у которых меньше трети здоровья", "lore": "Не оставляй недосказанного."},
	{"id": "giant", "tag": "по боссам", "req": "pierce", "pos": Vector2(0.045, 0.699), "br": 0, "name": "Охотник на гигантов", "max": 5, "desc": "+8% урона по боссам и усиленным врагам", "lore": "Чем больше тень, тем легче попасть."},
	{"id": "blast", "tag": "взрывчатка", "req": "boom", "pos": Vector2(0.050, 0.911), "br": 0, "name": "Подрывник", "max": 4, "desc": "Твои взрывы на 15% сильнее и шире", "lore": "Три секунды. Нет, уже две."},
	{"id": "last", "tag": "на грани", "req": "leech", "pos": Vector2(0.240, 0.911), "br": 0, "name": "Загнанный зверь", "max": 4, "desc": "Когда здоровья меньше 40%: +12% урона и темпа огня", "lore": "Отступать некуда, и это освобождает."},
	{"id": "thorn", "tag": "шипы", "req": "hp", "pos": Vector2(0.380, 0.416), "br": 1, "name": "Терновник", "max": 5, "desc": "Кто ударил тебя вблизи, получает 10 урона", "lore": "Не трогай — уколешься."},
	{"id": "medic", "tag": "спасатель", "req": "armor", "pos": Vector2(0.360, 0.637), "br": 1, "name": "Крепкая рука", "max": 3, "desc": "Поднимаешь раненых на 35% быстрее, у них больше здоровья", "lore": "Вставай. Нам ещё домой."},
	{"id": "still", "tag": "стойкость", "req": "wind", "pos": Vector2(0.565, 0.938), "br": 1, "name": "Дуб", "max": 4, "desc": "Пока стоишь на месте, урон ниже на 8%", "lore": "Буря проходит. Дуб остаётся."},
	{"id": "zap", "tag": "разряд", "req": "drone", "pos": Vector2(0.735, 0.708), "br": 2, "name": "Грозовой купол", "max": 4, "desc": "Щит бьёт током ближних врагов, по 10 урона", "lore": "Пахнет озоном и неприятностями."},
	{"id": "master", "tag": "горн", "req": "rocket", "pos": Vector2(0.650, 0.947), "br": 2, "name": "Золотые руки", "max": 4, "desc": "Горн в бункере берёт на 10% меньше лома", "lore": "Лишних деталей не бывает."},
	{"id": "robo", "tag": "роботы", "req": "zap", "pos": Vector2(0.770, 0.850), "br": 2, "name": "Хозяин машин", "max": 4, "desc": "Починенный робот на 25% сильнее и работает дольше", "lore": "Скажи ему спасибо. Он запомнит."},
	{"id": "belt", "tag": "патронташ", "req": "speed", "pos": Vector2(0.970, 0.274), "br": 3, "name": "Патронташ", "max": 4, "desc": "Несёшь на 15% больше патронов", "lore": "Тяжело, зато спокойно."},
	{"id": "dodge", "tag": "увёртка", "req": "ram", "pos": Vector2(0.940, 0.752), "br": 3, "name": "Полшага в сторону", "max": 5, "desc": "5% шанс, что удар пройдёт мимо", "lore": "Тебя там уже нет."},
	{"id": "trade", "tag": "лом", "req": "scan", "pos": Vector2(0.965, 0.894), "br": 3, "name": "Старьёвщик", "max": 4, "desc": "Находишь на 10% больше лома", "lore": "Чужой мусор, твоё сокровище."},
	{"id": "wise", "tag": "опыт", "req": "luck", "pos": Vector2(0.820, 0.956), "br": 3, "name": "Бортовой журнал", "max": 5, "desc": "+8% опыта", "lore": "Записывай, пока помнишь."},
	# корни планет: открываются, когда долетишь
	{"id": "forage", "pl": 0, "tag": "добыча", "req": "core", "pos": Vector2(0.065, 0.000), "br": 1, "name": "Дары леса", "max": 4, "desc": "5% шанс, что враг оставит еду", "lore": "Вердана кормит тех, кто умеет просить."},
	{"id": "free", "pl": 0, "tag": "воля", "req": "core", "pos": Vector2(0.127, 0.000), "br": 3, "name": "Гибкий стебель", "max": 4, "desc": "Замедление, корни, огонь и яд держатся на 18% меньше", "lore": "Гнётся, но не ломается."},
	{"id": "frost", "pl": 1, "tag": "мороз", "req": "core", "pos": Vector2(0.188, 0.000), "br": 0, "name": "Ледяной след", "max": 4, "desc": "Рывок замораживает врагов рядом, радиус +1 м", "lore": "Криос не отпускает, он отпечатывается."},
	{"id": "icearm", "pl": 1, "tag": "иней", "req": "core", "pos": Vector2(0.249, 0.000), "br": 1, "name": "Ледяная корка", "max": 4, "desc": "Кто ударил тебя вблизи, замерзает на 1 с", "lore": "Холод снаружи, тепло внутри."},
	{"id": "ember", "pl": 2, "tag": "пламя", "req": "core", "pos": Vector2(0.311, 0.000), "br": 0, "name": "Внутренний огонь", "max": 5, "desc": "Горящие враги получают на 12% больше урона", "lore": "Пирос научил: сначала искра."},
	{"id": "slag", "pl": 2, "tag": "закалка", "req": "core", "pos": Vector2(0.372, 0.000), "br": 1, "name": "Закалённый панцирь", "max": 4, "desc": "Огонь, лава и взрывы ранят на 15% слабее", "lore": "Сталь помнит печь и не боится её."},
	{"id": "mycel", "pl": 3, "tag": "грибница", "req": "core", "pos": Vector2(0.434, 0.000), "br": 1, "name": "Общая грибница", "max": 4, "desc": "Твоё убийство лечит всех рядом на 1.5", "lore": "Миазма шепчет: вы одно целое."},
	{"id": "spore", "pl": 3, "need": "shield", "tag": "споры", "req": "core", "pos": Vector2(0.566, 0.000), "br": 2, "name": "Облако спор", "max": 4, "desc": "Щит окутывает врагов: они медленнее ещё 1.5 с", "lore": "Дыши осторожно. Лучше пусть они."},
	{"id": "arc", "pl": 4, "tag": "молния", "req": "core", "pos": Vector2(0.628, 0.000), "br": 0, "name": "Блуждающий ток", "max": 5, "desc": "5% шанс, что попадание перекинется молнией на двух соседних врагов", "lore": "Вольтара бьёт не туда, куда целится. И попадает."},
	{"id": "ground", "pl": 4, "tag": "заземление", "req": "core", "pos": Vector2(0.689, 0.000), "br": 2, "name": "Заземление", "max": 4, "desc": "Кто грызёт твою постройку, получает 8 урона током", "lore": "Стена тоже умеет кусаться."},
	{"id": "press", "pl": 5, "tag": "глубина", "req": "core", "pos": Vector2(0.751, 0.000), "br": 1, "name": "Панцирь глубин", "max": 4, "desc": "Пока здоровья больше 80%, урон ниже на 7%", "lore": "Кто вынес давление Абиссали, того не согнёшь."},
	{"id": "tide", "pl": 5, "tag": "прилив", "req": "core", "pos": Vector2(0.812, 0.000), "br": 3, "name": "Приливная волна", "max": 4, "desc": "После рывка 2 с бежишь на 8% быстрее", "lore": "Море ушло. Привычка осталась."},
	{"id": "thirst", "pl": 6, "tag": "жажда", "req": "core", "pos": Vector2(0.874, 0.000), "br": 0, "name": "Жажда", "max": 5, "desc": "3 с после убийства урон выше на 6%", "lore": "Сангвина стучит в висках: ещё, ещё."},
	{"id": "scar", "pl": 6, "tag": "рубцы", "req": "core", "pos": Vector2(0.935, 0.000), "br": 1, "name": "Живая ткань", "max": 4, "desc": "Когда здоровья меньше половины, восстанавливаешь 0.8 HP в секунду", "lore": "Планета лечит своих. Теперь и тебя."},
]
const BRANCHES := ["ЯРОСТЬ", "СТОЙКОСТЬ", "ИСКРА", "ПУТЬ"]
const BRANCH_COL := [Color(1.0, 0.42, 0.32), Color(0.50, 0.95, 0.48), Color(0.40, 0.78, 1.0), Color(1.0, 0.80, 0.36)]

const SUIT_HEX := ["ff4d4d", "ff9933", "ffd633", "b3ff33", "33cc4d", "2ee6b8", "33e6ff", "4da6ff",
	"3355ff", "8c4dff", "cc4dff", "ff4dc4", "ff99b3", "f2f2f2", "a6a6b3", "b37a4d"]
const SUIT_NAMES := ["Красный", "Оранжевый", "Жёлтый", "Салатовый", "Зелёный", "Бирюзовый", "Голубой", "Небесный",
	"Синий", "Индиго", "Фиолетовый", "Пурпурный", "Розовый", "Белый", "Серебряный", "Коричневый"]

# Индексы в массиве игрока внутри снапшота
const P_ID := 0
const P_X := 1
const P_Y := 2
const P_Z := 3
const P_HP := 4
const P_MHP := 5
const P_ST := 6
const P_AX := 7
const P_AY := 8
const P_W := 9
const P_FL := 10
const P_DT := 11
const P_O2 := 12
const P_BAT := 13
const P_MBAT := 14
const P_FOOD := 15
const P_SCRAP := 16
const P_MED := 17
const P_AL := 18
const P_WM := 22
const P_XP := 23
const P_LVL := 24
const P_SP := 25
const P_SK := 26
const P_KILLS := 27
const P_REV := 28
const P_DX := 29
const P_DY := 30
const P_COL := 31
const P_HURT := 32
const P_NAME := 33
const P_HELM := 34
const P_REVS := 35
const P_DCD := 36      # доля перезарядки рывка
const P_TEMP := 37
const P_SHT := 38      # остаток щита, сек
const P_SHEL := 39     # в укрытии от климата
const P_CUR := 40      # активный слот оружия (0..2)
const P_LIFT := 41     # остаток поездки в лифте: >0 вниз, <0 вверх
const P_FX := 42       # остаток состояний в секундах, по порядку STATUS
const P_LOOK := 43     # внешность, см. LOOK
const P_LEAP := 44     # прыжок рывком через воду: 0..1, 0 — не в прыжке
const P_BAG := 45      # рюкзак: по три числа на ячейку [предмет или -1, количество, улучшение]
const P_UP := 46       # улучшения оружия: байт на каждый вид, см. up_lv/up_mod
const P_SIZE := 47
const SLOTS := 3

# Шлемы: верхняя строка спрайта (3 символа), антенна над ней, цвет визора, условие открытия.
# req: [поле профиля, порог]
# Внешность по слотам. req — [поле профиля, порог], desc — как открыть
const LOOK_SLOTS := ["visor", "pattern", "pack", "gun", "rocket", "trail", "ship"]
const LOOK_MASK := 0xFFFFFFF     # по 4 бита на слот
const LOOK := {
	"visor": [
		{"name": "Как у шлема", "req": ["", 0], "desc": ""},
		{"name": "Янтарь", "col": Color(1.0, 0.66, 0.16), "req": ["", 0], "desc": ""},
		{"name": "Изумруд", "col": Color(0.25, 1.0, 0.50), "req": ["", 0], "desc": ""},
		{"name": "Рубин", "col": Color(1.0, 0.22, 0.26), "req": ["games", 2], "desc": "сыграть 2 забега"},
		{"name": "Аметист", "col": Color(0.72, 0.38, 1.0), "req": ["kills", 50], "desc": "50 убийств"},
		{"name": "Зеркало", "col": Color(0.95, 0.97, 1.0), "req": ["planet", 1], "desc": "долететь до Криоса"},
		{"name": "Гроза", "col": Color(0.40, 0.55, 1.0), "req": ["planet", 4], "desc": "долететь до Вольтары"},
		{"name": "Глубина", "col": Color(0.10, 0.95, 0.85), "req": ["planet", 5], "desc": "долететь до Абиссали"},
		{"name": "Пульс", "col": Color(1.0, 0.36, 0.52), "req": ["planet", 6], "desc": "долететь до Сангвины"},
	],
	"pattern": [
		{"name": "Гладкий", "req": ["", 0], "desc": ""},
		{"name": "Полосы", "req": ["", 0], "desc": ""},
		{"name": "Двухцветный", "req": ["", 0], "desc": ""},
		{"name": "Камуфляж", "req": ["best", 2], "desc": "пережить 2 ночи"},
		{"name": "Сигнальный", "req": ["kills", 80], "desc": "80 убийств"},
		{"name": "Неон", "req": ["bosses", 1], "desc": "убить босса"},
		{"name": "Созвездие", "req": ["planet", 3], "desc": "долететь до Миазмы"},
		{"name": "Разряд", "req": ["planet", 4], "desc": "долететь до Вольтары"},
		{"name": "Чешуя", "req": ["planet", 5], "desc": "долететь до Абиссали"},
		{"name": "Жилы", "req": ["planet", 6], "desc": "долететь до Сангвины"},
		{"name": "Броня", "req": ["bosses", 4], "desc": "убить 4 боссов"},
	],
	"pack": [
		{"name": "Баллоны", "req": ["", 0], "desc": ""},
		{"name": "Турбины", "req": ["", 0], "desc": ""},
		{"name": "Радист", "req": ["revives", 1], "desc": "поднять союзника"},
		{"name": "Плащ", "req": ["best", 4], "desc": "пережить 4 ночи"},
		{"name": "Крылья", "req": ["kills", 250], "desc": "250 убийств"},
		{"name": "Росток ясеня", "req": ["planet", 2], "desc": "долететь до Пироса"},
		{"name": "Катушка", "req": ["planet", 4], "desc": "долететь до Вольтары"},
		{"name": "Медуза", "req": ["planet", 5], "desc": "долететь до Абиссали"},
		{"name": "Рёбра", "req": ["planet", 6], "desc": "долететь до Сангвины"},
		{"name": "Походный", "req": ["games", 3], "desc": "сыграть 3 забега"},
	],
	"gun": [
		{"name": "Заводской", "req": ["", 0], "desc": ""},
		{"name": "Пустыня", "m": Color(0.72, 0.58, 0.38), "l": Color(0.86, 0.76, 0.56), "a": Color(0.45, 0.33, 0.20), "g": Color(1.0, 0.75, 0.30), "req": ["", 0], "desc": ""},
		{"name": "Лесной", "m": Color(0.26, 0.38, 0.22), "l": Color(0.46, 0.52, 0.34), "a": Color(0.36, 0.25, 0.15), "g": Color(0.65, 1.0, 0.35), "req": ["best", 1], "desc": "пережить 1 ночь"},
		{"name": "Кость", "m": Color(0.84, 0.79, 0.66), "l": Color(0.94, 0.90, 0.80), "a": Color(0.52, 0.10, 0.14), "g": Color(1.0, 0.30, 0.25), "req": ["kills", 120], "desc": "120 убийств"},
		{"name": "Криос", "m": Color(0.40, 0.62, 0.78), "l": Color(0.84, 0.94, 1.0), "a": Color(0.20, 0.40, 0.62), "g": Color(0.45, 0.95, 1.0), "req": ["planet", 1], "desc": "долететь до Криоса"},
		{"name": "Магма", "m": Color(0.13, 0.10, 0.10), "l": Color(0.26, 0.20, 0.19), "a": Color(0.90, 0.30, 0.06), "g": Color(1.0, 0.45, 0.08), "req": ["planet", 2], "desc": "долететь до Пироса"},
		{"name": "Неон", "m": Color(0.17, 0.12, 0.28), "l": Color(0.36, 0.24, 0.55), "a": Color(0.95, 0.20, 0.75), "g": Color(1.0, 0.25, 0.85), "req": ["bosses", 2], "desc": "убить 2 боссов"},
		{"name": "Золото", "m": Color(0.86, 0.62, 0.14), "l": Color(1.0, 0.84, 0.38), "a": Color(0.16, 0.13, 0.10), "g": Color(1.0, 0.95, 0.60), "req": ["best", 10], "desc": "пережить 10 ночей"},
		{"name": "Гроза", "m": Color(0.20, 0.24, 0.44), "l": Color(0.55, 0.62, 0.86), "a": Color(0.86, 0.60, 0.26), "g": Color(0.60, 0.85, 1.0), "req": ["planet", 4], "desc": "долететь до Вольтары"},
		{"name": "Коралл", "m": Color(0.10, 0.40, 0.44), "l": Color(0.95, 0.60, 0.52), "a": Color(0.98, 0.86, 0.70), "g": Color(0.30, 1.0, 0.90), "req": ["planet", 5], "desc": "долететь до Абиссали"},
		{"name": "Живая сталь", "m": Color(0.44, 0.10, 0.14), "l": Color(0.80, 0.36, 0.34), "a": Color(0.90, 0.84, 0.72), "g": Color(1.0, 0.30, 0.34), "req": ["planet", 6], "desc": "долететь до Сангвины"},
		{"name": "Фарфор", "m": Color(0.88, 0.90, 0.94), "l": Color(0.98, 0.98, 1.0), "a": Color(0.16, 0.34, 0.74), "g": Color(0.45, 0.70, 1.0), "req": ["games", 5], "desc": "сыграть 5 забегов"},
	],
	"rocket": [
		{"name": "Классика", "a": Color(0.82, 0.86, 0.88), "b": Color(0.84, 0.18, 0.12), "req": ["", 0], "desc": ""},
		{"name": "Полярная", "a": Color(0.86, 0.92, 0.96), "b": Color(0.10, 0.46, 0.80), "req": ["", 0], "desc": ""},
		{"name": "Шмель", "a": Color(0.95, 0.70, 0.12), "b": Color(0.13, 0.13, 0.14), "req": ["", 0], "desc": ""},
		{"name": "Ясень", "a": Color(0.88, 0.86, 0.74), "b": Color(0.18, 0.48, 0.26), "req": ["planet", 1], "desc": "долететь до Криоса"},
		{"name": "Полночь", "a": Color(0.13, 0.16, 0.26), "b": Color(0.62, 0.34, 1.0), "req": ["planet", 3], "desc": "долететь до Миазмы"},
		{"name": "Громоотвод", "a": Color(0.62, 0.70, 0.90), "b": Color(0.90, 0.62, 0.20), "req": ["planet", 4], "desc": "долететь до Вольтары"},
		{"name": "Батискаф", "a": Color(0.10, 0.46, 0.50), "b": Color(1.0, 0.58, 0.46), "req": ["planet", 5], "desc": "долететь до Абиссали"},
		{"name": "Сердце", "a": Color(0.66, 0.16, 0.20), "b": Color(0.92, 0.86, 0.74), "req": ["planet", 6], "desc": "долететь до Сангвины"},
	],
	# след из-под ног при беге
	"trail": [
		{"name": "Нет", "req": ["", 0], "desc": ""},
		{"name": "Пыль", "col": Color(0.70, 0.64, 0.52), "req": ["", 0], "desc": ""},
		{"name": "Звёзды", "col": Color(1.0, 0.92, 0.55), "req": ["", 0], "desc": ""},
		{"name": "Листья", "col": Color(0.95, 0.48, 0.16), "req": ["best", 2], "desc": "пережить 2 ночи"},
		{"name": "Снежинки", "col": Color(0.80, 0.93, 1.0), "req": ["planet", 1], "desc": "долететь до Криоса"},
		{"name": "Угли", "col": Color(1.0, 0.42, 0.10), "req": ["planet", 2], "desc": "долететь до Пироса"},
		{"name": "Споры", "col": Color(0.80, 0.45, 1.0), "req": ["planet", 3], "desc": "долететь до Миазмы"},
		{"name": "Искры", "col": Color(0.55, 0.85, 1.0), "req": ["planet", 4], "desc": "долететь до Вольтары"},
		{"name": "Пузыри", "col": Color(0.45, 1.0, 0.92), "req": ["planet", 5], "desc": "долететь до Абиссали"},
		{"name": "Сердца", "col": Color(1.0, 0.34, 0.44), "req": ["revives", 5], "desc": "поднять союзника 5 раз"},
	],
	# раскраска палубы «Зари», выбирает хост
	"ship": [
		{"name": "Рассвет", "a": Color(0.95, 0.50, 0.18), "b": Color(0.40, 0.44, 0.50), "req": ["", 0], "desc": ""},
		{"name": "Айсберг", "a": Color(0.25, 0.70, 1.0), "b": Color(0.46, 0.54, 0.62), "req": ["", 0], "desc": ""},
		{"name": "Ясень", "a": Color(0.35, 0.90, 0.45), "b": Color(0.36, 0.40, 0.34), "req": ["planet", 1], "desc": "долететь до Криоса"},
		{"name": "Кузница", "a": Color(1.0, 0.26, 0.12), "b": Color(0.26, 0.24, 0.25), "req": ["planet", 2], "desc": "долететь до Пироса"},
		{"name": "Полночь", "a": Color(0.72, 0.38, 1.0), "b": Color(0.24, 0.24, 0.36), "req": ["planet", 3], "desc": "долететь до Миазмы"},
		{"name": "Лайнер", "a": Color(1.0, 0.80, 0.30), "b": Color(0.62, 0.62, 0.60), "req": ["planet", 5], "desc": "долететь до Абиссали"},
	],
}

const HELMETS := [
	{"name": "Стандартный", "art": "(●)", "top": "", "visor": Color(0.55, 0.85, 1.0), "req": ["", 0], "desc": "есть всегда"},
	{"name": "Ветеран", "art": "[■]", "top": "", "visor": Color(0.6, 1.0, 0.6), "req": ["best", 1], "desc": "пережить 1 ночь"},
	{"name": "Шипастый", "art": "<▲>", "top": "", "visor": Color(1.0, 0.6, 0.3), "req": ["best", 3], "desc": "пережить 3 ночи"},
	{"name": "Охотник", "art": "{◘}", "top": "", "visor": Color(1.0, 0.35, 0.35), "req": ["kills", 100], "desc": "100 убийств за все игры"},
	{"name": "Связист", "art": "(○)", "top": " ¡ ", "visor": Color(0.9, 0.9, 0.4), "req": ["revives", 3], "desc": "поднять союзника 3 раза"},
	{"name": "Победитель", "art": "╓▀╖", "top": "", "visor": Color(1.0, 0.3, 0.75), "req": ["bosses", 1], "desc": "убить Пожирателя"},
	{"name": "Жнец", "art": "(☻)", "top": "", "visor": Color(0.85, 0.85, 0.85), "req": ["kills", 500], "desc": "500 убийств за все игры"},
	{"name": "Золотой", "art": "[◙]", "top": " ▲ ", "visor": Color(1.0, 0.85, 0.2), "req": ["best", 10], "desc": "пережить 10 ночей"},
	{"name": "Гриб", "art": "(o)", "top": "", "visor": Color(0.75, 1.0, 0.55), "req": ["planet", 3], "desc": "долететь до Миазмы"},
	{"name": "Громоотвод", "art": "(+)", "top": "", "visor": Color(0.60, 0.80, 1.0), "req": ["planet", 4], "desc": "долететь до Вольтары"},
	{"name": "Водолаз", "art": "(O)", "top": "", "visor": Color(0.45, 1.0, 0.90), "req": ["planet", 5], "desc": "долететь до Абиссали"},
	{"name": "Рогатый", "art": "(V)", "top": "", "visor": Color(1.0, 0.36, 0.36), "req": ["planet", 6], "desc": "долететь до Сангвины"},
	{"name": "Капитан «Зари»", "art": "[=]", "top": "", "visor": Color(1.0, 0.72, 0.35), "req": ["home", 1], "desc": "вернуться домой"},
]


## Оружие в слоте из упакованного поля P_WM: -1 — пусто
static func slot_weapon(packed: int, i: int) -> int:
	return ((packed >> (i * 6)) & 63) - 1


## Улучшение ствола одним числом: уровень 0..5 и модуль (-1 — нет)
static func up_lv(u: int) -> int:
	return clampi(u & 7, 0, UP_MAX)


static func up_mod(u: int) -> int:
	return clampi((u >> 3) - 1, -1, MODS.size() - 1)


static func up_code(lv: int, mod: int) -> int:
	return lv | ((mod + 1) << 3)


## Предмет <-> оружие
static func item_weapon(k: int) -> int:
	if k == 17:
		return 0
	if k >= 9 and k <= 13:
		return k - 8
	if k > CORE:
		return k - 20      # пушки, добавленные позже модулей
	return k - 13 if k >= 19 and k <= 26 else -1


static func weapon_item(wi: int) -> int:
	return 17 if wi == 0 else (wi + 8 if wi <= 5 else (wi + 13 if wi <= 13 else wi + 20))


static func up_need(lv: int, master: int) -> int:
	return ceili(UP_COST[clampi(lv, 0, UP_MAX - 1)] * (1.0 - 0.1 * master))


static func skill_col(s: Dictionary) -> Color:
	return PLANETS[s.pl].col if s.has("pl") else BRANCH_COL[s.br]


static func pack_look(d: Dictionary) -> int:
	var v := 0
	for i in LOOK_SLOTS.size():
		v |= clampi(int(d.get(LOOK_SLOTS[i], 0)), 0, LOOK[LOOK_SLOTS[i]].size() - 1) << (i * 4)
	return v


## Номер варианта в слоте из упакованной внешности (с защитой от мусора из сети)
static func look_of(packed: int, slot: String) -> int:
	return clampi((packed >> (LOOK_SLOTS.find(slot) * 4)) & 15, 0, LOOK[slot].size() - 1)


static func suit(i: int) -> Color:
	return Color(SUIT_HEX[clampi(i, 0, 15)])


## Приёмы, которых нет с самого начала: их открывает первое очко в одноимённом навыке
const LOCKED := {"shield": "Щит", "drone": "Дрон"}
const TURRETS := 1        # турелей с самого начала, остальные даёт навык «Гарнизон»
const CAMP_PLANET := 1     # костёр разводят только на ледяной планете


## Открыт ли приём; sk — ранги навыков из снимка, пусто — ещё не знаем
static func unlocked(k: String, sk: PackedByteArray, planet: int) -> bool:
	if k == "camp":
		return planet == CAMP_PLANET
	return not LOCKED.has(k) or sk.is_empty() or sk[skill_index(k)] > 0


## Можно ли вложить очко: родитель на древе и, если есть, навык-условие. Возвращает id того, чего не хватает
static func skill_lack(s: Dictionary, rank: Callable) -> String:
	for id in [s.req, s.get("need", "")]:
		if id != "" and rank.call(id) < 1:
			return id
	return ""


static func xp_need(lvl: int) -> int:
	return 22 + lvl * 12


static func hash2(x: int, y: int) -> int:
	var n := x * 374761393 + y * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	return (n ^ (n >> 16)) & 0x7fffffff


static func skill_index(id: String) -> int:
	for i in SKILLS.size():
		if SKILLS[i].id == id:
			return i
	return -1
