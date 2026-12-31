extends RefCounted
class_name SceneFluidSystem

# Lightweight mobile-friendly pooled fluid system (zero per-frame allocations).
# Supports pre-cum/arousal wetness, timed per-pump climax streaming (exact volume conservation),
# internal fill, overflow/leaking drips on subsequent thrusts/pullout, and persistent mess decals.

const MAX_PARTICLES := 64
const MAX_DECALS := 40

# Pre-allocated particle pools
var px: PackedFloat32Array = PackedFloat32Array()
var py: PackedFloat32Array = PackedFloat32Array()
var pvx: PackedFloat32Array = PackedFloat32Array()
var pvy: PackedFloat32Array = PackedFloat32Array()
var pr: PackedFloat32Array = PackedFloat32Array()
var plife: PackedFloat32Array = PackedFloat32Array()
var pmax: PackedFloat32Array = PackedFloat32Array()
var pkind: PackedInt32Array = PackedInt32Array() # 0=wetness/precum, 1=climax_rope, 2=overflow_drip
var _p_cursor: int = 0

# Pre-allocated mess decal pools (persist on body/floor during scene, fade in afterglow)
var dx: PackedFloat32Array = PackedFloat32Array()
var dy: PackedFloat32Array = PackedFloat32Array()
var dr: PackedFloat32Array = PackedFloat32Array()
var dalpha: PackedFloat32Array = PackedFloat32Array()
var dcount: int = 0

# Continuous per-pump climax streaming state (adapted from Ironvale ClimaxRT)
var pumping: bool = false
var finish_inside: bool = true
var planned_ml: float = 0.0
var deposited_ml: float = 0.0
var internal_fill_ml: float = 0.0
var pumps_total: int = 0
var pumps_done: int = 0
var pump_t: float = 0.0
var pump_dur: float = 0.34
var pump_pause: float = 0.0
var pump_ml_target: float = 0.0
var pump_ml_sent: float = 0.0
var wetness: float = 0.0 # 0..1 pre-cum & arousal wetness
var _drip_accum: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	px.resize(MAX_PARTICLES); py.resize(MAX_PARTICLES)
	pvx.resize(MAX_PARTICLES); pvy.resize(MAX_PARTICLES)
	pr.resize(MAX_PARTICLES); plife.resize(MAX_PARTICLES)
	pmax.resize(MAX_PARTICLES); pkind.resize(MAX_PARTICLES)
	dx.resize(MAX_DECALS); dy.resize(MAX_DECALS)
	dr.resize(MAX_DECALS); dalpha.resize(MAX_DECALS)
	_rng.seed = 2026
	reset()

func reset() -> void:
	for i in MAX_PARTICLES:
		plife[i] = 0.0
	for i in MAX_DECALS:
		dalpha[i] = 0.0
	dcount = 0
	pumping = false
	planned_ml = 0.0
	deposited_ml = 0.0
	internal_fill_ml = 0.0
	pumps_total = 0
	pumps_done = 0
	pump_t = 0.0
	pump_pause = 0.0
	wetness = 0.0
	_drip_accum = 0.0

func start_climax_stream(giver: BodyProfile, inside: bool, edge_bonus: float = 0.0) -> void:
	finish_inside = inside
	var base_ml := 14.0
	if giver != null and giver.has_penis():
		base_ml = 12.0 + giver.ball_size * 26.0 + maxf(0.0, giver.cock_girth_in - 4.0) * 3.0
	var total_ml := base_ml * (1.0 + clampf(edge_bonus, 0.0, 1.0) * 0.85)
	planned_ml += total_ml
	pumps_total = clampi(4 + int(round(edge_bonus * 3.0)), 4, 7)
	pumps_done = 0
	pump_ml_target = total_ml / float(pumps_total)
	pump_ml_sent = 0.0
	pump_t = 0.0
	pump_dur = _rng.randf_range(0.28, 0.42)
	pump_pause = 0.0
	pumping = true

# Stop / Safeword halts streaming immediately; unstreamed fluid is never deposited.
func halt_immediately() -> void:
	pumping = false
	planned_ml = deposited_ml

func internal_fill_ratio() -> float:
	return clampf(internal_fill_ml / 55.0, 0.0, 1.0)

func step(dt: float, contact_pt: Vector2, floor_y: float, arousal: float, speed_norm: float, in_afterglow: bool) -> void:
	var step_dt := minf(dt, 0.05)
	# 1. Pre-cum & arousal wetness buildup
	if not in_afterglow:
		wetness = minf(1.0, wetness + step_dt * (0.03 + arousal * 0.09))
		_drip_accum += step_dt * (wetness * 1.4 + (internal_fill_ratio() * (1.5 + speed_norm * 3.0)))
		if _drip_accum >= 0.35:
			_drip_accum = 0.0
			var is_overflow := internal_fill_ml > 6.0
			_spawn_particle(
				contact_pt.x + _rng.randf_range(-10.0, 10.0),
				contact_pt.y + _rng.randf_range(-4.0, 8.0),
				_rng.randf_range(-28.0, 28.0),
				_rng.randf_range(12.0, 48.0),
				_rng.randf_range(3.2, 5.2) if is_overflow else _rng.randf_range(2.2, 3.4),
				_rng.randf_range(0.55, 0.95),
				2 if is_overflow else 0
			)
	else:
		# Gentle fade of mess decals during afterglow
		for i in MAX_DECALS:
			if dalpha[i] > 0.0:
				dalpha[i] = maxf(0.0, dalpha[i] - step_dt * 0.08)

	# 2. Timed per-pump climax streaming (zero-drift volume conservation)
	if pumping:
		if pump_pause > 0.0:
			pump_pause = maxf(0.0, pump_pause - step_dt)
		else:
			var prev_u := clampf(pump_t / pump_dur, 0.0, 1.0)
			pump_t += step_dt
			var cur_u := clampf(pump_t / pump_dur, 0.0, 1.0)
			# Smooth CDF (fast rise, gradual taper): F(u) = u^2 * (3 - 2u)
			var f_prev := prev_u * prev_u * (3.0 - 2.0 * prev_u)
			var f_cur := cur_u * cur_u * (3.0 - 2.0 * cur_u)
			var delta_ml := (f_cur - f_prev) * pump_ml_target
			if cur_u >= 1.0:
				# Exact conservation of remaining ml in this pump
				delta_ml = maxf(0.0, pump_ml_target - pump_ml_sent)
			pump_ml_sent += delta_ml
			deposited_ml += delta_ml
			if finish_inside:
				internal_fill_ml += delta_ml
				# Emit subtle seam leak / overflow bursts when full
				if internal_fill_ratio() > 0.35 or cur_u < 0.35:
					_spawn_particle(
						contact_pt.x + _rng.randf_range(-8.0, 8.0),
						contact_pt.y + 4.0,
						_rng.randf_range(-36.0, 36.0),
						_rng.randf_range(10.0, 65.0),
						_rng.randf_range(3.8, 6.2),
						_rng.randf_range(0.55, 0.95),
						2
					)
			else:
				# Pull-out pressurized rope arcs onto body & floor
				_spawn_particle(
					contact_pt.x + _rng.randf_range(-6.0, 6.0),
					contact_pt.y - 4.0,
					_rng.randf_range(-130.0, 140.0),
					_rng.randf_range(-140.0, -40.0),
					_rng.randf_range(4.2, 7.0),
					_rng.randf_range(0.75, 1.25),
					1
				)
			if cur_u >= 1.0:
				pumps_done += 1
				if pumps_done >= pumps_total:
					pumping = false
					deposited_ml = planned_ml
				else:
					pump_t = 0.0
					pump_ml_sent = 0.0
					pump_dur = _rng.randf_range(0.28, 0.42)
					pump_pause = _rng.randf_range(0.18, 0.34)

	# 3. Integrate pooled particles & create floor/body mess decals on landing
	for i in MAX_PARTICLES:
		if plife[i] <= 0.0:
			continue
		plife[i] -= step_dt
		pvy[i] += 360.0 * step_dt
		px[i] += pvx[i] * step_dt
		py[i] += pvy[i] * step_dt
		if py[i] >= floor_y:
			py[i] = floor_y
			_add_decal(px[i], floor_y + _rng.randf_range(-2.0, 6.0), pr[i] * 1.45)
			plife[i] = 0.0

func _spawn_particle(x: float, y: float, vx: float, vy: float, r: float, life: float, kind: int) -> void:
	var idx := _p_cursor
	_p_cursor = (_p_cursor + 1) % MAX_PARTICLES
	px[idx] = x; py[idx] = y
	pvx[idx] = vx; pvy[idx] = vy
	pr[idx] = r; plife[idx] = life; pmax[idx] = life
	pkind[idx] = kind

func _add_decal(x: float, y: float, r: float) -> void:
	var idx := dcount % MAX_DECALS
	dcount += 1
	dx[idx] = x; dy[idx] = y
	dr[idx] = clampf(r, 3.5, 11.0)
	dalpha[idx] = 0.88

func draw(canvas: CanvasItem, contact_pt: Vector2) -> void:
	# Persistent mess decals on floor/bodies (delicate flat ellipses scaled for close-up world zoom)
	for i in MAX_DECALS:
		if dalpha[i] <= 0.01:
			continue
		var col := Color(0.96, 0.95, 0.93, dalpha[i] * 0.78)
		var r := dr[i] * 0.28
		canvas.draw_colored_polygon(CharacterRig._ellipse_poly(Vector2(dx[i], dy[i]), r * 1.6, r * 0.45, 0.0, 10), col)

	# Subtle glossy wetness sheen at contact point
	if wetness > 0.15:
		var sheen := Color(0.96, 0.97, 1.0, wetness * 0.28)
		canvas.draw_circle(contact_pt, 2.2 + wetness * 1.8, sheen)

	# Active climax / overflow / pre-cum particles (delicate droplets + velocity ropes)
	for i in MAX_PARTICLES:
		if plife[i] <= 0.0:
			continue
		var a := clampf(plife[i] / maxf(0.01, pmax[i]), 0.0, 1.0)
		var col := Color(0.98, 0.97, 0.95, a * 0.90) if pkind[i] != 0 else Color(0.92, 0.95, 0.98, a * 0.58)
		var pos := Vector2(px[i], py[i])
		var r := pr[i] * 0.30
		canvas.draw_circle(pos, r, col)
		var tail := pos - Vector2(pvx[i], pvy[i]) * 0.018
		canvas.draw_line(tail, pos, col, r * 1.1, true)
