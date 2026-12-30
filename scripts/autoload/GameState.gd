extends Node

const SAVE_PATH := "user://blightfall_save_v1.json"
const SAVE_SCHEMA_VERSION := 1

var player_profile: BodyProfile = BodyProfile.make_default_player()

# Survival stats: Health & Stamina ONLY. Strictly NO hunger or thirst.
var max_hp: float = 100.0
var hp: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0

# Inventory & weapons
var scrap: int = 20
var medkits: int = 2
var unlocked_weapons: Array[String] = ["pistol"]
var active_weapon: String = "pistol"
var reserve_ammo: Dictionary = {"9mm": 48, "shells": 12, "smg": 56}
var mag_ammo: Dictionary = {"pistol": 12, "shotgun": 6, "smg": 28}
var weapon_upgrades: Dictionary = {"pistol": 0, "shotgun": 0, "smg": 0}

# World progression & Day/Night
var level_index: int = 0
var day: int = 1
var time_of_day: float = 10.5 # 0.0..24.0 hours
var undead_kills: int = 0
var scenes_completed: int = 0
var opened_crates: Dictionary = {} # crate_id -> true

# Met living NPCs (npc_id -> BodyProfile dict) and pregnancy journal
var met_npcs: Dictionary = {}
var journal_log: Array[String] = []

signal state_changed
signal pregnancy_updated(subject_name: String, partner_name: String)

func reset_new_run(custom_profile: BodyProfile = null) -> void:
	if custom_profile != null:
		player_profile = BodyProfile.from_dict(custom_profile.to_dict())
	else:
		player_profile = BodyProfile.make_default_player()
	max_hp = 100.0
	hp = max_hp
	max_stamina = 100.0
	stamina = max_stamina
	scrap = 20
	medkits = 2
	unlocked_weapons = ["pistol"]
	active_weapon = "pistol"
	reserve_ammo = {"9mm": 48, "shells": 12, "smg": 56}
	mag_ammo = {"pistol": 12, "shotgun": 6, "smg": 28}
	weapon_upgrades = {"pistol": 0, "shotgun": 0, "smg": 0}
	level_index = 0
	day = 1
	time_of_day = 10.5
	undead_kills = 0
	scenes_completed = 0
	opened_crates = {}
	met_npcs = {}
	journal_log = ["Day 1: Entered Ashen Boulevard after the outbreak."]
	state_changed.emit()

func has_weapon(wid: String) -> bool:
	return wid in unlocked_weapons

func unlock_weapon(wid: String) -> void:
	if wid not in unlocked_weapons and WeaponData.BASE.has(wid):
		unlocked_weapons.append(wid)
		var st := WeaponData.get_stats(wid, int(weapon_upgrades.get(wid, 0)))
		mag_ammo[wid] = int(st["mag_size"])
		state_changed.emit()

func cycle_weapon() -> String:
	if unlocked_weapons.size() <= 1:
		return active_weapon
	var idx := unlocked_weapons.find(active_weapon)
	active_weapon = unlocked_weapons[(idx + 1) % unlocked_weapons.size()]
	state_changed.emit()
	return active_weapon

func advance_time(hours: float) -> void:
	if hours <= 0.0:
		return
	var prev_day := day
	time_of_day += hours
	while time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
	var days_delta := hours / 24.0
	if player_profile.pregnant:
		player_profile.preg_days += days_delta
	for npc_id in met_npcs.keys():
		var d: Dictionary = met_npcs[npc_id]
		if bool(d.get("pregnant", false)):
			d["preg_days"] = float(d.get("preg_days", 0.0)) + days_delta
			met_npcs[npc_id] = d
	if day != prev_day:
		journal_log.append("Day %d dawned." % day)
	state_changed.emit()

func is_night() -> bool:
	return time_of_day >= 20.0 or time_of_day < 5.5

func format_clock() -> String:
	var h := int(floor(time_of_day)) % 24
	var m := int(floor((time_of_day - floor(time_of_day)) * 60.0))
	return "Day %d · %02d:%02d%s" % [day, h, m, " (NIGHT)" if is_night() else ""]

func register_living_npc(profile: BodyProfile) -> void:
	if not profile.is_living or profile.age < 21:
		return
	if not met_npcs.has(profile.id):
		met_npcs[profile.id] = profile.to_dict()
		state_changed.emit()

func get_npc_profile(npc_id: String) -> BodyProfile:
	if met_npcs.has(npc_id):
		return BodyProfile.from_dict(met_npcs[npc_id])
	return null

func update_npc_profile(profile: BodyProfile) -> void:
	if not profile.is_living or profile.age < 21:
		return
	met_npcs[profile.id] = profile.to_dict()
	state_changed.emit()

# Evaluates consensual climax pregnancy (either way based on anatomy)
func resolve_climax_pregnancy(partner: BodyProfile, fertility_chance: float = 0.45, rng: RandomNumberGenerator = null) -> Dictionary:
	var result := {"player_pregnant": false, "partner_pregnant": false}
	if partner == null or not partner.is_living or partner.age < 21:
		return result
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	# Partner -> Player
	if partner.has_penis() and player_profile.has_vagina() and not player_profile.pregnant:
		if r.randf() < fertility_chance:
			player_profile.pregnant = true
			player_profile.preg_days = 0.25
			player_profile.preg_partner = partner.display_name
			player_profile.preg_count += 1
			result["player_pregnant"] = true
			journal_log.append("Day %d: Became pregnant with %s's child." % [day, partner.display_name])
			pregnancy_updated.emit(player_profile.display_name, partner.display_name)
	# Player -> Partner
	if player_profile.has_penis() and partner.has_vagina() and not partner.pregnant:
		if r.randf() < fertility_chance:
			partner.pregnant = true
			partner.preg_days = 0.25
			partner.preg_partner = player_profile.display_name
			partner.preg_count += 1
			result["partner_pregnant"] = true
			journal_log.append("Day %d: %s became pregnant." % [day, partner.display_name])
			pregnancy_updated.emit(partner.display_name, player_profile.display_name)
	update_npc_profile(partner)
	scenes_completed += 1
	state_changed.emit()
	return result

func use_medkit() -> bool:
	if medkits <= 0 or hp >= max_hp:
		return false
	medkits -= 1
	hp = minf(max_hp, hp + 45.0)
	state_changed.emit()
	return true

func upgrade_weapon(wid: String) -> bool:
	if not has_weapon(wid):
		return false
	var cur := int(weapon_upgrades.get(wid, 0))
	if cur >= 5:
		return false
	var cost := WeaponData.upgrade_cost(cur)
	if scrap < cost:
		return false
	scrap -= cost
	weapon_upgrades[wid] = cur + 1
	var st := WeaponData.get_stats(wid, cur + 1)
	mag_ammo[wid] = int(st["mag_size"])
	state_changed.emit()
	return true

func craft_ammo() -> bool:
	if scrap < 8:
		return false
	scrap -= 8
	reserve_ammo["9mm"] = int(reserve_ammo.get("9mm", 0)) + 24
	reserve_ammo["shells"] = int(reserve_ammo.get("shells", 0)) + 8
	reserve_ammo["smg"] = int(reserve_ammo.get("smg", 0)) + 30
	state_changed.emit()
	return true

func craft_medkit() -> bool:
	if scrap < 12:
		return false
	scrap -= 12
	medkits += 1
	state_changed.emit()
	return true

func to_save_dict() -> Dictionary:
	return {
		"schema": SAVE_SCHEMA_VERSION,
		"player_profile": player_profile.to_dict(),
		"max_hp": max_hp,
		"hp": hp,
		"max_stamina": max_stamina,
		"stamina": stamina,
		"scrap": scrap,
		"medkits": medkits,
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"active_weapon": active_weapon,
		"reserve_ammo": reserve_ammo.duplicate(true),
		"mag_ammo": mag_ammo.duplicate(true),
		"weapon_upgrades": weapon_upgrades.duplicate(true),
		"level_index": level_index,
		"day": day,
		"time_of_day": time_of_day,
		"undead_kills": undead_kills,
		"scenes_completed": scenes_completed,
		"opened_crates": opened_crates.duplicate(true),
		"met_npcs": met_npcs.duplicate(true),
		"journal_log": journal_log.duplicate(),
	}

func from_save_dict(d: Dictionary) -> bool:
	if typeof(d) != TYPE_DICTIONARY:
		return false
	if d.has("player_profile"):
		player_profile = BodyProfile.from_dict(d["player_profile"])
	max_hp = float(d.get("max_hp", 100.0))
	hp = clampf(float(d.get("hp", max_hp)), 1.0, max_hp)
	max_stamina = float(d.get("max_stamina", 100.0))
	stamina = clampf(float(d.get("stamina", max_stamina)), 0.0, max_stamina)
	scrap = int(d.get("scrap", 20))
	medkits = int(d.get("medkits", 2))
	unlocked_weapons.clear()
	for w in d.get("unlocked_weapons", ["pistol"]):
		unlocked_weapons.append(str(w))
	if unlocked_weapons.is_empty():
		unlocked_weapons.append("pistol")
	active_weapon = str(d.get("active_weapon", "pistol"))
	reserve_ammo = d.get("reserve_ammo", {"9mm": 48, "shells": 12, "smg": 56}).duplicate(true)
	mag_ammo = d.get("mag_ammo", {"pistol": 12, "shotgun": 6, "smg": 28}).duplicate(true)
	weapon_upgrades = d.get("weapon_upgrades", {"pistol": 0, "shotgun": 0, "smg": 0}).duplicate(true)
	level_index = clampi(int(d.get("level_index", 0)), 0, LevelData.get_level_count() - 1)
	day = maxi(1, int(d.get("day", 1)))
	time_of_day = fposmod(float(d.get("time_of_day", 10.5)), 24.0)
	undead_kills = int(d.get("undead_kills", 0))
	scenes_completed = int(d.get("scenes_completed", 0))
	opened_crates = d.get("opened_crates", {}).duplicate(true)
	met_npcs = d.get("met_npcs", {}).duplicate(true)
	journal_log.clear()
	for line in d.get("journal_log", []):
		journal_log.append(str(line))
	state_changed.emit()
	return true

func save_game(path: String = SAVE_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_save_dict(), "\t"))
	f.close()
	return true

func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		return from_save_dict(parsed)
	return false

func has_save(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)
