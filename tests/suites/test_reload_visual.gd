extends TestSuite

## ART-011: el soldado quieto que recarga reproduce la recarga de su postura al ritmo de
## WeaponComponent; el cargador del fusil sale del arma (va al portacargadores del pecho) y
## vuelve a su sitio al terminar. Fuera de la mano el cargador está puesto.
const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
## A media recarga el cargador está en el pecho, lejos del arma (m).
const OUT_OF_RIFLE: float = 0.12
## Al terminar, de vuelta en su sitio (m).
const SEATED: float = 0.01


func run() -> void:
	var harness := LabHarness.new(tree, LAB_SCENE)
	var lab := await harness.open() as LabPosture
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.peek.enabled = false
	lab.help_calls.enabled = false
	var soldier := lab.player_units[0] as Soldier
	# Medir agarre/recarga con espacio; la espera/giro cerca del muro se prueba en INT.
	soldier.global_position.z -= 1.0
	var visual := soldier.get_node("SoldierVisual") as SoldierVisual
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var prop := visual.weapon_prop()
	check(prop != null and prop.has_magazine(), "ART11-01: el fusil tiene su pieza «Magazine»")
	for animation_name in SoldierVisual.RELOAD_ANIMATIONS:
		check(player.has_animation(animation_name), "ART11-01: animación %s" % animation_name)
	if prop == null or not prop.has_magazine():
		await harness.close_lab()
		return
	for i in 30:
		await tree.process_frame
	var seated := _magazine_in_rifle(prop)
	soldier.weapon.rounds_in_magazine = 0
	check(soldier.weapon.start_reload(), "ART11-03: empieza a recargar")
	var reload_ticks := soldier.weapon.definition.reload_ticks()
	var farthest := 0.0
	var played := false
	while soldier.weapon.is_reloading():
		await tree.physics_frame
		played = played or player.assigned_animation == SoldierVisual.RELOAD_ANIMATIONS[0]
		farthest = maxf(farthest, _magazine_in_rifle(prop).distance_to(seated))
	check(played, "ART11-03: quieto y de pie, reproduce «reload»")
	check(farthest > OUT_OF_RIFLE,
		"ART11-03: el cargador sale del arma durante la recarga (hasta %.2f m)" % farthest)
	check(soldier.weapon.rounds_in_magazine == soldier.weapon.definition.magazine_size,
		"ART11-03: la mecánica llenó el cargador en %d ticks" % reload_ticks)
	for i in 20:
		await tree.process_frame
	var back := _magazine_in_rifle(prop).distance_to(seated)
	check(back < SEATED, "ART11-03: al terminar, el cargador vuelve a su sitio (a %.3f m)" % back)
	# Suelto, el cargador está puesto aunque lo dejara a medias.
	soldier.weapon.rounds_in_magazine = 0
	soldier.weapon.start_reload()
	for i in reload_ticks / 2:
		await tree.physics_frame
	prop.drop()
	var loose := _magazine_in_rifle(prop).distance_to(seated)
	check(loose < SEATED, "ART11-03: el fusil soltado lleva el cargador puesto (a %.3f m)" % loose)
	await harness.close_lab()


## El cargador en las coordenadas del fusil.
func _magazine_in_rifle(prop: WeaponProp) -> Vector3:
	return prop.global_transform.affine_inverse() * prop.magazine_position()
