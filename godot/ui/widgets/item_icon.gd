class_name ItemIcon
extends PanelContainer
## An item's picture, for the shop, the loadout and the scout: the item as
## the fight stage draws it (FightStage.show_item), on a tile framed in its
## tier's color, with its stars along the bottom and, top right, a badge for
## its signature effect. Empty (item null): a dashed-looking blank frame.

## Frame colors: tiers 1-3 (bronze, silver, gold), then relics.
const TIER_COLORS := [Color("#a8743e"), Color("#8f9aa6"), Color("#c9a227"), Color("#7b4fa8")]
## Settings.colors "safe": the tiers apart in brightness too, dark bronze,
## pale silver, bright yellow gold, and a blue-violet for relics.
const SAFE_TIER_COLORS := [Color("#6e4318"), Color("#c3ccd6"), Color("#f2c80f"), Color("#4b3fd1")]
const STAR := Color("#e3b341")
const BADGE := Color("#2a1f18")

var item = null
var stars := 1
## The signature effect's key (Constants SIGNATURES), or "".
var effect := ""
var _art: FightStage
var _over: Control


## it: an item (GameData.item) or null for an empty slot. q: its stars.
## d: the side, in pixels. slot: for an empty one, the slot ("head",
## "main", "perk", "relic"...), drawn faintly as what goes there.
func _init(it = null, q := 1, d := 48.0, slot := "") -> void:
	item = it
	stars = q
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(d, d)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pivot_offset = Vector2(d, d) * 0.5
	var col := tier_color(it)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(d * 0.18))
	sb.set_border_width_all(2 if d >= 36 else 1)
	sb.anti_aliasing = true
	if it == null:
		sb.bg_color = Ui.c("bg")
		sb.border_color = Ui.c("line")
	else:
		# Opaque: the art is clipped to it.
		sb.bg_color = Ui.c("card").lerp(col, 0.16)
		sb.border_color = col
	add_theme_stylebox_override("panel", sb)
	if it == null:
		var like = _typical(slot)
		if like != null:
			clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
			var ghost := FightStage.new()
			ghost.show_item(like)
			ghost.material = _ghost_material()
			add_child(ghost)
		return
	clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	for s in GameData.const_value("SIGNATURES"):
		if it.has(s["key"]):
			effect = s["key"]
	_art = FightStage.new()
	_art.show_item(it)
	add_child(_art)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)


## slot -> the item drawn faintly in an empty one: its plainest (lowest
## tier, then cheapest).
static var _typical_items := {}


static func _typical(slot: String) -> Variant:
	if slot == "":
		return null
	if not _typical_items.has(slot):
		var best = null
		for it in GameData.all_items():
			if it["slot"] != slot:
				continue
			if best == null or [int(it.get("tier", 1)), int(it["cost"]), str(it["id"])] < [int(best.get("tier", 1)), int(best["cost"]), str(best["id"])]:
				best = it
		_typical_items[slot] = best
	return _typical_items[slot]


## One flat, faint color for an empty slot's picture.
static var _ghost: ShaderMaterial = null
static var _ghost_for := Color.TRANSPARENT


static func _ghost_material() -> ShaderMaterial:
	var col := Color(Ui.c("muted"), 0.3)
	if _ghost == null or _ghost_for != col:
		_ghost = FightStage.silhouette_material().duplicate()
		_ghost.set_shader_parameter("tint", col)
		_ghost_for = col
	return _ghost


## The frame color for an item's tier (relics their own).
static func tier_color(it) -> Color:
	if it == null:
		return Ui.c("line")
	var tiers: Array = SAFE_TIER_COLORS if Settings.safe_colors() else TIER_COLORS
	if it["kind"] == "relic":
		return tiers[3]
	return tiers[clampi(int(it.get("tier", 1)) - 1, 0, 2)]


## Stars and the effect badge, over the art.
func _draw_over() -> void:
	var d := minf(_over.size.x, _over.size.y)
	if stars > 1:
		var r := maxf(3.2, d * 0.085)
		var gap := r * 2.05
		var y := _over.size.y - r - d * 0.05
		var x0 := _over.size.x * 0.5 - gap * (stars - 1) * 0.5
		for i in stars:
			_star(Vector2(x0 + gap * i, y), r + 1.3, BADGE)
			_star(Vector2(x0 + gap * i, y), r, STAR)
	if effect != "":
		var r := maxf(5.0, d * 0.15)
		var c := Vector2(_over.size.x - r - d * 0.04, r + d * 0.04)
		draw_badge(_over, effect, c, r, tier_color(item))


func _star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + TAU * i / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	_over.draw_colored_polygon(pts, color)


## An effect's badge: its glyph on a dark disc ringed in ring (the item's
## tier color), radius r, at opacity alpha. The shop's pictures and the fight
## stage's callouts share it.
static func draw_badge(ci: CanvasItem, key: String, c: Vector2, r: float, ring: Color, alpha := 1.0) -> void:
	ci.draw_circle(c, r + 1.0, Color(ring, ring.a * alpha), true, -1.0, true)
	ci.draw_circle(c, r - 0.4, Color(BADGE, alpha), true, -1.0, true)
	draw_glyph(ci, key, c, r * 0.62, alpha)


## A small picture of an effect, white on the badge, in a circle of radius r.
static func draw_glyph(ci: CanvasItem, key: String, c: Vector2, r: float, alpha := 1.0) -> void:
	var o := ci
	var w := Color("#f4efe4", alpha)
	var lw := maxf(1.2, r * 0.28)
	match key:
		"bleed":
			# A drop.
			var pts := PackedVector2Array([c + Vector2(0, -r)])
			for i in 13:
				var a := lerpf(-0.35, PI + 0.35, i / 12.0)
				pts.append(c + Vector2(0, r * 0.3) + Vector2(cos(a), sin(a)) * r * 0.62)
			o.draw_colored_polygon(pts, Color("#e8574a", alpha))
		"sunder":
			# A crack through a plate.
			o.draw_polyline(PackedVector2Array([c + Vector2(-0.15, -1) * r, c + Vector2(0.25, -0.3) * r, c + Vector2(-0.25, 0.2) * r,
				c + Vector2(0.15, 1) * r]), w, lw, true)
		"knockdown":
			# Down, onto the ground.
			o.draw_line(c + Vector2(0, -r), c + Vector2(0, r * 0.35), w, lw, true)
			o.draw_polyline(PackedVector2Array([c + Vector2(-0.55, -0.1) * r, c + Vector2(0, 0.45) * r, c + Vector2(0.55, -0.1) * r]), w, lw, true)
			o.draw_line(c + Vector2(-r, r * 0.85), c + Vector2(r, r * 0.85), w, lw, true)
		"holdOff":
			# Kept at a distance: a bar, and an arrow pushed back from it.
			o.draw_line(c + Vector2(r * 0.55, -r), c + Vector2(r * 0.55, r), w, lw, true)
			o.draw_line(c + Vector2(-r, 0), c + Vector2(r * 0.2, 0), w, lw, true)
			o.draw_polyline(PackedVector2Array([c + Vector2(-0.45, -0.5) * r, c + Vector2(-1, 0) * r, c + Vector2(-0.45, 0.5) * r]), w, lw, true)
		"parry":
			# Crossed blades.
			o.draw_line(c + Vector2(-r, -r), c + Vector2(r, r), w, lw, true)
			o.draw_line(c + Vector2(r, -r), c + Vector2(-r, r), w, lw, true)
		"firstBlow":
			# A bolt.
			o.draw_colored_polygon(PackedVector2Array([c + Vector2(0.25, -1) * r, c + Vector2(-0.55, 0.15) * r, c + Vector2(-0.05, 0.15) * r,
				c + Vector2(-0.25, 1) * r, c + Vector2(0.55, -0.15) * r, c + Vector2(0.05, -0.15) * r]), Color("#f2d16b", alpha))
		"proof":
			# A shield, whole.
			o.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.8, -0.85) * r, c + Vector2(0.8, -0.85) * r, c + Vector2(0.8, 0.1) * r,
				c + Vector2(0, r), c + Vector2(-0.8, 0.1) * r]), w)
		"fitted":
			# Lighter than it looks: an arrow up.
			o.draw_line(c + Vector2(0, r), c + Vector2(0, -r * 0.8), w, lw, true)
			o.draw_polyline(PackedVector2Array([c + Vector2(-0.6, -0.2) * r, c + Vector2(0, -0.85) * r, c + Vector2(0.6, -0.2) * r]), w, lw, true)
		"rank":
			# Chevrons.
			for dy in [-0.45, 0.35]:
				o.draw_polyline(PackedVector2Array([c + Vector2(-0.8, dy + 0.4) * r, c + Vector2(0, dy - 0.3) * r, c + Vector2(0.8, dy + 0.4) * r]),
					w, lw, true)
		"steady":
			# An anchor.
			o.draw_line(c + Vector2(0, -r), c + Vector2(0, r * 0.85), w, lw, true)
			o.draw_line(c + Vector2(-0.5, -0.5) * r, c + Vector2(0.5, -0.5) * r, w, lw, true)
			o.draw_arc(c + Vector2(0, r * 0.15), r * 0.75, 0.3, PI - 0.3, 10, w, lw, true)
		"shieldHook":
			# A hook.
			o.draw_line(c + Vector2(0.3, -r), c + Vector2(0.3, r * 0.3), w, lw, true)
			o.draw_arc(c + Vector2(-0.15, 0.3) * r, r * 0.45, 0, PI, 8, w, lw, true)
