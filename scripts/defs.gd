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
const FIXED_GLYPHS := " /\"≈~-°^*'"

const FLOWER_COLS := [Color(1.0, 0.5, 0.75), Color(1.0, 0.9, 0.3), Color(0.95, 0.95, 1.0), Color(0.72, 0.52, 1.0), Color(1.0, 0.38, 0.3)]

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
]
const WEAPON_BONUS := [0, 60, 12, 80, 30, 18, 60, 15, 30, 56, 0, 80, 32, 100]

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
	"Модуль «Поджиг»", "Модуль «Лёд»", "Модуль «Вампир»", "Модуль «Магазин»", "Модуль «Затвор»", "Модуль «Оптика»", "Ядро босса"]
const ITEM_COL := [
	Color(1.0, 0.9, 0.35), Color(1.0, 0.55, 0.3), Color(1.0, 0.45, 0.15), Color(0.4, 0.95, 1.0),
	Color(1.0, 0.45, 0.55), Color(0.6, 0.85, 1.0), Color(0.7, 1.0, 0.35), Color(0.7, 0.7, 0.75),
	Color(1.0, 0.25, 0.25), Color(1.0, 0.9, 0.35), Color(1.0, 0.55, 0.3), Color(1.0, 0.45, 0.15),
	Color(1.0, 0.3, 0.3), Color(0.4, 0.95, 1.0), Color(0.45, 1.0, 0.95),
	Color(1.0, 0.85, 0.35), Color(1.0, 0.55, 0.20), Color(0.5, 0.95, 1.0), Color(1.0, 0.45, 0.95),
	Color(1.0, 0.85, 0.55), Color(0.65, 0.85, 0.35), Color(0.65, 0.65, 1.0), Color(0.75, 0.95, 0.70), Color(0.45, 1.0, 0.75), Color(0.60, 0.90, 1.0), Color(1.0, 0.60, 0.45), Color(1.0, 0.80, 0.40),
	Color(1.0, 0.50, 0.15), Color(0.55, 0.90, 1.0), Color(1.0, 0.30, 0.45), Color(1.0, 0.90, 0.40), Color(0.75, 0.80, 0.90), Color(0.55, 1.0, 0.70), Color(1.0, 0.35, 0.85),
]

# Враги
const ENEMIES := [
	{"name": "Рой", "g": "x", "c": Color(1.0, 0.35, 0.3), "hp": 14.0, "spd": 5.6, "dmg": 5.0, "r": 0.35, "xp": 3},
	{"name": "Танк", "g": "M", "c": Color(0.85, 0.55, 0.95), "hp": 170.0, "spd": 2.1, "dmg": 20.0, "r": 0.6, "xp": 22, "sdmg": 2.5},
	{"name": "Плевун", "g": "s", "c": Color(0.6, 1.0, 0.35), "hp": 30.0, "spd": 3.3, "dmg": 9.0, "r": 0.4, "xp": 8, "ranged": true},
	{"name": "Бомбер", "g": "o", "c": Color(1.0, 0.75, 0.2), "hp": 24.0, "spd": 4.3, "dmg": 35.0, "r": 0.4, "xp": 7, "boom": true},
	{"name": "Копатель", "g": "w", "c": Color(0.9, 0.68, 0.42), "hp": 45.0, "spd": 4.6, "dmg": 13.0, "r": 0.4, "xp": 12, "burrow": true},
	{"name": "Летун", "g": "v", "c": Color(0.5, 0.85, 1.0), "hp": 20.0, "spd": 5.0, "dmg": 7.0, "r": 0.35, "xp": 9, "fly": true},
	{"name": "Пожиратель", "g": "Ω", "c": Color(1.0, 0.2, 0.5), "hp": 1700.0, "spd": 2.2, "dmg": 20.0, "r": 1.4, "xp": 300, "boss": true},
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
]
const RAID_BOSS := [6, 15, 16, 17]     # кто приходит в рейд на каждой планете
const LAIR_BOSS := [18, 19, 20, 21]    # кто живёт в логове
# Особые виды планет: [слабый, сильный]
const NATIVE := [[7, 8], [9, 10], [11, 12], [13, 14]]
# Усиленные особи: 1 быстрый, 2 бронированный, 3 вампир, 4 свирепый
const ELITE := ["", "Быстрый", "Бронированный", "Вампир", "Свирепый"]
const ELITE_COL := [Color.WHITE, Color(0.45, 0.95, 1.0), Color(0.85, 0.88, 0.95), Color(1.0, 0.25, 0.45), Color(1.0, 0.65, 0.15)]
# Состояния игрока: [ключ, подпись, цвет, полезное]
const STATUS := [
	["slow", "замедлен", Color(0.55, 0.85, 1.0), false], ["root", "опутан", Color(0.55, 0.85, 0.35), false],
	["burn", "горишь", Color(1.0, 0.50, 0.15), false], ["poison", "отравлен: не лечишься", Color(0.75, 1.0, 0.45), false],
	["haste", "скорость", Color(0.45, 0.95, 1.0), true], ["rage", "урон +40%", Color(1.0, 0.65, 0.20), true], ["guard", "защита 40%", Color(0.80, 0.85, 1.0), true],
]
const BOSS_ART := [" ▄███▄ ", "██◉█◉██", " ▀╨ ╨▀ "]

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
		"lore": "Воздух здесь живой. За этой планетой — дом."},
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
	{"id": "hive", "tag": "турели", "req": "build", "pos": Vector2(0.650, 0.628), "br": 2, "name": "Улей", "max": 4, "desc": "Турели бьют на 20% сильнее и на 15% прочнее", "lore": "Они не спят, чтобы спал ты."},
	{"id": "drone", "tag": "дрон", "req": "shield", "pos": Vector2(0.770, 0.575), "br": 2, "name": "Светлячок", "max": 6, "desc": "Первое очко открывает дрона. Дальше он стреляет чаще и сильнее", "lore": "Он откликается на имя, но не говорит какое."},
	{"id": "rocket", "tag": "ракета", "req": "hive", "pos": Vector2(0.680, 0.788), "br": 2, "name": "Верфь", "max": 4, "desc": "+300 прочности ракеты, лучше ремонт", "lore": "Чертёж деда, нацарапанный на шлеме."},
	{"id": "speed", "tag": "скорость", "req": "core", "pos": Vector2(0.860, 0.265), "br": 3, "name": "Лёгкий шаг", "max": 10, "desc": "+3.5% скорости бега", "lore": "Беги, пока трава не успела примяться."},
	{"id": "dash", "tag": "рывок", "req": "speed", "pos": Vector2(0.930, 0.407), "br": 3, "name": "Сопло", "max": 6, "desc": "Первое очко открывает рывок. Дальше он готов на 12% быстрее и перелетает на 1 м больше воды", "lore": "Полсекунды, когда ты снова летишь."},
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
	{"id": "forage", "pl": 0, "tag": "добыча", "req": "core", "pos": Vector2(0.158, 0.000), "br": 1, "name": "Дары леса", "max": 4, "desc": "5% шанс, что враг оставит еду", "lore": "Вердана кормит тех, кто умеет просить."},
	{"id": "free", "pl": 0, "tag": "воля", "req": "core", "pos": Vector2(0.250, 0.000), "br": 3, "name": "Гибкий стебель", "max": 4, "desc": "Замедление, корни, огонь и яд держатся на 18% меньше", "lore": "Гнётся, но не ломается."},
	{"id": "frost", "pl": 1, "need": "dash", "tag": "мороз", "req": "core", "pos": Vector2(0.342, 0.000), "br": 0, "name": "Ледяной след", "max": 4, "desc": "Рывок замораживает врагов рядом, радиус +1 м", "lore": "Криос не отпускает, он отпечатывается."},
	{"id": "icearm", "pl": 1, "tag": "иней", "req": "core", "pos": Vector2(0.434, 0.000), "br": 1, "name": "Ледяная корка", "max": 4, "desc": "Кто ударил тебя вблизи, замерзает на 1 с", "lore": "Холод снаружи, тепло внутри."},
	{"id": "ember", "pl": 2, "tag": "пламя", "req": "core", "pos": Vector2(0.566, 0.000), "br": 0, "name": "Внутренний огонь", "max": 5, "desc": "Горящие враги получают на 12% больше урона", "lore": "Пирос научил: сначала искра."},
	{"id": "slag", "pl": 2, "tag": "закалка", "req": "core", "pos": Vector2(0.658, 0.000), "br": 1, "name": "Закалённый панцирь", "max": 4, "desc": "Огонь, лава и взрывы ранят на 15% слабее", "lore": "Сталь помнит печь и не боится её."},
	{"id": "mycel", "pl": 3, "tag": "грибница", "req": "core", "pos": Vector2(0.750, 0.000), "br": 1, "name": "Общая грибница", "max": 4, "desc": "Твоё убийство лечит всех рядом на 1.5", "lore": "Миазма шепчет: вы одно целое."},
	{"id": "spore", "pl": 3, "need": "shield", "tag": "споры", "req": "core", "pos": Vector2(0.842, 0.000), "br": 2, "name": "Облако спор", "max": 4, "desc": "Щит окутывает врагов: они медленнее ещё 1.5 с", "lore": "Дыши осторожно. Лучше пусть они."},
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
const LOOK_SLOTS := ["visor", "pattern", "pack", "gun", "rocket"]
const LOOK := {
	"visor": [
		{"name": "Как у шлема", "req": ["", 0], "desc": ""},
		{"name": "Янтарь", "col": Color(1.0, 0.66, 0.16), "req": ["", 0], "desc": ""},
		{"name": "Изумруд", "col": Color(0.25, 1.0, 0.50), "req": ["", 0], "desc": ""},
		{"name": "Рубин", "col": Color(1.0, 0.22, 0.26), "req": ["games", 2], "desc": "сыграть 2 забега"},
		{"name": "Аметист", "col": Color(0.72, 0.38, 1.0), "req": ["kills", 50], "desc": "50 убийств"},
		{"name": "Зеркало", "col": Color(0.95, 0.97, 1.0), "req": ["planet", 1], "desc": "долететь до Криоса"},
	],
	"pattern": [
		{"name": "Гладкий", "req": ["", 0], "desc": ""},
		{"name": "Полосы", "req": ["", 0], "desc": ""},
		{"name": "Двухцветный", "req": ["", 0], "desc": ""},
		{"name": "Камуфляж", "req": ["best", 2], "desc": "пережить 2 ночи"},
		{"name": "Сигнальный", "req": ["kills", 80], "desc": "80 убийств"},
		{"name": "Неон", "req": ["bosses", 1], "desc": "убить босса"},
		{"name": "Созвездие", "req": ["planet", 3], "desc": "долететь до Миазмы"},
	],
	"pack": [
		{"name": "Баллоны", "req": ["", 0], "desc": ""},
		{"name": "Турбины", "req": ["", 0], "desc": ""},
		{"name": "Радист", "req": ["revives", 1], "desc": "поднять союзника"},
		{"name": "Плащ", "req": ["best", 4], "desc": "пережить 4 ночи"},
		{"name": "Крылья", "req": ["kills", 250], "desc": "250 убийств"},
		{"name": "Росток ясеня", "req": ["planet", 2], "desc": "долететь до Пироса"},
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
	],
	"rocket": [
		{"name": "Классика", "a": Color(0.82, 0.86, 0.88), "b": Color(0.84, 0.18, 0.12), "req": ["", 0], "desc": ""},
		{"name": "Полярная", "a": Color(0.86, 0.92, 0.96), "b": Color(0.10, 0.46, 0.80), "req": ["", 0], "desc": ""},
		{"name": "Шмель", "a": Color(0.95, 0.70, 0.12), "b": Color(0.13, 0.13, 0.14), "req": ["", 0], "desc": ""},
		{"name": "Ясень", "a": Color(0.88, 0.86, 0.74), "b": Color(0.18, 0.48, 0.26), "req": ["planet", 1], "desc": "долететь до Криоса"},
		{"name": "Полночь", "a": Color(0.13, 0.16, 0.26), "b": Color(0.62, 0.34, 1.0), "req": ["planet", 3], "desc": "долететь до Миазмы"},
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
]


## Оружие в слоте из упакованного поля P_WM: -1 — пусто
static func slot_weapon(packed: int, i: int) -> int:
	return ((packed >> (i * 4)) & 15) - 1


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
	return k - 13 if k >= 19 and k <= 26 else -1


static func weapon_item(wi: int) -> int:
	return 17 if wi == 0 else (wi + 8 if wi <= 5 else wi + 13)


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
const LOCKED := {"dash": "Рывок", "shield": "Щит", "drone": "Дрон"}
const TURRETS := 4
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
