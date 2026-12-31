extends SceneTree

## Runner de pruebas sin dependencias externas. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd
## Devuelve código 0 si todo pasa y 1 si algo falla. `--fixed-fps 60` avanza un tick de
## física por frame sin esperar al reloj real; sin él las pruebas pasan igual, pero
## tardan lo mismo que la simulación en tiempo real.
## Cualquier error o aviso del motor durante las suites cuenta como fallo (ErrorCatcher).
## `-- --self-check-fail` añade un fallo forzado para comprobar el código de salida.

const SUITES: Array[String] = [
	"res://tests/suites/test_boot.gd",
	"res://tests/suites/test_lab_movement.gd",
	"res://tests/suites/test_inertia.gd",
	"res://tests/suites/test_gait.gd",
	"res://tests/suites/test_stop.gd",
	"res://tests/suites/test_posture_interrupt.gd",
	"res://tests/suites/test_dive.gd",
	"res://tests/suites/test_weapon_ready.gd",
	"res://tests/suites/test_weapon_stability.gd",
	"res://tests/suites/test_recoil.gd",
	"res://tests/suites/test_merged_body.gd",
	"res://tests/suites/test_carry_pace.gd",
	"res://tests/suites/test_magazine_cache.gd",
	"res://tests/suites/test_shared_animation_library.gd",
	"res://tests/suites/test_cover_debug_cache.gd",
	"res://tests/suites/test_invulnerable_tools.gd",
	"res://tests/suites/test_weapon_space.gd",
	"res://tests/suites/test_query_reuse.gd",
	"res://tests/suites/test_sim_equivalence.gd",
	"res://tests/suites/test_weapon_clearance_motion.gd",
	"res://tests/suites/test_rifle_envelope_visual.gd",
	"res://tests/suites/test_integrated_gameplay.gd",
	"res://tests/suites/test_prone_clearance.gd",
	"res://tests/suites/test_prone_compact_visual.gd",
	"res://tests/suites/test_lab_orders.gd",
	"res://tests/suites/test_lab_combat.gd",
	"res://tests/suites/test_lab_perception.gd",
	"res://tests/suites/test_lab_observability.gd",
	"res://tests/suites/test_combat_soak.gd",
	"res://tests/suites/test_lab_cover.gd",
	"res://tests/suites/test_lab_suppression.gd",
	"res://tests/suites/test_lab_cover_both.gd",
	"res://tests/suites/test_lab_squad.gd",
	"res://tests/suites/test_lab_fire_support.gd",
	"res://tests/suites/test_lab_bounds.gd",
	"res://tests/suites/test_lab_field.gd",
	"res://tests/suites/test_lab_posture.gd",
	"res://tests/suites/test_moving_fire.gd",
	"res://tests/suites/test_prone.gd",
	"res://tests/suites/test_gait_and_raise.gd",
	"res://tests/suites/test_hearing.gd",
	"res://tests/suites/test_signals.gd",
	"res://tests/suites/test_suppression_levels.gd",
	"res://tests/suites/test_contact_search.gd",
	"res://tests/suites/test_health_states.gd",
	"res://tests/suites/test_self_aid.gd",
	"res://tests/suites/test_buddy_aid.gd",
	"res://tests/suites/test_cpr.gd",
	"res://tests/suites/test_treatment.gd",
	"res://tests/suites/test_drag.gd",
	"res://tests/suites/test_soldier_visual.gd",
	"res://tests/suites/test_ragdoll.gd",
	"res://tests/suites/test_reload_visual.gd",
	"res://tests/suites/test_sling.gd",
	"res://tests/suites/test_lab_medical.gd",
	"res://tests/suites/test_help_calls.gd",
	"res://tests/suites/test_squads.gd",
	"res://tests/suites/test_cover_front.gd",
	"res://tests/suites/test_bounding_pairs.gd",
	"res://tests/suites/test_advance_flow.gd",
	"res://tests/suites/test_lean.gd",
	"res://tests/suites/test_march_stack.gd",
	"res://tests/suites/test_traffic.gd",
	"res://tests/suites/test_explosions.gd",
	"res://tests/suites/test_indirect_fire.gd",
	"res://tests/suites/test_log_echo.gd",
	"res://tests/suites/test_upper_body_layer.gd",
	"res://tests/suites/test_stride_twist.gd",
	"res://tests/suites/test_aimed_strafe.gd",
	"res://tests/suites/test_reload_walking.gd",
	"res://tests/suites/test_body_lean.gd",
	"res://tests/suites/test_foot_plant.gd",
	"res://tests/suites/test_aim_pose.gd",
	"res://tests/suites/test_building.gd",
	"res://tests/suites/test_gather.gd",
	"res://tests/suites/test_openings.gd",
	"res://tests/suites/test_opening_turns.gd",
	"res://tests/suites/test_windows.gd",
	"res://tests/suites/test_two_storey.gd",
	"res://tests/suites/test_split_clearing.gd",
	"res://tests/suites/test_stairs_clearing.gd",
	"res://tests/suites/test_house_generator.gd",
	"res://tests/suites/test_house_models.gd",
	"res://tests/suites/test_debris_look.gd",
	"res://tests/suites/test_rubble_piles.gd",
	"res://tests/suites/test_cellar_entrance.gd",
	"res://tests/suites/test_cellar_damage.gd",
	"res://tests/suites/test_cellar_floating.gd",
	"res://tests/suites/test_cellar_pit.gd",
	"res://tests/suites/test_debris_physics.gd",
	"res://tests/suites/test_he_burst.gd",
	"res://tests/suites/test_procedural_clearing.gd",
	"res://tests/suites/test_floor_perception.gd",
	"res://tests/suites/test_house_defense.gd",
	"res://tests/suites/test_stairs_assault.gd",
	"res://tests/suites/test_defender_retreat.gd",
	"res://tests/suites/test_footsteps.gd",
	"res://tests/suites/test_fire_reaction.gd",
	"res://tests/suites/test_wall_fire.gd",
	"res://tests/suites/test_give_way.gd",
	"res://tests/suites/test_aggressive_frag.gd",
	"res://tests/suites/test_utility_decision.gd",
	"res://tests/suites/test_threat_map.gd",
	"res://tests/suites/test_flank_route.gd",
	"res://tests/suites/test_reaction_time.gd",
	"res://tests/suites/test_morale.gd",
	"res://tests/suites/test_break_response.gd",
	"res://tests/suites/test_enemy_commander.gd",
	"res://tests/suites/test_map_editor.gd",
	"res://tests/suites/test_craters.gd",
	"res://tests/suites/test_ground_marks.gd",
	"res://tests/suites/test_mud.gd",
	"res://tests/suites/test_vegetation.gd",
	"res://tests/suites/test_tree_craters.gd",
	"res://tests/suites/test_vehicle_trees.gd",
	"res://tests/suites/test_roads.gd",
	"res://tests/suites/test_smooth_blasts.gd",
	"res://tests/suites/test_native_code.gd",
	"res://tests/suites/test_trenches.gd",
	"res://tests/suites/test_trench_digging.gd",
	"res://tests/suites/test_trench_styles.gd",
	"res://tests/suites/test_trench_shelters.gd",
	"res://tests/suites/test_shelter_entry.gd",
	"res://tests/suites/test_blast_effects.gd",
	"res://tests/suites/test_gas.gd",
	"res://tests/suites/test_structures.gd",
	"res://tests/suites/test_obstacles.gd",
	"res://tests/suites/test_earthworks.gd",
	"res://tests/suites/test_room_defense.gd",
	"res://tests/suites/test_clearing.gd",
	"res://tests/suites/test_entry_support.gd",
	"res://tests/suites/test_corner_throw.gd",
	"res://tests/suites/test_stack_flank.gd",
	"res://tests/suites/test_window_suppress.gd",
	"res://tests/suites/test_vault.gd",
	"res://tests/suites/test_blast_shock.gd",
	"res://tests/suites/test_wounds.gd",
	"res://tests/suites/test_building_entry.gd",
	"res://tests/suites/test_sound.gd",
	"res://tests/suites/test_sound_lab.gd",
	"res://tests/suites/test_sound_tune.gd",
	"res://tests/suites/test_sound_editor.gd",
	"res://tests/suites/test_sound_variants.gd",
	"res://tests/suites/test_sound_dsp.gd",
	"res://tests/suites/test_sound_sources.gd",
	"res://tests/suites/test_sound_analyzer.gd",
	"res://tests/suites/test_sound_ui.gd",
	"res://tests/suites/test_vehicles.gd",
	"res://tests/suites/test_vehicle_hull_smoke.gd",
	"res://tests/suites/test_vehicle_damage.gd",
	"res://tests/suites/test_vehicle_effects.gd",
	"res://tests/suites/test_vehicle_explosion.gd",
	"res://tests/suites/test_vehicle_mobility.gd",
	"res://tests/suites/test_vehicle_dismount.gd",
	"res://tests/suites/test_vehicle_medevac.gd",
	"res://tests/suites/test_vehicle_tow.gd",
	"res://tests/suites/test_vehicle_btr.gd",
	"res://tests/suites/test_vehicle_bmp.gd",
	"res://tests/suites/test_bmis_hud.gd",
	"res://tests/suites/test_day_cycle.gd",
	"res://tests/suites/test_bmis_orders.gd",
	"res://tests/suites/test_identity.gd",
	"res://tests/suites/test_support_calls.gd",
	"res://tests/suites/test_gunner_view.gd",
	"res://tests/suites/test_vehicle_tires.gd",
	"res://tests/suites/test_vehicle_wheel_wreck.gd",
	"res://tests/suites/test_pack_sway.gd",
	"res://tests/suites/test_soldiers_v2.gd",
	"res://tests/suites/test_soldier_physics.gd",
]


func _initialize() -> void:
	_run()


func _run() -> void:
	# JUG-176: las trincheras se rehacen en el mismo cuadro (las pruebas miden justo después).
	TrenchService.async_builds = false
	# JUG-309: sin las preferencias guardadas del usuario (ni pisarlas), cualquiera sea el orden de las suites.
	HudSettings.persistent = false
	# JUG-191: los tramos de camino rotos, también en el mismo cuadro.
	RoadNetwork.async_damage = false
	VehicleBlastDamage.spread = false
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var checks := 0
	var failures := 0
	# `-- --suite <texto>[,<texto>…]`: solo las suites cuya ruta contiene alguno (para iterar deprisa).
	var args := OS.get_cmdline_user_args()
	var only := args[args.find("--suite") + 1] if args.find("--suite") >= 0 and args.find("--suite") + 1 < args.size() else ""
	# `-- --no-inertia`: todas las suites con el movimiento de antes (D169, JUG-003); `--inertia`
	# la fuerza encendida.
	Locomotion.inertia_enabled = args.has("--inertia") or not args.has("--no-inertia")
	print("Inercia del cuerpo: %s" % ("encendida" if Locomotion.inertia_enabled else "apagada"))
	# Varias separadas por comas (JUG-083: reproducir fallos que dependen del orden de las suites).
	var wanted := only.split(",", false)
	for path in SUITES:
		if not only.is_empty() and not Array(wanted).any(func(part: String) -> bool: return path.contains(part)):
			continue
		print("== %s" % path)
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			# Un error de sintaxis no debe colgar el runner: cuenta como fallo y se sigue.
			print("  FAIL: la suite no carga (error de sintaxis)")
			checks += 1
			failures += 1
			continue
		var suite: TestSuite = script.new()
		suite.tree = self
		SoldierVisual.animation_lod_enabled = not suite.full_rate_animation
		await suite.run()
		SoldierVisual.animation_lod_enabled = true
		checks += suite.checks
		failures += suite.failures

	OS.remove_logger(catcher)
	checks += 1
	if catcher.count == 0:
		print("  PASS: ningún error ni aviso del motor durante las suites")
	else:
		failures += 1
		print("  FAIL: %d errores o avisos del motor durante las suites:" % catcher.count)
		for sample in catcher.samples:
			print("    %s" % sample)

	if OS.get_cmdline_user_args().has("--self-check-fail"):
		print("  FAIL: fallo forzado por --self-check-fail")
		checks += 1
		failures += 1

	print("RESULTADO: %s — %d comprobación(es), %d fallo(s)" % [
		"OK" if failures == 0 else "FALLÓ", checks, failures,
	])
	quit(1 if failures > 0 else 0)
