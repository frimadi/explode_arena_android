extends Node2D
# Bomb Arena - prototipe 1
# Fitur: arena grid, joystick virtual (kiri bawah), tombol bom, ledakan plus,
# batu hancur + item, detonator, nyawa + respawn (item reset), musuh bot.
# Keyboard (tes di laptop): panah = gerak, Spasi = bom, E = detonator.

const TILE := 56
const COLS := 25   # harus ganjil
const ROWS := 17   # harus ganjil
const MID_X := 12  # (COLS - 1) / 2
const MID_Y := 8   # (ROWS - 1) / 2
const GRID_ORIGIN := Vector2.ZERO
const OBSTACLE_RATIO := 0.14   # porsi rintangan permanen di dalam arena
const BLOCK_CHANCE := 0.55     # peluang sel kosong jadi batu hancur
const SCREEN_W := 1280.0
const SCREEN_H := 720.0

# bentuk rintangan permanen (acak, dicek agar tidak menutup jalan)
const SHAPES := [
	[Vector2i(0, 0)],
	[Vector2i(0, 0), Vector2i(1, 0)],
	[Vector2i(0, 0), Vector2i(0, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
]

const PLAYER_HALF := 20.0
const PLAYER_SPEED := 230.0
const ENEMY_SPEED := 90.0
const FUSE := 2.5
const FUSE_DETONATOR := 7.0
const FLAME_TIME := 0.45
const START_LIVES := 3
const START_BOMBS := 1
const START_RANGE := 2
const ENEMY_COUNT := 6
const ITEM_CHANCE := 0.4
const INVULN_TIME := 2.0

const JOY_CENTER := Vector2(110, 590)
const JOY_RADIUS := 80.0
const BOMB_BTN := Vector2(1150, 580)
const BOMB_BTN_R := 72.0
const DET_BTN := Vector2(1150, 430)
const DET_BTN_R := 50.0

enum State { PLAYING, OVER, WIN }
enum Item { BOMB, RANGE, DETONATOR }

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var grid: Array = []
var bombs: Array = []
var flames: Array = []
var items: Array = []
var enemies: Array = []

var state: int = State.PLAYING
var player_pos := Vector2.ZERO
var lives := START_LIVES
var invuln := 0.0
var max_bombs := START_BOMBS
var bomb_range := START_RANGE
var has_detonator := false
var kills := 0

var joy_touch := -1
var joy_vec := Vector2.ZERO
var clock := 0.0

var map_seed := 0
var cam: Camera2D
var ui: Node2D


func _ready() -> void:
	randomize()
	cam = Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = COLS * TILE
	cam.limit_bottom = ROWS * TILE
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 10.0
	add_child(cam)
	cam.make_current()
	# lapisan UI: joystick, tombol, dan HUD tetap diam di layar
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Node2D.new()
	layer.add_child(ui)
	ui.draw.connect(_draw_ui)
	reset()


# ---------- Setup ----------

func reset(new_seed: int = -1) -> void:
	map_seed = (randi() & 0x7fffffff) if new_seed < 0 else new_seed
	generate_map(map_seed)

	bombs.clear()
	flames.clear()
	items.clear()
	player_pos = cell_center(Vector2i(1, 1))
	lives = START_LIVES
	max_bombs = START_BOMBS
	bomb_range = START_RANGE
	has_detonator = false
	invuln = 0.0
	kills = 0
	joy_touch = -1
	joy_vec = Vector2.ZERO
	state = State.PLAYING
	if cam != null:
		cam.position = player_pos
		cam.reset_smoothing()


# Peta ditentukan sepenuhnya oleh seed (nanti seed ini yang dikirim lewat Bluetooth).
func generate_map(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	grid.clear()
	enemies.clear()
	for y in ROWS:
		var row: Array = []
		for x in COLS:
			row.append(1 if (x == 0 or y == 0 or x == COLS - 1 or y == ROWS - 1) else 0)
		grid.append(row)

	# 1) rintangan permanen acak, simetris 4 arah, tidak boleh memutus jalan
	var target := int((COLS - 2) * (ROWS - 2) * OBSTACLE_RATIO)
	var placed := 0
	var attempts := 0
	while placed < target and attempts < 400:
		attempts += 1
		var shape: Array = SHAPES[rng.randi() % SHAPES.size()]
		var ax := rng.randi_range(1, MID_X)
		var ay := rng.randi_range(1, MID_Y)
		placed += try_place_piece(shape, ax, ay)

	# 2) batu yang bisa dihancurkan (juga simetris)
	for y in range(1, MID_Y + 1):
		for x in range(1, MID_X + 1):
			if grid[y][x] != 0:
				continue
			if (x == 1 and y == 1) or (x == 2 and y == 1) or (x == 1 and y == 2):
				continue
			if rng.randf() < BLOCK_CHANCE:
				for m in mirrors(Vector2i(x, y)):
					grid[m.y][m.x] = 2

	# 3) musuh, jauh dari titik mulai pemain
	var spawned := 0
	var tries := 0
	while spawned < ENEMY_COUNT and tries < 800:
		tries += 1
		var c := Vector2i(rng.randi_range(1, COLS - 2), rng.randi_range(1, ROWS - 2))
		if grid[c.y][c.x] == 1:
			continue
		if abs(c.x - 1) + abs(c.y - 1) < 12:
			continue
		grid[c.y][c.x] = 0
		# beri ruang gerak: buka batu di sekitar titik muncul musuh
		for d in DIRS:
			for i in range(1, 3):
				var nc: Vector2i = c + d * i
				if grid[nc.y][nc.x] == 1:
					break
				grid[nc.y][nc.x] = 0
		var pos := cell_center(c)
		enemies.append({"pos": pos, "target": pos, "dir": Vector2i.ZERO})
		spawned += 1


func mirrors(c: Vector2i) -> Array:
	return [
		c,
		Vector2i(COLS - 1 - c.x, c.y),
		Vector2i(c.x, ROWS - 1 - c.y),
		Vector2i(COLS - 1 - c.x, ROWS - 1 - c.y),
	]


# Coba pasang satu potongan rintangan. Dibatalkan kalau memutus jalan.
# Mengembalikan jumlah sel rintangan yang bertambah (0 jika gagal).
func try_place_piece(shape: Array, ax: int, ay: int) -> int:
	var cells: Array = []
	for o in shape:
		var x: int = ax + o.x
		var y: int = ay + o.y
		if x < 1 or y < 1 or x > MID_X or y > MID_Y:
			return 0
		if x <= 3 and y <= 3:
			return 0  # area titik mulai pemain harus bebas
		if grid[y][x] != 0:
			return 0
		cells.append(Vector2i(x, y))
	var all: Array = []
	for c in cells:
		for m in mirrors(c):
			if not all.has(m):
				all.append(m)
	for m in all:
		grid[m.y][m.x] = 1
	if not map_is_connected():
		for m in all:
			grid[m.y][m.x] = 0
		return 0
	return all.size()


# Semua sel non-rintangan harus terjangkau dari titik mulai.
# (Batu hancur dianggap bisa dilewati karena bisa dibongkar.)
func map_is_connected() -> bool:
	var total := 0
	for y in ROWS:
		for x in COLS:
			if grid[y][x] != 1:
				total += 1
	var seen := {}
	var stack: Array = [Vector2i(1, 1)]
	seen[Vector2i(1, 1)] = true
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in DIRS:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
				continue
			if grid[n.y][n.x] == 1 or seen.has(n):
				continue
			seen[n] = true
			stack.append(n)
	return seen.size() == total


# ---------- Koordinat ----------

func cell_origin(c: Vector2i) -> Vector2:
	return GRID_ORIGIN + Vector2(c.x * TILE, c.y * TILE)


func cell_center(c: Vector2i) -> Vector2:
	return cell_origin(c) + Vector2(TILE, TILE) * 0.5


func px_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - GRID_ORIGIN.x) / TILE), floori((p.y - GRID_ORIGIN.y) / TILE))


# ---------- Input ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var p := te.position
		if te.pressed:
			if state != State.PLAYING:
				reset()
				return
			if joy_touch == -1 and p.distance_to(JOY_CENTER) <= JOY_RADIUS * 1.6:
				joy_touch = te.index
				update_joy(p)
			elif p.distance_to(BOMB_BTN) <= BOMB_BTN_R * 1.3:
				place_bomb()
			elif has_detonator and p.distance_to(DET_BTN) <= DET_BTN_R * 1.3:
				detonate()
		elif te.index == joy_touch:
			joy_touch = -1
			joy_vec = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == joy_touch:
			update_joy(de.position)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if state != State.PLAYING:
				reset()
			elif ke.keycode == KEY_SPACE:
				place_bomb()
			elif ke.keycode == KEY_E:
				detonate()


func update_joy(p: Vector2) -> void:
	var d := p - JOY_CENTER
	if d.length() < 12.0:
		joy_vec = Vector2.ZERO
	else:
		joy_vec = d.limit_length(JOY_RADIUS) / JOY_RADIUS


# ---------- Loop utama ----------

func _process(delta: float) -> void:
	clock += delta
	if state != State.PLAYING:
		queue_redraw()
		ui.queue_redraw()
		return
	invuln = maxf(invuln - delta, 0.0)

	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if v == Vector2.ZERO:
		v = joy_vec
	if v.length() > 0.0:
		move_player(v * PLAYER_SPEED * delta)

	update_bombs(delta)
	update_flames(delta)
	update_enemies(delta)
	check_pickups()
	check_hits()
	if state == State.PLAYING and enemies.is_empty():
		state = State.WIN
	cam.position = player_pos
	queue_redraw()
	ui.queue_redraw()


# ---------- Pemain ----------

func is_solid_for_player(c: Vector2i) -> bool:
	if grid[c.y][c.x] != 0:
		return true
	for b in bombs:
		if b["cell"] == c and b["solid"]:
			return true
	return false


func box_hits_solid(p: Vector2) -> bool:
	for ox in [-PLAYER_HALF, PLAYER_HALF]:
		for oy in [-PLAYER_HALF, PLAYER_HALF]:
			if is_solid_for_player(px_to_cell(p + Vector2(ox, oy))):
				return true
	return false


func move_player(d: Vector2) -> void:
	if d.x != 0.0:
		var nx := player_pos + Vector2(d.x, 0.0)
		if not box_hits_solid(nx):
			player_pos = nx
		else:
			nudge(true, absf(d.x))
	if d.y != 0.0:
		var ny := player_pos + Vector2(0.0, d.y)
		if not box_hits_solid(ny):
			player_pos = ny
		else:
			nudge(false, absf(d.y))


# Bantu pemain "meluncur" ke tengah lorong saat tersangkut di sudut
func nudge(horizontal: bool, amount: float) -> void:
	var center := cell_center(px_to_cell(player_pos))
	var np := player_pos
	if horizontal:
		np.y = move_toward(player_pos.y, center.y, amount)
	else:
		np.x = move_toward(player_pos.x, center.x, amount)
	if not box_hits_solid(np):
		player_pos = np


func hurt_player() -> void:
	if invuln > 0.0 or state != State.PLAYING:
		return
	lives -= 1
	# item kembali ke awal saat respawn
	max_bombs = START_BOMBS
	bomb_range = START_RANGE
	has_detonator = false
	if lives <= 0:
		state = State.OVER
		return
	player_pos = cell_center(Vector2i(1, 1))
	cam.reset_smoothing()
	invuln = INVULN_TIME


func check_pickups() -> void:
	var pc := px_to_cell(player_pos)
	for i in range(items.size() - 1, -1, -1):
		if items[i]["cell"] == pc:
			match items[i]["type"]:
				Item.BOMB:
					max_bombs += 1
				Item.RANGE:
					bomb_range += 1
				Item.DETONATOR:
					has_detonator = true
			items.remove_at(i)


# ---------- Bom dan ledakan ----------

func place_bomb() -> void:
	if state != State.PLAYING:
		return
	var c := px_to_cell(player_pos)
	for b in bombs:
		if b["cell"] == c:
			return
	if bombs.size() >= max_bombs:
		return
	var fuse := FUSE_DETONATOR if has_detonator else FUSE
	bombs.append({"cell": c, "t": fuse, "range": bomb_range, "solid": false})


func detonate() -> void:
	for b in bombs:
		b["t"] = 0.0


func update_bombs(delta: float) -> void:
	var prect := Rect2(player_pos - Vector2(PLAYER_HALF, PLAYER_HALF), Vector2(PLAYER_HALF * 2.0, PLAYER_HALF * 2.0))
	for b in bombs:
		b["t"] -= delta
		if not b["solid"]:
			var rect := Rect2(cell_origin(b["cell"]), Vector2(TILE, TILE))
			if not rect.intersects(prect):
				b["solid"] = true
	var again := true
	while again:
		again = false
		for b in bombs:
			if b["t"] <= 0.0:
				explode(b)
				again = true
				break


func explode(b: Dictionary) -> void:
	bombs.erase(b)
	var origin: Vector2i = b["cell"]
	var cells: Array = [origin]
	for d in DIRS:
		for i in range(1, int(b["range"]) + 1):
			var c: Vector2i = origin + d * i
			var t: int = grid[c.y][c.x]
			if t == 1:
				break
			cells.append(c)
			if t == 2:
				grid[c.y][c.x] = 0
				maybe_spawn_item(c)
				break
			var hit_bomb := false
			for ob in bombs:
				if ob["cell"] == c:
					ob["t"] = 0.0
					hit_bomb = true
			if hit_bomb:
				break
	flames.append({"cells": cells, "t": FLAME_TIME})


func maybe_spawn_item(c: Vector2i) -> void:
	if randf() < ITEM_CHANCE:
		var pool := [Item.BOMB, Item.BOMB, Item.RANGE, Item.RANGE, Item.DETONATOR]
		items.append({"cell": c, "type": pool.pick_random()})


func update_flames(delta: float) -> void:
	for i in range(flames.size() - 1, -1, -1):
		flames[i]["t"] -= delta
		if flames[i]["t"] <= 0.0:
			flames.remove_at(i)


func check_hits() -> void:
	var pc := px_to_cell(player_pos)
	for f in flames:
		for c in f["cells"]:
			if c == pc:
				hurt_player()
			for i in range(enemies.size() - 1, -1, -1):
				if px_to_cell(enemies[i]["pos"]) == c:
					enemies.remove_at(i)
					kills += 1
	for e in enemies:
		if e["pos"].distance_to(player_pos) < 34.0:
			hurt_player()


# ---------- Musuh ----------

func enemy_can_enter(c: Vector2i) -> bool:
	if grid[c.y][c.x] != 0:
		return false
	for b in bombs:
		if b["cell"] == c:
			return false
	return true


func update_enemies(delta: float) -> void:
	for e in enemies:
		var to_t: Vector2 = e["target"] - e["pos"]
		var step := ENEMY_SPEED * delta
		if to_t.length() <= step:
			e["pos"] = e["target"]
			pick_next(e)
		else:
			e["pos"] += to_t.normalized() * step


func pick_next(e: Dictionary) -> void:
	var here := px_to_cell(e["pos"])
	var options: Array = []
	for d in DIRS:
		if enemy_can_enter(here + d):
			options.append(d)
	if options.is_empty():
		e["dir"] = Vector2i.ZERO
		e["target"] = e["pos"]
		return
	var cur: Vector2i = e["dir"]
	if options.size() > 1:
		options.erase(-cur)
	var next: Vector2i
	if options.has(cur) and randf() < 0.75:
		next = cur
	else:
		next = options.pick_random()
	e["dir"] = next
	e["target"] = cell_center(here + next)


# ---------- Gambar ----------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, Vector2(COLS * TILE, ROWS * TILE)), Color("14202b"))

	# gambar hanya bagian arena yang terlihat di layar
	var view := Rect2(cam.get_screen_center_position() - Vector2(SCREEN_W, SCREEN_H) * 0.5, Vector2(SCREEN_W, SCREEN_H)).grow(TILE)
	var x0 := maxi(0, floori(view.position.x / TILE))
	var x1 := mini(COLS - 1, floori(view.end.x / TILE))
	var y0 := maxi(0, floori(view.position.y / TILE))
	var y1 := mini(ROWS - 1, floori(view.end.y / TILE))

	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var r := Rect2(cell_origin(Vector2i(x, y)), Vector2(TILE, TILE))
			var t: int = grid[y][x]
			if t == 1:
				draw_rect(r, Color("3a4a5c"))
				draw_rect(r.grow(-4), Color("4d6178"))
			elif t == 2:
				draw_rect(r, Color("8b5e34"))
				draw_rect(r.grow(-5), Color("a9743f"))
			else:
				draw_rect(r, Color("22313f") if (x + y) % 2 == 0 else Color("26384a"))

	for it in items:
		var ic := cell_center(it["cell"])
		var col := Color("4cc9f0")
		var label := "B"
		if it["type"] == Item.RANGE:
			col = Color("f72585")
			label = "A"
		elif it["type"] == Item.DETONATOR:
			col = Color("b5179e")
			label = "D"
		draw_circle(ic, 17.0, col)
		draw_string(font, ic + Vector2(-6, 7), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

	for b in bombs:
		var bc := cell_center(b["cell"])
		draw_circle(bc, 18.0 + sin(clock * 10.0) * 2.0, Color("0b0b0b"))
		draw_circle(bc + Vector2(6, -14), 4.0, Color("ff4d00") if b["t"] < 1.0 else Color("ffb703"))

	for f in flames:
		for c in f["cells"]:
			var fr := Rect2(cell_origin(c), Vector2(TILE, TILE)).grow(-4)
			draw_rect(fr, Color("ff7b00"))
			draw_rect(fr.grow(-10), Color("fff3b0"))

	for e in enemies:
		var p: Vector2 = e["pos"]
		draw_circle(p, 20.0, Color("e63946"))
		draw_circle(p + Vector2(-7, -4), 4.0, Color.WHITE)
		draw_circle(p + Vector2(7, -4), 4.0, Color.WHITE)

	var blink := invuln > 0.0 and int(invuln * 10.0) % 2 == 0
	if not blink:
		var pr := Rect2(player_pos - Vector2(PLAYER_HALF, PLAYER_HALF), Vector2(PLAYER_HALF * 2.0, PLAYER_HALF * 2.0))
		draw_rect(pr, Color("fb8500"))
		draw_rect(pr.grow(-4), Color("ffb703"))
		draw_circle(player_pos + Vector2(-7, -3), 3.0, Color("1e2a38"))
		draw_circle(player_pos + Vector2(7, -3), 3.0, Color("1e2a38"))


# UI digambar di CanvasLayer sehingga tidak ikut bergeser bersama kamera
func _draw_ui() -> void:
	var font := ThemeDB.fallback_font
	draw_controls(ui, font)
	draw_hud(ui, font)
	if state != State.PLAYING:
		ui.draw_rect(Rect2(0, 0, SCREEN_W, SCREEN_H), Color(0, 0, 0, 0.6))
		var msg := "MENANG!" if state == State.WIN else "KALAH"
		ui.draw_string(font, Vector2(0, 340), msg, HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 64, Color.WHITE)
		ui.draw_string(font, Vector2(0, 400), "Ketuk layar untuk main lagi", HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W, 28, Color("ffb703"))


func draw_controls(ci: CanvasItem, font: Font) -> void:
	ci.draw_circle(JOY_CENTER, JOY_RADIUS, Color(1, 1, 1, 0.10))
	ci.draw_arc(JOY_CENTER, JOY_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
	ci.draw_circle(JOY_CENTER + joy_vec * JOY_RADIUS * 0.6, 34.0, Color(1, 1, 1, 0.35))

	ci.draw_circle(BOMB_BTN, BOMB_BTN_R, Color(1, 0.72, 0.01, 0.30))
	ci.draw_arc(BOMB_BTN, BOMB_BTN_R, 0.0, TAU, 48, Color(1, 0.72, 0.01, 0.8), 4.0)
	ci.draw_string(font, BOMB_BTN + Vector2(-32, 9), "BOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)

	if has_detonator:
		ci.draw_circle(DET_BTN, DET_BTN_R, Color(0.71, 0.09, 0.62, 0.35))
		ci.draw_arc(DET_BTN, DET_BTN_R, 0.0, TAU, 48, Color(0.71, 0.09, 0.62, 0.9), 4.0)
		ci.draw_string(font, DET_BTN + Vector2(-24, 8), "DET", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)


func draw_hud(ci: CanvasItem, font: Font) -> void:
	ci.draw_rect(Rect2(6, 6, 150, 132), Color(0, 0, 0, 0.35))
	for i in lives:
		ci.draw_circle(Vector2(26 + i * 30, 30), 10.0, Color("e63946"))
	ci.draw_string(font, Vector2(14, 78), "Bom: %d" % max_bombs, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	ci.draw_string(font, Vector2(14, 108), "Api: %d" % bomb_range, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	ci.draw_rect(Rect2(1110, 6, 164, 70), Color(0, 0, 0, 0.35))
	ci.draw_string(font, Vector2(1122, 34), "Musuh: %d" % enemies.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	ci.draw_string(font, Vector2(1122, 62), "Skor: %d" % kills, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
