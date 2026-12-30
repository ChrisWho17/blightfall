extends RefCounted
class_name WeaponData

const ORDER := ["pistol", "shotgun", "smg"]

const BASE := {
	"pistol": {
		"name": "9mm Sidearm",
		"short": "PISTOL",
		"damage": 24.0,
		"fire_rate": 0.28,
		"mag_size": 12,
		"reload_time": 1.05,
		"spread_deg": 2.2,
		"pellets": 1,
		"bullet_speed": 980.0,
		"recoil_kick": 3.5,
		"ammo_type": "9mm",
		"color": Color(0.76, 0.78, 0.82),
		"muzzle_len": 26.0,
	},
	"shotgun": {
		"name": "Trench 12G",
		"short": "SHOTGUN",
		"damage": 16.0,
		"fire_rate": 0.78,
		"mag_size": 6,
		"reload_time": 1.55,
		"spread_deg": 11.5,
		"pellets": 5,
		"bullet_speed": 860.0,
		"recoil_kick": 9.5,
		"ammo_type": "shells",
		"color": Color(0.48, 0.34, 0.24),
		"muzzle_len": 36.0,
	},
	"smg": {
		"name": "Viper SMG",
		"short": "SMG",
		"damage": 14.0,
		"fire_rate": 0.105,
		"mag_size": 28,
		"reload_time": 1.35,
		"spread_deg": 5.5,
		"pellets": 1,
		"bullet_speed": 940.0,
		"recoil_kick": 2.4,
		"ammo_type": "smg",
		"color": Color(0.32, 0.36, 0.42),
		"muzzle_len": 30.0,
	},
}

static func get_stats(weapon_id: String, upgrade_lvl: int = 0) -> Dictionary:
	var base: Dictionary = BASE.get(weapon_id, BASE["pistol"]).duplicate(true)
	var lvl := clampi(upgrade_lvl, 0, 5)
	base["damage"] = float(base["damage"]) * (1.0 + 0.18 * lvl)
	base["mag_size"] = int(base["mag_size"]) + lvl * (2 if weapon_id != "smg" else 4)
	base["reload_time"] = maxf(0.45, float(base["reload_time"]) * (1.0 - 0.08 * lvl))
	base["upgrade_level"] = lvl
	return base

static func upgrade_cost(current_lvl: int) -> int:
	return 15 + current_lvl * 15
