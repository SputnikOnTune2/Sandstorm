extends Node
## Autoload "GameState": the player's progress between scenes (XMR, scrap,
## cargo, current town, car armour), saved on the device in one of SLOTS save
## slots. The slot last played is remembered in SETTINGS_PATH.

signal changed

## Number of save slots offered in the menu.
const SLOTS := 3
## The single save file of older builds; moved into slot 1 on first start.
const LEGACY_SAVE_PATH := "user://savegame.json"
const SETTINGS_PATH := "user://settings.json"
const START_XMR := 100
const CARGO_SLOTS := 4
const BASE_HEALTH := 100.0
## One crate breaks for every this much damage taken during a mission.
const DAMAGE_PER_BROKEN_CRATE := 40.0

var xmr: int = START_XMR
var scrap: int = 0
var cargo: Dictionary = {}          # good id -> crates
var cargo_slots: int = CARGO_SLOTS
var town: String = TradeData.START_TOWN
var car_health: float = BASE_HEALTH
## Upgrade id -> level bought (see TradeData.UPGRADES).
var upgrades: Dictionary = {}
## Special weapons owned, and the one on the car (see TradeData.SPECIALS).
var owned_specials: Array[String] = ["steam"]
var equipped_special: String = "steam"
var best_stars: Dictionary = {}     # road town id -> best stars
## Heat: +1 for every finished lap of the loop (see TradeData.HEAT).
var heat: int = 0
## Trophies won (e.g. "old_mother" for beating Gearjaw); shown on the car.
var trophies: Array[String] = []
## A free crate of the town's product waits at the market (the saviour's tribute).
var tribute_ready: bool = false
## Zone 2 towns whose favour you've done (their first arrival); they pay tribute after that.
var favours: Array[String] = []
## The road chosen in town: "" = the loop road, a TradeData.SIDE_ROADS id, or a
## TradeData.MAP_ROADS id (zone 2). Not saved.
var selected_road: String = ""
## Where a map road is driven from: "" = the current town, or a map pin such as
## the Sunrise Gate (entering zone 2 from Cinder Cross). Not saved.
var map_origin: String = ""
## Summary of the last road, shown once on arrival (empty = nothing to show).
var last_arrival: Dictionary = {}
## Zone 2 Heat (TradeData.ZONE2_HEAT): +1 per round of all three zone 2 towns
## in the Boilerback, up to 3. Separate from zone 1's `heat`.
var zone2_heat: int = 0
## Zone 2 towns reached in the Boilerback since the last round was completed.
var round_towns: Array[String] = []
## The car: "old" (the zone 1 buggy) or "boilerback" (built at Rustcradle).
var car_model: String = "old"
## The job taken from a town's job board (TradeData.JOBS id, "" = none). One at a time.
var active_job: String = ""
## Jobs finished in the current cycle of their town's board (they come back once
## every job of that town is done).
var jobs_done: Array[String] = []
## The order from the west taken in a zone 2 town (TradeData.ORDERS id, "" = none).
## One at a time, besides the road job.
var active_order: String = ""
## Orders delivered in the current cycle of their town's board.
var orders_done: Array[String] = []
## Hinge's grudge (TradeData.HINGE_GRUDGE): +1 every time you win the Road Home,
## up to the top. The Tender comes back with one more trick each time.
var hinge_grudge: int = 0
## The save slot being played (1..SLOTS).
var slot: int = 1


func _ready() -> void:
	_migrate_legacy_save()
	slot = _read_last_slot()
	load_game()


# --- Save slots -----------------------------------------------------------------

func slot_path(n: int) -> String:
	return "user://save_%d.json" % n


## The file of the slot being played.
func save_path() -> String:
	return slot_path(slot)


func slot_exists(n: int) -> bool:
	return FileAccess.file_exists(slot_path(n))


## Makes slot n the one being played (and remembered for CONTINUE). Does not
## load it: call load_game() or new_game() after.
func select_slot(n: int) -> void:
	slot = clampi(n, 1, SLOTS)
	GraphicsSettings.save_setting("last_slot", slot)   # keeps the other settings (graphics)


## Plays slot n: loads it, or starts a new game there if it is empty.
func play_slot(n: int) -> void:
	select_slot(n)
	if not load_game():
		new_game()


## Short summary of a slot for the menu; empty if the slot is free or unreadable.
func slot_info(n: int) -> Dictionary:
	if not slot_exists(n):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(slot_path(n)))
	if not (data is Dictionary):
		return {"damaged": true}
	var t: String = data.get("town", TradeData.START_TOWN)
	var stars := 0
	var bs = data.get("best_stars", {})
	if bs is Dictionary:
		for k in bs:
			stars += int(bs[k])
	return {
		"town": t if TradeData.TOWNS.has(t) else TradeData.START_TOWN,
		"xmr": int(data.get("xmr", START_XMR)),
		"heat": int(data.get("zone2_heat", 0)) if TradeData.zone_of(t if TradeData.TOWNS.has(t) else TradeData.START_TOWN) == 2 else int(data.get("heat", 0)),
		"stars": stars,
		"trophies": (data.get("trophies", []) as Array).size(),
		"saved_at": int(data.get("saved_at", 0)),
	}


## Deletes slot n's save. Deleting the slot being played also resets the
## progress in memory (unsaved), so nothing of it is written back.
func delete_slot(n: int) -> void:
	if slot_exists(n):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(n)))
	if n == slot:
		new_game(false)


func _read_last_slot() -> int:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return 1
	var data = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if data is Dictionary:
		return clampi(int(data.get("last_slot", 1)), 1, SLOTS)
	return 1


func _migrate_legacy_save() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	if not slot_exists(1):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(LEGACY_SAVE_PATH), ProjectSettings.globalize_path(slot_path(1)))
	else:
		push_warning("Old save file left in place: slot 1 is already used.")


func new_game(save := true) -> void:
	xmr = START_XMR
	scrap = 0
	cargo = {}
	cargo_slots = CARGO_SLOTS
	town = TradeData.START_TOWN
	car_health = BASE_HEALTH
	upgrades = {}
	owned_specials = ["steam"]
	equipped_special = "steam"
	best_stars = {}
	heat = 0
	trophies = []
	tribute_ready = false
	favours = []
	zone2_heat = 0
	round_towns = []
	car_model = "old"
	active_job = ""
	jobs_done = []
	active_order = ""
	orders_done = []
	hinge_grudge = 0
	selected_road = ""
	map_origin = ""
	last_arrival = {}
	if save:
		save_game()
	changed.emit()


func has_save() -> bool:
	return slot_exists(slot)


func save_game() -> void:
	var data := {
		"version": 1, "xmr": xmr, "scrap": scrap, "cargo": cargo, "cargo_slots": cargo_slots,
		"town": town, "car_health": car_health, "upgrades": upgrades, "owned_specials": owned_specials, "equipped_special": equipped_special, "best_stars": best_stars, "heat": heat, "trophies": trophies, "tribute_ready": tribute_ready, "favours": favours, "last_arrival": last_arrival, "car_model": car_model, "zone2_heat": zone2_heat, "round_towns": round_towns,
		"active_job": active_job, "jobs_done": jobs_done,
		"active_order": active_order, "orders_done": orders_done,
		"hinge_grudge": hinge_grudge,
		"saved_at": int(Time.get_unix_time_from_system()),
	}
	var f := FileAccess.open(save_path(), FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the game: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(data))


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(save_path(), FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary):
		push_warning("Save file is damaged; starting a new game.")
		return false
	xmr = int(data.get("xmr", START_XMR))
	scrap = int(data.get("scrap", 0))
	cargo = {}
	var saved_cargo: Dictionary = data.get("cargo", {})
	for good in saved_cargo:
		if TradeData.GOODS.has(good) and int(saved_cargo[good]) > 0:
			cargo[good] = int(saved_cargo[good])
	car_model = "boilerback" if String(data.get("car_model", "old")) == "boilerback" else "old"
	zone2_heat = clampi(int(data.get("zone2_heat", 0)), 0, TradeData.ZONE2_HEAT.size() - 1)
	round_towns = []
	for t in data.get("round_towns", []):
		if TradeData.ZONE2_TOWNS.has(String(t)) and not round_towns.has(String(t)):
			round_towns.append(String(t))
	upgrades = {}
	var saved_upgrades: Dictionary = data.get("upgrades", {})
	for id in saved_upgrades:
		if TradeData.UPGRADES.has(id):
			upgrades[id] = clampi(int(saved_upgrades[id]), 0, upgrade_max_level(id))
	cargo_slots = CARGO_SLOTS + upgrade_level("racks")
	owned_specials = ["steam"]
	for id in data.get("owned_specials", []):
		if TradeData.SPECIALS.has(id) and not owned_specials.has(id):
			owned_specials.append(id)
	var eq: String = data.get("equipped_special", "steam")
	equipped_special = eq if owned_specials.has(eq) else "steam"
	var saved_town: String = data.get("town", TradeData.START_TOWN)
	town = saved_town if TradeData.TOWNS.has(saved_town) else TradeData.START_TOWN
	car_health = clampf(float(data.get("car_health", max_health())), 1.0, max_health())
	best_stars = data.get("best_stars", {})
	heat = clampi(int(data.get("heat", 0)), 0, TradeData.MAX_HEAT)
	trophies = []
	for t in data.get("trophies", []):
		trophies.append(String(t))
	tribute_ready = bool(data.get("tribute_ready", false))
	favours = []
	for t in data.get("favours", []):
		favours.append(String(t))
	active_job = String(data.get("active_job", ""))
	if not TradeData.JOBS.has(active_job):
		active_job = ""
	jobs_done = []
	for id in data.get("jobs_done", []):
		if TradeData.JOBS.has(String(id)) and not jobs_done.has(String(id)):
			jobs_done.append(String(id))
	hinge_grudge = clampi(int(data.get("hinge_grudge", 0)), 0, TradeData.HINGE_GRUDGE.size() - 1)
	active_order = String(data.get("active_order", ""))
	if not TradeData.ORDERS.has(active_order):
		active_order = ""
	orders_done = []
	for id in data.get("orders_done", []):
		if TradeData.ORDERS.has(String(id)) and not orders_done.has(String(id)):
			orders_done.append(String(id))
	selected_road = ""
	map_origin = ""
	last_arrival = data.get("last_arrival", {})
	changed.emit()
	return true


# --- Trading -----------------------------------------------------------------

func cargo_count() -> int:
	var n := 0
	for good in cargo:
		n += int(cargo[good])
	return n


func crates_of(good_id: String) -> int:
	return int(cargo.get(good_id, 0))


func can_buy(good_id: String) -> bool:
	return cargo_count() < cargo_slots and xmr >= TradeData.price(town, good_id)


func buy(good_id: String) -> bool:
	if not can_buy(good_id):
		return false
	xmr -= TradeData.price(town, good_id)
	cargo[good_id] = crates_of(good_id) + 1
	_changed()
	return true


func sell(good_id: String) -> bool:
	if crates_of(good_id) <= 0:
		return false
	xmr += TradeData.price(town, good_id)
	cargo[good_id] = crates_of(good_id) - 1
	if cargo[good_id] <= 0:
		cargo.erase(good_id)
	_changed()
	return true


func sell_scrap() -> int:
	var earned := scrap * TradeData.SCRAP_PRICE
	xmr += earned
	scrap = 0
	_changed()
	return earned


## XMR that SELL ALL would bring here: every crate at this town's price, plus the scrap.
func sell_all_value() -> int:
	var total := scrap * TradeData.SCRAP_PRICE
	for good_id in cargo:
		total += crates_of(good_id) * TradeData.price(town, good_id)
	return total


## Sells every crate on the car and all the scrap. Returns the XMR earned.
func sell_all() -> int:
	var earned := sell_all_value()
	xmr += earned
	cargo = {}
	scrap = 0
	_changed()
	return earned


## XMR for a full repair.
func repair_cost() -> int:
	return int(ceil((max_health() - car_health) * TradeData.REPAIR_PRICE))


## Repairs as much as the player can afford. Returns the XMR spent.
func repair() -> int:
	var points := minf(max_health() - car_health, floor(xmr / TradeData.REPAIR_PRICE))
	if points <= 0.0:
		return 0
	var cost := int(ceil(points * TradeData.REPAIR_PRICE))
	xmr -= cost
	car_health = minf(car_health + points, max_health())
	_changed()
	return cost


# --- Upgrades ----------------------------------------------------------------

func max_health() -> float:
	return BASE_HEALTH + TradeData.ARMOUR_PER_LEVEL * upgrade_level("armour")


func upgrade_level(id: String) -> int:
	return int(upgrades.get(id, 0))


## Whether this upgrade fits the car (Spikes and the Boiler: the Boilerback only).
func upgrade_available(id: String) -> bool:
	var car_only := String(TradeData.UPGRADES[id].get("car", ""))
	return car_only == "" or car_only == car_model


## Prices of every level on this car: the Boilerback takes 3 more of the old lines.
func upgrade_prices(id: String) -> Array:
	if not upgrade_available(id):
		return []
	var up: Dictionary = TradeData.UPGRADES[id]
	var prices: Array = (up["prices"] as Array).duplicate()
	if is_boilerback():
		prices.append_array(up.get("boilerback_prices", []))
	return prices


func upgrade_max_level(id: String) -> int:
	return upgrade_prices(id).size()


## XMR for the next level, or -1 if it's maxed out.
func upgrade_price(id: String) -> int:
	var level := upgrade_level(id)
	var prices := upgrade_prices(id)
	return int(prices[level]) if level < prices.size() else -1


func can_buy_upgrade(id: String) -> bool:
	var price := upgrade_price(id)
	return price >= 0 and xmr >= price


func buy_upgrade(id: String) -> bool:
	if not can_buy_upgrade(id):
		return false
	xmr -= upgrade_price(id)
	upgrades[id] = upgrade_level(id) + 1
	match id:
		"armour":
			car_health += TradeData.ARMOUR_PER_LEVEL   # the new plates come undamaged
		"racks":
			cargo_slots = CARGO_SLOTS + upgrade_level("racks")
	_changed()
	return true


func owns_special(id: String) -> bool:
	return owned_specials.has(id)


func can_buy_special(id: String) -> bool:
	return not owns_special(id) and xmr >= int(TradeData.SPECIALS[id]["price"])


## Buy a special weapon (and put it on the car).
func buy_special(id: String) -> bool:
	if not can_buy_special(id):
		return false
	xmr -= int(TradeData.SPECIALS[id]["price"])
	owned_specials.append(id)
	equipped_special = id
	_changed()
	return true


## Put an owned special weapon on the car (the other one comes off).
func equip_special(id: String) -> bool:
	if not owns_special(id) or equipped_special == id:
		return false
	equipped_special = id
	_changed()
	return true


## Special weapon level as it counts: levels 4-6 count half (SPECIAL_LATE_LEVEL_FACTOR).
func special_power() -> float:
	var steam := upgrade_level("steam")
	return minf(steam, 3) + maxf(steam - 3, 0) * TradeData.SPECIAL_LATE_LEVEL_FACTOR


## Apply the bought upgrades to a car that's already in the scene tree.
func apply_upgrades(car: Car) -> void:
	car.max_health = max_health()
	car.set_spikes(upgrade_level("spikes"))
	car.boost_drain /= 1.0 + TradeData.BOILER_PER_LEVEL * upgrade_level("boiler")
	var engine := upgrade_level("engine")
	car.accel *= 1.0 + TradeData.ENGINE_SPEED_PER_LEVEL * engine
	car.boost_accel *= 1.0 + TradeData.ENGINE_SPEED_PER_LEVEL * engine
	car.boost_regen *= 1.0 + TradeData.ENGINE_REGEN_PER_LEVEL * engine
	car.weapons.gun_damage *= 1.0 + TradeData.GUN_DAMAGE_PER_LEVEL * upgrade_level("gun")
	var steam := special_power()
	car.weapons.special_cooldown *= 1.0 - TradeData.STEAM_COOLDOWN_PER_LEVEL * steam
	car.weapons.special_radius += TradeData.STEAM_RADIUS_PER_LEVEL * steam
	car.weapons.rocket_splash_radius += TradeData.ROCKET_SPLASH_PER_LEVEL * steam
	car.weapons.special_kind = equipped_special
	car.visuals.set_upgrade_look(upgrades, equipped_special, trophies, car_model)


# --- The Boilerback ----------------------------------------------------------------

func is_boilerback() -> bool:
	return car_model == "boilerback"


## Zone 2 towns visited so far (their favours done).
func zone2_towns_visited() -> int:
	var n := 0
	for t in TradeData.ZONE2_TOWNS:
		if favours.has(t):
			n += 1
	return n


## Gristle offers the deal here (Rustcradle, still in the old car).
func boilerback_offered() -> bool:
	return not is_boilerback() and town == String(TradeData.BOILERBACK["town"])


## The deal is open: all three zone 2 towns visited.
func boilerback_unlocked() -> bool:
	return zone2_towns_visited() >= TradeData.ZONE2_TOWNS.size()


## What's still missing for the deal (empty when it can be made).
func boilerback_missing() -> Array[String]:
	var missing: Array[String] = []
	if not boilerback_unlocked():
		missing.append("visit all three towns (%d / %d)" % [zone2_towns_visited(), TradeData.ZONE2_TOWNS.size()])
	var cost := int(TradeData.BOILERBACK["xmr"])
	if xmr < cost:
		missing.append("%d XMR more" % (cost - xmr))
	var crates: Dictionary = TradeData.BOILERBACK["crates"]
	for good in crates:
		var short := int(crates[good]) - crates_of(good)
		if short > 0:
			missing.append("%d more %s" % [short, String(TradeData.GOODS[good]["name"]).to_lower()])
	return missing


func can_take_boilerback() -> bool:
	return boilerback_offered() and boilerback_missing().is_empty()


## The recycling deal: the old car, the XMR and the crates go; the Boilerback
## comes with the four old lines at the start level, Spikes 1, no racks (4 crates)
## and fresh armour. One-way.
func take_boilerback() -> bool:
	if not can_take_boilerback():
		return false
	xmr -= int(TradeData.BOILERBACK["xmr"])
	var crates: Dictionary = TradeData.BOILERBACK["crates"]
	for good in crates:
		cargo[good] = crates_of(good) - int(crates[good])
		if cargo[good] <= 0:
			cargo.erase(good)
	car_model = "boilerback"
	var start := int(TradeData.BOILERBACK["start_level"])
	for id in ["armour", "engine", "gun", "steam"]:
		upgrades[id] = maxi(upgrade_level(id), start)
	upgrades["racks"] = 0
	upgrades["spikes"] = 1
	upgrades["boiler"] = 0
	cargo_slots = CARGO_SLOTS
	car_health = max_health()
	round_towns = [town]   # zone 2 Heat counts rounds from here
	_changed()
	return true


# --- Roads -------------------------------------------------------------------

## The road being driven: the chosen side road, or the loop road from this town.
func current_road() -> Dictionary:
	if selected_road != "" and TradeData.SIDE_ROADS.has(selected_road):
		var side: Dictionary = TradeData.SIDE_ROADS[selected_road].duplicate()
		if side["to"] == "":
			side["to"] = town   # back where you set off from
		return side
	if selected_road != "" and TradeData.MAP_ROADS.has(selected_road):
		var from := map_start()
		var r := TradeData.map_road_info(selected_road, from)
		return {"from": from, "to": TradeData.map_road_end(selected_road, from), "name": r["name"], "scene": r["scene"],
			"from_name": TradeData.town_name(from), "key": TradeData.map_road_key(selected_road, from)}
	return TradeData.ROADS[town]


## The key of the road being driven: best stars and jobs are kept per key (the
## town id for a loop road, the side road's id, a map road key per direction).
func current_road_key() -> String:
	return String(current_road().get("key", selected_road if selected_road != "" else town))


## The zone the player is in (1 or 2).
func zone() -> int:
	return TradeData.zone_of(town)


## The map pin a zone 2 road starts from: the Sunrise Gate when entering from
## zone 1, otherwise the town you're in.
func map_start() -> String:
	return map_origin if map_origin != "" else town


## Zone 2 is open once Gearjaw is broken.
func zone2_open() -> bool:
	return has_trophy(TradeData.SAVIOUR_TROPHY)


## A map road can be driven from `from` now: it's built that way, and the car
## it needs ("needs": "boilerback", the Road Home) is the one you have.
func map_road_open(id: String, from: String) -> bool:
	return TradeData.map_road_built(id, from) and map_road_lock(id) == ""


## Why a built map road is still shut ("" if it isn't).
func map_road_lock(id: String) -> String:
	if String(TradeData.MAP_ROADS[id].get("needs", "")) == "boilerback" and not is_boilerback():
		return "Hinge is alive and waits past the Sunrise Gate. Only the Boilerback outruns him: get it from Gristle first."
	return ""


## Choose a map road to drive next (from the map screen).
func select_map_road(id: String, from: String) -> void:
	selected_road = id
	map_origin = "" if from == town else from


## Prototype: zone 2 isn't finished, so a player in Holdfast can go back to
## Cinder Cross without a road (the real way back is Later: fetch missions).
func prototype_back_to_zone1() -> void:
	town = TradeData.START_TOWN
	tribute_ready = false
	selected_road = ""
	map_origin = ""
	last_arrival = {}
	_changed()


## Side roads that start in this town (ids).
func side_roads_here() -> Array[String]:
	var ids: Array[String] = []
	for id in TradeData.SIDE_ROADS:
		if (TradeData.SIDE_ROADS[id]["from"] as Array).has(town):
			ids.append(id)
	return ids


func side_road_unlocked(id: String) -> bool:
	return heat >= int(TradeData.SIDE_ROADS[id]["min_heat"])


func has_trophy(id: String) -> bool:
	return trophies.has(id)


# --- Tribute -----------------------------------------------------------------

## The towns call you their saviour once you've broken Gearjaw.
func is_saviour() -> bool:
	return has_trophy(TradeData.SAVIOUR_TROPHY)


## The good the current town pays its tribute in (what it makes).
func tribute_good() -> String:
	return TradeData.TOWNS[town]["makes"]


func can_take_tribute() -> bool:
	return tribute_ready and cargo_count() < cargo_slots


## Load the free crate onto the car. One per visit.
func take_tribute() -> bool:
	if not can_take_tribute():
		return false
	var good := tribute_good()
	cargo[good] = crates_of(good) + 1
	tribute_ready = false
	_changed()
	return true


## On arrival in a town: a new tribute waits (an untaken one from the last town is gone).
## Zone 1 towns pay the Gearbreaker; zone 2 towns pay once you've done their favour.
func _arrive_tribute() -> bool:
	tribute_ready = favours.has(town) if zone() == 2 else is_saviour()
	return tribute_ready


## First arrival in a zone 2 town: the road there was its favour. True if it's new.
func _arrive_favour() -> bool:
	if zone() != 2 or favours.has(town):
		return false
	favours.append(town)
	return true


## Break `count` random crates in `goods` (weighted by how many of each good
## there are). Returns the good ids that broke.
static func break_crates(goods: Dictionary, count: int) -> Array[String]:
	var broken: Array[String] = []
	for i in count:
		var total := 0
		for good in goods:
			total += int(goods[good])
		if total == 0:
			break
		var pick := randi() % total
		for good in goods.keys():
			pick -= int(goods[good])
			if pick < 0:
				goods[good] = int(goods[good]) - 1
				if goods[good] <= 0:
					goods.erase(good)
				broken.append(good)
				break
	return broken


## Called when a road's mission is won. `result`: scrap, xmr_bonus, stars,
## time, car_health, cargo (what's left), crates_lost (good ids).
func complete_road(result: Dictionary) -> void:
	var road := current_road()
	var from := town
	var road_key := current_road_key()   # best stars per road (and direction)
	scrap += int(result.get("scrap", 0))
	xmr += int(result.get("xmr_bonus", 0))
	car_health = clampf(float(result.get("car_health", car_health)), 1.0, max_health())
	cargo = result.get("cargo", cargo)
	var stars := int(result.get("stars", 0))
	best_stars[road_key] = maxi(int(best_stars.get(road_key, 0)), stars)
	var trophy := String(result.get("trophy", ""))
	var new_trophy := trophy != "" and not trophies.has(trophy)
	if new_trophy:
		trophies.append(trophy)
	var on_loop := selected_road == ""
	var road_id := selected_road
	selected_road = ""
	map_origin = ""
	town = road["to"]
	var job := _check_job(road_key, result)
	var order := _deliver_order()
	var grudge_up := _grudge_up(road_key)
	var favour := _arrive_favour()
	last_arrival = {
		"road": road["name"], "road_id": road_id, "from": from, "scrap": int(result.get("scrap", 0)),
		"xmr_bonus": int(result.get("xmr_bonus", 0)), "stars": stars,
		"time": float(result.get("time", 0.0)), "crates_lost": result.get("crates_lost", []),
		"heat_up": _lap_finished() if on_loop else false,
		"zone2_heat_up": _round_progress(),
		"trophy": trophy if new_trophy else "",
		"favour": favour,
		"tribute": _arrive_tribute(),
		"job": job,
		"order": order,
		"grudge_up": grudge_up,
	}
	_changed()


# --- Job board ------------------------------------------------------------------
# Each town posts jobs for the roads out of it (TradeData.JOBS): optional goals
# on a road you drive anyway, paid on arrival. Take one at a time; it counts the
# next time you win its road, and stays taken (try again) until it's done or dropped.

## How many jobs a town's board shows at once.
const JOBS_POSTED := 3


## The jobs on a town's board: the first JOBS_POSTED of its jobs that aren't done
## in this cycle and whose road can be driven from here now.
func jobs_posted(town_id: String = town) -> Array[String]:
	var open: Array[String] = []
	var all_done := true
	for id in TradeData.JOBS:
		var j: Dictionary = TradeData.JOBS[id]
		if j["town"] != town_id or not job_road_open(id):
			continue
		if not jobs_done.has(id):
			all_done = false
			if open.size() < JOBS_POSTED:
				open.append(id)
	if all_done and _clear_done_jobs(town_id):   # every job here done: the board fills up again
		return jobs_posted(town_id)
	return open


## Forgets this town's finished jobs; false if there were none.
func _clear_done_jobs(town_id: String) -> bool:
	var before := jobs_done.size()
	jobs_done.assign(jobs_done.filter(func(id: String) -> bool: return TradeData.JOBS[id]["town"] != town_id))
	return jobs_done.size() != before


## Can the job's road be driven from its town now?
func job_road_open(id: String) -> bool:
	var j: Dictionary = TradeData.JOBS[id]
	var road: String = j["road"]
	var from: String = j["town"]
	if TradeData.ROADS.has(road):
		return road == from
	if TradeData.SIDE_ROADS.has(road):
		return side_road_unlocked(road) and (TradeData.SIDE_ROADS[road]["from"] as Array).has(from)
	for map_id in TradeData.MAP_ROADS:
		if TradeData.map_road_key(map_id, from) == road and TradeData.map_roads_from(from).has(map_id):
			return map_road_open(map_id, from)
	return false


## The name of the road a job is on, as driven from its town.
func job_road_name(id: String) -> String:
	var j: Dictionary = TradeData.JOBS[id]
	var road: String = j["road"]
	if TradeData.ROADS.has(road):
		return String(TradeData.ROADS[road]["name"]).get_slice(": ", 1)
	if TradeData.SIDE_ROADS.has(road):
		return String(TradeData.SIDE_ROADS[road]["name"]).get_slice(": ", 1)
	var map_id := road.trim_suffix("_back")
	if TradeData.MAP_ROADS.has(map_id):
		return String(TradeData.map_road_info(map_id, j["town"])["name"])
	return road


func take_job(id: String) -> void:
	if TradeData.JOBS.has(id):
		active_job = id
		_changed()


func drop_job() -> void:
	active_job = ""
	_changed()


## Is the active job for the road being driven? (The mission HUD shows it then.)
func job_on_road(road_key: String) -> bool:
	return active_job != "" and TradeData.JOBS[active_job]["road"] == road_key


## Progress of the active job's count during a road ("3 / 6"), or "".
func job_progress(kills: Dictionary) -> String:
	if active_job == "":
		return ""
	var goal: Dictionary = TradeData.JOBS[active_job]["goal"]
	if goal.has("kills"):
		return "%d / %d" % [mini(int(kills.get(goal["kills"], 0)), int(goal["count"])), int(goal["count"])]
	return ""


## On a won road: is the active job for it, and was it done? Pays the reward.
## Returns {} if the job wasn't for this road, else {id, done, reward}.
func _check_job(road_key: String, result: Dictionary) -> Dictionary:
	if not job_on_road(road_key):
		return {}
	var id := active_job
	var done := job_goal_met(TradeData.JOBS[id]["goal"], result)
	var reward := int(TradeData.JOBS[id]["reward"])
	if done:
		xmr += reward
		active_job = ""
		if not jobs_done.has(id):
			jobs_done.append(id)
	return {"id": id, "done": done, "reward": reward}


# --- Hinge's grudge ------------------------------------------------------------

## Beating Hinge home makes him angrier: +1 grudge on a won Road Home (until the
## top). True if it went up.
func _grudge_up(road_key: String) -> bool:
	if road_key != "road_home" or hinge_grudge >= TradeData.HINGE_GRUDGE.size() - 1:
		return false
	hinge_grudge += 1
	return true


## The Tender at the current grudge: {name, adds, line}.
func hinge_grudge_info() -> Dictionary:
	return TradeData.HINGE_GRUDGE[clampi(hinge_grudge, 0, TradeData.HINGE_GRUDGE.size() - 1)]


# --- Orders from the west -------------------------------------------------------
# Zone 2 towns order goods only zone 1 makes (TradeData.ORDERS). One order at a
# time, besides the road job. Only in the Boilerback (the Road Home is the way
# back west). Handed over when you arrive in its town with the crates.

## How many orders a zone 2 town shows at once.
const ORDERS_POSTED := 2


## The orders on a town's board: none in zone 1 or in the old car; otherwise its
## first ORDERS_POSTED not delivered in this cycle (all delivered: they're back).
func orders_posted(town_id: String = town) -> Array[String]:
	var open: Array[String] = []
	if not is_boilerback() or TradeData.zone_of(town_id) != 2:
		return open
	var all_done := true
	for id in TradeData.ORDERS:
		if TradeData.ORDERS[id]["town"] != town_id:
			continue
		if not orders_done.has(id):
			all_done = false
			if open.size() < ORDERS_POSTED:
				open.append(id)
	if all_done:
		var before := orders_done.size()
		orders_done.assign(orders_done.filter(func(id: String) -> bool: return TradeData.ORDERS[id]["town"] != town_id))
		if orders_done.size() != before:
			return orders_posted(town_id)
	return open


func take_order(id: String) -> void:
	if TradeData.ORDERS.has(id):
		active_order = id
		_changed()


func drop_order() -> void:
	active_order = ""
	_changed()


## Can the active order be handed over here, now?
func can_deliver_order() -> bool:
	if active_order == "":
		return false
	var o: Dictionary = TradeData.ORDERS[active_order]
	return town == String(o["town"]) and crates_of(o["good"]) >= int(o["count"])


## Hand the order's crates over and get paid. Returns {id, reward}, or {} if it can't.
func deliver_order() -> Dictionary:
	var result := _deliver_order()
	if not result.is_empty():
		_changed()
	return result


func _deliver_order() -> Dictionary:
	if not can_deliver_order():
		return {}
	var id := active_order
	var o: Dictionary = TradeData.ORDERS[id]
	var good: String = o["good"]
	cargo[good] = crates_of(good) - int(o["count"])
	if int(cargo[good]) <= 0:
		cargo.erase(good)
	var reward := int(o["reward"])
	xmr += reward
	active_order = ""
	if not orders_done.has(id):
		orders_done.append(id)
	return {"id": id, "reward": reward}


## A job's goal against a won road's result (Mission._finish's complete_road
## data: kills, time, armour, stars, cargo, crates_lost).
static func job_goal_met(goal: Dictionary, result: Dictionary) -> bool:
	if goal.has("kills"):
		var kills: Dictionary = result.get("kills", {})
		return int(kills.get(goal["kills"], 0)) >= int(goal["count"])
	if goal.has("under"):
		return float(result.get("time", 1e9)) < float(goal["under"])
	if goal.has("armour"):
		return float(result.get("armour_share", 0.0)) >= float(goal["armour"])
	if goal.has("stars"):
		return int(result.get("stars", 0)) >= int(goal["stars"])
	if goal.has("deliver"):   # N crates of a good arrive, and not one crate broke on the way
		var cargo_after: Dictionary = result.get("cargo", {})
		return int(cargo_after.get(goal["deliver"], 0)) >= int(goal["count"]) and (result.get("crates_lost", []) as Array).is_empty()
	return false


## A lost road: keep the scrap collected on it (the town and cargo stay as they were).
func keep_scrap(amount: int) -> void:
	if amount <= 0:
		return
	scrap += amount
	_changed()


## Prototype: travel along a road that has no mission yet.
func skip_road() -> void:
	var road := current_road()
	last_arrival = {"road": road["name"], "from": town, "skipped": true}
	town = road["to"]
	last_arrival["heat_up"] = _lap_finished()
	last_arrival["tribute"] = _arrive_tribute()
	_changed()


## After arriving in a town: back in the start town means a lap of the loop is
## done, and Heat goes up (until the top). Returns true if it went up.
func _lap_finished() -> bool:
	if town != TradeData.START_TOWN or heat >= TradeData.MAX_HEAT:
		return false
	heat += 1
	return true


## The current Heat level's multipliers ({health, damage, reward, name, desc}).
## Zone 2: the Boilerback reached a town. A round is done once all three zone 2
## towns are in it; then zone 2 Heat goes up (until the top). True if it went up.
func _round_progress() -> bool:
	if not is_boilerback() or zone() != 2:
		return false
	if not round_towns.has(town):
		round_towns.append(town)
	if round_towns.size() < TradeData.ZONE2_TOWNS.size():
		return false
	round_towns = []
	if zone2_heat >= TradeData.ZONE2_HEAT.size() - 1:
		return false
	zone2_heat += 1
	return true


func zone2_heat_info() -> Dictionary:
	return TradeData.ZONE2_HEAT[clampi(zone2_heat, 0, TradeData.ZONE2_HEAT.size() - 1)]


func heat_info() -> Dictionary:
	return TradeData.HEAT[clampi(heat, 0, TradeData.MAX_HEAT)]


func clear_arrival() -> void:
	last_arrival = {}
	_changed()


func _changed() -> void:
	save_game()
	changed.emit()
