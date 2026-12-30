extends RefCounted
class_name LevelData

static func get_level_count() -> int:
	return 2

static func get_level(idx: int) -> Dictionary:
	if idx == 1:
		return _level_hospital()
	return _level_city_street()

static func _level_city_street() -> Dictionary:
	return {
		"index": 0,
		"id": "ashen_boulevard",
		"name": "Sector 1: Ashen Boulevard",
		"theme": "city",
		"width": 3600.0,
		"ground_y": 580.0,
		"spawn": Vector2(140.0, 510.0),
		"safehouse_x": 3400.0,
		"sky_day_top": Color(0.24, 0.30, 0.38),
		"sky_day_bot": Color(0.62, 0.48, 0.38),
		"sky_night_top": Color(0.05, 0.06, 0.11),
		"sky_night_bot": Color(0.14, 0.12, 0.18),
		# Solid ground segments & crates: Rect2(x, y, w, h)
		"solids": [
			Rect2(-80, 580, 3800, 220),
			Rect2(-80, -200, 80, 900),
			Rect2(3600, -200, 80, 900),
			# Abandoned car & concrete barricade cover
			Rect2(560, 520, 130, 60),
			Rect2(1480, 510, 140, 70),
			Rect2(2460, 520, 120, 60),
		],
		# One-way platforms (balconies, bus roofs, overpasses): Rect2(x, y, w, h)
		"one_ways": [
			Rect2(360, 445, 220, 16),
			Rect2(740, 380, 260, 16),
			Rect2(1060, 290, 240, 16),
			Rect2(1380, 420, 220, 16),
			Rect2(1740, 350, 280, 16),
			Rect2(2120, 440, 220, 16),
			Rect2(2380, 310, 280, 16),
			Rect2(2800, 410, 260, 16),
		],
		# Ladders: Rect2(x, top_y, w, h)
		"ladders": [
			Rect2(440, 445, 36, 135),
			Rect2(960, 290, 36, 290),
			Rect2(1940, 350, 36, 230),
			Rect2(2600, 310, 36, 270),
		],
		# Scavengeable loot crates
		"crates": [
			{"id": "c0_1", "pos": Vector2(470, 415), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c0_2", "pos": Vector2(880, 350), "kind": "weapon_shotgun", "label": "Trench 12G"},
			{"id": "c0_3", "pos": Vector2(1180, 260), "kind": "medkit", "label": "Medkit"},
			{"id": "c0_4", "pos": Vector2(1660, 550), "kind": "scrap", "label": "Scrap Cache"},
			{"id": "c0_5", "pos": Vector2(1890, 320), "kind": "weapon_smg", "label": "Viper SMG"},
			{"id": "c0_6", "pos": Vector2(2520, 280), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c0_7", "pos": Vector2(2920, 380), "kind": "scrap", "label": "Scrap Cache"},
		],
		# Initial undead placements
		"undead": [
			{"kind": "shambler", "pos": Vector2(680, 540)},
			{"kind": "shambler", "pos": Vector2(1020, 540)},
			{"kind": "runner", "pos": Vector2(1320, 540)},
			{"kind": "shambler", "pos": Vector2(1820, 310)},
			{"kind": "brute", "pos": Vector2(2150, 530)},
			{"kind": "runner", "pos": Vector2(2620, 540)},
			{"kind": "shambler", "pos": Vector2(2980, 540)},
			{"kind": "brute", "pos": Vector2(3180, 530)},
		],
		# Living 21+ seducer encounters
		"living_npcs": [
			{"id": "city_seducer_1", "seed": 1041, "role": "seducer", "pos": Vector2(1160, 540)},
			{"id": "city_raider_1", "seed": 2087, "role": "raider_seducer", "pos": Vector2(2320, 540)},
		],
	}

static func _level_hospital() -> Dictionary:
	return {
		"index": 1,
		"id": "st_jude_triage",
		"name": "Sector 2: St. Jude Triage & Suburb",
		"theme": "hospital",
		"width": 3900.0,
		"ground_y": 580.0,
		"spawn": Vector2(140.0, 510.0),
		"safehouse_x": 3680.0,
		"sky_day_top": Color(0.18, 0.28, 0.30),
		"sky_day_bot": Color(0.48, 0.54, 0.46),
		"sky_night_top": Color(0.04, 0.08, 0.10),
		"sky_night_bot": Color(0.10, 0.16, 0.18),
		"solids": [
			Rect2(-80, 580, 4100, 220),
			Rect2(-80, -200, 80, 900),
			Rect2(3900, -200, 80, 900),
			Rect2(620, 510, 140, 70),
			Rect2(1680, 515, 160, 65),
			Rect2(2740, 510, 130, 70),
		],
		"one_ways": [
			Rect2(320, 430, 240, 16),
			Rect2(680, 340, 300, 16),
			Rect2(1080, 420, 240, 16),
			Rect2(1400, 300, 300, 16),
			Rect2(1820, 390, 260, 16),
			Rect2(2200, 290, 280, 16),
			Rect2(2560, 420, 240, 16),
			Rect2(2920, 330, 300, 16),
		],
		"ladders": [
			Rect2(380, 430, 36, 150),
			Rect2(910, 340, 36, 240),
			Rect2(1630, 300, 36, 280),
			Rect2(2420, 290, 36, 290),
			Rect2(3160, 330, 36, 250),
		],
		"crates": [
			{"id": "c1_1", "pos": Vector2(440, 400), "kind": "medkit", "label": "Triage Medkit"},
			{"id": "c1_2", "pos": Vector2(820, 310), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c1_3", "pos": Vector2(1540, 270), "kind": "scrap", "label": "Hospital Parts"},
			{"id": "c1_4", "pos": Vector2(1940, 360), "kind": "ammo", "label": "Ammo Crate"},
			{"id": "c1_5", "pos": Vector2(2340, 260), "kind": "medkit", "label": "Field Medkit"},
			{"id": "c1_6", "pos": Vector2(3060, 300), "kind": "scrap", "label": "Bunker Scrap"},
		],
		"undead": [
			{"kind": "runner", "pos": Vector2(720, 540)},
			{"kind": "shambler", "pos": Vector2(980, 540)},
			{"kind": "brute", "pos": Vector2(1460, 530)},
			{"kind": "runner", "pos": Vector2(1880, 540)},
			{"kind": "shambler", "pos": Vector2(2280, 250)},
			{"kind": "runner", "pos": Vector2(2520, 540)},
			{"kind": "brute", "pos": Vector2(2960, 530)},
			{"kind": "runner", "pos": Vector2(3320, 540)},
			{"kind": "brute", "pos": Vector2(3460, 530)},
		],
		"living_npcs": [
			{"id": "hosp_seducer_1", "seed": 3119, "role": "seducer", "pos": Vector2(1240, 540)},
			{"id": "hosp_raider_1", "seed": 4273, "role": "raider_seducer", "pos": Vector2(2680, 540)},
		],
	}
