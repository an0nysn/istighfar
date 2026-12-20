extends Node3D
## Astaghfirullah Path
## Tap anywhere: the character jumps to the next rock and every landing counts as one
## "Astaghfirullah". Every tap always succeeds. At 100 you arrive in the green garden (Jannah).
## Everything (world, UI, audio) is built from code so the project stays small and easy to edit.

# ------------------------------------------------------------------ settings
const TARGET: int = 100               # how many dhikr until Jannah
const SPACING: float = 3.4            # distance between rocks
const JUMP_TIME: float = 0.40         # seconds per jump
const JUMP_HEIGHT: float = 1.4
const SAVE_PATH: String = "user://progress.cfg"

const AR_DHIKR: String = "أَسْتَغْفِرُ اللَّهَ"
const TR_DHIKR: String = "Astaghfirullah"
const EN_DHIKR: String = "I seek forgiveness from Allah."
const AR_JANNAH: String = "الْجَنَّة"
const EN_JANNAH: String = "You reached 100.\nMay Allah forgive us and grant us Jannah. Ameen."

# ------------------------------------------------------------------ state
var count: int = 0
var muted: bool = false
var jumping: bool = false
var queued_tap: bool = false
var playing: bool = false             # false while a menu is open
var in_heaven: bool = false
var time_passed: float = 0.0

var rocks: Dictionary = {}
var env: Environment
var sun: DirectionalLight3D
var follow: Node3D
var lava: MeshInstance3D
var lava_mat: ShaderMaterial
var embers: CPUParticles3D
var fireflies: CPUParticles3D
var glow_light: OmniLight3D
var player: Node3D
var visual: Node3D
var cam: Camera3D
var cam_offset: Vector3 = Vector3(0.0, 3.1, 5.4)
var squash_tween: Tween

var arabic_font: Font
var music: AudioStreamPlayer
var sfx_chime: AudioStreamPlayer
var sfx_jump: AudioStreamPlayer

# materials
var rock_top_mat: StandardMaterial3D
var rock_mid_mat: StandardMaterial3D
var rock_dark_mat: StandardMaterial3D
var spike_mat: StandardMaterial3D
var grass_mat: StandardMaterial3D
var earth_mat: StandardMaterial3D
var trunk_mat: StandardMaterial3D
var leaf_mat: StandardMaterial3D

# UI
var ui_root: Control
var lbl_ar: Label
var lbl_tr: Label
var lbl_en: Label
var bar: ProgressBar
var lbl_count: Label
var lbl_hint: Label
var btn_menu: Button
var btn_sound: Button
var menu_panel: Control
var btn_continue: Button
var btn_new: Button
var end_panel: Control


# ================================================================== lifecycle
func _ready() -> void:
	randomize()
	arabic_font = load("res://fonts/Amiri-Regular.ttf") as Font
	_load_progress()
	AudioServer.set_bus_mute(0, muted)
	_make_materials()
	_build_environment()
	_build_lava()
	_build_player()
	_build_camera()
	_build_particles()
	_build_ui()
	_setup_audio()

	player.position = rock_pos(count)
	cam.position = player.position + cam_offset
	_refresh_rocks()
	_update_texts(false)

	if count >= TARGET:
		_enter_heaven(true)
		_show_end(true)
	else:
		_show_menu()

	if OS.get_cmdline_user_args().has("--autotest"):
		_autotest()


func _process(delta: float) -> void:
	time_passed += delta
	var bob: float = 0.0
	if not jumping:
		bob = sin(time_passed * 2.2) * 0.025
	visual.position.y = bob

	follow.position = Vector3(player.position.x, 0.0, player.position.z)
	lava.position = Vector3(0.0, -0.95, player.position.z)
	glow_light.light_energy = 3.2 + sin(time_passed * 3.1) * 0.5 + sin(time_passed * 7.3) * 0.25

	var look_ahead: float = -3.0 if in_heaven else -4.0
	var target_pos: Vector3 = player.position + cam_offset
	cam.position = cam.position.lerp(target_pos, 1.0 - exp(-delta * 4.0))
	cam.look_at(player.position + Vector3(0.0, 0.7, look_ahead))


func _unhandled_input(event: InputEvent) -> void:
	var pressed: bool = false
	# On phones a touch is also delivered as a left mouse click, so this covers both.
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventKey:
		var k: InputEventKey = event
		pressed = k.pressed and not k.echo and (k.keycode == KEY_SPACE or k.keycode == KEY_ENTER)
	if pressed:
		_try_jump()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_save_progress()
		if music:
			music.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if music:
			music.stream_paused = false
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_progress()


# ================================================================== saving
func _load_progress() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		count = clampi(int(cf.get_value("progress", "count", 0)), 0, TARGET)
		muted = bool(cf.get_value("settings", "muted", false))


func _save_progress() -> void:
	var cf := ConfigFile.new()
	cf.set_value("progress", "count", count)
	cf.set_value("settings", "muted", muted)
	cf.save(SAVE_PATH)


# ================================================================== world building
func _mat(c: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _make_materials() -> void:
	rock_top_mat = _mat(Color(0.52, 0.50, 0.48), 0.95)
	rock_mid_mat = _mat(Color(0.31, 0.28, 0.27), 0.95)
	rock_dark_mat = _mat(Color(0.16, 0.14, 0.14), 1.0)
	spike_mat = _mat(Color(0.12, 0.10, 0.10), 1.0)
	grass_mat = _mat(Color(0.22, 0.66, 0.26), 0.9)
	earth_mat = _mat(Color(0.36, 0.25, 0.16), 1.0)
	trunk_mat = _mat(Color(0.35, 0.22, 0.12), 1.0)
	leaf_mat = _mat(Color(0.14, 0.55, 0.22), 0.9)


func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.008, 0.006)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.25, 0.15)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.20, 0.04, 0.015)
	env.fog_density = 0.028
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.1
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -20.0, 0.0)
	sun.light_color = Color(1.0, 0.55, 0.35)
	sun.light_energy = 0.55
	add_child(sun)

	follow = Node3D.new()
	add_child(follow)
	glow_light = OmniLight3D.new()
	glow_light.light_color = Color(1.0, 0.42, 0.1)
	glow_light.omni_range = 11.0
	glow_light.position = Vector3(0.0, -0.4, 0.5)
	follow.add_child(glow_light)


func _build_lava() -> void:
	lava = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(110.0, 200.0)
	lava.mesh = pm
	lava_mat = ShaderMaterial.new()
	lava_mat.shader = load("res://scripts/lava.gdshader") as Shader
	lava.material_override = lava_mat
	add_child(lava)


func _build_player() -> void:
	player = Node3D.new()
	add_child(player)
	visual = Node3D.new()
	player.add_child(visual)

	var white: StandardMaterial3D = _mat(Color(0.96, 0.96, 0.94), 0.8)
	var skin: StandardMaterial3D = _mat(Color(0.82, 0.62, 0.48), 0.8)

	var body := MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.3
	cap_mesh.height = 1.1
	body.mesh = cap_mesh
	body.material_override = white
	body.position.y = 0.55
	visual.add_child(body)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.21
	hm.height = 0.42
	head.mesh = hm
	head.material_override = skin
	head.position.y = 1.27
	visual.add_child(head)

	var cap := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.23
	cm.height = 0.46
	cap.mesh = cm
	cap.material_override = white
	cap.scale = Vector3(1.0, 0.6, 1.0)
	cap.position.y = 1.38
	visual.add_child(cap)


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 140.0
	add_child(cam)
	cam.current = true


func _build_particles() -> void:
	# floating embers
	embers = CPUParticles3D.new()
	embers.amount = 70
	embers.lifetime = 4.0
	embers.preprocess = 4.0
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(10.0, 0.1, 14.0)
	embers.direction = Vector3(0.0, 1.0, 0.0)
	embers.spread = 25.0
	embers.gravity = Vector3(0.0, 0.2, 0.0)
	embers.initial_velocity_min = 0.8
	embers.initial_velocity_max = 2.4
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.2
	embers.mesh = _particle_mesh(Color(1.0, 0.55, 0.12), 0.09)
	embers.color_ramp = _fade_gradient()
	embers.position = Vector3(0.0, -0.8, -4.0)
	follow.add_child(embers)

	# golden fireflies that appear in Jannah
	fireflies = CPUParticles3D.new()
	fireflies.amount = 40
	fireflies.lifetime = 6.0
	fireflies.preprocess = 6.0
	fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fireflies.emission_sphere_radius = 7.0
	fireflies.direction = Vector3(0.0, 1.0, 0.0)
	fireflies.spread = 180.0
	fireflies.gravity = Vector3.ZERO
	fireflies.initial_velocity_min = 0.1
	fireflies.initial_velocity_max = 0.5
	fireflies.mesh = _particle_mesh(Color(1.0, 0.92, 0.5), 0.12)
	fireflies.color_ramp = _fade_gradient()
	fireflies.position = Vector3(0.0, 2.0, -4.0)
	fireflies.emitting = false
	follow.add_child(fireflies)


func _particle_mesh(c: Color, size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	q.material = m
	return q


func _fade_gradient() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	g.colors = PackedColorArray([
		Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)
	])
	return g


# ---- rocks
func rock_pos(i: int) -> Vector3:
	# deterministic winding path, so saved progress always rebuilds the same level
	var x: float = sin(float(i) * 0.9) * 1.3 + cos(float(i) * 0.37) * 0.6 - 0.6
	if i >= TARGET:
		x = 0.0
	return Vector3(x, 0.0, -float(i) * SPACING)


func _refresh_rocks() -> void:
	var from_i: int = maxi(0, count - 4)
	var to_i: int = mini(TARGET, count + 12)
	for i in range(from_i, to_i + 1):
		if not rocks.has(i):
			var r: Node3D = _make_island() if i == TARGET else _make_rock(i)
			add_child(r)
			rocks[i] = r
	for key in rocks.keys():
		var idx: int = int(key)
		if idx < from_i or idx > to_i:
			(rocks[key] as Node3D).queue_free()
			rocks.erase(key)


func _make_rock(i: int) -> Node3D:
	var root := Node3D.new()
	root.position = rock_pos(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + i

	var r_top: float = rng.randf_range(1.15, 1.45)
	var spin: float = rng.randf() * TAU

	# layered stone, like the slabs in the video
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = r_top
	tm.bottom_radius = r_top * 0.97
	tm.height = 0.26
	tm.radial_segments = 7
	tm.rings = 1
	top.mesh = tm
	top.material_override = rock_top_mat
	top.position.y = -0.13
	top.rotation.y = spin
	root.add_child(top)

	var mid := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = r_top * 0.95
	mm.bottom_radius = r_top * 0.85
	mm.height = 0.3
	mm.radial_segments = 7
	mm.rings = 1
	mid.mesh = mm
	mid.material_override = rock_mid_mat
	mid.position.y = -0.41
	mid.rotation.y = spin + 0.3
	root.add_child(mid)

	var under := MeshInstance3D.new()
	var um := CylinderMesh.new()
	um.top_radius = r_top * 0.8
	um.bottom_radius = r_top * 0.35
	um.height = 0.9
	um.radial_segments = 7
	um.rings = 1
	under.mesh = um
	under.material_override = rock_dark_mat
	under.position.y = -1.0
	under.rotation.y = spin + 0.6
	root.add_child(under)

	# dark cave spikes along both sides
	if i % 2 == 0:
		for side in [-1.0, 1.0]:
			var sp := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.05
			sm.bottom_radius = rng.randf_range(1.2, 2.6)
			sm.height = rng.randf_range(5.0, 13.0)
			sm.radial_segments = 5
			sm.rings = 1
			sp.mesh = sm
			sp.material_override = spike_mat
			var wx: float = float(side) * rng.randf_range(10.0, 18.0)
			sp.position = Vector3(wx - root.position.x, sm.height * 0.5 - 1.0, rng.randf_range(-1.5, 1.5))
			sp.add_to_group("spikes")
			root.add_child(sp)
	return root


func _make_island() -> Node3D:
	var root := Node3D.new()
	root.position = rock_pos(TARGET)       # landing spot on the island's near edge
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var centre := Vector3(0.0, 0.0, -4.6)

	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 5.6
	bm.bottom_radius = 3.6
	bm.height = 1.6
	bm.radial_segments = 28
	bm.rings = 1
	body.mesh = bm
	body.material_override = earth_mat
	body.position = centre + Vector3(0.0, -0.9, 0.0)
	root.add_child(body)

	var grass := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 5.6
	gm.bottom_radius = 5.6
	gm.height = 0.12
	gm.radial_segments = 28
	gm.rings = 1
	grass.mesh = gm
	grass.material_override = grass_mat
	grass.position = centre + Vector3(0.0, -0.06, 0.0)
	root.add_child(grass)

	# trees
	for n in 10:
		var a: float = rng.randf() * TAU
		var rr: float = rng.randf_range(2.4, 4.8)
		var p: Vector3 = centre + Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		if p.length() < 2.4:
			continue
		var trunk := MeshInstance3D.new()
		var trm := CylinderMesh.new()
		trm.top_radius = 0.12
		trm.bottom_radius = 0.18
		trm.height = 1.5
		trm.radial_segments = 6
		trunk.mesh = trm
		trunk.material_override = trunk_mat
		trunk.position = p + Vector3(0.0, 0.75, 0.0)
		root.add_child(trunk)
		var leaves := MeshInstance3D.new()
		var lm := SphereMesh.new()
		var lr: float = rng.randf_range(0.9, 1.25)
		lm.radius = lr
		lm.height = lr * 2.0
		lm.radial_segments = 10
		lm.rings = 6
		leaves.mesh = lm
		leaves.material_override = leaf_mat
		leaves.position = p + Vector3(0.0, 1.9, 0.0)
		root.add_child(leaves)

	# flowers
	var flower_colors: Array[Color] = [
		Color(1.0, 0.55, 0.75), Color(1.0, 0.9, 0.3), Color(1.0, 1.0, 1.0), Color(0.7, 0.6, 1.0)
	]
	for n in 36:
		var a2: float = rng.randf() * TAU
		var r2: float = rng.randf_range(0.5, 5.0)
		var fp: Vector3 = centre + Vector3(cos(a2) * r2, 0.08, sin(a2) * r2)
		if fp.length() < 1.2:
			continue
		var fl := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.09
		fm.height = 0.18
		fm.radial_segments = 6
		fm.rings = 3
		fl.mesh = fm
		fl.material_override = _mat(flower_colors[rng.randi() % flower_colors.size()], 0.7)
		fl.position = fp
		root.add_child(fl)

	# small pond
	var pond := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 1.3
	pm.bottom_radius = 1.3
	pm.height = 0.03
	pm.radial_segments = 20
	pond.mesh = pm
	var pond_mat := StandardMaterial3D.new()
	pond_mat.albedo_color = Color(0.3, 0.85, 0.95)
	pond_mat.emission_enabled = true
	pond_mat.emission = Color(0.2, 0.6, 0.7)
	pond_mat.emission_energy_multiplier = 0.6
	pond.material_override = pond_mat
	pond.position = centre + Vector3(1.9, 0.02, -1.0)
	root.add_child(pond)

	# beam of light at the far end of the garden (visible from far away, even in fog)
	var beam := MeshInstance3D.new()
	var bem := CylinderMesh.new()
	bem.top_radius = 0.9
	bem.bottom_radius = 1.5
	bem.height = 22.0
	bem.radial_segments = 16
	bem.cap_top = false
	bem.cap_bottom = false
	beam.mesh = bem
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.disable_fog = true
	beam_mat.albedo_color = Color(1.0, 0.95, 0.7, 0.22)
	beam.material_override = beam_mat
	beam.position = centre + Vector3(0.0, 11.0, -1.5)
	root.add_child(beam)
	return root


# ================================================================== gameplay
func _try_jump() -> void:
	if not playing or in_heaven:
		return
	if jumping:
		queued_tap = true        # remember one tap so fast tapping feels smooth
		return
	_do_jump()


func _do_jump() -> void:
	jumping = true
	lbl_hint.visible = false
	var start: Vector3 = player.position
	var target_index: int = count + 1
	var end: Vector3 = rock_pos(target_index)

	sfx_jump.pitch_scale = randf_range(0.9, 1.1)
	sfx_jump.play()

	var tw := create_tween()
	tw.tween_method(_jump_step.bind(start, end), 0.0, 1.0, JUMP_TIME)
	tw.tween_callback(_on_land.bind(target_index))

	if is_instance_valid(squash_tween):
		squash_tween.kill()
	visual.scale = Vector3.ONE
	squash_tween = create_tween()
	squash_tween.tween_property(visual, "scale", Vector3(1.12, 0.78, 1.12), 0.05)
	squash_tween.tween_property(visual, "scale", Vector3(0.92, 1.14, 0.92), JUMP_TIME - 0.05)


func _jump_step(t: float, start: Vector3, end: Vector3) -> void:
	var p: Vector3 = start.lerp(end, t)
	p.y += sin(t * PI) * JUMP_HEIGHT
	player.position = p


func _on_land(idx: int) -> void:
	jumping = false
	count = idx
	player.position = rock_pos(idx)

	if is_instance_valid(squash_tween):
		squash_tween.kill()
	visual.scale = Vector3(1.22, 0.74, 1.22)
	squash_tween = create_tween()
	squash_tween.tween_property(visual, "scale", Vector3.ONE, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var milestone: bool = count % 10 == 0
	var notes: Array[float] = [0.75, 0.84, 1.0, 1.12, 1.26, 1.5]
	sfx_chime.pitch_scale = 0.5 if milestone else notes[randi() % notes.size()]
	sfx_chime.play()

	_refresh_rocks()
	_update_texts(true, milestone)
	_save_progress()

	if count >= TARGET:
		_complete()
	elif queued_tap:
		queued_tap = false
		_do_jump()


func _complete() -> void:
	playing = false
	queued_tap = false
	_enter_heaven(false)
	await get_tree().create_timer(3.0).timeout
	_show_end(false)


func _enter_heaven(instant: bool) -> void:
	in_heaven = true
	cam_offset = Vector3(0.0, 4.2, 9.0)
	get_tree().call_group("spikes", "hide")
	embers.emitting = false
	fireflies.emitting = true

	var dur: float = 0.0 if instant else 3.5
	_to(env, "background_color", Color(0.55, 0.82, 1.0), dur)
	_to(env, "ambient_light_color", Color(0.95, 0.98, 0.95), dur)
	_to(env, "ambient_light_energy", 1.0, dur)
	_to(env, "fog_light_color", Color(0.85, 0.95, 1.0), dur)
	_to(env, "fog_density", 0.006, dur)
	_to(env, "glow_intensity", 0.4, dur)
	_to(sun, "light_energy", 1.2, dur)
	_to(sun, "light_color", Color(1.0, 0.96, 0.85), dur)
	_to(glow_light, "omni_range", 0.01, dur)
	if instant:
		lava_mat.set_shader_parameter("heaven", 1.0)
	else:
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: lava_mat.set_shader_parameter("heaven", v), 0.0, 1.0, dur)


func _to(obj: Object, prop: String, value: Variant, dur: float) -> void:
	if dur <= 0.0:
		obj.set(prop, value)
	else:
		create_tween().tween_property(obj, prop, value, dur)


# ================================================================== UI
func _label(text: String, size: int, color: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("outline_size", 10)
	if font != null:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, small: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(230, 92) if small else Vector2(660, 130)
	b.add_theme_font_size_override("font_size", 34 if small else 46)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bg: Color = Color(0.08, 0.03, 0.02, 0.7) if small else Color(0.96, 0.58, 0.18, 0.96)
	var fg: Color = Color(1, 0.9, 0.8) if small else Color(0.12, 0.04, 0.0)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.18) if st == "pressed" else bg
		sb.set_corner_radius_all(46 if not small else 30)
		if small:
			sb.set_border_width_all(2)
			sb.border_color = Color(1, 0.6, 0.25, 0.8)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	return b


func _full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	_full_rect(ui_root)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_root)

	# --- top text block (Arabic / transliteration / English) + thin progress line
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 190
	top.offset_left = 40
	top.offset_right = -40
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(top)

	lbl_ar = _label(AR_DHIKR, 118, Color(1, 0.97, 0.9), arabic_font)
	lbl_tr = _label(TR_DHIKR, 56, Color(1, 0.93, 0.8))
	lbl_en = _label(EN_DHIKR, 40, Color(0.95, 0.9, 0.85))
	top.add_child(lbl_ar)
	top.add_child(lbl_tr)
	top.add_child(lbl_en)

	bar = ProgressBar.new()
	bar.min_value = 0
	bar.max_value = TARGET
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(640, 10)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.2)
	bg.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.78, 0.35, 0.95)
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	top.add_child(bar)

	# --- counter + hint at the bottom
	lbl_count = _label("0 / %d" % TARGET, 76, Color(1, 0.93, 0.8))
	lbl_count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lbl_count.offset_top = -330
	lbl_count.offset_bottom = -230
	ui_root.add_child(lbl_count)

	lbl_hint = _label("Tap anywhere to jump", 40, Color(1, 1, 1, 0.85))
	lbl_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lbl_hint.offset_top = -210
	lbl_hint.offset_bottom = -140
	ui_root.add_child(lbl_hint)

	# --- small corner buttons
	btn_menu = _button("Menu", true)
	btn_menu.position = Vector2(36, 60)
	btn_menu.pressed.connect(_on_menu_pressed)
	ui_root.add_child(btn_menu)

	btn_sound = _button("Sound: On", true)
	btn_sound.position = Vector2(1080 - 36 - 230, 60)
	btn_sound.pressed.connect(_on_sound_pressed)
	ui_root.add_child(btn_sound)
	_refresh_sound_button()

	_build_menu()
	_build_end()


func _build_menu() -> void:
	menu_panel = Control.new()
	_full_rect(menu_panel)
	ui_root.add_child(menu_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	_full_rect(dim)
	menu_panel.add_child(dim)

	var box := VBoxContainer.new()
	_full_rect(box)
	box.offset_left = 60
	box.offset_right = -60
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 26)
	menu_panel.add_child(box)

	box.add_child(_label(AR_DHIKR, 140, Color(1, 0.97, 0.9), arabic_font))
	box.add_child(_label(TR_DHIKR, 64, Color(1, 0.85, 0.55)))
	var tag: Label = _label("Tap to jump across the stones.\nEvery landing is one Astaghfirullah.\nReach %d to arrive in Jannah." % TARGET, 38, Color(1, 1, 1, 0.85))
	box.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	box.add_child(gap)

	btn_continue = _button("Start")
	btn_continue.pressed.connect(_on_continue_pressed)
	box.add_child(btn_continue)
	btn_new = _button("New journey")
	btn_new.pressed.connect(_on_new_pressed)
	box.add_child(btn_new)


func _build_end() -> void:
	end_panel = Control.new()
	_full_rect(end_panel)
	end_panel.visible = false
	ui_root.add_child(end_panel)
	var tint := ColorRect.new()
	tint.color = Color(0.02, 0.18, 0.1, 0.5)
	_full_rect(tint)
	end_panel.add_child(tint)

	var box := VBoxContainer.new()
	_full_rect(box)
	box.offset_left = 60
	box.offset_right = -60
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 26)
	end_panel.add_child(box)

	box.add_child(_label(AR_JANNAH, 170, Color(1, 0.95, 0.65), arabic_font))
	box.add_child(_label("Jannah", 76, Color(1, 1, 1)))
	box.add_child(_label(EN_JANNAH, 40, Color(1, 1, 1, 0.95)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	box.add_child(gap)
	var b_look := _button("Look around")
	b_look.pressed.connect(func() -> void: end_panel.visible = false)
	box.add_child(b_look)
	var b_again := _button("Begin again")
	b_again.pressed.connect(_on_new_pressed)
	box.add_child(b_again)


func _update_texts(pulse: bool, big: bool = false) -> void:
	lbl_count.text = "%d / %d" % [count, TARGET]
	bar.value = count
	if pulse:
		for l in [lbl_ar, lbl_tr]:
			var lab: Label = l
			lab.pivot_offset = lab.size * 0.5
			lab.scale = Vector2(1.12, 1.12) if not big else Vector2(1.25, 1.25)
			create_tween().tween_property(lab, "scale", Vector2.ONE, 0.35) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		lbl_count.pivot_offset = lbl_count.size * 0.5
		lbl_count.scale = Vector2(1.3, 1.3) if big else Vector2(1.1, 1.1)
		create_tween().tween_property(lbl_count, "scale", Vector2.ONE, 0.3)


func _show_menu() -> void:
	playing = false
	menu_panel.visible = true
	end_panel.visible = false
	btn_continue.text = "Start" if count == 0 else "Continue  (%d / %d)" % [count, TARGET]
	btn_new.visible = count > 0


func _show_end(instant: bool) -> void:
	menu_panel.visible = false
	end_panel.visible = true
	if not instant:
		end_panel.modulate.a = 0.0
		create_tween().tween_property(end_panel, "modulate:a", 1.0, 1.5)
	else:
		end_panel.modulate.a = 1.0


func _on_continue_pressed() -> void:
	menu_panel.visible = false
	playing = true
	lbl_hint.visible = (count == 0)


func _on_new_pressed() -> void:
	count = 0
	_save_progress()
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	if in_heaven:
		_show_end(true)
	else:
		_show_menu()


func _on_sound_pressed() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	_refresh_sound_button()
	_save_progress()


func _refresh_sound_button() -> void:
	btn_sound.text = "Sound: Off" if muted else "Sound: On"


# ================================================================== audio
func _setup_audio() -> void:
	# To use your own nasheed / humming: put a file named nasheed.ogg (or nasheed.mp3)
	# into res://audio/ and it will be used instead of the built-in calm hum.
	var stream: AudioStream = null
	for path in ["res://audio/nasheed.ogg", "res://audio/nasheed.mp3", "res://audio/calm_hum.ogg"]:
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			break
	if stream != null:
		stream.set("loop", true)
	music = AudioStreamPlayer.new()
	music.stream = stream
	music.volume_db = -60.0
	add_child(music)
	music.finished.connect(music.play)   # safety net if the stream does not loop itself
	if stream != null:
		music.play()
		create_tween().tween_property(music, "volume_db", -9.0, 4.0)

	sfx_chime = AudioStreamPlayer.new()
	sfx_chime.stream = load("res://audio/chime.ogg") as AudioStream
	sfx_chime.volume_db = -6.0
	add_child(sfx_chime)

	sfx_jump = AudioStreamPlayer.new()
	sfx_jump.stream = load("res://audio/jump.ogg") as AudioStream
	sfx_jump.volume_db = -14.0
	add_child(sfx_jump)


# ================================================================== debug helper
# Run:  godot --headless --path . -- --autotest
func _autotest() -> void:
	Engine.time_scale = 8.0
	menu_panel.visible = false
	playing = true
	while count < TARGET:
		_try_jump()
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	print("AUTOTEST count=", count, " in_heaven=", in_heaven, " end_visible=", end_panel.visible)
	get_tree().quit()
