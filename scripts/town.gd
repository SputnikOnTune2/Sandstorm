extends Control
## Town screen: trader, market (buy / sell), scrap, repairs, and the road on.
## Built in code; every button is at least 64 px tall for thumbs.

const MENU_SCENE := "res://scenes/menu.tscn"
const MAP_SCENE := "res://scenes/map.tscn"
const TEXT := Color(1.0, 0.96, 0.88)
const PANEL := Color(0.12, 0.10, 0.09, 0.8)
const BUTTON_H := 64
const MARKET_ART := "res://art/markets/%s.jpg"
const PORTRAIT_ART := "res://art/portraits/%s.jpg"

var _town: Dictionary
var _xmr_label: Label
var _cargo_label: Label
var _scrap_label: Label
var _scrap_button: Button
var _sell_all_button: Button
var _tribute_row: HBoxContainer
var _tribute_label: Label
var _tribute_button: Button
var _armour_bar: ProgressBar
var _armour_label: Label
var _repair_button: Button
var _quote: Label
var _rows: Dictionary = {}   # good id -> {have: Label, buy: Button, sell: Button}
var _upgrade_rows: Dictionary = {}   # upgrade id -> {level: Label, buy: Button}
var _special_rows: Dictionary = {}   # special id -> {state: Label, button: Button}
var _market_box: VBoxContainer
var _workshop_box: VBoxContainer
var _workshop_scroll: ScrollContainer
## Gristle's Boilerback deal (Rustcradle, old car only).
var _deal_missing: Label
var _deal_button: Button
var _deal_armed: bool = false
var _market_tab: Button
var _workshop_tab: Button
## The side road (Gearjaw) tab, only in towns that have one.
var _east_tab: Button
var _east_box: VBoxContainer
var _east_checks: Array[Label] = []
var _east_verdict: Label
var _east_button: Button
var _east_note: Label
## The job board (TradeData.JOBS): its tab and contents, rebuilt on every change.
var _jobs_tab: Button
var _jobs_scroll: ScrollContainer
var _jobs_box: VBoxContainer
var _road_job: Label
var _popup: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.selected_road = ""   # back in town: the loop road unless a side road is chosen
	GameState.map_origin = ""
	_town = TradeData.TOWNS[GameState.town]
	Sfx.play_music("town")
	_build()
	GameState.changed.connect(_refresh)
	_refresh()
	if not GameState.last_arrival.is_empty():
		_show_arrival()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file(MENU_SCENE)


# --- Layout -----------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = _town["color"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_add_backdrop()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# Header: town name, faction, XMR.
	var header := HBoxContainer.new()
	root.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	titles.add_child(_outlined(_label(_town["name"].to_upper(), 46, _town["accent"])))
	titles.add_child(_outlined(_label(_town["faction"], 20, TEXT.darkened(0.15))))
	var menu_button := _button("MENU", func() -> void: get_tree().change_scene_to_file(MENU_SCENE))
	menu_button.custom_minimum_size = Vector2(120, BUTTON_H)
	_xmr_label = _outlined(_label("", 34, Art.BRASS.lightened(0.2)))
	_xmr_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_xmr_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(24, 0)
	header.add_child(spacer)
	header.add_child(menu_button)

	# Body: trader | market | garage & road.
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)
	body.add_child(_trader_panel())
	body.add_child(_market_panel())
	body.add_child(_road_panel())


## The town's market behind the panels (art/markets/<town>.jpg, rendered by
## tools/render_markets.gd), darkened towards the bottom so the panels and
## their text stay readable. Towns without a picture keep the plain colour.
func _add_backdrop() -> void:
	var path := MARKET_ART % GameState.town
	if not ResourceLoader.exists(path):
		return
	var pic := TextureRect.new()
	pic.texture = load(path)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	var gradient := Gradient.new()   # dark behind the header, lighter mid-screen, dark at the bottom
	gradient.offsets = PackedFloat32Array([0.0, 0.2, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0.6)])
	var shade_tex := GradientTexture2D.new()
	shade_tex.gradient = gradient
	shade_tex.fill_from = Vector2(0, 0)
	shade_tex.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = shade_tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)


## A dark outline, so header text reads on a bright market picture.
func _outlined(label: Label) -> Label:
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.03, 0.9))
	return label


func _trader_panel() -> Control:
	var box := _panel(230)
	var art_path := PORTRAIT_ART % GameState.town
	if ResourceLoader.exists(art_path):
		# The trader's portrait (art/portraits, rendered by tools/render_portraits.gd),
		# in a frame in the town's accent colour.
		var frame := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0.6)
		style.border_color = _town["accent"].darkened(0.2)
		style.set_border_width_all(2)
		frame.add_theme_stylebox_override("panel", style)
		box.add_child(frame)
		var pic := TextureRect.new()
		pic.texture = load(art_path)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(0, 160)
		pic.clip_contents = true
		frame.add_child(pic)
	else:
		var portrait := Portrait.new()
		portrait.accent = _town["accent"]
		portrait.initials = _initials(_town["trader"])
		portrait.custom_minimum_size = Vector2(0, 150)
		portrait.clip_contents = true
		box.add_child(portrait)
	box.add_child(_label(_town["trader"], 26, TEXT))
	box.add_child(_label(_town["trader_title"], 18, TEXT.darkened(0.25)))
	var lines: Array = _town.get("lines_boilerback", _town["lines"]) if GameState.is_boilerback() else _town["lines"]
	_quote = _label("“%s”" % lines[randi() % lines.size()], 19, _town["accent"].lightened(0.35))
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_quote)
	return box.get_parent()


func _market_panel() -> Control:
	var box := _panel(0)
	box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	_market_tab = _button("MARKET", func() -> void: _show_tab(0))
	_workshop_tab = _button("WORKSHOP", func() -> void: _show_tab(1))
	_jobs_tab = _button("JOBS", func() -> void: _show_tab(3))
	var tabs: Array[Button] = [_market_tab, _workshop_tab, _jobs_tab]
	if not GameState.side_roads_here().is_empty():
		_east_tab = _button("EAST ROAD", func() -> void: _show_tab(2))
		tabs.append(_east_tab)
	for tab in tabs:
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(150 if tabs.size() < 4 else 0, 56)
		if tabs.size() >= 4:
			tab.add_theme_font_size_override("font_size", 19)
		head.add_child(tab)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_cargo_label = _label("", 20, TEXT)
	_cargo_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_cargo_label)

	_market_box = VBoxContainer.new()
	_market_box.add_theme_constant_override("separation", 10)
	box.add_child(_market_box)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	_market_box.add_child(grid)
	for good_id in TradeData.GOODS:
		# This zone's goods, plus anything you brought from the other zone.
		if TradeData.good_zone(good_id) != GameState.zone() and GameState.crates_of(good_id) <= 0:
			continue
		var good: Dictionary = TradeData.GOODS[good_id]
		var name_box := VBoxContainer.new()
		name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_box.add_child(_label(good["name"], 22, TEXT))
		name_box.add_child(_label(good["desc"], 14, TEXT.darkened(0.3)))
		grid.add_child(name_box)
		var tag := TradeData.price_tag(GameState.town, good_id)
		var price_text := "%d XMR" % TradeData.price(GameState.town, good_id)
		if tag != "":
			price_text += "\n" + tag
		var tag_color := Art.NEON_CYAN if tag == "CHEAP" else (Art.NEON_MAGENTA.lightened(0.2) if tag == "WANTED" else TEXT)
		var price_label := _label(price_text, 20, tag_color)
		price_label.custom_minimum_size = Vector2(96, 0)
		grid.add_child(price_label)
		var have := _label("", 20, TEXT)
		have.custom_minimum_size = Vector2(50, 0)
		grid.add_child(have)
		var buy := _button("BUY", func() -> void: GameState.buy(good_id); Sfx.play("coins"))
		var sell := _button("SELL", func() -> void: GameState.sell(good_id); Sfx.play("coins"))
		buy.custom_minimum_size.x = 92
		sell.custom_minimum_size.x = 92
		grid.add_child(buy)
		grid.add_child(sell)
		_rows[good_id] = {"have": have, "buy": buy, "sell": sell}

	# The saviour's tribute: one free crate of the town's product per visit.
	_tribute_row = HBoxContainer.new()
	_tribute_row.add_theme_constant_override("separation", 14)
	_market_box.add_child(_tribute_row)
	_tribute_label = _label("", 18, _town["accent"].lightened(0.3))
	_tribute_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tribute_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tribute_row.add_child(_tribute_label)
	_tribute_button = _button("TAKE IT", func() -> void: GameState.take_tribute(); Sfx.play("coins"))
	_tribute_button.custom_minimum_size = Vector2(190, BUTTON_H)
	_tribute_row.add_child(_tribute_button)

	var scrap_row := HBoxContainer.new()
	scrap_row.add_theme_constant_override("separation", 14)
	_market_box.add_child(scrap_row)
	_scrap_label = _label("", 18, TEXT)
	_scrap_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrap_row.add_child(_scrap_label)
	_scrap_button = _button("SELL SCRAP", func() -> void: GameState.sell_scrap(); Sfx.play("coins"))
	_scrap_button.custom_minimum_size = Vector2(190, BUTTON_H)
	scrap_row.add_child(_scrap_button)
	# Everything at once: all crates at this town's prices, plus the scrap.
	_sell_all_button = _button("SELL ALL", func() -> void: GameState.sell_all(); Sfx.play("coins"))
	_sell_all_button.custom_minimum_size = Vector2(190, BUTTON_H)
	scrap_row.add_child(_sell_all_button)
	_workshop_box = _build_workshop()
	_workshop_scroll = ScrollContainer.new()
	_workshop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_workshop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_workshop_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workshop_scroll.add_child(_workshop_box)
	box.add_child(_workshop_scroll)
	if _east_tab != null:
		_east_box = _build_east_road(GameState.side_roads_here()[0])
		box.add_child(_east_box)
	_jobs_box = VBoxContainer.new()
	_jobs_box.add_theme_constant_override("separation", 12)
	_jobs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jobs_scroll = ScrollContainer.new()
	_jobs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_jobs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_jobs_scroll.add_child(_jobs_box)
	box.add_child(_jobs_scroll)
	_show_tab(0)
	return box.get_parent()


func _build_workshop() -> VBoxContainer:
	var w := VBoxContainer.new()
	w.add_theme_constant_override("separation", 8)
	if GameState.boilerback_offered():
		w.add_child(_build_deal())
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	w.add_child(grid)
	for id in TradeData.UPGRADES:
		var up: Dictionary = TradeData.UPGRADES[id]
		var name_box := VBoxContainer.new()
		name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_box.add_child(_label(up["name"], 21, TEXT))
		name_box.add_child(_label(up["desc"], 14, TEXT.darkened(0.3)))
		grid.add_child(name_box)
		var level := _label("", 20, Art.BRASS.lightened(0.2))
		level.custom_minimum_size = Vector2(70, 0)
		grid.add_child(level)
		var buy := _button("", func() -> void: GameState.buy_upgrade(id))
		buy.custom_minimum_size = Vector2(150, 52)
		buy.add_theme_font_size_override("font_size", 19)
		grid.add_child(buy)
		_upgrade_rows[id] = {"level": level, "buy": buy, "name": name_box}

	# Special weapon: one or the other on the car.
	w.add_child(_label("SPECIAL WEAPON  (one at a time)", 18, Art.BRASS.lightened(0.2)))
	var sgrid := GridContainer.new()
	sgrid.columns = 3
	sgrid.add_theme_constant_override("h_separation", 14)
	sgrid.add_theme_constant_override("v_separation", 8)
	w.add_child(sgrid)
	for id in TradeData.SPECIALS:
		var sp: Dictionary = TradeData.SPECIALS[id]
		var name_box := VBoxContainer.new()
		name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_box.add_child(_label(sp["name"], 21, TEXT))
		name_box.add_child(_label(sp["desc"], 14, TEXT.darkened(0.3)))
		sgrid.add_child(name_box)
		var state := _label("", 16, Art.NEON_CYAN)
		state.custom_minimum_size = Vector2(70, 0)
		sgrid.add_child(state)
		var b := _button("", func() -> void:
			if GameState.owns_special(id):
				GameState.equip_special(id)
			else:
				GameState.buy_special(id))
		b.custom_minimum_size = Vector2(150, 52)
		b.add_theme_font_size_override("font_size", 19)
		sgrid.add_child(b)
		_special_rows[id] = {"state": state, "button": b}
	return w


## The Boilerback: Gristle's recycling deal, at the top of Rustcradle's workshop.
func _build_deal() -> VBoxContainer:
	var deal: Dictionary = TradeData.BOILERBACK
	var d := VBoxContainer.new()
	d.add_theme_constant_override("separation", 6)
	d.add_child(_label("THE BOILERBACK  ·  %s's deal" % _town["trader"], 22, _town["accent"].lightened(0.2)))
	var line := _label("“%s”" % deal["line"], 16, _town["accent"].lightened(0.4))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_child(line)
	var desc := _label(deal["desc"], 15, TEXT.darkened(0.15))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_child(desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	d.add_child(row)
	var parts: Array[String] = ["your old car", "%d,%03d XMR" % [int(deal["xmr"]) / 1000, int(deal["xmr"]) % 1000]]
	var crates: Dictionary = deal["crates"]
	for good in crates:
		parts.append("%d %s" % [int(crates[good]), String(TradeData.GOODS[good]["name"]).to_lower()])
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var price := _label("Price: " + " + ".join(parts), 17, TEXT)
	price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(price)
	_deal_missing = _label("", 15, Art.NEON_MAGENTA.lightened(0.3))
	_deal_missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_deal_missing)
	_deal_button = _button("RECYCLE MY CAR", _on_deal_pressed)
	_deal_button.custom_minimum_size = Vector2(230, BUTTON_H)
	_deal_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_deal_button)
	d.add_child(HSeparator.new())
	return d


## One-way: the first press asks, the second makes the deal.
func _on_deal_pressed() -> void:
	if not _deal_armed:
		_deal_armed = true
		_deal_button.text = "SURE? NO WAY BACK"
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if is_instance_valid(_deal_button) and _deal_armed:
				_deal_armed = false
				_deal_button.text = "RECYCLE MY CAR")
		return
	_deal_armed = false
	if not GameState.take_boilerback():
		return
	Sfx.play("coins")
	_show_message("THE BOILERBACK", [
		"%s: \"%s\"" % [_town["trader"], TradeData.BOILERBACK["done_line"]],
		"Armour %d, the old car's engine, gun and special weapon, and a spiked ram plough. Three more levels of every upgrade in the workshop, plus Spikes and the Boiler." % int(GameState.max_health()),
		"The cargo racks didn't fit the new frame: 4 crates for now (racks still 100 XMR each).",
	], "TO THE WORKSHOP", func() -> void: get_tree().reload_current_scene())


## 0 market, 1 workshop, 2 the side road (east road), 3 the job board.
func _show_tab(tab: int) -> void:
	_market_box.visible = tab == 0
	_workshop_scroll.visible = tab == 1
	_jobs_scroll.visible = tab == 3
	_market_tab.button_pressed = tab == 0
	_workshop_tab.button_pressed = tab == 1
	_jobs_tab.button_pressed = tab == 3
	if _east_tab != null:
		_east_box.visible = tab == 2
		_east_tab.button_pressed = tab == 2


## The job board: the job you've taken (wherever it's from), then this town's
## posted jobs, each with the trader's line and TAKE JOB.
func _refresh_jobs() -> void:
	if _jobs_box == null:
		return
	for c in _jobs_box.get_children():
		c.queue_free()
	_add_active_order()
	var active := GameState.active_job
	if active != "":
		var j: Dictionary = TradeData.JOBS[active]
		var card := _job_card(active, Art.NEON_CYAN)
		var head := _label("YOUR JOB  ·  from %s" % TradeData.town_name(j["town"]), 15, Art.NEON_CYAN.lightened(0.3))
		card.get_child(0).get_child(0).add_child(head)
		card.get_child(0).get_child(0).move_child(head, 0)
		var drop := _button("DROP", func() -> void: GameState.drop_job(); Sfx.play("ui_click"))
		drop.custom_minimum_size = Vector2(130, BUTTON_H)
		card.get_child(0).add_child(drop)
		_jobs_box.add_child(card)
	var posted := GameState.jobs_posted()
	_jobs_box.add_child(_label("%s's board: one job at a time, paid when you arrive." % _town["trader"], 16, TEXT.darkened(0.15)))
	if posted.is_empty():
		_jobs_box.add_child(_label("No work posted here right now.", 18, TEXT.darkened(0.3)))
	for id in posted:
		if id == active:
			continue
		var card := _job_card(id, _town["accent"])
		var take := _button("TAKE JOB" if active == "" else "SWAP", func() -> void: GameState.take_job(id); Sfx.play("ui_click"))
		take.custom_minimum_size = Vector2(130, BUTTON_H)
		card.get_child(0).add_child(take)
		_jobs_box.add_child(card)
	_add_posted_orders()


## The order from the west you've taken, at the top of the JOBS tab in every town
## (with HAND OVER where it can be handed over).
func _add_active_order() -> void:
	var active := GameState.active_order
	if active != "":
		var o: Dictionary = TradeData.ORDERS[active]
		var card := _order_card(active, Art.NEON_MAGENTA)
		var col := card.get_child(0).get_child(0)
		var top := _label("YOUR ORDER  ·  for %s in %s" % [TradeData.TOWNS[o["town"]]["trader"], TradeData.town_name(o["town"])], 15, Art.NEON_MAGENTA.lightened(0.3))
		col.add_child(top)
		col.move_child(top, 0)
		var buttons := VBoxContainer.new()
		card.get_child(0).add_child(buttons)
		if GameState.can_deliver_order():
			var hand := _button("HAND OVER", func() -> void:
				var done := GameState.deliver_order()
				if not done.is_empty():
					Sfx.play("ui_buy"))
			hand.custom_minimum_size = Vector2(150, BUTTON_H)
			buttons.add_child(hand)
		var drop := _button("DROP", func() -> void: GameState.drop_order(); Sfx.play("ui_click"))
		drop.custom_minimum_size = Vector2(150, BUTTON_H)
		buttons.add_child(drop)
		_jobs_box.add_child(card)


## Orders from the west a zone 2 town posts (in the Boilerback only), under its jobs.
func _add_posted_orders() -> void:
	if GameState.zone() != 2:
		return
	var active := GameState.active_order
	_jobs_box.add_child(_label("ORDERS FROM THE WEST", 20, Art.BRASS.lightened(0.2)))
	if not GameState.is_boilerback():
		var note := _label("%s has work for whoever can drive the Road Home, and Hinge watches it. Come back in the Boilerback." % _town["trader"], 16, TEXT.darkened(0.2))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_jobs_box.add_child(note)
		return
	_jobs_box.add_child(_label("Goods from zone 1, brought back over the Road Home. One order at a time.", 16, TEXT.darkened(0.15)))
	for id in GameState.orders_posted():
		if id == active:
			continue
		var card := _order_card(id, _town["accent"])
		var take := _button("TAKE ORDER" if active == "" else "SWAP", func() -> void: GameState.take_order(id); Sfx.play("ui_click"))
		take.custom_minimum_size = Vector2(150, BUTTON_H)
		card.get_child(0).add_child(take)
		_jobs_box.add_child(card)


## An order as a card: the crates wanted, where they're cheapest, how many are
## aboard, the reward and the trader's line. Like _job_card.
func _order_card(id: String, ring: Color) -> PanelContainer:
	var o: Dictionary = TradeData.ORDERS[id]
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.06, 0.05, 0.75)
	st.border_color = ring.darkened(0.2)
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	st.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var good: String = o["good"]
	var good_name := String(TradeData.GOODS[good]["name"])
	col.add_child(_label("Bring %d crates of %s to %s" % [int(o["count"]), good_name.to_lower(), TradeData.town_name(o["town"])], 21, TEXT))
	col.add_child(_label("Cheapest in %s  ·  aboard %d / %d  ·  +%d XMR" % [TradeData.town_name(TradeData.maker_of(good)), mini(GameState.crates_of(good), int(o["count"])), int(o["count"]), int(o["reward"])], 16, Art.BRASS.lightened(0.25)))
	var quote := _label("\"%s\"" % o["line"], 15, ring.lerp(TEXT, 0.5))
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(quote)
	return panel


## A job as a card: what to do, on which road, the reward and the trader's line.
## Returns the panel; its HBox (child 0) holds the text column, then room for a button.
func _job_card(id: String, ring: Color) -> PanelContainer:
	var j: Dictionary = TradeData.JOBS[id]
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.06, 0.05, 0.75)
	st.border_color = ring.darkened(0.2)
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	st.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	col.add_child(_label(String(j["text"]), 21, TEXT))
	col.add_child(_label("On %s  ·  +%d XMR" % [GameState.job_road_name(id), int(j["reward"])], 16, Art.BRASS.lightened(0.25)))
	var quote := _label("\"%s\"" % j["line"], 15, ring.lerp(TEXT, 0.5))
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(quote)
	return panel


## Gearjaw: the story, the readiness check (what the road will test) and the button.
func _build_east_road(road_id: String) -> VBoxContainer:
	var road: Dictionary = TradeData.SIDE_ROADS[road_id]
	var w := VBoxContainer.new()
	w.add_theme_constant_override("separation", 10)
	w.add_child(_label(String(road["name"]).to_upper(), 24, Art.RUSTBORN_RED.lightened(0.35)))
	var story := _label("The only road east runs straight through Gearjaw, the Rustborn fortress. Warlord Hinge has put a price on your car, and his land-train Old Mother guards the Sunrise Gate. Nobody has come back that way in twenty years.", 16, TEXT.darkened(0.1))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.add_child(story)
	# The readiness check; once Gearjaw is broken it makes room for the Sunrise Gate.
	var checks := VBoxContainer.new()
	checks.add_theme_constant_override("separation", 10)
	checks.visible = not GameState.zone2_open()
	w.add_child(checks)
	checks.add_child(_label("WHAT THE ROAD WILL TEST", 18, Art.BRASS.lightened(0.2)))
	for check in TradeData.GEARJAW_CHECKS:
		var l := _label("", 18, TEXT)
		checks.add_child(l)
		_east_checks.append(l)
	_east_verdict = _label("", 18, TEXT)
	_east_verdict.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	checks.add_child(_east_verdict)
	_east_note = _label("", 16, Art.NEON_MAGENTA.lightened(0.3))
	_east_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.add_child(_east_note)
	_east_button = _button("DRIVE TO GEARJAW", func() -> void:
		GameState.selected_road = road_id
		get_tree().change_scene_to_file(road["scene"]))
	_east_button.custom_minimum_size = Vector2(0, 72)
	_east_button.add_theme_font_size_override("font_size", 26)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	w.add_child(buttons)
	_east_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_east_button)
	# Once Gearjaw is broken: on through the Sunrise Gate into zone 2 (one-way for now).
	if GameState.zone2_open():
		_east_button.text = "GEARJAW AGAIN"
		var through := _button("THROUGH THE\nSUNRISE GATE", func() -> void:
			GameState.map_origin = TradeData.ENTRY_NODE
			get_tree().change_scene_to_file(MAP_SCENE))
		through.custom_minimum_size = Vector2(0, 72)
		through.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		through.add_theme_font_size_override("font_size", 22)
		buttons.add_child(through)
		var warn := _label("Past the Sunrise Gate lies an open map of new towns. The only way back is the Road Home from Holdfast Dam, and Hinge watches it: you need the Boilerback for that. Zone 1 goods only fetch normal prices out there.", 15, Art.NEON_MAGENTA.lightened(0.3))
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.add_child(warn)
	return w


func _refresh_east_road() -> void:
	if _east_box == null:
		return
	var road_id: String = GameState.side_roads_here()[0]
	var ready := 0
	for i in TradeData.GEARJAW_CHECKS.size():
		var check: Array = TradeData.GEARJAW_CHECKS[i]
		var have := GameState.upgrade_level(String(check[0]))
		var ok := have >= int(check[1])
		if ok:
			ready += 1
		var l := _east_checks[i]
		l.text = "%s  %s: level %d of %d recommended" % ["✓" if ok else "✗", check[2], have, int(check[1])]
		l.add_theme_color_override("font_color", Art.NEON_CYAN.lightened(0.3) if ok else Art.RUSTBORN_RED.lightened(0.4))
	var all_ready := ready == TradeData.GEARJAW_CHECKS.size()
	var rockets := "" if GameState.owns_special("rockets") else "  Rockets are strongly recommended against Old Mother."
	_east_verdict.text = ("\"Hinge is waiting.\"" if all_ready else "\"You'll need a better car. Or a lot of luck.\"") + rockets
	var unlocked := GameState.side_road_unlocked(road_id)
	_east_button.disabled = not unlocked
	if not unlocked:
		_east_note.text = "Nobody will tell you the way yet. Drive the whole loop once first."
	elif GameState.has_trophy("old_mother"):
		_east_note.text = "You broke Gearjaw once. Hinge has rebuilt Old Mother. (Win again: 150 XMR)"
	else:
		_east_note.text = "First win: 600 XMR and Old Mother's skull for your bonnet. Scrap is kept if you lose."


func _road_panel() -> Control:
	var box := _panel(270)
	box.add_child(_label("GARAGE", 26, TEXT))
	_armour_label = _label("", 20, TEXT)
	box.add_child(_armour_label)
	_armour_bar = ProgressBar.new()
	_armour_bar.max_value = GameState.max_health()
	_armour_bar.show_percentage = false
	_armour_bar.custom_minimum_size = Vector2(0, 22)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0, 0, 0, 0.5)
	bar_bg.border_color = Art.BRASS
	bar_bg.set_border_width_all(2)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Art.RUSTBORN_RED.lightened(0.2)
	_armour_bar.add_theme_stylebox_override("background", bar_bg)
	_armour_bar.add_theme_stylebox_override("fill", bar_fill)
	box.add_child(_armour_bar)
	_repair_button = _button("REPAIR", func() -> void: GameState.repair(); Sfx.play("repair"))
	box.add_child(_repair_button)

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	_road_job = _label("", 15, Art.NEON_CYAN.lightened(0.3))
	_road_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_road_job)

	if GameState.zone() == 2:
		# Zone 2: an open map instead of the fixed loop.
		box.add_child(_label("THE ROAD ON", 22, TEXT))
		var hint := _label("Pick a road on the map. Every road out here is hard.", 16, TEXT.darkened(0.1))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(hint)
		var heat_text := _zone2_heat_text()
		if heat_text != "":
			var heat_label := _label(heat_text, 15, Art.RUSTBORN_RED.lightened(0.35))
			heat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(heat_label)
		var open_map := _button("OPEN THE MAP", func() -> void: get_tree().change_scene_to_file(MAP_SCENE))
		open_map.custom_minimum_size = Vector2(0, 84)
		open_map.add_theme_font_size_override("font_size", 28)
		box.add_child(open_map)
		return box.get_parent()
	var road := GameState.current_road()
	box.add_child(_label("THE ROAD ON", 22, TEXT))
	var where := _label("%s\nto %s" % [road["name"], TradeData.town_name(road["to"])], 18, TEXT.darkened(0.1))
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(where)
	if GameState.heat > 0:
		var h := GameState.heat_info()
		var heat_label := _label("HEAT %d: %s\n%s Enemies tougher, rewards +%d%%." % [GameState.heat, String(h["name"]).to_upper(), h["desc"], int(round((float(h["reward"]) - 1.0) * 100.0))], 16, Art.RUSTBORN_RED.lightened(0.35))
		heat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(heat_label)
	if road["scene"] != "":
		var drive := _button("DRIVE ON", func() -> void: get_tree().change_scene_to_file(road["scene"]))
		drive.custom_minimum_size = Vector2(0, 84)
		drive.add_theme_font_size_override("font_size", 30)
		box.add_child(drive)
	else:
		var note := _label("This road isn't built yet.", 16, Art.NEON_MAGENTA.lightened(0.3))
		box.add_child(note)
		var skip := _button("SKIP ROAD\n(prototype)", _skip_road)
		skip.add_theme_font_size_override("font_size", 18)
		box.add_child(skip)
	return box.get_parent()


## The taken job, if any, and where it counts.
func _road_job_text() -> String:
	var lines: Array[String] = []
	var id := GameState.active_job
	if id != "":
		var j: Dictionary = TradeData.JOBS[id]
		lines.append("JOB: %s (+%d XMR) on %s" % [j["text"], int(j["reward"]), GameState.job_road_name(id)])
	var oid := GameState.active_order
	if oid != "":
		var o: Dictionary = TradeData.ORDERS[oid]
		lines.append("ORDER: %d %s for %s (%d aboard)" % [int(o["count"]), String(TradeData.GOODS[o["good"]]["name"]).to_lower(), TradeData.town_name(o["town"]), GameState.crates_of(o["good"])])
	return "\n".join(lines)


## Zone 2 Heat and this round's towns (the Boilerback only; empty before it).
func _zone2_heat_text() -> String:
	if not GameState.is_boilerback():
		return ""
	var lines: Array[String] = []
	if GameState.zone2_heat > 0:
		var h := GameState.zone2_heat_info()
		lines.append("HEAT %d: %s. Enemies tougher, roads faster, rewards +%d%%." % [GameState.zone2_heat, String(h["name"]).to_upper(), int(round((float(h["reward"]) - 1.0) * 100.0))])
	if GameState.zone2_heat < TradeData.ZONE2_HEAT.size() - 1:
		var still: Array[String] = []
		for t in TradeData.ZONE2_TOWNS:
			if not GameState.round_towns.has(t):
				still.append(TradeData.town_name(t))
		lines.append("Heat %d after %s." % [GameState.zone2_heat + 1, " and ".join(still) if still.size() <= 2 else "all three towns"])
	return "\n".join(lines)


func _skip_road() -> void:
	GameState.skip_road()
	get_tree().reload_current_scene()


# --- Refresh ----------------------------------------------------------------

func _refresh() -> void:
	_xmr_label.text = "%d XMR" % GameState.xmr
	_cargo_label.text = "Cargo %d / %d crates" % [GameState.cargo_count(), GameState.cargo_slots]
	for good_id in _rows:
		var row: Dictionary = _rows[good_id]
		(row["have"] as Label).text = "× %d" % GameState.crates_of(good_id)
		(row["buy"] as Button).disabled = not GameState.can_buy(good_id)
		(row["sell"] as Button).disabled = GameState.crates_of(good_id) <= 0
	_scrap_label.text = "Scrap: %d  (%d XMR each, any town)" % [GameState.scrap, TradeData.SCRAP_PRICE]
	for id in _special_rows:
		var srow: Dictionary = _special_rows[id]
		var sb := srow["button"] as Button
		var equipped: bool = GameState.equipped_special == id
		(srow["state"] as Label).text = "ON CAR" if equipped else ""
		if equipped:
			sb.text = "EQUIPPED"
			sb.disabled = true
		elif GameState.owns_special(id):
			sb.text = "EQUIP"
			sb.disabled = false
		else:
			sb.text = "BUY  %d XMR" % int(TradeData.SPECIALS[id]["price"])
			sb.disabled = not GameState.can_buy_special(id)
	if _deal_button != null:
		var missing := GameState.boilerback_missing()
		_deal_missing.text = "" if missing.is_empty() else "Still needed: " + ", ".join(missing)
		_deal_button.disabled = not GameState.can_take_boilerback()
	for id in _upgrade_rows:
		var row: Dictionary = _upgrade_rows[id]
		var fits := GameState.upgrade_available(id)
		for key in ["name", "level", "buy"]:
			(row[key] as Control).visible = fits
		var lvl := GameState.upgrade_level(id)
		var top := GameState.upgrade_max_level(id)
		(row["level"] as Label).text = "●".repeat(lvl) + "○".repeat(top - lvl)
		var price := GameState.upgrade_price(id)
		var b := row["buy"] as Button
		b.text = "MAX" if price < 0 else "BUY  %d XMR" % price
		b.disabled = not GameState.can_buy_upgrade(id)
	_scrap_button.disabled = GameState.scrap <= 0
	var all_value := GameState.sell_all_value()
	_sell_all_button.text = "SELL ALL  +%d" % all_value if all_value > 0 else "SELL ALL"
	_sell_all_button.disabled = all_value <= 0
	_tribute_row.visible = GameState.tribute_ready
	if GameState.tribute_ready:
		var good: String = TradeData.GOODS[GameState.tribute_good()]["name"]
		var full := not GameState.can_take_tribute()
		_tribute_label.text = "Tribute for the Gearbreaker: 1 free crate of %s.%s" % [good, "  Make room on the car first." if full else ""]
		_tribute_button.disabled = full
	_refresh_east_road()
	_refresh_jobs()
	if _road_job != null:
		_road_job.text = _road_job_text()
		_road_job.visible = _road_job.text != ""
	# Max first: a ProgressBar clamps the value to the current max (a new armour plate showed as damage).
	_armour_bar.max_value = GameState.max_health()
	_armour_bar.value = GameState.car_health
	_armour_label.text = "Armour %d / %d" % [int(GameState.car_health), int(GameState.max_health())]
	var cost := GameState.repair_cost()
	_repair_button.text = "REPAIR  %d XMR" % cost if cost > 0 else "REPAIRED"
	_repair_button.disabled = cost <= 0 or GameState.xmr <= 0


# --- Arrival summary --------------------------------------------------------

func _show_arrival() -> void:
	var a := GameState.last_arrival
	var lines: Array[String] = []
	if a.get("skipped", false):
		lines.append("You took the road \"%s\" (prototype skip: no mission yet)." % a["road"])
	else:
		lines.append("You made it through \"%s\"." % a["road"])
		var stars := int(a.get("stars", 0))
		lines.append("Stars: %d / 3     Time: %d:%02d" % [stars, int(a.get("time", 0.0)) / 60, int(a.get("time", 0.0)) % 60])
		lines.append("Scrap collected: +%d     XMR bonus: +%d" % [int(a.get("scrap", 0)), int(a.get("xmr_bonus", 0))])
		var lost: Array = a.get("crates_lost", [])
		if lost.is_empty():
			lines.append("All crates arrived in one piece.")
		else:
			var names: Array[String] = []
			for good in lost:
				names.append(TradeData.GOODS[good]["name"])
			lines.append("Crates broken on the road: %d (%s)" % [lost.size(), ", ".join(names)])
	var job: Dictionary = a.get("job", {})
	if not job.is_empty() and TradeData.JOBS.has(String(job["id"])):
		var jt := String(TradeData.JOBS[job["id"]]["text"])
		if job.get("done", false):
			lines.append("JOB DONE: %s. +%d XMR." % [jt, int(job["reward"])])
		else:
			lines.append("Job not done: %s. It's still yours: try again next time." % jt)
	var order: Dictionary = a.get("order", {})
	if not order.is_empty() and TradeData.ORDERS.has(String(order["id"])):
		var o: Dictionary = TradeData.ORDERS[order["id"]]
		lines.append("ORDER DELIVERED: %d crates of %s for %s. +%d XMR." % [int(o["count"]), String(TradeData.GOODS[o["good"]]["name"]).to_lower(), _town["trader"], int(order["reward"])])
	elif GameState.active_order != "" and TradeData.ORDERS[GameState.active_order]["town"] == GameState.town:
		lines.append("%s's order needs more crates of %s than you brought." % [_town["trader"], String(TradeData.GOODS[TradeData.ORDERS[GameState.active_order]["good"]]["name"]).to_lower()])
	if a.get("favour", false):
		var favour_line: String = (_town.get("favour_by_road", {}) as Dictionary).get(String(a.get("road_id", "")), _town["favour"])
		lines.append("%s: \"%s\"" % [_town["trader"], favour_line])
	if a.get("grudge_up", false):
		var g := GameState.hinge_grudge_info()
		lines.append("HINGE'S GRUDGE %d: you beat him home, and he's rebuilding. Next time: %s, with %s." % [GameState.hinge_grudge, g["name"], g["adds"]])
		if String(g["line"]) != "":
			lines.append("%s: \"%s\"" % [_town["trader"], g["line"]])
	elif String(a.get("road_id", "")) == "road_home":
		lines.append("%s: \"Back from past the gate! With Hinge on your tail, I hear. That man never could let go of an engine, love.\"" % _town["trader"])
	if String(a.get("trophy", "")) == "old_mother":
		lines.append("You broke Gearjaw! Old Mother's skull is bolted to your bonnet.")
	if a.get("tribute", false) and a.get("favour", false):
		lines.append("From now on %s pays you tribute: a free crate of %s waits at the market." % [_town["name"], TradeData.GOODS[GameState.tribute_good()]["name"]])
	elif a.get("tribute", false):
		lines.append("%s: \"%s\" A free crate of %s waits at the market." % [_town["trader"], _town["tribute"], TradeData.GOODS[GameState.tribute_good()]["name"]])
	if a.get("zone2_heat_up", false):
		var h2 := GameState.zone2_heat_info()
		lines.append("You've been to all three towns in the Boilerback. HEAT %d (%s): %s Enemies are tougher and the roads faster from now on, rewards +%d%%." % [GameState.zone2_heat, h2["name"], h2["desc"], int(round((float(h2["reward"]) - 1.0) * 100.0))])
	if a.get("heat_up", false):
		var h := GameState.heat_info()
		lines.append("You closed the loop. HEAT %d (%s): %s Enemies are tougher from now on, rewards +%d%%." % [GameState.heat, h["name"], h["desc"], int(round((float(h["reward"]) - 1.0) * 100.0))])
	_show_message("WELCOME TO %s" % _town["name"].to_upper(), lines, "TO THE MARKET", func() -> void: GameState.clear_arrival())


## A message over the town screen; `on_ok` runs when it's closed.
func _show_message(title: String, lines: Array[String], button_text: String, on_ok: Callable) -> void:
	_popup = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.08, 0.07, 0.97)
	style.border_color = _town["accent"]
	style.set_border_width_all(3)
	style.set_content_margin_all(28)
	_popup.add_theme_stylebox_override("panel", style)
	_popup.custom_minimum_size = Vector2(620, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_popup.add_child(box)
	box.add_child(_label(title, 32, _town["accent"]))
	for line in lines:
		var l := _label(line, 20, TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
	var popup := _popup
	var ok := _button(button_text, func() -> void:
		popup.queue_free()
		on_ok.call())
	box.add_child(ok)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	add_child(center)
	center.add_child(_popup)
	_popup.tree_exited.connect(func() -> void:
		dim.queue_free()
		center.queue_free())


# --- Helpers ----------------------------------------------------------------

func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110, BUTTON_H)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(on_press)
	return b


## A dark panel with padding; returns the inner VBox (its parent is the panel).
func _panel(width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Art.BRASS.darkened(0.3)
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	if width > 0.0:
		panel.custom_minimum_size = Vector2(width, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	return box


func _initials(name: String) -> String:
	var parts := name.split(" ")
	var s := ""
	for p in parts:
		if p.length() > 0:
			s += p[0]
	return s.to_upper()


## Fallback trader portrait (a town without art/portraits): a silhouette in the town's accent colour.
class Portrait extends Control:
	var accent := Color.WHITE
	var initials := ""

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.42)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		draw_circle(c + Vector2(0, size.y * 0.62), size.y * 0.45, accent.darkened(0.45))   # shoulders
		draw_circle(c, size.y * 0.24, accent.darkened(0.2))                               # head
		draw_arc(c, size.y * 0.24, 0, TAU, 32, accent.lightened(0.3), 3.0)
		var font := ThemeDB.fallback_font
		draw_string(font, c + Vector2(-60, 12), initials, HORIZONTAL_ALIGNMENT_CENTER, 120, 32, Color(1, 1, 1, 0.9))
