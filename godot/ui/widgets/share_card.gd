class_name ShareCard
extends RefCounted
## A picture to share: a debate's verdict or a run's result, with the
## fighters as the fight screen draws them and the code that opens it
## again. Rendered off screen at 1200 x 630 (a link preview's shape), saved
## as a PNG (on the web, downloaded), and its code copied with it.
##
## spec: {tag, headline, head_variation?, prose?, lines: [String],
##        builds: [build, build?], scene?, code, code_hint, file}

const SIZE := Vector2i(1200, 630)


## Renders the card and saves it; tells the player where it went (a toast).
static func share(main: Main, spec: Dictionary) -> void:
	var img: Image = await render(main, spec)
	if img == null:
		main.toast("Couldn't draw the card.", "error")
		return
	if spec.get("code", "") != "":
		DisplayServer.clipboard_set(spec["code"])
	var where := save(img, spec.get("file", "fight-or-die"))
	if where == "":
		main.toast("Couldn't save the card.", "error")
	elif where == "download":
		main.toast("Card downloaded. Its code is copied too.")
	else:
		main.toast("Card saved to %s. Its code is copied too." % where)


## The card as an image, drawn in a viewport of its own under main.
static func render(main: Main, spec: Dictionary) -> Image:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	main.add_child(vp)
	var root := Control.new()
	root.theme = main.theme
	root.size = Vector2(SIZE)
	vp.add_child(root)
	_layout(root, spec)
	for i in 3:
		await main.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


static func _layout(root: Control, spec: Dictionary) -> void:
	var builds: Array = spec["builds"]
	var field := FightStage.new()
	root.add_child(field)
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.size = Vector2(SIZE)
	field.show_backdrop(builds[0], spec.get("scene", FightStage.home_scene(builds[0]["warriorId"])))
	# The fighters on the right, facing each other; one alone stands centered there.
	var spots: Array = [[0.47, 0.71, false], [0.70, 0.94, true]] if builds.size() > 1 else [[0.55, 0.85, false]]
	for k in builds.size():
		var fig := FightStage.new()
		root.add_child(fig)
		fig.position = Vector2(SIZE.x * spots[k][0], SIZE.y * 0.26)
		fig.size = Vector2(SIZE.x * (spots[k][1] - spots[k][0]), SIZE.y * 0.64)
		fig.show_figure(builds[k], spots[k][2])

	# The words, on a card at the left.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color(Ui.c("card"), 0.93), Ui.c("line"), 16, 1, 30, 24))
	card.position = Vector2(36, 36)
	card.custom_minimum_size = Vector2(500, 0)
	root.add_child(card)
	var v := Ui.vbox(card, 10)
	var tag := Ui.label(v, str(spec.get("tag", "")).to_upper(), "Tag")
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var head := Ui.label(v, spec["headline"], spec.get("head_variation", "Display"))
	if spec.has("head_variation"):
		head.add_theme_font_override("font", UiTheme.HEADING_FONT)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if spec.has("head_color"):
		head.add_theme_color_override("font_color", spec["head_color"])
	if spec.get("prose", "") != "":
		var p := Ui.label(v, spec["prose"], "")
		p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.add_theme_font_size_override("font_size", 17)
	for line in spec.get("lines", []):
		var l := Ui.label(v, line, "H3")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if spec.get("squares", []).size() > 0:
		v.add_child(_squares(spec["squares"]))

	# The game and the code, in a strip along the bottom.
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", UiTheme.box(Color(0.1, 0.09, 0.08, 0.88), Color.TRANSPARENT, 0, 0, 24, 10))
	foot.position = Vector2(0, SIZE.y - 56)
	foot.size = Vector2(SIZE.x, 56)
	root.add_child(foot)
	var row := Ui.hbox(foot, 16)
	var name := Ui.label(row, "Fight or Die", "H2", false)
	name.add_theme_font_override("font", UiTheme.HEADING_FONT)
	name.add_theme_color_override("font_color", Color.WHITE)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var code: String = spec.get("code", "")
	if code != "":
		var c := Label.new()
		c.text = "%s  %s" % [spec.get("code_hint", ""), code]
		c.add_theme_font_size_override("font_size", 13 if code.length() < 90 else 11)
		c.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
		c.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		c.max_lines_visible = 2
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(c)


## A run's rounds as squares, each marked as well as colored: ✓ won,
## ✗ lost, – drawn.
static func _squares(history: Array) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	for o in history:
		var sq := Panel.new()
		sq.custom_minimum_size = Vector2(26, 26)
		var col: Color = {"win": Ui.c("win"), "loss": Ui.c("loss")}.get(o, Ui.c("muted"))
		sq.add_theme_stylebox_override("panel", UiTheme.box(col, Color.TRANSPARENT, 5, 0, 0, 0))
		flow.add_child(sq)
		var mark := Label.new()
		mark.text = {"win": "✓", "loss": "✗"}.get(o, "–")
		mark.add_theme_color_override("font_color", Color.WHITE)
		mark.add_theme_font_size_override("font_size", 15)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		sq.add_child(mark)
	return flow


## Saves the image: on the web as a download ("download"); elsewhere in
## Pictures/Fight or Die (or the game's own folder if that fails), shown in
## the file manager on desktop. Returns where, or "" if it couldn't.
static func save(img: Image, base: String) -> String:
	var name := "%s-%s.png" % [base, Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")]
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), name, "image/png")
		return "download"
	for dir in [OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), OS.get_user_data_dir()]:
		if dir == "":
			continue
		var folder: String = dir.path_join("Fight or Die")
		DirAccess.make_dir_recursive_absolute(folder)
		var path := folder.path_join(name)
		if img.save_png(path) == OK:
			if not OS.has_feature("mobile"):
				OS.shell_show_in_file_manager(path)
			return folder
	return ""
