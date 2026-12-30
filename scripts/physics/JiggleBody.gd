extends RefCounted
class_name JiggleBody

# Allocation-free second-order spring-damper soft-body physics for bust, butt, thighs, belly, and balls.
# Uses only scalar floats so per-frame updates perform zero heap allocations on mobile.

var bust_y: float = 0.0
var bust_vy: float = 0.0
var bust_x: float = 0.0
var bust_vx: float = 0.0

var butt_y: float = 0.0
var butt_vy: float = 0.0

var thigh_y: float = 0.0
var thigh_vy: float = 0.0

var belly_y: float = 0.0
var belly_vy: float = 0.0

var balls_y: float = 0.0
var balls_vy: float = 0.0
var balls_x: float = 0.0
var balls_vx: float = 0.0

const MAX_OFFSET := 18.0

func reset() -> void:
	bust_y = 0.0; bust_vy = 0.0; bust_x = 0.0; bust_vx = 0.0
	butt_y = 0.0; butt_vy = 0.0
	thigh_y = 0.0; thigh_vy = 0.0
	belly_y = 0.0; belly_vy = 0.0
	balls_y = 0.0; balls_vy = 0.0; balls_x = 0.0; balls_vx = 0.0

func impulse(vy: float, vx: float, profile: BodyProfile) -> void:
	if not Settings.jiggle_enabled or Settings.jiggle_intensity <= 0.001 or profile == null:
		return
	var inten := Settings.jiggle_intensity
	var bust_s := clampf(profile.bust, 0.0, 1.0)
	var butt_s := clampf(profile.butt, 0.0, 1.0)
	var thigh_s := clampf(profile.hips * 0.6 + profile.build * 0.4, 0.0, 1.0)
	var belly_s := clampf(profile.belly_size() * 0.85 + profile.build * 0.25, 0.0, 1.1)
	var balls_s := clampf(profile.ball_size, 0.0, 1.0) if profile.has_penis() else 0.0

	bust_vy += vy * bust_s * inten * 1.15
	bust_vx += vx * bust_s * inten * 0.90
	butt_vy += vy * butt_s * inten * 0.95
	thigh_vy += vy * thigh_s * inten * 0.70
	belly_vy += vy * belly_s * inten * 0.88
	balls_vy += vy * balls_s * inten * 1.20
	balls_vx += vx * balls_s * inten * 1.10

func step(dt: float, profile: BodyProfile) -> void:
	if not Settings.jiggle_enabled or Settings.jiggle_intensity <= 0.001:
		reset()
		return
	var step_dt := minf(dt, 0.033)
	var bust_mass := 1.0 + (profile.bust if profile != null else 0.5) * 0.65
	var butt_mass := 1.0 + (profile.butt if profile != null else 0.5) * 0.55
	var belly_mass := 1.0 + (profile.belly_size() if profile != null else 0.0) * 0.95
	var balls_mass := 1.0 + (profile.ball_size if profile != null else 0.5) * 0.75

	# Bust spring (stiffness 180, damping 9.5)
	var ay := (-180.0 * bust_y - 9.5 * bust_vy) / bust_mass
	bust_vy += ay * step_dt
	bust_y = clampf(bust_y + bust_vy * step_dt, -MAX_OFFSET, MAX_OFFSET)
	var ax := (-160.0 * bust_x - 9.0 * bust_vx) / bust_mass
	bust_vx += ax * step_dt
	bust_x = clampf(bust_x + bust_vx * step_dt, -MAX_OFFSET, MAX_OFFSET)

	# Butt spring
	ay = (-210.0 * butt_y - 11.0 * butt_vy) / butt_mass
	butt_vy += ay * step_dt
	butt_y = clampf(butt_y + butt_vy * step_dt, -MAX_OFFSET, MAX_OFFSET)

	# Thigh spring
	ay = (-240.0 * thigh_y - 12.5 * thigh_vy)
	thigh_vy += ay * step_dt
	thigh_y = clampf(thigh_y + thigh_vy * step_dt, -MAX_OFFSET, MAX_OFFSET)

	# Belly spring (heavier/slower when pregnant)
	ay = (-150.0 * belly_y - 8.5 * belly_vy) / belly_mass
	belly_vy += ay * step_dt
	belly_y = clampf(belly_y + belly_vy * step_dt, -MAX_OFFSET, MAX_OFFSET)

	# Balls pendulum-spring
	ay = (-145.0 * balls_y - 7.8 * balls_vy) / balls_mass
	balls_vy += ay * step_dt
	balls_y = clampf(balls_y + balls_vy * step_dt, -MAX_OFFSET, MAX_OFFSET)
	ax = (-130.0 * balls_x - 7.2 * balls_vx) / balls_mass
	balls_vx += ax * step_dt
	balls_x = clampf(balls_x + balls_vx * step_dt, -MAX_OFFSET, MAX_OFFSET)

func max_displacement() -> float:
	return maxf(
		maxf(absf(bust_y), absf(bust_x)),
		maxf(maxf(absf(butt_y), absf(thigh_y)), maxf(absf(belly_y), maxf(absf(balls_y), absf(balls_x))))
	)

func is_settled(eps: float = 0.08) -> bool:
	return max_displacement() < eps and absf(bust_vy) < eps and absf(balls_vy) < eps and absf(belly_vy) < eps
