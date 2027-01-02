extends SceneTree
## Transfere as animações CC0 (Universal Animation Library 1 e 2, RPG Characters e KayKit) para o esqueleto dos
## corpos de client/assets/characters/heroes e grava uma AnimationLibrary só (heroes/animacoes.res).
## Uso: godot --headless --path client -s <repo>/tools/personagens/retarget.gd -- <pasta dos pacotes baixados>
##
## Cada osso do destino segue o giro do osso equivalente (tabelas abaixo) medido a partir da pose T das duas pontas; a
## diferença de direção dos membros entre as duas poses T é descontada. O quadril leva o movimento da origem na
## proporção da altura, corrigido para o pé mais baixo ficar na mesma altura do chão. O pacote KayKit não tem dedos,
## clavículas nem pescoço: as mãos fecham com os dedos da pose de espada e o resto segue o osso de cima.

## homem.glb (o esqueleto de destino) não fica no repositório: gere antes com montar_corpos.py e apague depois.
const HEROES := "res://assets/characters/heroes/"
const FPS := 30.0

const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]

var skel: Skeleton3D
var rest_g := {}       # osso -> giro global em repouso (destino)
var rest_p := {}
var lib := AnimationLibrary.new()
var fist := {}         # osso -> giro local (punho fechado)
var info := {}

func maps() -> Dictionary:
	var ue := {}
	for b in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]:
		ue[b] = b
	for s in ["l", "r"]:
		for b in ["clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot", "ball"]:
			ue[b + "_" + s] = b + "_" + s
		for f in FINGERS:
			for n in ["01", "02", "03"]:
				ue["%s_%s_%s" % [f, n, s]] = "%s_%s_%s" % [f, n, s]
	var rig := {"pelvis": "DEF-hips", "spine_01": "DEF-spine.001", "spine_02": "DEF-spine.002", "spine_03": "DEF-spine.003", "neck_01": "DEF-neck", "Head": "DEF-head"}
	var kk := {"pelvis": "hips", "spine_01": "spine", "spine_02": "spine", "spine_03": "chest", "neck_01": "head", "Head": "head"}
	var rpg := {"pelvis": "Hips", "spine_01": "Abdomen", "spine_02": "Abdomen", "spine_03": "Torso", "neck_01": "Neck", "Head": "Head"}
	for s in ["l", "r"]:
		var S: String = s.to_upper()
		for p in [["clavicle", "shoulder"], ["upperarm", "upper_arm"], ["lowerarm", "forearm"], ["hand", "hand"], ["thigh", "thigh"], ["calf", "shin"], ["foot", "foot"], ["ball", "toe"]]:
			rig["%s_%s" % [p[0], s]] = "DEF-%s.%s" % [p[1], S]
		for f in FINGERS:
			for n in ["01", "02", "03"]:
				rig["%s_%s_%s" % [f, n, s]] = "DEF-%s.%s.%s" % ["thumb" if f == "thumb" else "f_" + f, n, S]
		for p in [["upperarm", "upperarm"], ["lowerarm", "lowerarm"], ["hand", "hand"], ["thigh", "upperleg"], ["calf", "lowerleg"], ["foot", "foot"], ["ball", "toes"]]:
			kk["%s_%s" % [p[0], s]] = "%s.%s" % [p[1], s]
		for p in [["clavicle", "Shoulder"], ["upperarm", "UpperArm"], ["lowerarm", "LowerArm"], ["hand", "Fist"], ["thigh", "UpperLeg"], ["calf", "LowerLeg"], ["foot", "Foot"]]:
			rpg["%s_%s" % [p[0], s]] = "%s.%s" % [p[1], S]
	return {"ue": ue, "rig": rig, "kk": kk, "rpg": rpg}

## Segmentos que definem a direção de cada membro (osso, osso seguinte).
const LIMB := {"upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot"}

func gname(sk: Skeleton3D, want: String) -> int:
	for v in [want, want.replace(".", "_"), want.replace(".", "")]:
		var i := sk.find_bone(v)
		if i >= 0:
			return i
	return -1

func load_scene(path: String) -> Node3D:
	var st
	var doc
	if path.ends_with(".fbx"):
		doc = FBXDocument.new()
		st = FBXState.new()
	else:
		doc = GLTFDocument.new()
		st = GLTFState.new()
	var err = doc.append_from_file(path, st)
	assert(err == OK, path)
	return doc.generate_scene(st, FPS)

func gx(sk: Skeleton3D, i: int) -> Transform3D:
	var t := sk.get_bone_pose(i)
	var p := sk.get_bone_parent(i)
	while p >= 0:
		t = sk.get_bone_pose(p) * t
		p = sk.get_bone_parent(p)
	# até a raiz da cena (FBX traz escala e giro no esqueleto)
	var n: Node = sk
	while n is Node3D:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

func pose_at(ap: AnimationPlayer, anim: String, t: float) -> void:
	ap.assigned_animation = anim
	ap.seek(t, true)

func source(path: String, map: Dictionary, ref_anim: String, clips: Array) -> void:
	var sc := load_scene(path)
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
	root.add_child(sc)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var idx := {}
	for b in map:
		var i := gname(sk, map[b])
		if i < 0:
			print("  sem osso ", map[b])
		else:
			idx[b] = i
	if ref_anim != "":
		pose_at(ap, find_anim(ap, ref_anim), 0.0)
	else:
		sk.reset_bone_poses()
	var ref := {}
	for b in idx:
		ref[b] = gx(sk, idx[b])
	var corr := {}
	for b in idx:
		corr[b] = Quaternion.IDENTITY
	for l in LIMB:
		for s in ["_l", "_r"]:
			var a: String = l + s
			var c: String = LIMB[l] + s
			var ds: Vector3 = (ref[c].origin - ref[a].origin).normalized()
			var dt: Vector3 = (rest_p[c] - rest_p[a]).normalized()
			corr[a] = Quaternion(dt, ds)
	for s in ["_l", "_r"]:
		if idx.has("hand" + s):
			corr["hand" + s] = corr["lowerarm" + s]
			for f in FINGERS:
				for n in ["_01", "_02", "_03"]:
					if idx.has(f + n + s):
						corr[f + n + s] = corr["lowerarm" + s]
	print(path.get_file(), " braço da pose T: ", (ref["hand_l"].origin - ref["upperarm_l"].origin).normalized().snappedf(0.01), " quadril ", snappedf(ref["pelvis"].origin.y, 0.001), " pé ", snappedf(ref["foot_l"].origin.y, 0.001))
	var hs: float = ref["pelvis"].origin.y - ref["foot_l"].origin.y
	var ht: float = rest_p["pelvis"].y - rest_p["foot_l"].y
	var kh := ht / hs
	for c in clips:
		var an := find_anim(ap, c[0])
		if an == "":
			print("  FALTA ", c[0])
			continue
		convert_clip(sk, ap, an, c, idx, ref, corr, kh)
	sc.queue_free()

func find_anim(ap: AnimationPlayer, short: String) -> String:
	for a in ap.get_animation_list():
		if a == short or a.ends_with("|" + short) or a.trim_suffix("-loop") == short:
			return a
	return ""

const ORDER := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r"]

## c: [animação de origem, nome no jogo, opções]. opções: loop, a, b (trecho em s), fist (lados que fecham a mão),
## inplace (tira o avanço do quadril), mirror não é usado.
func convert_clip(sk: Skeleton3D, ap: AnimationPlayer, an: String, c: Array, idx: Dictionary, ref: Dictionary, corr: Dictionary, kh: float) -> void:
	var o: Dictionary = c[2] if c.size() > 2 else {}
	var src := ap.get_animation(an)
	var a: float = o.get("a", 0.0)
	var b: float = minf(o.get("b", src.length), src.length)
	var n := maxi(2, int(round((b - a) * FPS)) + 1)
	var out := Animation.new()
	out.length = maxf((n - 1) / FPS, 0.001)
	if o.get("loop", false):
		out.loop_mode = Animation.LOOP_LINEAR
	var keep_fingers := idx.has("index_01_l")
	var order := ORDER.duplicate()
	for s in ["l", "r"]:
		for f in FINGERS:
			for k in ["01", "02", "03"]:
				order.append("%s_%s_%s" % [f, k, s])
	var tr := {}
	for bn in order:
		tr[bn] = out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr[bn], "Armature/Skeleton3D:" + bn)
	var tp := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(tp, "Armature/Skeleton3D:pelvis")
	var fists: String = o.get("fist", "" if keep_fingers else "lr")
	var last := {}
	var tips := []
	var p0 := Vector3.INF
	for i in n:
		var t := i / FPS
		pose_at(ap, an, minf(a + t, src.length - (0.0001 if o.get("loop", false) else 0.0)))
		var g := {}
		var pos := {}
		for bn in order:
			var bi := skel.find_bone(bn)
			var pn := skel.get_bone_name(skel.get_bone_parent(bi))
			var pg: Quaternion = g.get(pn, rest_g[pn])
			var q: Quaternion
			var finger: bool = bn.begins_with("index") or bn.begins_with("middle") or bn.begins_with("ring") or bn.begins_with("pinky") or bn.begins_with("thumb")
			if finger and (bn.substr(bn.length() - 1) in fists or not idx.has(bn)):
				q = pg * (fist.get(bn, skel.get_bone_rest(bi).basis.get_rotation_quaternion()) as Quaternion)
			elif idx.has(bn):
				var d: Quaternion = gx(sk, idx[bn]).basis.get_rotation_quaternion() * (ref[bn] as Transform3D).basis.get_rotation_quaternion().inverse()
				if (bn == "neck_01" or bn == "spine_01") and not keep_fingers:
					# um osso da origem para dois do destino: metade do giro em cada um
					var pd: Quaternion = (pg * (rest_g[pn] as Quaternion).inverse())
					d = pd.slerp(d, 0.5)
				q = d * (corr[bn] as Quaternion) * (rest_g[bn] as Quaternion)
			else:
				q = pg * skel.get_bone_rest(bi).basis.get_rotation_quaternion()
			g[bn] = q
			var loc := (pg.inverse() * q).normalized()
			if last.has(bn) and (last[bn] as Quaternion).dot(loc) < 0.0:
				loc = -loc
			last[bn] = loc
			out.rotation_track_insert_key(tr[bn], t, loc)
			pos[bn] = (pos[pn] + pg * skel.get_bone_rest(bi).origin) if pos.has(pn) else Vector3.ZERO
		# quadril: deslocamento da origem na proporção; altura pelo pé mais baixo
		var hp: Vector3 = gx(sk, idx["pelvis"]).origin - ref["pelvis"].origin
		if p0 == Vector3.INF:
			p0 = hp
		var h := Vector3(hp.x * kh, 0.0, hp.z * kh)
		if o.get("inplace", false):
			h -= Vector3(p0.x, 0, p0.z).lerp(Vector3(hp.x, 0, hp.z), 1.0) * kh
		var low_s := INF
		var low_t := INF
		for f in ["foot_l", "foot_r", "ball_l", "ball_r"]:
			if not pos.has(f) or not idx.has(f):
				continue
			low_s = minf(low_s, gx(sk, idx[f]).origin.y - ref[f].origin.y)
			low_t = minf(low_t, pos[f].y - (rest_p[f].y - rest_p["pelvis"].y))
		h.y = low_s * kh - low_t
		if o.get("lie", false):
			# deitado: quem manda é o quadril da origem, não os pés
			h.y = hp.y * kh
		out.position_track_insert_key(tp, t, skel.get_bone_global_rest(skel.get_bone_parent(skel.find_bone("pelvis"))).affine_inverse() * (rest_p["pelvis"] + h))
		tips.append([pos["hand_r"] + h, pos["hand_l"] + h])
	if o.get("loop", false):
		# fecha o ciclo: o último quadro é o primeiro
		for bn in order:
			out.track_set_key_value(tr[bn], n - 1, out.track_get_key_value(tr[bn], 0))
		out.track_set_key_value(tp, n - 1, out.track_get_key_value(tp, 0))
	# instante de maior velocidade de cada mão (para casar o golpe com strike_in)
	var best := [0.0, 0.0]
	var when := [0.0, 0.0]
	for i in range(1, n):
		for h2 in 2:
			var v2: float = (tips[i][h2] as Vector3).distance_to(tips[i - 1][h2]) * FPS
			if v2 > best[h2]:
				best[h2] = v2
				when[h2] = (i - 0.5) / FPS
	out.optimize(0.004, 0.004, 3)
	lib.add_animation(c[1], out)
	print("  %-14s %.2fs  mão dir. %.1f m/s em %.2f  mão esq. %.1f m/s em %.2f" % [c[1], out.length, best[0], when[0], best[1], when[1]])

func _init() -> void:
	var base: String = OS.get_cmdline_user_args()[0]
	var tgt: Node3D = load(HEROES + "homem.glb").instantiate()
	skel = tgt.find_children("*", "Skeleton3D", true, false)[0]
	print("esqueleto em ", tgt.get_path_to(skel))
	for i in skel.get_bone_count():
		var gr := skel.get_bone_global_rest(i)
		rest_g[skel.get_bone_name(i)] = gr.basis.get_rotation_quaternion()
		rest_p[skel.get_bone_name(i)] = gr.origin
	var m := maps()
	var ual1 := base + "/ual1/ex/Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb"
	var ual2 := base + "/ual2/ex/Universal Animation Library 2 [Standard]/Unreal-Godot/UAL2_Standard.glb"
	var kk := base + "/kaykit_git/KayKit-Character-Pack-Adventures-1.0/addons/kaykit_character_pack_adventures/Characters/gltf/Knight.glb"
	var kk2 := base + "/kaykit_git/sk/addons/kaykit_character_pack_skeletons/Characters/gltf/Skeleton_Minion.glb"
	var rpg := base + "/../../dl_rpg/RPG Characters - Nov 2020/FBX/"
	# punho fechado: os dedos da mão direita na espada; a esquerda, espelhada pela mão do escudo
	source(ual1, m["rig"], "A_TPose", [["Sword_Idle", "tmp_fist"]])
	source(ual2, m["ue"], "A_TPose", [["Idle_Shield_Loop", "tmp_fist2"]])
	for pair in [["tmp_fist", "r"], ["tmp_fist2", "l"]]:
		var an := lib.get_animation(pair[0])
		for i in an.get_track_count():
			var bn := str(an.track_get_path(i).get_concatenated_subnames())
			if bn.ends_with("_" + pair[1]) and bn.get_slice("_", 0) in FINGERS:
				fist[bn] = an.rotation_track_interpolate(i, 0.0)
		lib.remove_animation(pair[0])
	var L := {"loop": true}
	source(ual1, m["rig"], "A_TPose", [
		["Idle_Loop", "idle", L], ["Idle_Talking_Loop", "talk", L], ["Sword_Idle", "guard_one", L], ["Spell_Simple_Idle_Loop", "guard_cast", L],
		["Walk_Loop", "walk", L], ["Walk_Formal_Loop", "walk_formal", L], ["Jog_Fwd_Loop", "jog", L], ["Sprint_Loop", "sprint", L],
		["Crouch_Idle_Loop", "crouch", L], ["Roll", "roll", {"inplace": true}], ["Jump_Start", "jump_start"], ["Jump_Loop", "jump_loop", L], ["Jump_Land", "jump_land"],
		["Hit_Chest", "hit_chest"], ["Hit_Head", "hit_head"], ["Death01", "death", {"lie": true}], ["Interact", "interact"], ["PickUp_Table", "pickup"],
		["Fixing_Kneeling", "kneel_work", L], ["Sitting_Idle_Loop", "sit", L], ["Sitting_Talking_Loop", "sit_talk", L],
		["Punch_Cross", "punch_cross"], ["Punch_Jab", "punch_jab"], ["Spell_Simple_Shoot", "spell_shoot"], ["Spell_Simple_Enter", "spell_enter"],
		["Sword_Attack", "sword_attack"]])
	source(ual2, m["ue"], "A_TPose", [
		["Idle_FoldArms_Loop", "idle_arms", L], ["Idle_Lantern_Loop", "idle_lantern", L], ["Idle_No_Loop", "idle_no", L], ["Idle_Rail_Loop", "idle_rail", L],
		["Idle_Shield_Loop", "guard_shield", L], ["Yes", "yes"], ["Consume", "consume"], ["Hit_Knockback", "knockback"], ["LayToIdle", "get_up", {"lie": true}],
		["Melee_Hook", "hook"], ["OverhandThrow", "throw"], ["Shield_OneShot", "shield_bash"], ["Sword_Block", "sword_block"],
		["Sword_Regular_A", "sword_a"], ["Sword_Regular_B", "sword_b"], ["Sword_Regular_C", "sword_c"], ["Sword_Regular_Combo", "sword_combo"],
		["Shield_Dash_RM", "shield_dash", {"inplace": true}], ["Sword_Dash_RM", "sword_dash", {"inplace": true}],
		["TreeChopping_Loop", "chop_tree"], ["Walk_Carry_Loop", "walk_carry", L], ["Farm_Watering", "watering"], ["Slide_Loop", "slide", L]])
	source(kk, m["kk"], "T-Pose", [
		["2H_Melee_Idle", "guard_two", L], ["2H_Melee_Attack_Chop", "two_chop"], ["2H_Melee_Attack_Slice", "two_slice"], ["2H_Melee_Attack_Spin", "two_spin"],
		["2H_Melee_Attack_Spinning", "two_spinning", L], ["2H_Melee_Attack_Stab", "two_stab"], ["1H_Melee_Attack_Chop", "one_chop"],
		["1H_Melee_Attack_Slice_Diagonal", "one_diag"], ["1H_Melee_Attack_Slice_Horizontal", "one_horiz"], ["1H_Melee_Attack_Stab", "one_stab"],
		["Spellcast_Long", "cast_long"], ["Spellcast_Raise", "cast_raise"], ["Spellcast_Shoot", "cast_shoot"], ["Spellcasting", "casting", L],
		["Throw", "kk_throw"], ["Block", "block"], ["Block_Attack", "block_attack"], ["Blocking", "blocking", L], ["Cheer", "cheer"],
		["Dodge_Backward", "dodge_b", {"inplace": true}], ["Dodge_Left", "dodge_l", {"inplace": true}], ["Dodge_Right", "dodge_r", {"inplace": true}], ["Dodge_Forward", "dodge_f", {"inplace": true}],
		["Running_Strafe_Left", "strafe_l", L], ["Running_Strafe_Right", "strafe_r", L], ["Walking_Backwards", "walk_back", L], ["Use_Item", "use_item"]])
	source(kk2, m["kk"], "T-Pose", [["Taunt", "taunt"], ["Spellcast_Summon", "cast_summon"], ["1H_Melee_Attack_Jump_Chop", "jump_chop"], ["Idle_Combat", "kk_guard", L]])
	source(rpg + "Ranger.fbx", m["rpg"], "", [["Bow_Attack_Draw", "bow_draw"], ["Bow_Attack_Shoot", "bow_shoot"], ["Idle_Weapon", "bow_idle", L], ["Idle_Attacking", "bow_guard", L]])
	source(rpg + "Wizard.fbx", m["rpg"], "", [["Staff_Attack", "staff_attack"], ["Spell1", "staff_spell1"], ["Spell2", "staff_spell2"], ["Idle_Weapon", "staff_idle", L], ["Idle_Attacking", "staff_guard", L], ["Run_Weapon", "staff_run", L]])
	# arco: puxar e soltar numa animação só
	var full := (lib.get_animation("bow_draw") as Animation).duplicate(true) as Animation
	var shot := lib.get_animation("bow_shoot")
	var at := full.length
	full.length = at + shot.length
	for i in shot.get_track_count():
		var j := full.find_track(shot.track_get_path(i), shot.track_get_type(i))
		for k in range(1, shot.track_get_key_count(i)):
			full.track_insert_key(j, at + shot.track_get_key_time(i, k), shot.track_get_key_value(i, k))
	lib.add_animation("bow_full", full)
	lib.remove_animation("bow_draw")
	lib.remove_animation("bow_shoot")
	var err := ResourceSaver.save(lib, HEROES + "animacoes.res", ResourceSaver.FLAG_COMPRESS)
	print("gravado: ", error_string(err), "  ", lib.get_animation_list().size(), " animações, ", FileAccess.get_file_as_bytes(HEROES + "animacoes.res").size() / 1024, " KB")
	quit()
