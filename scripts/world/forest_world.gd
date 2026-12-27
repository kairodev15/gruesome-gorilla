class_name ForestWorld
extends Node3D

# Builds the Howl Hollow forest arena faithfully from HowlHollow.apk, expanded slightly for 20-player lobbies.
# Static geometry is batched into minimal draw calls with vertex colors for crisp Quest 90Hz performance.

const WOOD := Color(0.45, 0.29, 0.18)
const DARKWOOD := Color(0.30, 0.19, 0.12)
const STONE := Color(0.44, 0.44, 0.55)
const MOON_DIR := Vector3(-0.35, 0.42, -0.84)

var world_body: StaticBody3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun_light: DirectionalLight3D
var moon_mesh: MeshInstance3D
var flame_nodes: Array[Node3D] = []
var fire_lights: Array[OmniLight3D] = []
var firefly_holder: Node3D
var star_holder: Node3D
var sound_bank: SoundBank
var cricket_timer: float = 1.2
var _clock: float = 0.0
var _solids_meta: Array[Dictionary] = [] # quick height queries for shadows/spawning

func build(sounds: SoundBank = null) -> void:
	sound_bank = sounds
	_setup_environment()
	_setup_geometry()
	_setup_sky_props()
	_setup_campfires()

func _setup_environment() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.04, 0.12)
	sky_mat.sky_horizon_color = Color(0.08, 0.11, 0.25)
	sky_mat.ground_bottom_color = Color(0.03, 0.05, 0.07)
	sky_mat.ground_horizon_color = Color(0.06, 0.08, 0.16)
	sky_mat.sun_angle_max = 12.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.40, 0.65)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.085, 0.20)
	env.fog_density = 0.024
	env.fog_sky_affect = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "MoonLight"
	sun_light.light_color = Color(0.55, 0.64, 0.92)
	sun_light.light_energy = 0.92
	sun_light.shadow_enabled = false # Fast on standalone Quest 2/3/3S with 20 players
	sun_light.look_at_from_position(Vector3(12, 24, 18), Vector3.ZERO, Vector3.UP)
	add_child(sun_light)

func _add_col_box(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.transform = Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), center)
	world_body.add_child(cs)
	_solids_meta.append({"t": 0, "x": center.x, "z": center.z, "hx": size.x * 0.5, "hz": size.z * 0.5, "yaw": yaw, "top": center.y + size.y * 0.5})

func _add_col_cyl(base_pos: Vector3, r: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	cs.shape = s
	cs.position = base_pos + Vector3(0.0, h * 0.5, 0.0)
	world_body.add_child(cs)
	_solids_meta.append({"t": 1, "x": base_pos.x, "z": base_pos.z, "r": r, "top": base_pos.y + h})

func _add_col_sphere(center: Vector3, r: float) -> void:
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = r
	cs.shape = s
	cs.position = center
	world_body.add_child(cs)
	_solids_meta.append({"t": 2, "x": center.x, "z": center.z, "r": r, "top": center.y + r * 0.9})

func _setup_geometry() -> void:
	world_body = StaticBody3D.new()
	world_body.name = "ForestArenaColliders"
	world_body.collision_layer = GameConstants.LAYER_WORLD
	world_body.collision_mask = 0
	add_child(world_body)

	# Ground collider plane / thick disk slab so sub-stepped sphere casts never tunnel.
	_add_col_box(Vector3(0.0, -0.5, 0.0), Vector3(72.0, 1.0, 72.0), 0.0)

	# Invisible cylindrical perimeter fence made of overlapping segments matching ARENA_RADIUS = 28m
	var segs: int = 24
	var fence_r: float = GameConstants.ARENA_RADIUS + 0.45
	var seg_w: float = TAU * fence_r / float(segs) * 1.15
	for i in range(segs):
		var a: float = float(i) / float(segs) * TAU
		var pos := Vector3(cos(a) * fence_r, 3.0, sin(a) * fence_r)
		_add_col_box(pos, Vector3(seg_w, 6.0, 0.9), -a + PI * 0.5)

	var mesh := MeshUtils.new()
	var lamps := MeshUtils.new()
	var rng := MeshUtils.SeededRng.new(11)

	# Ground tiles (dirt clearing + path from spawn to campfire + mossy grass forest floor)
	for ix in range(-34, 34, 2):
		for iz in range(-34, 34, 2):
			var cx: float = float(ix) + 1.0
			var cz: float = float(iz) + 1.0
			if Vector2(cx, cz).length() > 35.5:
				continue
			var dirt: bool = Vector2(cx, cz).length() < 5.4 or (absf(cx) < 1.6 and cz > 0.0 and cz < 15.0)
			var k1: float = rng.range_f(0.86, 1.10)
			var k2: float = rng.range_f(0.86, 1.10)
			var c1: Color = Color(0.38 * k1, 0.28 * k1, 0.20 * k1) if dirt else Color(0.14 * k1, 0.31 * k1, 0.19 * k1)
			var c2: Color = Color(0.38 * k2, 0.28 * k2, 0.20 * k2) if dirt else Color(0.14 * k2, 0.31 * k2, 0.19 * k2)
			mesh.tri(Vector3(ix, 0, iz + 2), Vector3(ix + 2, 0, iz + 2), Vector3(ix + 2, 0, iz), c1)
			mesh.tri(Vector3(ix, 0, iz + 2), Vector3(ix + 2, 0, iz), Vector3(ix, 0, iz), c2)

	# Grass tufts scattered outside camp clearing
	for _k in range(310):
		var a: float = rng.range_f(0.0, TAU)
		var r: float = sqrt(rng.next()) * 27.0
		var gx: float = cos(a) * r
		var gz: float = sin(a) * r
		if r < 5.3 or (absf(gx) < 1.8 and gz > 0.0 and gz < 15.0):
			continue
		mesh.cyl(Vector3(gx, 0.0, gz), 0.075, 0.0, rng.range_f(0.12, 0.28), 4, Color(0.18, 0.42, 0.24))

	# Helper closures
	var add_box := func(center: Vector3, size: Vector3, col: Color, yaw: float = 0.0) -> void:
		mesh.box(center, size, col, yaw)
		_add_col_box(center, size, yaw)

	var add_post := func(base_pos: Vector3, r: float, h: float, col: Color) -> void:
		mesh.cyl(base_pos, r, r * 0.9, h, 8, col)
		_add_col_cyl(base_pos, r, h)

	var add_rock := func(x: float, z: float, r: float, col: Color = STONE) -> void:
		var y: float = r * 0.25
		mesh.ball(Vector3(x, y, z), Vector3(r, r, r), col, 5, 8, 0.28)
		_add_col_sphere(Vector3(x, y, z), r * 0.96)

	var add_firepit := func(x: float, z: float) -> void:
		for i in range(8):
			var a: float = float(i) / 8.0 * TAU
			add_rock.call(x + cos(a) * 0.56, z + sin(a) * 0.56, 0.135, Color(0.35, 0.34, 0.41))
		mesh.box(Vector3(x, 0.08, z), Vector3(0.75, 0.11, 0.13), DARKWOOD, 0.7)
		mesh.box(Vector3(x, 0.12, z), Vector3(0.75, 0.11, 0.13), DARKWOOD, -0.7)

	var add_cabin := func(x: float, z: float, yaw: float) -> void:
		var at := func(lx: float, ly: float, lz: float) -> Vector3:
			return Vector3(x, ly, z) + Vector3(lx, 0.0, lz).rotated(Vector3.UP, yaw)
		add_box.call(Vector3(x, 0.9, z), Vector3(3.4, 1.8, 2.8), WOOD, yaw)
		mesh.prism(Vector3(x, 1.8, z), 4.1, 0.7, 3.2, Color(0.58, 0.20, 0.19), DARKWOOD, yaw)
		_add_col_box(Vector3(x, 2.02, z), Vector3(3.0, 0.44, 3.0), yaw) # climbable flat roof perch
		mesh.box(at.call(-0.75, 0.62, 1.41), Vector3(0.66, 1.22, 0.05), DARKWOOD, yaw)
		lamps.box(at.call(0.75, 1.08, 1.41), Vector3(0.64, 0.54, 0.05), Color(1.0, 0.78, 0.32), yaw)
		mesh.box(at.call(0.75, 1.08, 1.44), Vector3(0.05, 0.54, 0.04), DARKWOOD, yaw)
		mesh.box(at.call(0.75, 1.08, 1.44), Vector3(0.64, 0.05, 0.04), DARKWOOD, yaw)

	var add_tower := func(x: float, z: float) -> void:
		for i in [-1.0, 1.0]:
			for k in [-1.0, 1.0]:
				add_post.call(Vector3(x + i * 1.05, 0.0, z + k * 1.05), 0.14, 2.8, WOOD)
		add_box.call(Vector3(x, 2.9, z), Vector3(2.8, 0.22, 2.8), DARKWOOD, 0.0)
		# Half-railing posts so monkeys can leap/vault cleanly off the tower
		for i in [-1.25, 1.25]:
			mesh.box(Vector3(x + i, 3.35, z + 1.25), Vector3(0.09, 0.7, 0.09), WOOD)
		lamps.box(Vector3(x + 1.25, 3.78, z + 1.25), Vector3(0.20, 0.24, 0.20), Color(1.0, 0.84, 0.38))

	var add_tent := func(x: float, z: float, yaw: float, col: Color) -> void:
		mesh.prism(Vector3(x, 0.0, z), 1.6, 1.08, 1.85, col, col * 0.65, yaw)
		var v := func(lx: float, ly: float) -> Vector3:
			return Vector3(x, ly, z) + Vector3(lx, 0.0, 0.94).rotated(Vector3.UP, yaw)
		mesh.tri(v.call(-0.35, 0.0), v.call(0.35, 0.0), v.call(0.0, 0.60), Color(0.07, 0.05, 0.11))
		_add_col_box(Vector3(x, 0.36, z), Vector3(1.15, 0.72, 1.65), yaw)

	# --- Iconic Howl Hollow Camp Landmarks ---
	add_firepit.call(0.0, 0.0)
	add_firepit.call(-3.0, -15.0)
	add_box.call(Vector3(0.0, 0.18, -1.75), Vector3(1.75, 0.36, 0.36), WOOD, 0.0)
	add_box.call(Vector3(-1.85, 0.18, 0.4), Vector3(1.75, 0.36, 0.36), WOOD, PI * 0.5)
	add_box.call(Vector3(1.85, 0.18, 0.4), Vector3(1.75, 0.36, 0.36), WOOD, PI * 0.5)

	add_tent.call(-4.4, -3.4, 0.8, Color(0.24, 0.56, 0.82))
	add_tent.call(4.4, -3.9, -0.7, Color(0.88, 0.42, 0.22))
	add_tent.call(0.0, -5.8, 0.0, Color(0.32, 0.68, 0.42))

	add_cabin.call(-11.5, -6.2, 0.6)
	add_cabin.call(12.2, -9.2, -0.7)

	# Two watchtowers for rich 20-player verticality
	add_tower.call(9.8, 5.2)
	add_tower.call(-12.8, 8.2)

	# Climable boulders (original 8 + 4 outer ring rocks for 20-player juking)
	var rocks: Array[Array] = [
		[-7.0, 7.0, 0.95], [5.0, -8.6, 0.80], [15.0, 1.0, 1.25], [-15.2, 4.0, 1.15],
		[4.6, 8.2, 0.58], [-5.5, 13.0, 0.72], [13.2, 13.5, 1.45], [-12.2, -15.2, 1.35],
		[19.0, -2.5, 1.2], [-19.5, -10.0, 1.35], [2.5, -20.5, 1.15], [17.0, 9.5, 1.05]
	]
	for rk in rocks:
		add_rock.call(rk[0], rk[1], rk[2])

	# High wooden canopy platforms connecting climbing routes for Gorilla Tag monkeys
	add_box.call(Vector3(-6.2, 3.15, -10.8), Vector3(2.4, 0.18, 2.4), DARKWOOD, 0.4)
	add_post.call(Vector3(-6.2, 0.0, -10.8), 0.30, 3.1, Color(0.34, 0.22, 0.16))
	add_box.call(Vector3(14.0, 3.05, -2.0), Vector3(2.3, 0.18, 2.3), DARKWOOD, -0.3)
	add_post.call(Vector3(14.0, 0.0, -2.0), 0.30, 3.0, Color(0.34, 0.22, 0.16))

	# 48 climbable pine trees inside the arena
	var keep: Array[Array] = [
		[0.0, 0.0, 7.2], [0.0, 10.5, 4.5], [-11.5, -6.2, 4.2], [12.2, -9.2, 4.2],
		[9.8, 5.2, 3.6], [-12.8, 8.2, 3.6], [-3.0, -15.0, 3.0],
		[-6.2, -10.8, 2.4], [14.0, -2.0, 2.4]
	]
	for s in GameConstants.BOT_SPOTS:
		keep.append([s.x, s.y, 1.7])
	for rk in rocks:
		keep.append([rk[0], rk[1], rk[2] + 1.35])

	var planted: Array[Vector2] = []
	for _t in range(1200):
		if planted.size() >= 48:
			break
		var a: float = rng.range_f(0.0, TAU)
		var rad: float = rng.range_f(6.2, 26.2)
		var tx: float = cos(a) * rad
		var tz: float = sin(a) * rad
		if absf(tx) < 2.8 and tz > 0.0 and tz < 16.0:
			continue
		var bad: bool = false
		for kp in keep:
			if Vector2(tx - kp[0], tz - kp[1]).length() < kp[2]:
				bad = true
				break
		if bad:
			continue
		for pl in planted:
			if Vector2(tx - pl.x, tz - pl.y).length() < 3.15:
				bad = true
				break
		if bad:
			continue
		planted.append(Vector2(tx, tz))
		var h: float = rng.range_f(3.8, 6.9)
		var tr: float = rng.range_f(0.24, 0.36)
		var lk: float = rng.range_f(0.78, 1.18)
		var leaf := Color(0.09 * lk, 0.28 * lk, 0.25 * lk)
		add_post.call(Vector3(tx, 0.0, tz), tr, h * 0.72, Color(0.32, 0.21, 0.15))
		for i in range(3):
			mesh.cyl(Vector3(tx, maxf(2.2, h * 0.42) + float(i) * h * 0.17, tz), tr * (4.1 - float(i) * 0.92), 0.0, h * 0.35, 7, leaf)

	# Outer perimeter cliff boulders forming the natural ring
	for i in range(62):
		var a: float = float(i) / 62.0 * TAU
		var rr: float = 29.8 + rng.range_f(-0.45, 0.65)
		var s: float = rng.range_f(1.8, 2.75)
		var k: float = rng.range_f(0.72, 1.1)
		mesh.ball(Vector3(cos(a) * rr, s * 0.35, sin(a) * rr), Vector3(s, s * rng.range_f(0.9, 1.75), s), Color(0.18 * k, 0.19 * k, 0.30 * k), 5, 7, 0.35)

	# Towering dark forest silhouette wall behind the boulders
	for _i in range(74):
		var a: float = rng.range_f(0.0, TAU)
		var rr: float = rng.range_f(32.5, 38.5)
		mesh.cyl(Vector3(cos(a) * rr, 0.8, sin(a) * rr), rng.range_f(1.4, 2.2), 0.0, rng.range_f(6.5, 11.5), 6, Color(0.06, 0.15, 0.18))

	var world_mi := MeshInstance3D.new()
	world_mi.name = "ForestGeometry"
	world_mi.mesh = mesh.commit(null, MeshUtils.make_vc_material(false, false, false, 0.92))
	add_child(world_mi)

	var lamp_mi := MeshInstance3D.new()
	lamp_mi.name = "ForestLamps"
	lamp_mi.mesh = lamps.commit(null, MeshUtils.make_vc_material(true, false, false, 1.0))
	add_child(lamp_mi)

func _setup_sky_props() -> void:
	# Glowing full moon
	var m_builder := MeshUtils.new()
	m_builder.ball(Vector3.ZERO, Vector3(4.0, 4.0, 4.0), Color(1.0, 0.94, 0.76), 9, 14)
	moon_mesh = MeshInstance3D.new()
	moon_mesh.name = "Moon"
	moon_mesh.mesh = m_builder.commit(null, MeshUtils.make_vc_material(true))
	moon_mesh.position = MOON_DIR.normalized() * 76.0
	add_child(moon_mesh)

	# 480 Stars (MultiMeshInstance3D = 1 draw call!)
	var rng := MeshUtils.SeededRng.new(77)
	star_holder = Node3D.new()
	star_holder.name = "Stars"
	add_child(star_holder)
	var smi := MultiMeshInstance3D.new()
	var smm := MultiMesh.new()
	smm.transform_format = MultiMesh.TRANSFORM_3D
	smm.instance_count = 420
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.32, 0.32, 0.32)
	sbox.material = MeshUtils.make_solid_material(Color(0.95, 0.96, 1.0), true)
	smm.mesh = sbox
	for i in range(420):
		var th: float = rng.range_f(0.0, TAU)
		var el: float = rng.range_f(0.10, 1.45)
		var pos := Vector3(cos(th) * cos(el) * 82.0, sin(el) * 82.0, sin(th) * cos(el) * 82.0)
		smm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
	smi.multimesh = smm
	star_holder.add_child(smi)

	# 85 drifting forest fireflies (MultiMeshInstance3D = 1 draw call!)
	firefly_holder = Node3D.new()
	firefly_holder.name = "Fireflies"
	add_child(firefly_holder)
	var fmi := MultiMeshInstance3D.new()
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D
	fmm.instance_count = 85
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.065, 0.065, 0.065)
	fbox.material = MeshUtils.make_solid_material(Color(0.84, 1.0, 0.45), true)
	fmm.mesh = fbox
	for i in range(85):
		var th: float = rng.range_f(0.0, TAU)
		var rad: float = rng.range_f(3.0, 25.0)
		fmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cos(th) * rad, rng.range_f(0.45, 2.8), sin(th) * rad)))
	fmi.multimesh = fmm
	firefly_holder.add_child(fmi)

func _setup_campfires() -> void:
	var spots: Array[Vector3] = [Vector3(0.0, 0.08, 0.0), Vector3(-3.0, 0.08, -15.0)]
	var flame_mesh := MeshUtils.new().cyl(Vector3.ZERO, 1.0, 0.0, 1.0, 6, Color(1.0, 0.56, 0.14)).commit(null, MeshUtils.make_vc_material(true, true, true, 1.0, 0.0, true))
	for idx in range(spots.size()):
		var pos: Vector3 = spots[idx]
		var holder := Node3D.new()
		holder.position = pos
		add_child(holder)
		for i in range(3):
			var fm := MeshInstance3D.new()
			fm.mesh = flame_mesh
			fm.scale = Vector3(0.26 - i * 0.06, 0.68 - i * 0.14, 0.26 - i * 0.06)
			holder.add_child(fm)
			flame_nodes.append(fm)
		var light := OmniLight3D.new()
		light.position = pos + Vector3(0.0, 0.95, 0.0)
		light.light_color = Color(1.0, 0.58, 0.22)
		light.light_energy = 2.6
		light.omni_range = 12.5
		light.shadow_enabled = false
		add_child(light)
		fire_lights.append(light)

		if sound_bank != null and sound_bank.campfire_loop != null:
			var crackle := AudioStreamPlayer3D.new()
			crackle.stream = sound_bank.campfire_loop
			crackle.volume_db = -10.0
			crackle.max_distance = 16.0
			crackle.position = pos + Vector3(0.0, 0.3, 0.0)
			add_child(crackle)
			crackle.play()

	# Watchtower lanterns
	for lpos in [Vector3(11.05, 3.78, 6.45), Vector3(-11.55, 3.78, 9.45)]:
		var ll := OmniLight3D.new()
		ll.position = lpos
		ll.light_color = Color(1.0, 0.80, 0.42)
		ll.light_energy = 1.65
		ll.omni_range = 9.0
		ll.shadow_enabled = false
		add_child(ll)

func update_atmosphere(delta: float, time_left: float, phase: int, deer_proximity: float, roar_flash: float) -> void:
	_clock += delta
	var dawn: float = 0.0
	if phase == GameConstants.PHASE_HUNT:
		dawn = clampf(1.0 - time_left / 48.0, 0.0, 1.0)
	elif phase == GameConstants.PHASE_POST_ROUND:
		dawn = clampf(1.0 - time_left / 48.0, 0.0, 1.0)

	# Slight dread shift (darker crimson-slate fog) when the ominous Deer is close or roaring!
	var dread: float = clampf(deer_proximity * 0.55 + roar_flash * 0.65, 0.0, 0.85)
	var night_sky := Color(0.03, 0.04, 0.12)
	var dawn_sky := Color(0.76, 0.38, 0.32)
	var night_hor := Color(0.08, 0.11, 0.25)
	var dawn_hor := Color(0.95, 0.56, 0.36)

	sky_mat.sky_top_color = night_sky.lerp(dawn_sky, dawn).lerp(Color(0.14, 0.02, 0.03), dread * 0.45)
	sky_mat.sky_horizon_color = night_hor.lerp(dawn_hor, dawn).lerp(Color(0.24, 0.04, 0.05), dread * 0.55)
	env.fog_light_color = Color(0.055, 0.08, 0.18).lerp(Color(0.86, 0.50, 0.42), dawn).lerp(Color(0.22, 0.03, 0.04), dread * 0.55)
	env.fog_density = lerpf(0.026, 0.015, dawn) + dread * 0.018
	env.ambient_light_color = Color(0.34, 0.40, 0.65).lerp(Color(0.85, 0.65, 0.56), dawn).lerp(Color(0.55, 0.14, 0.14), dread * 0.35)
	sun_light.light_color = Color(0.55, 0.64, 0.92).lerp(Color(1.0, 0.68, 0.45), dawn)
	sun_light.light_energy = lerpf(0.92, 1.35, dawn)

	if star_holder != null:
		star_holder.visible = dawn < 0.85
	if firefly_holder != null:
		firefly_holder.position = Vector3(sin(_clock * 0.48) * 0.42, sin(_clock * 0.85) * 0.20, cos(_clock * 0.41) * 0.42)
		firefly_holder.visible = dawn < 0.78

	# Flickering campfires
	var flick: float = 1.0 + sin(_clock * 11.2) * 0.09 + sin(_clock * 23.7) * 0.06
	for i in range(fire_lights.size()):
		fire_lights[i].light_energy = (2.6 + sin(_clock * 7.0 + float(i) * 2.1) * 0.25) * flick
	for i in range(flame_nodes.size()):
		var layer: int = i % 3
		var h: float = (0.66 - layer * 0.14) * (1.0 + sin(_clock * (9.0 + layer * 4.0) + float(i) * 2.0) * 0.18)
		var w: float = 0.26 - layer * 0.06
		flame_nodes[i].scale = Vector3(w, h, w)
		flame_nodes[i].rotation.y = _clock * (float(layer) + 1.0)

	# Ambient night crickets fading by sunrise
	if sound_bank != null and dawn < 0.65:
		cricket_timer -= delta
		if cricket_timer <= 0.0:
			cricket_timer = randf_range(0.75, 2.2)
			var ang: float = randf_range(0.0, TAU)
			var pos := Vector3(cos(ang) * 14.0, 0.4, sin(ang) * 14.0)
			SoundBank.play_3d(self, sound_bank.cricket, pos, -12.0, randf_range(0.95, 1.05), 24.0)

func support_height(x: float, z: float, ref_y: float = 2.0) -> float:
	var best: float = 0.0
	for s in _solids_meta:
		var top: float = s["top"]
		if top <= best or top > ref_y - 0.15:
			continue
		var dx: float = x - s["x"]
		var dz: float = z - s["z"]
		var inside: bool = false
		if s["t"] == 0:
			var l: Vector3 = Vector3(dx, 0.0, dz).rotated(Vector3.UP, -s["yaw"])
			inside = absf(l.x) < s["hx"] + 0.15 and absf(l.z) < s["hz"] + 0.15
		else:
			inside = Vector2(dx, dz).length() < s["r"] + 0.12
		if inside:
			best = top
	return best
