extends SceneTree
## Headless test of the orders from the west (TradeData.ORDERS, GameState orders):
##   godot --headless --path . -s tools/orders_test.gd
## Which orders a zone 2 town posts (none in the old car or in zone 1), a whole
## fetch trip (take the order, the Road Home, crates in zone 1, back over the
## Spillway, handed over on arrival), too few crates, the board refilling,
## saving, and the JOBS tab (TAKE ORDER, HAND OVER).
## Restores the player's save afterwards.

var _gs: Node
var _save_backup := ""
var _failures: Array[String] = []
var _f := 0


func _initialize() -> void:
	_gs = root.get_node("GameState")
	if FileAccess.file_exists(_gs.save_path()):
		_save_backup = FileAccess.get_file_as_string(_gs.save_path())


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures.append(what)


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_test_board()
		_test_trip()
		_test_short()
		_test_refill()
		_test_saving()
		_boilerback_game()
		_gs.town = "rustcradle"
		_gs.cargo = {"jerky": 4}
		change_scene_to_file("res://scenes/town.tscn")
	elif _f == 5:
		current_scene._show_tab(3)
	elif _f == 7:
		_test_take_on_screen()
	elif _f == 9:
		_test_hand_over_on_screen()
		_end()
		return true
	return false


func _boilerback_game() -> void:
	_gs.new_game(false)
	_gs.trophies.append("old_mother")
	_gs.car_model = "boilerback"
	_gs.cargo_slots = 6


## A won road from the current town (or map pin) along `map_road`.
func _drive(map_road: String, from: String, cargo: Dictionary) -> void:
	_gs.select_map_road(map_road, from)
	_gs.complete_road({"scrap": 0, "xmr_bonus": 0, "stars": 1, "time": 80.0, "car_health": 50.0,
		"cargo": cargo, "crates_lost": [], "kills": {}, "armour_share": 0.5})


func _test_board() -> void:
	_gs.new_game(false)
	_gs.town = "holdfast_dam"
	_check(_gs.orders_posted().is_empty(), "no orders in the old car (the Road Home is shut)")
	_boilerback_game()
	_check(_gs.orders_posted("holdfast_dam") == ["hd_water", "hd_jerky"], "Holdfast posts its 2 orders (%s)" % [_gs.orders_posted("holdfast_dam")])
	_check(_gs.orders_posted("cinder_cross").is_empty(), "zone 1 towns post no orders")
	for id in TradeData.ORDERS:
		var o: Dictionary = TradeData.ORDERS[id]
		_check(TradeData.zone_of(o["town"]) == 2 and TradeData.good_zone(o["good"]) == 1 and TradeData.maker_of(o["good"]) != "", "order %s: a zone 2 town wants a zone 1 good" % id)


func _test_trip() -> void:
	_boilerback_game()
	_gs.town = "holdfast_dam"
	_gs.take_order("hd_water")
	_check(_gs.active_order == "hd_water" and not _gs.can_deliver_order(), "order taken, nothing aboard yet")
	_drive("road_home", "holdfast_dam", {})
	_check(_gs.town == "cinder_cross" and _gs.active_order == "hd_water", "home in Cinder Cross, the order still taken")
	_gs.cargo = {"water": 4, "jerky": 1}   # bought in Sump City
	var xmr_before: int = _gs.xmr
	_gs.town = "cinder_cross"
	_drive("spillway", TradeData.ENTRY_NODE, {"water": 4, "jerky": 1})
	var order: Dictionary = _gs.last_arrival.get("order", {})
	_check(_gs.town == "holdfast_dam" and order.get("id", "") == "hd_water", "handed over on arrival in Holdfast (%s)" % [order])
	_check(_gs.xmr == xmr_before + 420 and _gs.crates_of("water") == 0 and _gs.crates_of("jerky") == 1, "paid 420 XMR, the water's gone, the rest stays (xmr +%d)" % (_gs.xmr - xmr_before))
	_check(_gs.active_order == "" and _gs.orders_done.has("hd_water"), "the order is done")
	_check(_gs.orders_posted("holdfast_dam") == ["hd_jerky"], "the board shows the other order")


func _test_short() -> void:
	_boilerback_game()
	_gs.town = "holdfast_dam"
	_gs.take_order("hd_jerky")
	_gs.town = "cinder_cross"
	_drive("spillway", TradeData.ENTRY_NODE, {"jerky": 3})
	_check(_gs.last_arrival.get("order", {}).is_empty() and _gs.active_order == "hd_jerky" and _gs.crates_of("jerky") == 3, "3 of 4 crates: not handed over, the order stays")
	_gs.town = "rustcradle"
	_gs.cargo = {"jerky": 4}
	_check(not _gs.can_deliver_order(), "the crates only count in the order's own town")


func _test_refill() -> void:
	_boilerback_game()
	_gs.orders_done.append_array(["rc_jerky", "rc_chips", "hd_water"])
	_check(_gs.orders_posted("rustcradle") == ["rc_jerky", "rc_chips"], "every Rustcradle order done: the board starts again")
	_check(not _gs.orders_done.has("rc_jerky") and _gs.orders_done.has("hd_water"), "only Rustcradle's done orders are forgotten")


func _test_saving() -> void:
	_boilerback_game()
	_gs.take_order("lv_chips")
	_gs.orders_done.append("lv_water")
	_gs.hinge_grudge = 2
	_gs.save_game()
	_gs.active_order = ""
	_gs.orders_done.clear()
	_gs.hinge_grudge = 0
	_gs.load_game()
	_check(_gs.active_order == "lv_chips" and _gs.orders_done == ["lv_water"], "the order and the done ones are saved")
	_check(_gs.hinge_grudge == 2, "Hinge's grudge is saved too")


func _button(text: String) -> Button:
	for b in current_scene.find_children("*", "Button", true, false):
		if (b as Button).text == text and (b as Button).is_visible_in_tree():
			return b
	return null


func _test_take_on_screen() -> void:
	var take := _button("TAKE ORDER")
	_check(take != null, "Rustcradle's JOBS tab shows TAKE ORDER")
	if take != null:
		take.pressed.emit()
		_check(_gs.active_order == "rc_jerky", "pressing it takes Gristle's first order (%s)" % _gs.active_order)


func _test_hand_over_on_screen() -> void:
	var hand := _button("HAND OVER")
	_check(hand != null, "with 4 jerky aboard in Rustcradle: HAND OVER")
	if hand != null:
		var before: int = _gs.xmr
		hand.pressed.emit()
		_check(_gs.active_order == "" and _gs.xmr == before + 320 and _gs.crates_of("jerky") == 0, "handed over: +320 XMR, the jerky's gone")


func _end() -> void:
	if _save_backup != "":
		var f := FileAccess.open(_gs.save_path(), FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	elif FileAccess.file_exists(_gs.save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_gs.save_path()))
	print("\norders: %s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED: %s" % [_failures.size(), ", ".join(_failures)]))
