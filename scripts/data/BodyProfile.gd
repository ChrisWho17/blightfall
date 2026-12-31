extends RefCounted
class_name BodyProfile

const SPECIES_HUMAN := "human"
const FURRY_SPECIES := ["wolf", "fox", "cat", "bunny", "dragon"]
const ANATOMIES := ["female", "male", "futa"]
const COCK_STYLES_HUMAN := ["human"]
const COCK_STYLES_ALL := ["human", "canine", "equine", "draconic"]
const NIPPLE_STYLES := ["normal", "puffy", "pointy"]
const HAIR_STYLES := ["bob", "long", "ponytail", "cropped", "wavy"]
const TOP_STYLES := ["jacket", "tank_top", "hoodie", "crop_top"]
const BOTTOM_STYLES := ["jeans", "cargo_pants", "shorts", "skirt"]
const UNDERWEAR_STYLES := ["bra_briefs", "lace", "tactical", "none"]
const BOOTS_STYLES := ["combat_boots", "sneakers"]

const SKIN_PALETTE := [
	Color(0.95, 0.82, 0.72),
	Color(0.89, 0.71, 0.58),
	Color(0.76, 0.56, 0.43),
	Color(0.58, 0.39, 0.28),
	Color(0.39, 0.25, 0.18),
	Color(0.92, 0.78, 0.70),
]

const FUR_PALETTE := [
	Color(0.52, 0.50, 0.54), # timber wolf gray
	Color(0.82, 0.42, 0.18), # fox russet
	Color(0.24, 0.22, 0.26), # panther charcoal
	Color(0.86, 0.78, 0.68), # cream bunny
	Color(0.28, 0.46, 0.38), # sage dragon
	Color(0.68, 0.52, 0.36), # tawny tan
]

const HAIR_PALETTE := [
	Color(0.12, 0.10, 0.12),
	Color(0.32, 0.20, 0.13),
	Color(0.66, 0.46, 0.22),
	Color(0.64, 0.20, 0.14),
	Color(0.82, 0.76, 0.62),
	Color(0.24, 0.28, 0.36),
]

const OUTFIT_PALETTE := [
	Color(0.24, 0.30, 0.26), # olive tactical
	Color(0.30, 0.22, 0.20), # rust leather
	Color(0.20, 0.24, 0.32), # slate denim
	Color(0.34, 0.28, 0.20), # khaki canvas
	Color(0.28, 0.18, 0.26), # plum jacket
	Color(0.18, 0.20, 0.22), # charcoal flak
]

const NPC_FIRST_NAMES := [
	"Mara", "Dante", "Sloane", "Kira", "Vance", "Tessa",
	"Rhea", "Cole", "Nadia", "Bram", "Lina", "Gideon",
	"Sable", "Rowan", "Elena", "Marcus", "Freya", "Jax",
]

var id: String = "player"
var display_name: String = "Survivor"
var age: int = 24
var is_living: bool = true
var sex_anatomy: String = "female" # female, male, futa
var species: String = "human"
var role: String = "player" # player, seducer, raider_seducer, survivor

# Varied physical proportions
var height_in: float = 67.0 # 58..82 inches (4'10" .. 6'10")
var build: float = 0.45 # 0.0 slim .. 1.0 curvy/heavy
var muscle: float = 0.40 # 0.0 soft .. 1.0 muscular
var bust: float = 0.50 # 0.0 flat .. 1.0 huge
var hips: float = 0.55 # 0.0 narrow .. 1.0 wide
var butt: float = 0.55 # 0.0 small .. 1.0 huge
var cock_length_in: float = 0.0 # 0 if none, else 4.5..13.0
var cock_girth_in: float = 0.0 # 0 if none, else 4.0..8.5
var ball_size: float = 0.0 # 0 if none, else 0.2..1.0
var cock_style: String = "human"
var perkiness: float = 0.62 # 0.2 soft .. 1.0 perky
var nipple_style: String = "normal" # normal, puffy, pointy
var nipple_size: float = 0.50 # 0.2 .. 1.0
var hair_style: String = "long"

# Multi-layer survivor clothing system
var top_style: String = "jacket"
var bottom_style: String = "cargo_pants"
var underwear_style: String = "bra_briefs"
var boots_style: String = "combat_boots"
var top_color: Color = Color(0.24, 0.30, 0.26)
var bottom_color: Color = Color(0.18, 0.21, 0.27)
var underwear_color: Color = Color(0.18, 0.14, 0.20)

var skin_color: Color = Color(0.89, 0.71, 0.58)
var hair_color: Color = Color(0.22, 0.15, 0.11)
var outfit_color: Color = Color(0.24, 0.30, 0.26)
var accent_color: Color = Color(0.82, 0.52, 0.22)

# Pregnancy tracking
var pregnant: bool = false
var preg_days: float = 0.0
var preg_partner: String = ""
var preg_count: int = 0


# Guaranteed consistent species & skin rendering: anthro only when Furries setting is ON and profile is anthro.
func effective_species() -> String:
	if Settings.furries_enabled and species != SPECIES_HUMAN:
		return species
	return SPECIES_HUMAN

func effective_skin_color() -> Color:
	if effective_species() != SPECIES_HUMAN:
		return skin_color
	# If profile was originally generated with a fur color while furries was on, map cleanly to a human skin tone
	for fc in FUR_PALETTE:
		if skin_color.is_equal_approx(fc):
			return SKIN_PALETTE[abs(id.hash()) % SKIN_PALETTE.size()]
	return skin_color

func has_penis() -> bool:
	return sex_anatomy == "male" or sex_anatomy == "futa"

func has_vagina() -> bool:
	return sex_anatomy == "female" or sex_anatomy == "futa"

func belly_size() -> float:
	if not pregnant:
		return 0.0
	# Visible progressive belly growth across in-game days (reaches full term around day 14 for gameplay pacing)
	return clampf(0.12 + (preg_days / 14.0) * 0.88, 0.12, 1.0)

func height_scale() -> float:
	return clampf(height_in / 67.0, 0.84, 1.24)

func format_height() -> String:
	var total_in := int(round(height_in))
	var ft := total_in / 12
	var rem := total_in % 12
	return "%d'%d\"" % [ft, rem]

func summary_line() -> String:
	var parts: Array[String] = []
	parts.append("%s (%d, %s)" % [display_name, age, species.capitalize()])
	parts.append(format_height())
	if bust >= 0.65:
		parts.append("Full bust")
	elif bust >= 0.35:
		parts.append("Med bust")
	if has_penis():
		parts.append("%.1f\"L / %.1f\"G" % [cock_length_in, cock_girth_in])
		if ball_size >= 0.7:
			parts.append("Heavy balls")
	if pregnant:
		parts.append("Pregnant (Day %d)" % int(ceil(preg_days)))
	return " · ".join(parts)

func ensure_anatomy_consistency() -> void:
	if age < 18:
		age = 18
	if role != "player" and age < 21:
		age = 21
	if not has_penis():
		cock_length_in = 0.0
		cock_girth_in = 0.0
		ball_size = 0.0
	else:
		if cock_length_in < 4.5:
			cock_length_in = 7.0
		if cock_girth_in < 4.0:
			cock_girth_in = 5.4
		if ball_size < 0.2:
			ball_size = 0.55

static func make_default_player() -> BodyProfile:
	var p := BodyProfile.new()
	p.id = "player"
	p.display_name = "Chris"
	p.age = 24
	p.is_living = true
	p.role = "player"
	p.sex_anatomy = "futa"
	p.species = "human"
	p.height_in = 69.0
	p.build = 0.48
	p.muscle = 0.45
	p.bust = 0.58
	p.hips = 0.62
	p.butt = 0.60
	p.cock_length_in = 7.8
	p.cock_girth_in = 5.8
	p.ball_size = 0.62
	p.cock_style = "human"
	p.skin_color = SKIN_PALETTE[1]
	p.hair_color = HAIR_PALETTE[1]
	p.outfit_color = OUTFIT_PALETTE[0]
	p.accent_color = Color(0.86, 0.54, 0.20)
	return p

static func generate_npc(seed_val: int, furries_on: bool = false, npc_role: String = "seducer", forced_id: String = "") -> BodyProfile:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var p := BodyProfile.new()
	p.id = forced_id if forced_id != "" else "npc_%d" % abs(seed_val)
	p.display_name = NPC_FIRST_NAMES[rng.randi() % NPC_FIRST_NAMES.size()]
	p.age = rng.randi_range(21, 39) # Strictly 21+ adult
	p.is_living = true
	p.role = npc_role

	var anat_roll := rng.randf()
	if anat_roll < 0.42:
		p.sex_anatomy = "female"
	elif anat_roll < 0.74:
		p.sex_anatomy = "futa"
	else:
		p.sex_anatomy = "male"

	if furries_on and rng.randf() < 0.65:
		p.species = FURRY_SPECIES[rng.randi() % FURRY_SPECIES.size()]
		p.skin_color = FUR_PALETTE[rng.randi() % FUR_PALETTE.size()]
	else:
		p.species = SPECIES_HUMAN
		p.skin_color = SKIN_PALETTE[rng.randi() % SKIN_PALETTE.size()]

	p.height_in = snappedf(rng.randf_range(59.0, 81.0), 0.5)
	p.build = snappedf(rng.randf_range(0.12, 0.94), 0.02)
	p.muscle = snappedf(rng.randf_range(0.15, 0.88), 0.02)
	if p.sex_anatomy == "male":
		p.bust = snappedf(rng.randf_range(0.0, 0.14), 0.02)
		p.hips = snappedf(rng.randf_range(0.18, 0.52), 0.02)
		p.butt = snappedf(rng.randf_range(0.22, 0.62), 0.02)
	else:
		p.bust = snappedf(rng.randf_range(0.18, 0.98), 0.02)
		p.hips = snappedf(rng.randf_range(0.32, 0.96), 0.02)
		p.butt = snappedf(rng.randf_range(0.30, 0.98), 0.02)

	if p.has_penis():
		p.cock_length_in = snappedf(rng.randf_range(5.0, 12.5), 0.1)
		p.cock_girth_in = snappedf(rng.randf_range(4.4, 8.2), 0.1)
		p.ball_size = snappedf(rng.randf_range(0.25, 0.98), 0.02)
		if p.species != SPECIES_HUMAN:
			p.cock_style = COCK_STYLES_ALL[rng.randi() % COCK_STYLES_ALL.size()]
		else:
			p.cock_style = "human"
	else:
		p.cock_length_in = 0.0
		p.cock_girth_in = 0.0
		p.ball_size = 0.0
		p.cock_style = "human"

	p.hair_color = HAIR_PALETTE[rng.randi() % HAIR_PALETTE.size()]
	p.outfit_color = OUTFIT_PALETTE[rng.randi() % OUTFIT_PALETTE.size()]
	p.top_color = p.outfit_color
	p.bottom_color = OUTFIT_PALETTE[(rng.randi() + 2) % OUTFIT_PALETTE.size()].darkened(0.15)
	p.underwear_color = Color(0.22, 0.14, 0.20).lerp(p.accent_color, 0.25)
	p.top_style = TOP_STYLES[rng.randi() % TOP_STYLES.size()]
	p.bottom_style = BOTTOM_STYLES[rng.randi() % BOTTOM_STYLES.size()]
	p.underwear_style = UNDERWEAR_STYLES[rng.randi() % 3]
	p.boots_style = BOOTS_STYLES[rng.randi() % BOOTS_STYLES.size()]
	p.hair_style = HAIR_STYLES[rng.randi() % HAIR_STYLES.size()]
	p.perkiness = snappedf(rng.randf_range(0.35, 0.92), 0.02)
	p.nipple_style = NIPPLE_STYLES[rng.randi() % NIPPLE_STYLES.size()]
	p.nipple_size = snappedf(rng.randf_range(0.32, 0.85), 0.02)
	p.accent_color = Color(0.86, 0.34, 0.28) if npc_role == "raider_seducer" else Color(0.36, 0.74, 0.68)
	p.ensure_anatomy_consistency()
	return p

func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"age": age,
		"is_living": is_living,
		"sex_anatomy": sex_anatomy,
		"species": species,
		"role": role,
		"height_in": height_in,
		"build": build,
		"muscle": muscle,
		"bust": bust,
		"hips": hips,
		"butt": butt,
		"cock_length_in": cock_length_in,
		"cock_girth_in": cock_girth_in,
		"ball_size": ball_size,
		"cock_style": cock_style,
		"perkiness": perkiness,
		"nipple_style": nipple_style,
		"nipple_size": nipple_size,
		"hair_style": hair_style,
		"top_style": top_style,
		"bottom_style": bottom_style,
		"underwear_style": underwear_style,
		"boots_style": boots_style,
		"top_color": top_color.to_html(false),
		"bottom_color": bottom_color.to_html(false),
		"underwear_color": underwear_color.to_html(false),
		"skin_color": skin_color.to_html(false),
		"hair_color": hair_color.to_html(false),
		"outfit_color": outfit_color.to_html(false),
		"accent_color": accent_color.to_html(false),
		"pregnant": pregnant,
		"preg_days": preg_days,
		"preg_partner": preg_partner,
		"preg_count": preg_count,
	}

static func from_dict(d: Dictionary) -> BodyProfile:
	var p := BodyProfile.new()
	p.id = str(d.get("id", "player"))
	p.display_name = str(d.get("display_name", "Survivor"))
	p.age = int(d.get("age", 24))
	p.is_living = bool(d.get("is_living", true))
	p.sex_anatomy = str(d.get("sex_anatomy", "female"))
	p.species = str(d.get("species", "human"))
	p.role = str(d.get("role", "player"))
	p.height_in = float(d.get("height_in", 67.0))
	p.build = float(d.get("build", 0.45))
	p.muscle = float(d.get("muscle", 0.40))
	p.bust = float(d.get("bust", 0.50))
	p.hips = float(d.get("hips", 0.55))
	p.butt = float(d.get("butt", 0.55))
	p.cock_length_in = float(d.get("cock_length_in", 0.0))
	p.cock_girth_in = float(d.get("cock_girth_in", 0.0))
	p.ball_size = float(d.get("ball_size", 0.0))
	p.cock_style = str(d.get("cock_style", "human"))
	p.perkiness = float(d.get("perkiness", 0.62))
	p.nipple_style = str(d.get("nipple_style", "normal"))
	p.nipple_size = float(d.get("nipple_size", 0.50))
	p.hair_style = str(d.get("hair_style", "long"))
	p.top_style = str(d.get("top_style", "jacket"))
	p.bottom_style = str(d.get("bottom_style", "cargo_pants"))
	p.underwear_style = str(d.get("underwear_style", "bra_briefs"))
	p.boots_style = str(d.get("boots_style", "combat_boots"))
	p.top_color = Color.html(str(d.get("top_color", p.outfit_color.to_html(false))))
	p.bottom_color = Color.html(str(d.get("bottom_color", "2e3545")))
	p.underwear_color = Color.html(str(d.get("underwear_color", "2e2433")))
	p.skin_color = Color.html(str(d.get("skin_color", "e3b594")))
	p.hair_color = Color.html(str(d.get("hair_color", "38261c")))
	p.outfit_color = Color.html(str(d.get("outfit_color", "3d4d42")))
	p.accent_color = Color.html(str(d.get("accent_color", "db8a33")))
	p.pregnant = bool(d.get("pregnant", false))
	p.preg_days = float(d.get("preg_days", 0.0))
	p.preg_partner = str(d.get("preg_partner", ""))
	p.preg_count = int(d.get("preg_count", 0))
	p.ensure_anatomy_consistency()
	return p
