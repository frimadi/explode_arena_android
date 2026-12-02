extends Node2D
# Bomb Arena - prototipe 2
# Arena luas dengan kamera, rintangan acak simetris, air, bentuk ledakan,
# item (bom, api, detonator, bentuk, tembus, sepatu, perisai, tendang),
# musuh beragam (darah tersembunyi), bar darah pemain, getaran dan suara.
# Keyboard (tes di laptop): panah = gerak, Spasi = bom, E = detonator.

const TILE := 56
const COLS := 25   # harus ganjil
const ROWS := 17   # harus ganjil
const MID_X := 12  # (COLS - 1) / 2
const MID_Y := 8   # (ROWS - 1) / 2
const GRID_ORIGIN := Vector2.ZERO
const OBSTACLE_RATIO := 0.14   # porsi rintangan permanen di dalam arena
const WATER_RATIO := 0.07      # porsi area air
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
# bentuk genangan air (kecil supaya tidak jadi tempat bersembunyi)
const WATER_SHAPES := [
	[Vector2i(0, 0), Vector2i(1, 0)],
	[Vector2i(0, 0), Vector2i(0, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
]

# --- pemain ---
const PLAYER_HALF := 20.0
const PLAYER_SPEED := 230.0
const PLAYER_MAX_HP := 100
const FLAME_DMG := 40
const HIT_INVULN := 1.0       # kebal sebentar setelah terkena serangan
const INVULN_TIME := 2.0      # kebal setelah respawn
const SPEED_STEP := 0.18      # tambahan kecepatan per sepatu
const MAX_SPEED_LV := 3
const START_LIVES := 3
const START_BOMBS := 1
const START_RANGE := 2

# --- bom ---
const FUSE := 2.5
const FUSE_DETONATOR := 7.0
const FLAME_TIME := 0.45
const SLIDE_SPEED := 7.0      # kecepatan bom meluncur (sel per detik)
const ITEM_CHANCE := 0.4
const ENEMY_DROP_CHANCE := 0.3

# --- musuh ---
const ENEMY_COUNT := 6
const ENEMY_ORDER := ["wander", "wander", "runner", "chaser", "bomber", "tank"]
const CHASE_RANGE := 10
const CHASE_DEPTH := 14

# --- kontrol di layar ---
const JOY_CENTER := Vector2(110, 590)
const JOY_RADIUS := 80.0
const BOMB_BTN := Vector2(1150, 580)
const BOMB_BTN_R := 72.0
const DET_BTN := Vector2(1150, 430)
const DET_BTN_R := 50.0

const SHAKE_DECAY := 30.0

enum State { PLAYING, OVER, WIN }
enum Item { BOMB, RANGE, DETONATOR, SHAPE_H, SHAPE_V, SHAPE_SQ, PIERCE, SPEED, SHIELD, KICK }
enum Shape { PLUS, HORIZ, VERT, SQUARE }

const SHAPE_NAMES := ["Plus", "Horizontal", "Vertikal", "Kotak"]
const SHAPE_GLYPHS := ["+", "-", "|", "o"]
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

# jenis musuh: darah (tersembunyi), kecepatan, kerusakan sentuhan, ukuran, warna
var enemy_types := {
	"wander": {"hp": 1, "speed": 90.0, "dmg": 15, "radius": 20.0, "color": Color("e63946")},
	"runner": {"hp": 1, "speed": 160.0, "dmg": 15, "radius": 16.0, "color": Color("ffd166")},
	"chaser": {"hp": 2, "speed": 105.0, "dmg": 20, "radius": 20.0, "color": Color("9d4edd")},
	"bomber": {"hp": 2, "speed": 80.0, "dmg": 15, "radius": 20.0, "color": Color("2a9d8f")},
	"tank": {"hp": 4, "speed": 55.0, "dmg": 30, "radius": 25.0, "color": Color("495867")},
}

var grid: Array = []      # 0 kosong, 1 rintangan permanen, 2 batu hancur, 3 air
var bombs: Array = []
var flames: Array = []
var items: Array = []
var enemies: Array = []

var state: int = State.PLAYING
var player_pos := Vector2.ZERO
var player_hp := PLAYER_MAX_HP
var lives := START_LIVES
var invuln := 0.0
var max_bombs := START_BOMBS
var bomb_range := START_RANGE
var has_detonator := false
var blast_shape: int = Shape.PLUS
var can_pierce := false
var speed_lv := 0
var has_shield := false
var can_kick := false
var kills := 0

var joy_touch := -1
var joy_vec := Vector2.ZERO
var clock := 0.0
var shake := 0.0

var map_seed := 0
var cam: Camera2D
var ui: Node2D

var sfx := {}
var sfx_players: Array = []
var sfx_index := 0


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
	setup_audio()
	reset()


# ---------- Setup ----------

func reset_items() -> void:
	max_bombs = START_BOMBS
	bomb_range = START_RANGE
	has_detonator = false
	blast_shape = Shape.PLUS
	can_pierce = false
	speed_lv = 0
	has_shield = false
	can_kick = false


func reset(new_seed: int = -1) -> void:
	map_seed = (randi() & 0x7fffffff) if new_seed < 0 else new_seed
	generate_map(map_seed)

	bombs.clear()
	flames.clear()
	items.clear()
	player_pos = cell_center(Vector2i(1, 1))
	player_hp = PLAYER_MAX_HP
	lives = START_LIVES
	reset_items()
	invuln = 0.0
	kills = 0
	shake = 0.0
	joy_touch = -1
	joy_vec = Vector2.ZERO
	state = State.PLAYING
	if cam != null:
		cam.position = player_pos
		cam.reset_smoothing()


func make_enemy(kind: String, pos: Vector2) -> Dictionary:
	var info: Dictionary = enemy_types[kind]
	return {
		"kind": kind, "hp": info["hp"], "speed": info["speed"],
		"pos": pos, "target": pos, "dir": Vector2i.ZERO,
		"hit_cd": 0.0, "flash": 0.0, "bomb_cd": randf_range(3.0, 6.0),
		"flee_cell": Vector2i(-1, -1), "flee_steps": 0,
	}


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

	# 1b) air: bisa dilewati pemain dan musuh, tapi menghalangi ledakan biasa
	var water_target := int((COLS - 2) * (ROWS - 2) * WATER_RATIO)
	var water_placed := 0
	attempts = 0
	while water_placed < water_target and attempts < 300:
		attempts += 1
		var wshape: Array = WATER_SHAPES[rng.randi() % WATER_SHAPES.size()]
		var wx := rng.randi_range(1, MID_X)
		var wy := rng.randi_range(1, MID_Y)
		water_placed += place_water_piece(wshape, wx, wy)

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
		if grid[c.y][c.x] == 1 or grid[c.y][c.x] == 3:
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
				if grid[nc.y][nc.x] == 2:
					grid[nc.y][nc.x] = 0
		enemies.append(make_enemy(ENEMY_ORDER[spawned % ENEMY_ORDER.size()], cell_center(c)))
		spawned += 1


func place_water_piece(shape: Array, ax: int, ay: int) -> int:
	var all: Array = []
	for o in shape:
		var x: int = ax + o.x
		var y: int = ay + o.y
		if x < 1 or y < 1 or x > MID_X or y > MID_Y:
			return 0
		if x <= 3 and y <= 3:
			return 0
		if grid[y][x] != 0:
			return 0
		for m in mirrors(Vector2i(x, y)):
			if not all.has(m):
				all.append(m)
	for m in all:
		grid[m.y][m.x] = 3
	return all.size()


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
# (Batu hancur dan air dianggap bisa dilewati.)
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
	shake = move_toward(shake, 0.0, SHAKE_DECAY * delta)
	cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake
	if state != State.PLAYING:
		queue_redraw()
		ui.queue_redraw()
		return
	invuln = maxf(invuln - delta, 0.0)

	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if v == Vector2.ZERO:
		v = joy_vec
	if v.length() > 0.0:
		var spd := PLAYER_SPEED * (1.0 + SPEED_STEP * speed_lv)
		move_player(v * spd * delta)

	update_bombs(delta)
	update_flames(delta)
	update_enemies(delta)
	check_pickups()
	check_hits()
	if state == State.PLAYING and enemies.is_empty():
		state = State.WIN
		play_sfx("win")
	cam.position = player_pos
	queue_redraw()
	ui.queue_redraw()


# ---------- Suara, getaran, goyang layar ----------

func vibrate(ms: int) -> void:
	Input.vibrate_handheld(ms)


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)


func setup_audio() -> void:
	# suara dibuat langsung dari kode (tanpa file), jadi bebas hak cipta
	sfx["place"] = synth([[520.0, 300.0, 0.09, 0.5]])
	sfx["pickup"] = synth([[660.0, 660.0, 0.07, 0.5], [880.0, 880.0, 0.10, 0.5]])
	sfx["hurt"] = synth([[150.0, 80.0, 0.28, 0.6]], "square")
	sfx["kick"] = synth([[240.0, 110.0, 0.12, 0.6]], "sine", 0.05)
	sfx["shield"] = synth([[900.0, 1500.0, 0.16, 0.45]])
	sfx["kill"] = synth([[300.0, 760.0, 0.13, 0.5]])
	sfx["win"] = synth([[523.0, 523.0, 0.12, 0.5], [659.0, 659.0, 0.12, 0.5], [784.0, 784.0, 0.12, 0.5], [1047.0, 1047.0, 0.25, 0.5]])
	sfx["lose"] = synth([[400.0, 150.0, 0.7, 0.5]], "square")
	sfx["explode"] = synth([[70.0, 35.0, 0.55, 0.6]], "sine", 0.55)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)


# Menyusun bunyi: tiap bagian = [frekuensi awal, frekuensi akhir, durasi, volume].
# noise_len > 0 menambahkan desis noise (untuk ledakan dan tendangan).
func synth(parts: Array, wave: String = "sine", noise_len: float = 0.0) -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var noise := RandomNumberGenerator.new()
	noise.seed = 7
	var lp := 0.0
	for part in parts:
		var n := int(float(part[2]) * rate)
		var phase := 0.0
		for i in n:
			var t := float(i) / float(n)
			var f := lerpf(float(part[0]), float(part[1]), t)
			phase += TAU * f / rate
			var s := sin(phase)
			if wave == "square":
				s = 1.0 if s >= 0.0 else -1.0
				s *= 0.6
			var env := pow(1.0 - t, 1.5)
			samples.append(s * float(part[3]) * env)
	if noise_len > 0.0:
		var nn := int(noise_len * rate)
		while samples.size() < nn:
			samples.append(0.0)
		for i in nn:
			var t := float(i) / float(nn)
			lp = lerpf(lp, noise.randf_range(-1.0, 1.0), 0.25)
			samples[i] += lp * 0.9 * pow(1.0 - t, 2.0)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = bytes
	return wav


func play_sfx(sound: String, volume_db: float = 0.0) -> void:
	if not sfx.has(sound) or sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = sfx_players[sfx_index]
	sfx_index = (sfx_index + 1) % sfx_players.size()
	p.stream = sfx[sound]
	p.volume_db = volume_db
	p.play()


# ---------- Pemain ----------

func is_solid_for_player(c: Vector2i) -> bool:
	var t: int = grid[c.y][c.x]
	if t == 1 or t == 2:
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
			try_kick(Vector2i(int(signf(d.x)), 0))
			nudge(true, absf(d.x))
	if d.y != 0.0:
		var ny := player_pos + Vector2(0.0, d.y)
		if not box_hits_solid(ny):
			player_pos = ny
		else:
			try_kick(Vector2i(0, int(signf(d.y))))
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


func try_kick(dir: Vector2i) -> void:
	if not can_kick:
		return
	var ahead := px_to_cell(player_pos + Vector2(dir) * (PLAYER_HALF + 2.0))
	for b in bombs:
		if b["cell"] == ahead and b["solid"] and b["dir"] == Vector2i.ZERO:
			if bomb_can_enter(ahead + dir, b):
				b["dir"] = dir
				b["off"] = 0.0
				play_sfx("kick")
			return


func reset_after_death() -> void:
	reset_items()
	player_hp = PLAYER_MAX_HP
	player_pos = cell_center(Vector2i(1, 1))
	cam.reset_smoothing()
	invuln = INVULN_TIME


func hurt_player(amount: int) -> void:
	if invuln > 0.0 or state != State.PLAYING:
		return
	invuln = HIT_INVULN
	if has_shield:
		has_shield = false  # perisai menahan satu serangan lalu pecah
		play_sfx("shield")
		vibrate(40)
		add_shake(4.0)
		return
	player_hp -= amount
	play_sfx("hurt")
	vibrate(120)
	add_shake(8.0)
	if player_hp <= 0:
		lives -= 1
		if lives <= 0:
			player_hp = 0
			state = State.OVER
			play_sfx("lose")
			vibrate(300)
			return
		reset_after_death()  # nyawa berkurang, respawn, item kembali ke awal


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
				Item.SHAPE_H:
					blast_shape = Shape.HORIZ
				Item.SHAPE_V:
					blast_shape = Shape.VERT
				Item.SHAPE_SQ:
					blast_shape = Shape.SQUARE
				Item.PIERCE:
					can_pierce = true
				Item.SPEED:
					speed_lv = mini(speed_lv + 1, MAX_SPEED_LV)
				Item.SHIELD:
					has_shield = true
				Item.KICK:
					can_kick = true
			items.remove_at(i)
			play_sfx("pickup")


# ---------- Bom dan ledakan ----------

func count_bombs(owner_name: String) -> int:
	var n := 0
	for b in bombs:
		if b["owner"] == owner_name:
			n += 1
	return n


func new_bomb(c: Vector2i, fuse: float, reach: int, shape: int, pierce: bool, owner_name: String) -> Dictionary:
	return {
		"cell": c, "t": fuse, "range": reach, "solid": false,
		"shape": shape, "pierce": pierce, "owner": owner_name,
		"dir": Vector2i.ZERO, "off": 0.0,
	}


func place_bomb() -> void:
	if state != State.PLAYING:
		return
	var c := px_to_cell(player_pos)
	if grid[c.y][c.x] == 3:
		return  # bom tidak bisa dipasang di atas air
	for b in bombs:
		if b["cell"] == c:
			return
	if count_bombs("player") >= max_bombs:
		return
	var fuse := FUSE_DETONATOR if has_detonator else FUSE
	bombs.append(new_bomb(c, fuse, bomb_range, blast_shape, can_pierce, "player"))
	play_sfx("place")


func detonate() -> void:
	for b in bombs:
		if b["owner"] == "player":
			b["t"] = 0.0


# Sel tujuan boleh dimasuki bom yang meluncur? (hanya lantai kosong tanpa bom/musuh)
func bomb_can_enter(c: Vector2i, self_bomb: Dictionary) -> bool:
	if grid[c.y][c.x] != 0:
		return false
	for b in bombs:
		if b != self_bomb and b["cell"] == c:
			return false
	for e in enemies:
		if px_to_cell(e["pos"]) == c:
			return false
	return true


func update_bombs(delta: float) -> void:
	var prect := Rect2(player_pos - Vector2(PLAYER_HALF, PLAYER_HALF), Vector2(PLAYER_HALF * 2.0, PLAYER_HALF * 2.0))
	for b in bombs:
		b["t"] -= delta
		if b["dir"] != Vector2i.ZERO:
			b["off"] += SLIDE_SPEED * delta
			if b["off"] >= 1.0:
				b["cell"] += b["dir"]
				b["off"] -= 1.0
				if not bomb_can_enter(b["cell"] + b["dir"], b):
					b["dir"] = Vector2i.ZERO
					b["off"] = 0.0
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


# 0 = ledakan terhalang (sel tidak terkena)
# 1 = sel terkena, ledakan boleh lanjut
# 2 = sel terkena, ledakan berhenti di sini
func blast_hit(c: Vector2i, pierce: bool) -> int:
	var t: int = grid[c.y][c.x]
	if t == 1:
		return 0
	if t == 3 and not pierce:
		return 0
	if t == 2:
		grid[c.y][c.x] = 0
		maybe_spawn_item(c)
		return 1 if pierce else 2
	for ob in bombs:
		if ob["cell"] == c:
			ob["t"] = 0.0
			return 1 if pierce else 2
	return 1


func explode(b: Dictionary) -> void:
	bombs.erase(b)
	var origin: Vector2i = b["cell"]
	var shape: int = b["shape"]
	var pierce: bool = b["pierce"]
	var reach: int = int(b["range"])
	var cells: Array = [origin]

	if shape == Shape.SQUARE:
		var radius := maxi(1, floori(reach / 2.0))
		var seen := {origin: true}
		var frontier: Array = [origin]
		while not frontier.is_empty():
			var cur: Vector2i = frontier.pop_front()
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var n := cur + Vector2i(dx, dy)
					if seen.has(n):
						continue
					if abs(n.x - origin.x) > radius or abs(n.y - origin.y) > radius:
						continue
					if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
						continue
					seen[n] = true
					var r := blast_hit(n, pierce)
					if r == 0:
						continue
					cells.append(n)
					if r == 1:
						frontier.append(n)
	else:
		var dirs: Array = DIRS
		if shape == Shape.HORIZ:
			dirs = [Vector2i(1, 0), Vector2i(-1, 0)]
		elif shape == Shape.VERT:
			dirs = [Vector2i(0, 1), Vector2i(0, -1)]
		for d in dirs:
			for i in range(1, reach + 1):
				var c: Vector2i = origin + d * i
				var r := blast_hit(c, pierce)
				if r == 0:
					break
				cells.append(c)
				if r == 2:
					break
	flames.append({"cells": cells, "t": FLAME_TIME})

	# efek: suara, goyang layar, getaran (makin dekat makin kuat)
	var dist := (Vector2(px_to_cell(player_pos)) - Vector2(origin)).length()
	play_sfx("explode", clampf(-2.0 - dist * 1.2, -24.0, 0.0))
	if dist < 9.0:
		add_shake(lerpf(10.0, 2.0, dist / 9.0))
	if dist < 5.0:
		vibrate(50)


func maybe_spawn_item(c: Vector2i, chance: float = ITEM_CHANCE) -> void:
	if randf() < chance:
		var pool := [Item.BOMB, Item.BOMB, Item.BOMB, Item.RANGE, Item.RANGE, Item.RANGE,
			Item.DETONATOR, Item.SHAPE_H, Item.SHAPE_V, Item.SHAPE_SQ, Item.PIERCE,
			Item.SPEED, Item.SPEED, Item.SHIELD, Item.SHIELD, Item.KICK]
		items.append({"cell": c, "type": pool.pick_random()})


func update_flames(delta: float) -> void:
	for i in range(flames.size() - 1, -1, -1):
		flames[i]["t"] -= delta
		if flames[i]["t"] <= 0.0:
			flames.remove_at(i)


func check_hits() -> void:
	var fcells := {}
	for f in flames:
		for c in f["cells"]:
			fcells[c] = true
	if fcells.has(px_to_cell(player_pos)):
		hurt_player(FLAME_DMG)

	# ledakan mengurangi darah musuh (darah tidak ditampilkan)
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		if e["hit_cd"] <= 0.0 and fcells.has(px_to_cell(e["pos"])):
			e["hp"] -= 1
			e["hit_cd"] = FLAME_TIME + 0.15
			e["flash"] = 0.3
			if e["hp"] <= 0:
				enemies.remove_at(i)
				kills += 1
				play_sfx("kill")
				maybe_spawn_item(px_to_cell(e["pos"]), ENEMY_DROP_CHANCE)

	# sentuhan musuh melukai pemain
	for e in enemies:
		var info: Dictionary = enemy_types[e["kind"]]
		if e["pos"].distance_to(player_pos) < float(info["radius"]) + PLAYER_HALF * 0.7:
			hurt_player(int(info["dmg"]))


# ---------- Musuh ----------

func enemy_can_enter(c: Vector2i) -> bool:
	var t: int = grid[c.y][c.x]
	if t == 1 or t == 2:
		return false
	for b in bombs:
		if b["cell"] == c:
			return false
	return true


func update_enemies(delta: float) -> void:
	for e in enemies:
		e["hit_cd"] = maxf(e["hit_cd"] - delta, 0.0)
		e["flash"] = maxf(e["flash"] - delta, 0.0)
		if e["kind"] == "bomber":
			e["bomb_cd"] -= delta
			if e["bomb_cd"] <= 0.0:
				e["bomb_cd"] = randf_range(3.0, 6.0)
				enemy_place_bomb(e)
		var to_t: Vector2 = e["target"] - e["pos"]
		var step: float = float(e["speed"]) * delta
		if to_t.length() <= step:
			e["pos"] = e["target"]
			pick_next(e)
		else:
			e["pos"] += to_t.normalized() * step


func enemy_place_bomb(e: Dictionary) -> void:
	if count_bombs("enemy") >= 2:
		return
	var c := px_to_cell(e["pos"])
	if grid[c.y][c.x] == 3:
		return
	for b in bombs:
		if b["cell"] == c:
			return
	bombs.append(new_bomb(c, FUSE, 2, Shape.PLUS, false, "enemy"))
	e["flee_cell"] = c
	e["flee_steps"] = 4  # lari menjauh dari bomnya sendiri


# Langkah pertama jalur terpendek dari 'from' ke 'to' (BFS), atau ZERO bila tidak ada.
func path_first_step(from: Vector2i, to: Vector2i, max_depth: int) -> Vector2i:
	var first := {from: Vector2i.ZERO}
	var depth := {from: 0}
	var queue: Array = [from]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == to:
			return first[cur]
		if depth[cur] >= max_depth:
			continue
		for d in DIRS:
			var n: Vector2i = cur + d
			if first.has(n):
				continue
			if n != to and not enemy_can_enter(n):
				continue
			first[n] = d if cur == from else first[cur]
			depth[n] = depth[cur] + 1
			queue.append(n)
	return Vector2i.ZERO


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
	var next: Vector2i = Vector2i.ZERO
	var decided := false

	if e["flee_steps"] > 0:
		# pemasang bom: menjauh dari bom yang baru dipasang
		e["flee_steps"] -= 1
		var flee: Vector2i = e["flee_cell"]
		var best := -1
		for d in options:
			var n: Vector2i = here + d
			var dist := absi(n.x - flee.x) + absi(n.y - flee.y)
			if dist > best:
				best = dist
				next = d
		decided = true
	elif e["kind"] == "chaser":
		var pc := px_to_cell(player_pos)
		if absi(pc.x - here.x) + absi(pc.y - here.y) <= CHASE_RANGE:
			var step := path_first_step(here, pc, CHASE_DEPTH)
			if step != Vector2i.ZERO:
				next = step
				decided = true

	if not decided:
		if options.size() > 1:
			options.erase(-cur)
		var keep := 0.45 if e["kind"] == "runner" else 0.75
		if options.has(cur) and randf() < keep:
			next = cur
		else:
			next = options.pick_random()
	e["dir"] = next
	e["target"] = cell_center(here + next)


# ---------- Gambar ----------

func item_style(kind: int) -> Array:
	match kind:
		Item.RANGE:
			return [Color("f72585"), "A"]
		Item.DETONATOR:
			return [Color("b5179e"), "D"]
		Item.SHAPE_H:
			return [Color("2a9d8f"), "H"]
		Item.SHAPE_V:
			return [Color("2a9d8f"), "V"]
		Item.SHAPE_SQ:
			return [Color("2a9d8f"), "K"]
		Item.PIERCE:
			return [Color("06d6a0"), "T"]
		Item.SPEED:
			return [Color("f4a261"), "S"]
		Item.SHIELD:
			return [Color("8ecae6"), "P"]
		Item.KICK:
			return [Color("e9c46a"), "N"]
	return [Color("4cc9f0"), "B"]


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
			elif t == 3:
				var wv := sin(clock * 2.0 + x * 0.9 + y * 0.6) * 3.0
				draw_rect(r, Color("1b4b82"))
				draw_rect(r.grow(-4), Color("2f7bc2"))
				draw_line(r.position + Vector2(10, 20 + wv), r.position + Vector2(TILE - 10, 20 + wv), Color(1, 1, 1, 0.35), 2.0)
				draw_line(r.position + Vector2(10, 36 - wv), r.position + Vector2(TILE - 10, 36 - wv), Color(1, 1, 1, 0.25), 2.0)
			else:
				draw_rect(r, Color("22313f") if (x + y) % 2 == 0 else Color("26384a"))

	for it in items:
		var ic := cell_center(it["cell"])
		var style := item_style(it["type"])
		draw_circle(ic, 17.0, style[0])
		draw_string(font, ic + Vector2(-6, 7), style[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

	for b in bombs:
		var bc := cell_center(b["cell"]) + Vector2(b["dir"]) * float(b["off"]) * TILE
		draw_circle(bc, 18.0 + sin(clock * 10.0) * 2.0, Color("0b0b0b"))
		draw_circle(bc + Vector2(6, -14), 4.0, Color("ff4d00") if b["t"] < 1.0 else Color("ffb703"))
		if b["pierce"]:
			draw_arc(bc, 23.0, 0.0, TAU, 24, Color("06d6a0"), 3.0)
		if b["owner"] == "enemy":
			draw_arc(bc, 23.0, 0.0, TAU, 24, Color("e63946"), 3.0)
		draw_string(font, bc + Vector2(-5, 6), SHAPE_GLYPHS[b["shape"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	for f in flames:
		for c in f["cells"]:
			var fr := Rect2(cell_origin(c), Vector2(TILE, TILE)).grow(-4)
			draw_rect(fr, Color("ff7b00"))
			draw_rect(fr.grow(-10), Color("fff3b0"))

	for e in enemies:
		draw_enemy(e)

	var blink := invuln > 0.0 and int(invuln * 10.0) % 2 == 0
	if not blink:
		var pr := Rect2(player_pos - Vector2(PLAYER_HALF, PLAYER_HALF), Vector2(PLAYER_HALF * 2.0, PLAYER_HALF * 2.0))
		draw_rect(pr, Color("fb8500"))
		draw_rect(pr.grow(-4), Color("ffb703"))
		draw_circle(player_pos + Vector2(-7, -3), 3.0, Color("1e2a38"))
		draw_circle(player_pos + Vector2(7, -3), 3.0, Color("1e2a38"))
	if has_shield:
		draw_arc(player_pos, 30.0, 0.0, TAU, 32, Color(0.56, 0.79, 0.9, 0.5 + 0.3 * sin(clock * 6.0)), 4.0)


# Darah musuh sengaja tidak digambar; musuh hanya berkedip putih saat terkena.
func draw_enemy(e: Dictionary) -> void:
	var info: Dictionary = enemy_types[e["kind"]]
	var p: Vector2 = e["pos"]
	var rad: float = info["radius"]
	var col: Color = info["color"]
	if e["flash"] > 0.0:
		col = Color.WHITE
	draw_circle(p, rad, col)
	match e["kind"]:
		"tank":
			draw_arc(p, rad - 3.0, 0.0, TAU, 24, Color("1d2833"), 4.0)
		"bomber":
			draw_circle(p + Vector2(0, -rad - 3.0), 6.0, Color("0b0b0b"))
		"chaser":
			for k in 4:
				var a := k * TAU / 4.0 + PI / 4.0
				draw_line(p + Vector2(cos(a), sin(a)) * rad, p + Vector2(cos(a), sin(a)) * (rad + 6.0), col, 4.0)
		"runner":
			draw_line(p + Vector2(-rad - 8.0, 0), p + Vector2(-rad, 0), Color(1, 1, 1, 0.5), 3.0)
	draw_circle(p + Vector2(-7, -4), 4.0, Color.WHITE)
	draw_circle(p + Vector2(7, -4), 4.0, Color.WHITE)
	draw_circle(p + Vector2(-7, -4), 1.8, Color("1e2a38"))
	draw_circle(p + Vector2(7, -4), 1.8, Color("1e2a38"))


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
	ci.draw_rect(Rect2(6, 6, 206, 170), Color(0, 0, 0, 0.38))

	# bar darah pemain
	var ratio := clampf(float(player_hp) / float(PLAYER_MAX_HP), 0.0, 1.0)
	ci.draw_rect(Rect2(14, 14, 190, 20), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(16, 16, 186.0 * ratio, 16), Color("e63946").lerp(Color("57cc99"), ratio))
	ci.draw_string(font, Vector2(20, 31), "HP %d" % maxi(player_hp, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

	# nyawa
	for i in lives:
		ci.draw_circle(Vector2(24 + i * 26, 52), 9.0, Color("e63946"))

	ci.draw_string(font, Vector2(14, 84), "Bom: %d   Api: %d" % [max_bombs, bomb_range], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	ci.draw_string(font, Vector2(14, 108), "Bentuk: %s" % SHAPE_NAMES[blast_shape], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)

	# lencana kemampuan aktif
	var badges: Array = []
	if speed_lv > 0:
		badges.append(["S%d" % speed_lv, Color("f4a261")])
	if has_shield:
		badges.append(["P", Color("8ecae6")])
	if can_kick:
		badges.append(["N", Color("e9c46a")])
	if has_detonator:
		badges.append(["D", Color("b5179e")])
	if can_pierce:
		badges.append(["T", Color("06d6a0")])
	for i in badges.size():
		var bp := Vector2(28 + i * 38, 146)
		ci.draw_circle(bp, 16.0, badges[i][1])
		ci.draw_string(font, bp + Vector2(-9, 7), badges[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	ci.draw_rect(Rect2(1110, 6, 164, 70), Color(0, 0, 0, 0.38))
	ci.draw_string(font, Vector2(1122, 34), "Musuh: %d" % enemies.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	ci.draw_string(font, Vector2(1122, 62), "Skor: %d" % kills, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
