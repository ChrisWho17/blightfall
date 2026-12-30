extends RefCounted
class_name LevelData

# Blightfall v0.2.0: One continuous seamless side-scrolling world (14,400 px wide)
# Zones:
#   0 (0..3600):     Ashen Boulevard (Ruined City)
#   1 (3600..7200):  St. Jude Triage (Overrun Hospital)
#   2 (7200..10800): Oakridge Suburbs (Suburbs + Raider Holding Pen & Stash)
#   3 (10800..14400): Quarantine Perimeter & Evac Point (Endgame)

const WORLD_WIDTH := 14400.0
const GROUND_Y := 580.0
const RAIDER_PEN_SPAWN := Vector2(8950.0, 580.0)
const RAIDER_PEN_GATE_X := 9070.0
const RAIDER_STASH_POS := Vector2(9240.0, 554.0)
const EVAC_X := 14120.0

static func get_level_count() -> int:
	return 1

static func get_zone_at(x: float) -> Dictionary:
	var zones := get_zones()
	for z in zones:
		if x >= float(z["x0"]) and x < float(z["x1"]):
			return z
	return zones[zones.size() - 1]

static func get_zones() -> Array[Dictionary]:
	return [
		{
			"index": 0,
			"id": "ashen_boulevard",
			"name": "Ashen Boulevard",
			"subtitle": "Ruined City",
			"theme": "city",
			"x0": 0.0,
			"x1": 3600.0,
			"sky_day_top": Color(0.24, 0.30, 0.38),
			"sky_day_bot": Color(0.62, 0.48, 0.38),
			"sky_night_top": Color(0.05, 0.06, 0.11),
			"sky_night_bot": Color(0.14, 0.12, 0.18),
			"window_col": Color(0.95, 0.68, 0.28, 0.36),
		},
		{
			"index": 1,
			"id": "st_jude_triage",
			"name": "St. Jude Triage",
			"subtitle": "Overrun Hospital",
			"theme": "hospital",
			"x0": 3600.0,
			"x1": 7200.0,
			"sky_day_top": Color(0.18, 0.28, 0.32),
			"sky_day_bot": Color(0.46, 0.54, 0.48),
			"sky_night_top": Color(0.04, 0.08, 0.11),
			"sky_night_bot": Color(0.10, 0.16, 0.18),
			"window_col": Color(0.40, 0.84, 0.78, 0.38),
		},
		{
			"index": 2,
			"id": "oakridge_suburbs",
			"name": "Oakridge Suburbs",
			"subtitle": "Abandoned Homes & Raider Territory",
			"theme": "suburbs",
			"x0": 7200.0,
			"x1": 10800.0,
			"sky_day_top": Color(0.28, 0.30, 0.36),
			"sky_day_bot": Color(0.64, 0.42, 0.32),
			"sky_night_top": Color(0.06, 0.05, 0.10),
			"sky_night_bot": Color(0.16, 0.11, 0.14),
			"window_col": Color(0.96, 0.54, 0.32, 0.36),
		},
		{
			"index": 3,
			"id": "quarantine_evac",
			"name": "Quarantine Perimeter",
			"subtitle": "Evac Helipad Ahead",
			"theme": "evac",
			"x0": 10800.0,
			"x1": 14400.0,
			"sky_day_top": Color(0.22, 0.26, 0.34),
			"sky_day_bot": Color(0.72, 0.54, 0.34),
			"sky_night_top": Color(0.05, 0.07, 0.12),
			"sky_night_bot": Color(0.18, 0.14, 0.12),
			"window_col": Color(0.42, 0.92, 0.62, 0.42),
		},
	]

static func get_level(_idx: int = 0) -> Dictionary:
	return get_continuous_world()

static func get_continuous_world() -> Dictionary:
	return {
		"index": 0,
		"id": "blightfall_continuous",
		"name": "Blightfall Quarantine Zone",
		"width": WORLD_WIDTH,
		"ground_y": GROUND_Y,
		"spawn": Vector2(140.0, 510.0),
		"evac_x": EVAC_X,
		"raider_pen_rect": Rect2(8860.0, 420.0, 210.0, 160.0),
		"raider_pen_gate": Rect2(9060.0, 420.0, 18.0, 160.0),
		"raider_stash_pos": RAIDER_STASH_POS,
		"safehouses": [
			{"id": "sh_city", "x": 3400.0, "name": "Boulevard Safehouse"},
			{"id": "sh_hosp", "x": 7000.0, "name": "Triage Safehouse"},
			{"id": "sh_suburb", "x": 10600.0, "name": "Oakridge Bunker"},
		],
		"zones": get_zones(),
		"solids": [
			Rect2(-80, GROUND_Y, WORLD_WIDTH + 200.0, 220),
			Rect2(-80, -200, 80, 900),
			Rect2(WORLD_WIDTH, -200, 80, 900),
			# Zone 0: City cover
			Rect2(560, 520, 130, 60),
			Rect2(1480, 510, 140, 70),
			Rect2(2460, 520, 120, 60),
			# Zone 1: Hospital barricades
			Rect2(4220, 510, 140, 70),
			Rect2(5280, 515, 160, 65),
			Rect2(6340, 510, 130, 70),
			# Zone 2: Suburb fences & Raider Holding Pen back wall/roof
			Rect2(7820, 520, 120, 60),
			Rect2(8846, 410, 18, 170), # Raider pen back wall
			Rect2(8846, 404, 232, 16), # Raider pen roof
			Rect2(9680, 515, 140, 65),
			# Zone 3: QZ military concrete Jersey barriers
			Rect2(11420, 510, 150, 70),
			Rect2(12480, 505, 160, 75),
			Rect2(13460, 510, 140, 70),
		],
		"one_ways": [
			# Zone 0: Ashen Boulevard
			Rect2(360, 445, 220, 16),
			Rect2(740, 380, 260, 16),
			Rect2(1060, 290, 240, 16),
			Rect2(1380, 420, 220, 16),
			Rect2(1740, 350, 280, 16),
			Rect2(2120, 440, 220, 16),
			Rect2(2380, 310, 280, 16),
			Rect2(2800, 410, 260, 16),
			# Zone 1: St. Jude Triage
			Rect2(3920, 430, 240, 16),
			Rect2(4280, 340, 300, 16),
			Rect2(4680, 420, 240, 16),
			Rect2(5000, 300, 300, 16),
			Rect2(5420, 390, 260, 16),
			Rect2(5800, 290, 280, 16),
			Rect2(6160, 420, 240, 16),
			Rect2(6520, 330, 300, 16),
			# Zone 2: Oakridge Suburbs
			Rect2(7520, 440, 240, 16),
			Rect2(7960, 350, 280, 16),
			Rect2(8380, 430, 240, 16),
			Rect2(9360, 410, 260, 16),
			Rect2(9820, 330, 280, 16),
			Rect2(10180, 430, 240, 16),
			# Zone 3: Quarantine Perimeter
			Rect2(11140, 430, 260, 16),
			Rect2(11580, 340, 280, 16),
			Rect2(12040, 420, 260, 16),
			Rect2(12620, 330, 300, 16),
			Rect2(13120, 410, 260, 16),
			Rect2(13640, 350, 260, 16),
		],
		"ladders": [
			# Zone 0
			Rect2(440, 445, 36, 135),
			Rect2(960, 290, 36, 290),
			Rect2(1940, 350, 36, 230),
			Rect2(2600, 310, 36, 270),
			# Zone 1
			Rect2(3980, 430, 36, 150),
			Rect2(4510, 340, 36, 240),
			Rect2(5230, 300, 36, 280),
			Rect2(6020, 290, 36, 290),
			Rect2(6760, 330, 36, 250),
			# Zone 2
			Rect2(7600, 440, 36, 140),
			Rect2(8180, 350, 36, 230),
			Rect2(9960, 330, 36, 250),
			# Zone 3
			Rect2(11720, 340, 36, 240),
			Rect2(12780, 330, 36, 250),
			Rect2(13780, 350, 36, 230),
		],
		"crates": [
			# Zone 0
			{"id": "c0_1", "pos": Vector2(470, 415), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c0_2", "pos": Vector2(880, 350), "kind": "weapon_shotgun", "label": "Trench 12G"},
			{"id": "c0_3", "pos": Vector2(1180, 260), "kind": "medkit", "label": "Medkit"},
			{"id": "c0_4", "pos": Vector2(1660, 550), "kind": "scrap", "label": "Scrap Cache"},
			{"id": "c0_5", "pos": Vector2(1890, 320), "kind": "weapon_smg", "label": "Viper SMG"},
			{"id": "c0_6", "pos": Vector2(2520, 280), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c0_7", "pos": Vector2(2920, 380), "kind": "scrap", "label": "Scrap Cache"},
			# Zone 1
			{"id": "c1_1", "pos": Vector2(4040, 400), "kind": "medkit", "label": "Triage Medkit"},
			{"id": "c1_2", "pos": Vector2(4420, 310), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c1_3", "pos": Vector2(5140, 270), "kind": "scrap", "label": "Hospital Parts"},
			{"id": "c1_4", "pos": Vector2(5540, 360), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c1_5", "pos": Vector2(5940, 260), "kind": "medkit", "label": "Field Medkit"},
			{"id": "c1_6", "pos": Vector2(6660, 300), "kind": "scrap", "label": "Bunker Scrap"},
			# Zone 2
			{"id": "c2_1", "pos": Vector2(7660, 410), "kind": "ammo", "label": "Suburb Ammo"},
			{"id": "c2_2", "pos": Vector2(8100, 320), "kind": "medkit", "label": "Home Medkit"},
			{"id": "c2_3", "pos": Vector2(9500, 380), "kind": "scrap", "label": "Garage Scrap"},
			{"id": "c2_4", "pos": Vector2(10300, 400), "kind": "ammo", "label": "Ammo Crate"},
			# Zone 3
			{"id": "c3_1", "pos": Vector2(11720, 310), "kind": "ammo", "label": "QZ Military Ammo"},
			{"id": "c3_2", "pos": Vector2(12760, 300), "kind": "medkit", "label": "Evac Medkit"},
			{"id": "c3_3", "pos": Vector2(13760, 320), "kind": "scrap", "label": "QZ Scrap"},
		],
		"undead": [
			# Zone 0
			{"kind": "shambler", "pos": Vector2(680, 540)},
			{"kind": "shambler", "pos": Vector2(1020, 540)},
			{"kind": "runner", "pos": Vector2(1320, 540)},
			{"kind": "shambler", "pos": Vector2(1820, 310)},
			{"kind": "brute", "pos": Vector2(2150, 530)},
			{"kind": "runner", "pos": Vector2(2620, 540)},
			{"kind": "shambler", "pos": Vector2(2980, 540)},
			{"kind": "brute", "pos": Vector2(3180, 530)},
			# Zone 1
			{"kind": "runner", "pos": Vector2(4320, 540)},
			{"kind": "shambler", "pos": Vector2(4580, 540)},
			{"kind": "brute", "pos": Vector2(5060, 530)},
			{"kind": "runner", "pos": Vector2(5480, 540)},
			{"kind": "shambler", "pos": Vector2(5880, 250)},
			{"kind": "runner", "pos": Vector2(6120, 540)},
			{"kind": "brute", "pos": Vector2(6560, 530)},
			# Zone 2
			{"kind": "shambler", "pos": Vector2(7720, 540)},
			{"kind": "runner", "pos": Vector2(8220, 540)},
			{"kind": "shambler", "pos": Vector2(8600, 540)},
			{"kind": "runner", "pos": Vector2(9520, 540)},
			{"kind": "brute", "pos": Vector2(10120, 530)},
			# Zone 3
			{"kind": "runner", "pos": Vector2(11340, 540)},
			{"kind": "brute", "pos": Vector2(11920, 530)},
			{"kind": "runner", "pos": Vector2(12420, 540)},
			{"kind": "brute", "pos": Vector2(13120, 530)},
			{"kind": "runner", "pos": Vector2(13580, 540)},
		],
		"living_npcs": [
			{"id": "city_seducer_1", "seed": 1041, "role": "seducer", "pos": Vector2(1160, 540)},
			{"id": "city_raider_1", "seed": 2087, "role": "raider_seducer", "pos": Vector2(2320, 540)},
			{"id": "hosp_seducer_1", "seed": 3119, "role": "seducer", "pos": Vector2(4840, 540)},
			{"id": "hosp_raider_1", "seed": 4273, "role": "raider_seducer", "pos": Vector2(6280, 540)},
			{"id": "suburb_seducer_1", "seed": 5317, "role": "seducer", "pos": Vector2(8420, 540)},
			{"id": "suburb_raider_1", "seed": 6421, "role": "raider_seducer", "pos": Vector2(9860, 540)},
			{"id": "qz_seducer_1", "seed": 7529, "role": "seducer", "pos": Vector2(12240, 540)},
		],
	}
