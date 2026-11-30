class_name CaHistoryChart
extends Control
## CA by season for the player card. Points are {season, ca}.


var points: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_points(rows: Array) -> void:
	points = rows
	queue_redraw()


func _draw() -> void:
	if points.is_empty() or size.x < 48.0 or size.y < 48.0:
		return

	var font := WeTokens.font()
	var value_font := WeTokens.font_semibold()
	if font == null:
		font = ThemeDB.fallback_font
	if value_font == null:
		value_font = font

	var plot := Rect2(40, 28, size.x - 64, size.y - 56)
	if plot.size.x < 8.0 or plot.size.y < 8.0:
		return

	var lo := int(_row(0).get("ca", 0))
	var hi := lo
	for i in points.size():
		var ca := int(_row(i).get("ca", 0))
		lo = mini(lo, ca)
		hi = maxi(hi, ca)
	if hi - lo < 8:
		var mid := int(round((float(lo) + float(hi)) * 0.5))
		lo = mid - 4
		hi = mid + 4
	lo = maxi(0, lo - 2)
	hi = mini(100, hi + 2)
	if hi <= lo:
		hi = mini(100, lo + 8)
	var span := float(hi - lo)

	var grid := WeTokens.BORDER
	for step in 4:
		var fraction := float(step) / 3.0
		var gy := plot.position.y + plot.size.y * fraction
		draw_line(Vector2(plot.position.x, gy), Vector2(plot.end.x, gy), grid, 1.0)
		var grid_ca := hi - int(round(span * fraction))
		_draw_label(
			font, str(grid_ca),
			Vector2(0, gy - 7), 32, 11, WeTokens.TEXT_DIM,
			HORIZONTAL_ALIGNMENT_RIGHT
		)

	var coords: PackedVector2Array = PackedVector2Array()
	for i in points.size():
		var t := 0.5 if points.size() == 1 else float(i) / float(points.size() - 1)
		var ca := float(int(_row(i).get("ca", 0)))
		var x := plot.position.x + plot.size.x * t
		var y := plot.position.y + plot.size.y * (1.0 - (ca - float(lo)) / span)
		coords.append(Vector2(x, y))

	if coords.size() >= 2:
		var fill := PackedVector2Array()
		fill.append(Vector2(coords[0].x, plot.end.y))
		for point in coords:
			fill.append(point)
		fill.append(Vector2(coords[coords.size() - 1].x, plot.end.y))
		draw_colored_polygon(fill, Color(WeTokens.ACCENT, 0.08))
		draw_polyline(coords, WeTokens.ACCENT_DIM, 2.0, true)

	var latest := coords[coords.size() - 1]
	draw_line(latest, Vector2(latest.x, plot.end.y), Color(WeTokens.ACCENT, 0.35), 1.0)
	var label_x := -INF

	for i in coords.size():
		var point := coords[i]
		var is_latest := i == coords.size() - 1
		draw_circle(point, 5 if is_latest else 3, WeTokens.INSET, true, -1.0, true)
		draw_circle(point, 3.5 if is_latest else 2, WeTokens.ACCENT, true, -1.0, true)
		if not is_latest and (point.x - label_x < 40 or latest.x - point.x < 40):
			continue
		label_x = point.x
		if not is_latest:
			_draw_label(font, str(int(_row(i).get("ca", 0))), Vector2(point.x - 20, point.y - 20),
				40, 11, WeTokens.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		_draw_label(
			font, str(int(_row(i).get("season", 0))),
			Vector2(point.x - 20, plot.end.y + 7), 40, 11,
			WeTokens.TEXT if is_latest else WeTokens.TEXT_DIM,
			HORIZONTAL_ALIGNMENT_CENTER
		)

	var badge := Rect2(latest.x - 18, latest.y - 26, 36, 20)
	draw_style_box(WeTokens.panel(WeTokens.SURFACE_RAISED, WeTokens.BORDER, 8, 0), badge)
	_draw_label(value_font, str(int(_row(points.size() - 1).get("ca", 0))),
		badge.position + Vector2(0, 3), badge.size.x, 12, WeTokens.TEXT, HORIZONTAL_ALIGNMENT_CENTER)


func _row(index: int) -> Dictionary:
	var raw: Variant = points[index]
	return raw if typeof(raw) == TYPE_DICTIONARY else {}


func _draw_label(
	font: Font,
	text: String,
	origin: Vector2,
	width: float,
	font_size: int,
	color: Color,
	alignment: HorizontalAlignment
) -> void:
	if font == null:
		return
	draw_string(font, origin + Vector2(0.0, font_size), text, alignment, width, font_size, color)
