extends RefCounted
class_name CncPact

const ALL_POSITIONS := ["pinned", "missionary", "cowgirl", "doggy", "standing"]

var partner_id: String = ""
var partner_name: String = ""
var active: bool = false
var player_agreed: bool = false
var partner_agreed: bool = false
var allowed_positions: Array[String] = ["pinned", "missionary", "doggy"]
var roughness: int = 2 # 1 Playful, 2 Firm, 3 Rough
var allow_inside: bool = true
var allow_pregnancy: bool = false
var safeword: String = "RED"
var remaining_days: float = 5.0

func is_valid_and_active() -> bool:
	return active and player_agreed and partner_agreed and partner_id != "" and remaining_days > 0.0

func is_position_allowed(pos_id: String) -> bool:
	return pos_id in allowed_positions

func clamp_position(pos_id: String) -> String:
	if is_position_allowed(pos_id):
		return pos_id
	if not allowed_positions.is_empty():
		return allowed_positions[0]
	return "missionary"

func revoke() -> void:
	active = false
	remaining_days = 0.0

func tick_days(days_delta: float) -> void:
	if not active:
		return
	remaining_days = maxf(0.0, remaining_days - days_delta)
	if remaining_days <= 0.0:
		active = false

func summary_line() -> String:
	var rough_lbl := "Playful" if roughness == 1 else ("Firm" if roughness == 2 else "Rough")
	var in_lbl := "Inside OK" if allow_inside else "Pull-Out Only"
	var preg_lbl := "Preg OK" if allow_pregnancy else "No Preg"
	return "CNC Pact w/ %s (%s · %s · %s · Safeword: %s · %.1fd left)" % [
		partner_name, rough_lbl, in_lbl, preg_lbl, safeword, remaining_days
	]

func to_dict() -> Dictionary:
	return {
		"partner_id": partner_id,
		"partner_name": partner_name,
		"active": active,
		"player_agreed": player_agreed,
		"partner_agreed": partner_agreed,
		"allowed_positions": allowed_positions.duplicate(),
		"roughness": roughness,
		"allow_inside": allow_inside,
		"allow_pregnancy": allow_pregnancy,
		"safeword": safeword,
		"remaining_days": remaining_days,
	}

static func from_dict(d: Dictionary) -> CncPact:
	var p := CncPact.new()
	p.partner_id = str(d.get("partner_id", ""))
	p.partner_name = str(d.get("partner_name", ""))
	p.active = bool(d.get("active", false))
	p.player_agreed = bool(d.get("player_agreed", false))
	p.partner_agreed = bool(d.get("partner_agreed", false))
	p.allowed_positions.clear()
	for pos in d.get("allowed_positions", ["pinned", "missionary", "doggy"]):
		p.allowed_positions.append(str(pos))
	if p.allowed_positions.is_empty():
		p.allowed_positions.append("pinned")
	p.roughness = clampi(int(d.get("roughness", 2)), 1, 3)
	p.allow_inside = bool(d.get("allow_inside", true))
	p.allow_pregnancy = bool(d.get("allow_pregnancy", false))
	p.safeword = str(d.get("safeword", "RED"))
	if p.safeword.strip_edges() == "":
		p.safeword = "RED"
	p.remaining_days = float(d.get("remaining_days", 0.0))
	return p
