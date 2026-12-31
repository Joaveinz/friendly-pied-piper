extends Node2D

# Illustrations use a 960 by 540 field. Pivots are in the original drawing units.
const CENTRE := Vector2(480, 270)
const BOARDS := preload("res://assets/cutscenes/opening/boards.webp")
const CART := preload("res://assets/cutscenes/opening/cart.webp")
const CHOCK := preload("res://assets/cutscenes/opening/chock.webp")
const CLOAK := preload("res://assets/cutscenes/opening/cloak.webp")
const COUNCIL := preload("res://assets/cutscenes/opening/council.webp")
const FORGE := preload("res://assets/cutscenes/opening/forge.webp")
const GESTURE := preload("res://assets/cutscenes/opening/gesture.webp")
const GLOW := preload("res://assets/cutscenes/opening/glow.webp")
const GUILDER := preload("res://assets/cutscenes/opening/guilder.webp")
const HAMMER := preload("res://assets/cutscenes/opening/hammer.webp")
const LANE := preload("res://assets/cutscenes/opening/lane.webp")
const LATCH := preload("res://assets/cutscenes/opening/latch.webp")
const MARKET := preload("res://assets/cutscenes/opening/market.webp")
const OFFER := preload("res://assets/cutscenes/opening/offer.webp")
const PIPER := preload("res://assets/cutscenes/opening/piper.webp")
const PUSH := preload("res://assets/cutscenes/opening/push.webp")
const PUSH_LEFT := preload("res://assets/cutscenes/opening/push_left.webp")
const PUSH_RIGHT := preload("res://assets/cutscenes/opening/push_right.webp")
const REEDS := preload("res://assets/cutscenes/opening/reeds.webp")
const RIVER := preload("res://assets/cutscenes/opening/river.webp")
const SEED := preload("res://assets/cutscenes/opening/seed.webp")
const SHADE := preload("res://assets/cutscenes/opening/shade.webp")
const SHUTTER := preload("res://assets/cutscenes/opening/shutter.webp")
const SIGN := preload("res://assets/cutscenes/opening/sign.webp")
const SLEEVE := preload("res://assets/cutscenes/opening/sleeve.webp")
const SMITH := preload("res://assets/cutscenes/opening/smith.webp")
const SPARKLES := preload("res://assets/cutscenes/opening/sparkles.webp")
const STREET := preload("res://assets/cutscenes/opening/street.webp")
const STREET_RAT := preload("res://assets/cutscenes/opening/street_rat.webp")
const TREES := preload("res://assets/cutscenes/opening/trees.webp")
const VALLEY := preload("res://assets/cutscenes/opening/valley.webp")
const WALKER := preload("res://assets/cutscenes/opening/walker.webp")
const WALKER_LEFT := preload("res://assets/cutscenes/opening/walker_left.webp")
const WALKER_RIGHT := preload("res://assets/cutscenes/opening/walker_right.webp")
const WHEEL := preload("res://assets/cutscenes/opening/wheel.webp")
const WINDOW := preload("res://assets/cutscenes/opening/window.webp")
const WITNESS := preload("res://assets/cutscenes/opening/witness.webp")

var time := 0.0


func pose(seconds: float):
	time = seconds
	queue_redraw()


func _paint(texture: Texture2D, at := Vector2.ZERO, pivot := Vector2.ZERO, angle := 0.0,
		zoom := Vector2.ONE, opacity := 1.0):
	draw_set_transform(at, angle, zoom)
	var extent := texture.get_size() / 1.6 if texture != MARKET else CENTRE * 2
	draw_texture_rect(texture, Rect2(-pivot, extent), false, Color(1, 1, 1, opacity))


func _light(at: Vector2, radius: float, strength: float):
	var flicker := 0.91 + 0.06 * sin(time * 12.3) + 0.03 * sin(time * 18.8)
	_paint(GLOW, at, Vector2(100, 100), 0, Vector2.ONE * radius / 100.0, strength * flicker)


func _draw():
	var zoom := 1.0
	var pan := Vector2.ZERO
	if time < 22:
		_kernel(time - 17)
		zoom = 1.24
		pan.x = lerpf(84, -76, smoothstep(17, 22, time))
	elif time < 29:
		_gold(time - 22)
		var reveal := smoothstep(22, 28.7, time)
		zoom = lerpf(1.52, 1.04, reveal)
		pan = Vector2(-128, -97) * (1.0 - reveal)
	elif time < 35:
		_road(time - 29)
		zoom = 1.08 + 0.1 * smoothstep(29, 35, time)
	elif time < 42:
		_cart(time - 35, true)
		zoom = 1.18
		pan.x = lerpf(66, -70, smoothstep(35, 42, time))
	elif time < 46:
		_paint(OFFER)
		var pass_hand := smoothstep(42.1, 45.8, time)
		_paint(SLEEVE, Vector2(27 - 69 * pass_hand, -19 * sin(PI * pass_hand)), Vector2(150, 70), -0.055 * pass_hand)
		_light(Vector2(793, 115), 172, 0.42)
		zoom = 1.15 - 0.09 * pass_hand
	elif time < 53:
		var drift := smoothstep(46, 53, time)
		_river(drift)
		zoom = 1.18
		pan.x = lerpf(77, -81, drift)
	elif time < 63:
		_portrait(time - 53)
		zoom = 1.04 + 0.095 * smoothstep(53, 63, time)
		pan.x = -36 * smoothstep(54, 59, time)
	elif time < 74:
		_forge(time - 70)
		zoom = 1.06 + 0.12 * smoothstep(70, 74, time)
	elif time < 77:
		_cart(time - 74, false)
		zoom = 1.42
		pan = Vector2(-143, -92)
	elif time < 82:
		_shutters(time - 77)
		zoom = 1.05
	else:
		_paint(MARKET)
		var settle := 1.0 - smoothstep(82, 87.9, time)
		zoom = 1.0 + 0.126 * settle
		pan.y = (-26 + 3 * sin(9 * time)) * settle

	# Keep the moving camera behind the fixed subtitle strip.
	scale = Vector2.ONE * 1.2 * zoom
	position = 1.2 * (CENTRE * (1.0 - zoom) + pan)


func _kernel(t: float):
	_paint(BOARDS)
	var x := 140.0 + 132.0 * t
	var height := 0.0
	# Parabolic hops end on the three wood ticks in the recording.
	for hop in [[0.0, 2.75, 113], [2.75, 4.37, 39], [4.37, 4.95, 5]]:
		var u := clampf(inverse_lerp(hop[0], hop[1], t), 0, 1)
		height += 4.0 * u * (1.0 - u) * hop[2]
	_paint(SHADE, Vector2(x, 404), Vector2(50, 10), 0, Vector2.ONE, 0.88 - height / 165)
	_paint(SEED, Vector2(x, 390 - height), Vector2(40, 40), 0.6 * sin(t * 5) - 0.15)
	_light(Vector2(293, 203), 250, 0.3)


func _gold(t: float):
	_paint(COUNCIL)
	var spin := exp(-1.8 * t)
	var at := Vector2(657 - 106 * smoothstep(0, 1.5, t), 421)
	_paint(SHADE, at + Vector2(0, 14), Vector2(50, 10))
	_paint(GUILDER, at - Vector2(0, 28 * spin), Vector2(50, 50),
		0.9 * sin(18 * t) * spin, Vector2(0.88, 0.24 + 0.7 * spin))
	_paint(WITNESS, Vector2(22 * sin(t * 0.65), 0))
	_light(Vector2(207, 179), 210, 0.38)
	_light(Vector2(80, 224), 204, 0.34)


func _road(t: float):
	_paint(VALLEY)
	var u := t / 6.0
	var step := TAU * (t - 0.46) / 1.27
	var foot := Vector2(664 - 109 * u, 481 - 76 * u)
	var distance := 0.93 - 0.38 * u
	_paint(SHADE, foot, Vector2(50, 10), 0, Vector2(2.6, 1.4) * distance)
	for side in [-1, 1]:
		var lift := maxf(0, side * sin(step))
		var hip := foot - Vector2(0, 58 + 14 * lift) * distance
		_paint(WALKER_LEFT if side < 0 else WALKER_RIGHT, hip, Vector2(160, 20),
			0.13 * side * cos(step), Vector2.ONE * distance)
	_paint(WALKER, foot - Vector2(0, 5 * absf(sin(step))), Vector2(160, 398),
		0.037 * sin(step), Vector2.ONE * distance)
	_paint(TREES, Vector2(32 * u, 0))


func _cart(t: float, pushing: bool):
	_paint(LANE)
	var travel := -68.0 + 65.0 * (1.0 - smoothstep(0, 1.65, t))
	if pushing:
		travel = -39.0 + 8 * smoothstep(0.6, 1.36, t) + 117 * smoothstep(2.1, 6.8, t)
	_paint(CART, Vector2(414 + travel, -48))
	_paint(WHEEL, Vector2(694 + travel, 300), Vector2(180, 180), travel / 175)
	if pushing:
		var shoulder := Vector2(296 + travel, 180)
		var lean := 0.067 * sin(t * 3.4)
		for side in [-1, 1]:
			var plant: float = 0.99 + side * 0.35
			var lift := sin(PI * smoothstep(plant - 0.48, plant, t))
			var stride := (travel + 31) * TAU / 65.0
			lift += maxf(0, side * sin(stride)) * smoothstep(2, 3, t)
			var hip := shoulder + Vector2(0, 10 - 19 * lift)
			_paint(PUSH_LEFT if side < 0 else PUSH_RIGHT, hip, Vector2(376, 0),
				0.053 * side * cos(stride) - 0.08 * lift)
		_paint(PUSH, shoulder, Vector2(376, 340), lean * 0.39)
		_paint(CLOAK, shoulder, Vector2(376, 340), lean)
	else:
		_paint(CHOCK, Vector2(440, 405))


func _river(drift: float):
	_paint(RIVER)
	for i in 2:
		var phase := fmod(time * 0.35 + i * 0.5, 1.0)
		_paint(SPARKLES, Vector2(55 * phase, 308 + 7 * i), Vector2.ZERO,
			0, Vector2.ONE, sin(PI * phase))
	_paint(SIGN, Vector2(77 - 113 * drift, 90))
	_paint(REEDS, Vector2(270 - 70 * drift, 555), Vector2(0, 275), 0.023 * sin(time * 2.2))


func _portrait(t: float):
	_paint(WINDOW)
	_light(Vector2(839, 345), 192, 0.42)
	var nod := 0.044 * sin(t * 2.7) + 0.073 * smoothstep(7.5, 9.6, t)
	_paint(PIPER, Vector2(454, 375 + 3 * sin(t * 2)), Vector2(624, 445), nod)
	var gesture := smoothstep(2.0, 3.55, t) - smoothstep(6.9, 8.7, t)
	_paint(GESTURE, Vector2(637, 638 - 331 * gesture), Vector2.ZERO, -0.17 * gesture)


func _forge(t: float):
	_paint(FORGE)
	_light(Vector2(110, 325), 194, 0.64)
	var hammer := Vector2(413, 202 - 114 * (1.0 - smoothstep(0.1, 1.36, t)))
	_paint(HAMMER, hammer, Vector2(93, 82))
	_paint(SMITH, hammer + Vector2(343, -182) + Vector2(340, -77) * smoothstep(1.6, 3.4, t))


func _shutters(t: float):
	_paint(STREET)
	var run := smoothstep(0.1, 2.74, t)
	_paint(STREET_RAT, Vector2(190 + 666 * run, 397 - 3 * absf(sin(t * 22))),
		Vector2(265, 72), 0.04 * sin(22 * t), Vector2.ONE * 0.51)
	var gap := 185.0 * (1.0 - smoothstep(1.9, 4.22, t))
	_paint(SHUTTER, Vector2(480 - gap, 0), Vector2(504, 0))
	_paint(SHUTTER, Vector2(480 + gap, 0), Vector2(504, 0), 0, Vector2(-1, 1))
	_paint(LATCH, Vector2(442 - gap, 274), Vector2(14, 24), -1.39 * (1.0 - smoothstep(4.35, 4.77, t)))
