extends Node

const SAVE_PATH := "user://blightfall_save_v1.json"
const SAVE_SCHEMA_VERSION := 3

var player_profile: BodyProfile = BodyProfile.make_default_player()

# Survival stats: Health & Stamina ONLY. Strictly NO hunger or thirst.
var max_hp: float = 100.0
var hp: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0

# Non-sexual knockdown consequence states
var injured_hours: float = 0.0
var last_knockdown_source: String = "undead" # Slower movement & 70% max stamina when > 0
var captured_in_pen: bool = false
var raider_stash_items: Dictionary = {} # {"scrap": int, "9mm": int, "shells": int, "smg": int}
var knockdowns_total: int = 0

# Inventory & weapons
var scrap: int = 20
var medkits: int = 2
var unlocked_weapons: Array[String] = ["pistol"]
var active_weapon: String = "pistol"
var reserve_ammo: Dictionary = {"9mm": 48, "shells": 12, "smg": 56}
var mag_ammo: Dictionary = {"pistol": 12, "shotgun": 6, "smg": 28}
var weapon_upgrades: Dictionary = {"pistol": 0, "shotgun": 0, "smg": 0}

# Continuous map position & checkpoints
var level_index: int = 0
var player_pos: Vector2 = Vector2(140.0, 510.0)
var last_checkpoint_pos: Vector2 = Vector2(140.0, 510.0)
var current_zone_idx: int = 0

# World progression & Day/Night
var day: int = 1
var time_of_day: float = 10.5 # 0.0..24.0 hours
var undead_kills: int = 0
var scenes_completed: int = 0
var partners_impregnated: int = 0
var survivors_rescued: int = 0
var opened_crates: Dictionary = {} # crate_id -> true
var rescued_npc_ids: Dictionary = {} # npc_id -> true
var consensual_partner_ids: Dictionary = {} # npc_id -> true (eligible for CNC pact negotiation)
var cnc_pacts: Dictionary = {} # npc_id -> CncPact dict
var aftercare_buff_hours: float = 0.0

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
	injured_hours = 0.0
	captured_in_pen = false
	raider_stash_items = {}
	knockdowns_total = 0
	scrap = 20
	medkits = 2
	unlocked_weapons = ["pistol"]
	active_weapon = "pistol"
	reserve_ammo = {"9mm": 48, "shells": 12, "smg": 56}
	mag_ammo = {"pistol": 12, "shotgun": 6, "smg": 28}
	weapon_upgrades = {"pistol": 0, "shotgun": 0, "smg": 0}
	level_index = 0
	player_pos = Vector2(140.0, 510.0)
	last_checkpoint_pos = Vector2(140.0, 510.0)
	current_zone_idx = 0
	day = 1
	time_of_day = 10.5
	undead_kills = 0
	scenes_completed = 0
	partners_impregnated = 0
	survivors_rescued = 0
	opened_crates = {}
	rescued_npc_ids = {}
	consensual_partner_ids = {}
	cnc_pacts = {}
	aftercare_buff_hours = 0.0
	met_npcs = {}
	journal_log = ["Day 1: Entered Ashen Boulevard on the road to the Quarantine Evac Point."]
	state_changed.emit()

func get_effective_max_stamina() -> float:
	return max_stamina * (0.70 if injured_hours > 0.0 else 1.0)

func get_move_speed_mult() -> float:
	return 0.76 if injured_hours > 0.0 else 1.0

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
	if injured_hours > 0.0:
		injured_hours = maxf(0.0, injured_hours - hours)
	if aftercare_buff_hours > 0.0:
		aftercare_buff_hours = maxf(0.0, aftercare_buff_hours - hours)
	var p_days_delta := hours / 24.0
	for pid in cnc_pacts.keys():
		var pact := CncPact.from_dict(cnc_pacts[pid])
		if pact.active:
			pact.tick_days(p_days_delta)
			cnc_pacts[pid] = pact.to_dict()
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

func mark_survivor_rescued(npc_id: String, npc_name: String) -> void:
	if npc_id == "" or rescued_npc_ids.has(npc_id):
		return
	rescued_npc_ids[npc_id] = true
	survivors_rescued = rescued_npc_ids.size()
	journal_log.append("Day %d: %s joined your evac roster." % [day, npc_name])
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

# Non-sexual knockdown consequences ONLY. Under no circumstances may this trigger sex or pregnancy.
func apply_knockdown_consequence(force_kind: String = "", rng: RandomNumberGenerator = null) -> Dictionary:
	knockdowns_total += 1
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var kind := force_kind
	if kind == "":
		kind = "captured_raiders" if r.randf() < 0.45 else "injured_loot"

	if kind == "captured_raiders":
		var stashed_scrap := int(floor(float(scrap) * 0.40))
		var stashed_9mm := int(floor(float(reserve_ammo.get("9mm", 0)) * 0.35))
		var stashed_sh := int(floor(float(reserve_ammo.get("shells", 0)) * 0.35))
		var stashed_smg := int(floor(float(reserve_ammo.get("smg", 0)) * 0.35))
		scrap -= stashed_scrap
		reserve_ammo["9mm"] = int(reserve_ammo.get("9mm", 0)) - stashed_9mm
		reserve_ammo["shells"] = int(reserve_ammo.get("shells", 0)) - stashed_sh
		reserve_ammo["smg"] = int(reserve_ammo.get("smg", 0)) - stashed_smg
		raider_stash_items = {
			"scrap": int(raider_stash_items.get("scrap", 0)) + stashed_scrap,
			"9mm": int(raider_stash_items.get("9mm", 0)) + stashed_9mm,
			"shells": int(raider_stash_items.get("shells", 0)) + stashed_sh,
			"smg": int(raider_stash_items.get("smg", 0)) + stashed_smg,
		}
		captured_in_pen = true
		hp = max_hp * 0.65
		stamina = get_effective_max_stamina()
		player_pos = LevelData.RAIDER_PEN_SPAWN
		advance_time(2.0)
		journal_log.append("Day %d: Captured by raiders! Escaped the holding pen to reclaim gear." % day)
		state_changed.emit()
		return {
			"kind": "captured_raiders",
			"sexual": false,
			"message": "Captured by raiders! You wake up in the Oakridge holding pen. Pick the lock [USE] to escape and reclaim your gear stash outside.",
		}
	else:
		var lost_scrap := int(floor(float(scrap) * 0.35))
		var lost_9mm := int(floor(float(reserve_ammo.get("9mm", 0)) * 0.25))
		scrap -= lost_scrap
		reserve_ammo["9mm"] = int(reserve_ammo.get("9mm", 0)) - lost_9mm
		advance_time(1.5)
		injured_hours = 4.0
		hp = max_hp * 0.55
		stamina = minf(stamina, get_effective_max_stamina())
		journal_log.append("Day %d: Knocked down and injured (-%d scrap, -%d 9mm)." % [day, lost_scrap, lost_9mm])
		state_changed.emit()
		return {
			"kind": "injured_loot",
			"sexual": false,
			"message": "Injured! Lost %d scrap and %d 9mm. Slower movement & reduced max stamina for 4h." % [lost_scrap, lost_9mm],
		}

func retrieve_raider_stash() -> bool:
	if raider_stash_items.is_empty():
		return false
	scrap += int(raider_stash_items.get("scrap", 0))
	reserve_ammo["9mm"] = int(reserve_ammo.get("9mm", 0)) + int(raider_stash_items.get("9mm", 0))
	reserve_ammo["shells"] = int(reserve_ammo.get("shells", 0)) + int(raider_stash_items.get("shells", 0))
	reserve_ammo["smg"] = int(reserve_ammo.get("smg", 0)) + int(raider_stash_items.get("smg", 0))
	raider_stash_items.clear()
	state_changed.emit()
	return true

# Evaluates consensual climax pregnancy for a SINGLE act (giver_role = "player" or "npc").
# ONLY the receiving partner of this act can conceive, and ONLY if finish_inside & allow_pregnancy are true.
func resolve_act_conception(
	partner: BodyProfile,
	giver_role: String = "player",
	finish_inside: bool = true,
	allow_pregnancy: bool = true,
	fertility_chance: float = 0.55,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var result := {"player_pregnant": false, "partner_pregnant": false, "giver_role": giver_role, "finish_inside": finish_inside}
	if partner == null or not partner.is_living or partner.age < 21:
		return result
	consensual_partner_ids[partner.id] = true
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()

	if finish_inside and allow_pregnancy:
		if giver_role == "npc":
			# Partner penetrates Player -> ONLY Player can conceive from this act
			if partner.has_penis() and player_profile.has_vagina() and not player_profile.pregnant:
				if r.randf() < fertility_chance:
					player_profile.pregnant = true
					player_profile.preg_days = 0.25
					player_profile.preg_partner = partner.display_name
					player_profile.preg_count += 1
					result["player_pregnant"] = true
					journal_log.append("Day %d: Knocked up by %s!" % [day, partner.display_name])
					pregnancy_updated.emit(player_profile.display_name, partner.display_name)
		else:
			# Player penetrates Partner -> ONLY Partner can conceive from this act
			if player_profile.has_penis() and partner.has_vagina() and not partner.pregnant:
				if r.randf() < fertility_chance:
					partner.pregnant = true
					partner.preg_days = 0.25
					partner.preg_partner = player_profile.display_name
					partner.preg_count += 1
					partners_impregnated += 1
					result["partner_pregnant"] = true
					journal_log.append("Day %d: Knocked up %s!" % [day, partner.display_name])
					pregnancy_updated.emit(partner.display_name, player_profile.display_name)

	update_npc_profile(partner)
	mark_survivor_rescued(partner.id, partner.display_name)
	scenes_completed += 1
	state_changed.emit()
	return result

# Legacy wrapper forwarding to single-act conception with inferred default giver
func resolve_climax_pregnancy(partner: BodyProfile, fertility_chance: float = 0.55, rng: RandomNumberGenerator = null, giver_role: String = "") -> Dictionary:
	var role := giver_role
	if role == "":
		if player_profile.has_penis() and partner != null and partner.has_vagina():
			role = "player"
		elif partner != null and partner.has_penis() and player_profile.has_vagina():
			role = "npc"
		else:
			role = "player"
	return resolve_act_conception(partner, role, true, true, fertility_chance, rng)

# --- Negotiated CNC Pact Helpers (living 21+ consensual partners only) ---
func can_negotiate_cnc_with(partner_id: String) -> bool:
	if not consensual_partner_ids.has(partner_id):
		return false
	var prof := get_npc_profile(partner_id)
	return prof != null and prof.is_living and prof.age >= 21

func set_cnc_pact(pact: CncPact) -> bool:
	if pact == null or not can_negotiate_cnc_with(pact.partner_id):
		return false
	if not (pact.player_agreed and pact.partner_agreed):
		return false
	pact.active = true
	cnc_pacts[pact.partner_id] = pact.to_dict()
	journal_log.append("Day %d: Negotiated CNC pact with %s (Safeword: %s)." % [day, pact.partner_name, pact.safeword])
	state_changed.emit()
	return true

func get_cnc_pact(partner_id: String) -> CncPact:
	if cnc_pacts.has(partner_id):
		var p := CncPact.from_dict(cnc_pacts[partner_id])
		if p.is_valid_and_active():
			return p
	return null

func get_active_cnc_pacts() -> Array[CncPact]:
	var out: Array[CncPact] = []
	for pid in cnc_pacts.keys():
		var p := CncPact.from_dict(cnc_pacts[pid])
		if p.is_valid_and_active():
			out.append(p)
	return out

func revoke_cnc_pact(partner_id: String) -> bool:
	if not cnc_pacts.has(partner_id):
		return false
	var p := CncPact.from_dict(cnc_pacts[partner_id])
	p.revoke()
	cnc_pacts[partner_id] = p.to_dict()
	journal_log.append("Day %d: Revoked CNC pact with %s." % [day, p.partner_name])
	state_changed.emit()
	return true

func apply_aftercare_buff(partner_name: String) -> void:
	hp = minf(max_hp, hp + 20.0)
	stamina = minf(get_effective_max_stamina(), stamina + 30.0)
	aftercare_buff_hours = 3.0
	journal_log.append("Day %d: Aftercare check-in with %s (+20 HP, +30 Stamina, 3h recovery buff)." % [day, partner_name])
	state_changed.emit()

# Three distinct M / F / Futa endgames with pregnancy-driven variants
func compute_endgame_data() -> Dictionary:
	var anat := player_profile.sex_anatomy # "male", "female", "futa"
	var p_preg := player_profile.pregnant
	var p_days := int(ceil(player_profile.preg_days))
	var knocked := partners_impregnated
	var rescued := survivors_rescued

	if anat == "male":
		if knocked >= 2:
			return {
				"anatomy": "male",
				"variant": "colony_father",
				"title": "MALE ENDING: FATHER OF THE NEW COLONY",
				"body": "The evac chopper lifts off over the burning Quarantine Perimeter with %d expectant mothers and %d rescued survivors following your lead. Beyond the wall, the outpost rallies around the new generation you helped start—healthy, loud, and fiercely alive." % [knocked, rescued],
			}
		elif knocked == 1:
			return {
				"anatomy": "male",
				"variant": "bonded_pair",
				"title": "MALE ENDING: OUT OF THE ASHES TOGETHER",
				"body": "As the extraction rotors drown out the distant horde, you pull your pregnant partner onto the deck alongside %d survivors. One future is already growing on the way to the safe zone." % rescued,
			}
		else:
			return {
				"anatomy": "male",
				"variant": "lone_gunman",
				"title": "MALE ENDING: LAST GUN OUT OF BLIGHTFALL",
				"body": "Empty brass trails behind you across four sectors as the chopper clears the perimeter wall. With %d undead put to rest and %d survivors guided out, you live to fight another dawn." % [undead_kills, rescued],
			}
	elif anat == "female":
		if p_preg and p_days >= 5:
			return {
				"anatomy": "female",
				"variant": "heavily_pregnant_evac",
				"title": "FEMALE ENDING: HEAVY WITH TOMORROW",
				"body": "Cradling your visibly swollen belly (%d days along with %s's child), you climb aboard the evac chopper while %d grateful survivors cover the ramp. Even after the virus, new life refuses to wait." % [p_days, player_profile.preg_partner, rescued],
			}
		elif p_preg:
			return {
				"anatomy": "female",
				"variant": "expectant_survivor",
				"title": "FEMALE ENDING: A NEW SPARK BEYOND THE WALL",
				"body": "You made it past the Quarantine Perimeter carrying %s's child (%d days pregnant) with %d survivors at your side. The city behind you is ash, but what's growing inside you is pure hope." % [player_profile.preg_partner, p_days, rescued],
			}
		else:
			return {
				"anatomy": "female",
				"variant": "iron_valkyrie",
				"title": "FEMALE ENDING: UNBROKEN SURVIVOR",
				"body": "From Ashen Boulevard through St. Jude and Oakridge to the evac pad, nothing could stop you. %d undead turned to ash, %d survivors rescued, and the open road ahead." % [undead_kills, rescued],
			}
	else: # futa
		if p_preg and knocked >= 1:
			return {
				"anatomy": "futa",
				"variant": "dual_dynasty",
				"title": "FUTA ENDING: BOTH SIDES OF THE FUTURE",
				"body": "Heavy with %s's child (%d days along) while %d pregnant partners and %d rescued survivors crowd around you on the evac deck, you didn't just survive Blightfall—you started an entire dynasty on both sides." % [player_profile.preg_partner, p_days, knocked, rescued],
			}
		elif knocked >= 1:
			return {
				"anatomy": "futa",
				"variant": "futa_matriarch",
				"title": "FUTA ENDING: LEADER OF THE NEW DAWN",
				"body": "With %d expectant partners and %d survivors rallying behind your gun, the evac chopper carries your growing found family over the Quarantine Wall into a fresh start." % [knocked, rescued],
			}
		elif p_preg:
			return {
				"anatomy": "futa",
				"variant": "futa_expectant",
				"title": "FUTA ENDING: CARRYING THE FLAME",
				"body": "Pregnant with %s's child (%d days along) after fighting across four sectors, you step onto the evac pad with %d survivors cheering as the rotors spin up." % [player_profile.preg_partner, p_days, rescued],
			}
		else:
			return {
				"anatomy": "futa",
				"variant": "futa_ace",
				"title": "FUTA ENDING: QUEEN OF THE QUARANTINE",
				"body": "Four sectors cleared, %d undead reduced to ash, %d survivors brought to safety. The evac chopper lifts you above the ruins on your own terms." % [undead_kills, rescued],
			}

func use_medkit() -> bool:
	if medkits <= 0 or hp >= max_hp:
		return false
	medkits -= 1
	hp = minf(max_hp, hp + 45.0)
	if injured_hours > 0.0:
		injured_hours = maxf(0.0, injured_hours - 2.0)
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
		"injured_hours": injured_hours,
		"captured_in_pen": captured_in_pen,
		"raider_stash_items": raider_stash_items.duplicate(true),
		"knockdowns_total": knockdowns_total,
		"scrap": scrap,
		"medkits": medkits,
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"active_weapon": active_weapon,
		"reserve_ammo": reserve_ammo.duplicate(true),
		"mag_ammo": mag_ammo.duplicate(true),
		"weapon_upgrades": weapon_upgrades.duplicate(true),
		"level_index": level_index,
		"player_pos": [player_pos.x, player_pos.y],
		"last_checkpoint_pos": [last_checkpoint_pos.x, last_checkpoint_pos.y],
		"current_zone_idx": current_zone_idx,
		"day": day,
		"time_of_day": time_of_day,
		"undead_kills": undead_kills,
		"scenes_completed": scenes_completed,
		"partners_impregnated": partners_impregnated,
		"survivors_rescued": survivors_rescued,
		"opened_crates": opened_crates.duplicate(true),
		"rescued_npc_ids": rescued_npc_ids.duplicate(true),
		"consensual_partner_ids": consensual_partner_ids.duplicate(true),
		"cnc_pacts": cnc_pacts.duplicate(true),
		"aftercare_buff_hours": aftercare_buff_hours,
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
	injured_hours = float(d.get("injured_hours", 0.0))
	captured_in_pen = bool(d.get("captured_in_pen", false))
	raider_stash_items = d.get("raider_stash_items", {}).duplicate(true)
	knockdowns_total = int(d.get("knockdowns_total", 0))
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
	level_index = 0
	var pp = d.get("player_pos", [140.0, 510.0])
	if typeof(pp) == TYPE_ARRAY and pp.size() >= 2:
		player_pos = Vector2(float(pp[0]), float(pp[1]))
	else:
		player_pos = Vector2(140.0, 510.0)
	var cp = d.get("last_checkpoint_pos", [140.0, 510.0])
	if typeof(cp) == TYPE_ARRAY and cp.size() >= 2:
		last_checkpoint_pos = Vector2(float(cp[0]), float(cp[1]))
	else:
		last_checkpoint_pos = Vector2(140.0, 510.0)
	current_zone_idx = int(d.get("current_zone_idx", 0))
	day = maxi(1, int(d.get("day", 1)))
	time_of_day = fposmod(float(d.get("time_of_day", 10.5)), 24.0)
	undead_kills = int(d.get("undead_kills", 0))
	scenes_completed = int(d.get("scenes_completed", 0))
	partners_impregnated = int(d.get("partners_impregnated", 0))
	survivors_rescued = int(d.get("survivors_rescued", 0))
	opened_crates = d.get("opened_crates", {}).duplicate(true)
	rescued_npc_ids = d.get("rescued_npc_ids", {}).duplicate(true)
	consensual_partner_ids = d.get("consensual_partner_ids", {}).duplicate(true)
	cnc_pacts = d.get("cnc_pacts", {}).duplicate(true)
	aftercare_buff_hours = float(d.get("aftercare_buff_hours", 0.0))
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
