extends Screen
## Achievements (Achievements, achievements.json): every one, by group,
## earned or not, with progress for the counted ones. Opened from the title
## screen; Esc goes back.


func build() -> void:
	var compact: bool = main.compact
	var page := Ui.scroll_page(self, 10 if compact else 14)
	var all: Array = GameData.achievements()
	var got: int = all.filter(func(a): return Achievements.is_earned(main.profile, a["id"])).size()
	var head := Ui.hbox(page, 12)
	Ui.label(head, "Achievements", "H1", false)
	var count := Ui.label(head, "%d of %d earned" % [got, all.size()], "Muted", false)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.spacer(head)
	Ui.button(head, "Back", main.home, "GhostButton").tooltip_text = "Esc"
	Ui.label(page, "Each is earned once, in any run, the daily challenge included.", "SmallMuted")
	for g in GameData.achievement_groups():
		Ui.label(page, g["name"], "H2")
		var grid := GridContainer.new()
		grid.columns = 3 if compact else 4
		grid.add_theme_constant_override("h_separation", 8 if compact else 12)
		grid.add_theme_constant_override("v_separation", 8 if compact else 12)
		page.add_child(grid)
		for a in all:
			if a["group"] == g["id"]:
				_card(grid, a)


func _card(grid: GridContainer, a: Dictionary) -> void:
	var earned := Achievements.is_earned(main.profile, a["id"])
	var panel := Ui.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UiTheme.box(Ui.c("card"), Ui.c("gold") if earned else Ui.c("line"), 10, 2 if earned else 1, 12, 10)
	panel.add_theme_stylebox_override("panel", sb)
	grid.add_child(panel)
	var v := Ui.vbox(panel, 4)
	var top := Ui.hbox(v, 6)
	var name := Ui.label(top, a["name"], "H3", false)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	if earned:
		Ui.chip(top, "✓", Ui.c("gold")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		name.add_theme_color_override("font_color", Ui.c("muted"))
	Ui.label(v, a["desc"], "Small" if earned else "SmallMuted")
	var p = Achievements.progress(main.profile, a["id"])
	if p != null and not earned:
		Ui.label(v, "%d of %d" % [p["have"], p["need"]], "Tag", false).add_theme_color_override("font_color", Ui.c("gold"))


func on_key(k: Key) -> bool:
	if k == KEY_ENTER or k == KEY_KP_ENTER:
		main.home()
		return true
	return false
