extends TestSuite

## WB-1 (JUG-094, D283): creador de mapas.
## - ME-01: guardar y cargar un mapa da las mismas alturas y apariciones.
## - ME-02: cada pincel cambia solo dentro de su radio y en el sentido esperado.
## - ME-03: en el editor, deshacer y rehacer un trazo y una aparición devuelven el estado exacto.
## - ME-04: la colisión del terreno coincide con `MapData.height_at` (rayos hacia abajo, también
##   dentro de las celdas, a los dos lados de su diagonal).
## - ME-05: el mapa se juega (MapLab): los escuadrones aparecen sobre el terreno y un soldado sube
##   por orden a la cima de una colina.
## WB-2 (JUG-095, D284), objetos:
## - ME-06: guardar y cargar conserva los objetos (también los de una definición desconocida).
## - ME-07: en el editor, colocar, mover, girar y borrar un objeto, y deshacer y rehacer cada paso,
##   dejan los datos exactos; el validador avisa de un soldado que aparecería dentro de un objeto
##   y de una definición desconocida.
## - ME-08: en cuesta, la base del objeto queda a la altura más baja bajo su huella (no flota).
## - ME-09: en la partida, los objetos del mapa dan superficies de cobertura, los sacos terreros
##   enlaces de salto, y un soldado rodea un muro alto para llegar detrás.
## WB-3 (JUG-096, D285), casas y texturas:
## - ME-10: TextureLibrary encuentra las texturas descargadas (paredes, pasto, barro, tierra,
##   asfalto) y sus materiales llevan color y normal (PNG, no el EXR que Godot no lee).
## - ME-11: una casa colocada en el editor lleva la textura elegida en todas las paredes y en el
##   suelo; pintar una pared cambia solo esa; deshacer la devuelve; guardar y cargar la conserva.
## - ME-12: el rayo de «Pintar pared» encuentra la pared de casa bajo el ratón (con el techo oculto).
## - ME-13: el validador avisa de una casa en desnivel; «Aplanar bajo la casa» lo resuelve y se deshace.
## - ME-14: en la partida, la casa del mapa es un edificio válido de la IA, da cobertura y un
##   soldado entra por orden a una habitación; con él dentro se quita el techo.
## - ME-19 (JUG-099): en esa casa, un soldado que va a una habitación tras una puerta interior
##   cerrada la tumba de una patada y llega (antes la partida de mapas no tenía DoorBreaching).
## JUG-100 (D288), casas rurales ucranianas (doc 19):
## - ME-20: 40 semillas dan casas de una planta con veranda, entrada, 2 o más ventanas a la calle,
##   huecos que no se pisan, y un Building válido; el estilo «lab» sigue dando la casa de antes.
## - ME-21: en la partida, un soldado sube los escalones del zócalo y llega a la habitación más
##   alejada de la entrada (pasando por las puertas interiores).
## JUG-101 (D290), pueblo:
## - ME-22: «Valla en línea» pone los tramos seguidos y girados a lo largo de la línea (también en
##   diagonal); deshacer los quita todos de una vez y rehacer los devuelve.
## - ME-23: 30 semillas de dos plantas dan casas válidas con escalera, recibidor y rellano; en la
##   partida un soldado sube y llega a la habitación de arriba más lejana.
## - ME-24: la bodega (JUG-102: enterrada) es un edificio válido de dos plantas con escalera; en la
##   partida un soldado baja a la bóveda (tumbando la puerta si está cerrada), que queda una planta
##   por debajo del terreno, con la tierra de encima a ras.
## - ME-27 (JUG-102): la casa no sigue al terreno: un montículo contra su pared y un hoyo al lado no
##   la mueven, el terreno no asoma dentro (pozo y parche) y el trozo de malla la recorta; altura y
##   giro por los ejes con deshacer; se guarda la altura. En la partida (ME-27b), con el montículo, la
##   casa es válida, el montículo se pisa y dentro el navmesh sigue en el suelo.
## - ME-29 (JUG-104): un hoyo hondo junto a la pared no impide probar el mapa; solo avisa. ME-13 lee
##   ahora el aviso en `warnings()` (antes era un problema de `validate()` que bloqueaba jugar).
## - ME-28 (JUG-103): con 8 casas en un mapa de 256 m, pintar junto a una pared tarda poco por paso
##   (antes se congelaba) y la colisión rehecha por partes es igual que rehecha entera.
## - ME-25: casas dañadas (una y dos plantas, y la de laboratorio): edificio válido, huecos sin pisarse
##   ni por encima de la pared, lo mismo para la misma semilla. JUG-102 (D292): conservan el tejado,
##   con agujeros si es inclinado, 2 o más impactos en las paredes y ventanas rotas (la brecha es
##   opcional). JUG-111 (D301): ya no hay casas en ruinas (se hacen rompiéndolas y guardando el campo).
## - ME-26: en la partida, un soldado que viene del lado de una brecha a ras de suelo de una casa dañada
##   entra por ella (sube la rampa de cascotes). JUG-111 (D304): antes se quedaba quieto a 14 m: el
##   navmesh junto a la rampa queda 0,7 m sobre el suelo y el agente no daba por alcanzado su primer
##   punto (path_desired_distance 0,6 medido en 3D); ahora el navmesh se hornea más pegado al suelo.
## - ME-30 (JUG-112, D303): en la partida, un cráter y dos explosiones contra una casa; «Guardar el campo
##   en el mapa» lo escribe en el archivo; al volver a cargar el mapa, la casa tiene las mismas piezas en
##   pie y los mismos agujeros, los escombros y los cascotes siguen ahí (casi todos quietos), el cráter
##   sigue en el terreno y la casa es un edificio válido; «Borrar el campo» deja la casa entera y el
##   terreno como estaba.
## WB-4 (JUG-097, D286), suelo:
## - ME-15: pintar barro pone de base el pasto y el barro donde se pinta (pesos que suman 255),
##   el terreno pasa al shader de capas con la textura del barro, deshacer vuelve al terreno sin
##   capas y rehacer da los mismos pesos; guardar y cargar los conserva.
## - ME-31 (JUG-144): suelos procedurales en la biblioteca, base del pincel, giro guardado y material.
## - ME-16: la partida en ese mapa dibuja el suelo con el shader de capas.
## WB-4 (JUG-098, D287), pasto alto:
## - ME-17: pintar pasto pone matas solo donde se pinta; borrar las quita; deshacer y rehacer
##   devuelven las mismas matas; guardar y cargar conserva la densidad; la partida las dibuja.
## JUG-150 (D344), HUD del creador:
## - ME-32: el HUD tiene barra superior, barra de herramientas, panel derecho y barra de estado; cada
##   herramienta abre su página y marca su botón; cada atajo (1–9, 0, P, V, B, L, C) elige su
##   herramienta; escribiendo en un campo, un atajo no cambia la herramienta ni mueve la cámara, y un
##   clic en el mapa devuelve los atajos; los paneles solo paran el ratón dentro de su rectángulo
##   (clic en el panel no pone nada; en el mapa, sí); capa o grupo bloqueado no se edita y oculto no se
##   ve; «Sin guardar» y guardar; Historial con una fila por operación; borrar el campo guardado pide
##   confirmación; volver de probar recupera cámara, herramienta, capas y página. JUG-151: también el
##   historial; Tab y Mayús+Tab recorren los controles en el orden fijo del HUD.
## JUG-151 (D345, D346):
## - ME-33: un mapa de la versión 1 carga con las capas por defecto; lo nuevo va a la capa elegida o,
##   en automático, a la de su tipo; un grupo oculto o bloqueado oculta o bloquea sus capas; renombrar,
##   ordenar, pegar (IDs nuevos) y borrar (pasando lo que tiene a su tipo) se deshacen; las capas por
##   defecto no se borran; pasar el elegido a otra capa; guardar y cargar conserva capas y destinos.
## - ME-34: el borrador de cosas respeta las capas bloqueadas, parte un camino y es un deshacer por
##   trazo; borrar suelo vuelve a la base; el cubo contiguo no pasa a lo distinto (tolerancia 0), se
##   deshace; rectángulo y pasto en todo el mapa.
## JUG-152 (C-1, D348):
## - ME-35: la regla mide en planta y sobre el terreno (una loma: sube y baja), suma tramos, quita el
##   último punto con Retroceso, termina con Enter, borra con Esc, se ve solo con la Regla, no marca
##   «Sin guardar» ni entra en deshacer; el HUD muestra los datos.
## JUG-153 (C-2, D349):
## - ME-36: caja de pantalla elige lo que tiene adentro; Mayús+clic suma, Ctrl+clic saca, clic en vacío
##   suelta; mover, girar alrededor del centro, arrastrar el grupo, borrar y pasar de capa son un
##   deshacer cada uno; una capa bloqueada frena el grupo; copiar y pegar (IDs nuevos, también en otro
##   mapa) y duplicar; elegir uno solo sigue como antes; el HUD cuenta los elegidos.
## JUG-166 (C-10, D363):
## - ME-49: mapa de cobertura: detrás de un muro, protegido de algún lado; dentro del muro, sin pintar; detrás
##   de una valla, solo tapado; en el campo, abierto; en un pozo de 1,5 m, cubierto; los sacos cubren al
##   agachado y no al parado; texto bajo el puntero; resumen; un cambio del mapa pide recalcular; HUD; quitar.
## JUG-165 (D362):
## - ME-50 (JUG-173, D372/D373): cambiar el tipo de la casa de una parcela la reacomoda (misma casa, fachada
##   a 6 m, nada pisa la casa, un deshacer); variante de objetos con modelo en el creador (nuevo, elegido, deshacer).
## - ME-47 (ampliada): además, hojas del portón en sus bisagras, abiertas hacia adentro; patio de tierra y
##   huerta arada pintados a mano, y deshacer los devuelve con sus capas; frutales.
## - ME-48: aplanado del patio en ladera (afuera no cambia; deshacer exacto); lo que ya había (el árbol
##   donde va la casa se quita, el muro y el camino dejan hueco en la valla, sin quitar el árbol frena la
##   casa); calle con casas arrastrada (camino y 10 parcelas mirando a la calle, vallas compartidas sin
##   repetir, un deshacer) y a lo largo de un camino curvo sin casas encimadas; portón cerrado en la
##   partida: fuera de la región de navegación, se abre hacia adentro cuando llega un cuerpo y lo deja pasar.
## JUG-164 (C-9, D361):
## - ME-47: parcela: un clic pone valla (frente con hueco de portón y dos hojas abiertas hacia adentro),
##   casa con la fachada a la calle a la distancia pedida, del lado contrario al portón, y los cuatro anexos
##   alineados, sin pisarse y adentro de la valla; un solo paso «Parcela» que se deshace y rehace entero;
##   girada con R; espejada; en una parcela chica avisa lo que no entra; botón y página del HUD.
## JUG-163 (D360):
## - ME-46: casilla «Puente» del panel (tramo del nodo elegido; un paso); pegar una capa con un camino
##   encima de otra obra avisa.
## JUG-162 (D359):
## - ME-45: caminos: con «Seleccionar», un clic en un camino lo elige (pasa a «Camino»); clic en un nodo
##   lo elige; Supr lo quita (un paso); el panel tiene altura, talud y corona y la altura cambia el nodo
##   elegido; el borrador corta un camino en terraplén y el terreno vuelve, con deshacer exacto.
## JUG-161 (C-8, D358):
## - ME-44: sellos de relieve: loma (3 m en el centro, nada en el borde, baja de a poco), hondonada,
##   meseta con la parte de arriba plana, terraplén girado 90° con arriba plano y nada fuera de su
##   ancho; dos lomas se suman; un paso «Sello: loma» que se deshace; la caja sobre la loma sube con
##   el terreno; capa de terreno bloqueada; rejilla; HUD (alto ↔ profundidad).
## JUG-160 (C-7, D357):
## - ME-43: línea de visión: una pared alta tapa lo de atrás y no lo de adelante ni el costado; un muro
##   bajo tapa a un acostado pero no a uno parado; una loma tapa, salvo con los ojos 15 m más altos; poner
##   una pared nueva la recalcula sola; el alcance cambia el paso; «Quitar» la saca; HUD en Análisis.
## JUG-159 (D356):
## - ME-42: las reglas del pintado automático se guardan con el mapa y vuelven al cargarlo (cambiarlas
##   deja «Sin guardar»; un mapa sin reglas trae las de fábrica; una textura que no existe queda vacía);
##   el cálculo en hilos da lo mismo que el pincel vértice por vértice; deshacer un pintado solo de suelo
##   no toca las alturas.
## JUG-158 (D355):
## - ME-41: reglas del pintado automático que se agregan, sacan y reordenan (y el HUD las sigue); regla
##   «cerca de un camino»; borde irregular (el límite varía entre filas, sin él no); regla de pasto alto
##   sin textura (no toca el suelo) con deshacer; el historial guarda solo los vértices cambiados;
##   «Borrar cosas» saca el pasto alto del pincel (con su filtro), con deshacer, y sin el filtro no.
## JUG-157 (C-6, D354):
## - ME-40: el pintado automático pone barro en lo bajo, pasto seco en lo alto y grava en lo empinado
##   (la última regla manda), deja la base en lo llano, los pesos suman 255, es un deshacer; se corrige
##   pintando encima y «No tocar lo ya pintado» lo respeta; el pincel «Auto» solo cambia donde pasa;
##   la capa de suelo bloqueada lo impide.
## JUG-156 (C-5, D353):
## - ME-39: el pincel de dispersión llena hasta la densidad pedida sin pisarse ni pisar el camino ni
##   lo que ya está, no pasa de la densidad al repetir, es un deshacer por trazo, Mayús saca solo los
##   de la lista, no pone nada donde aparecen soldados, respeta la capa bloqueada; el tamaño («scale») cambia la huella y la caja de colisión.
## JUG-155 (D351, D352):
## - ME-38: huellas giradas que se pisan o no; ejes del elegido para la rejilla y alinear; rejilla
##   dibujada con profundidad; repetir saltea lugares ocupados; plantilla: guardar la selección, lista,
##   elegir (herramienta y página), poner girada con un deshacer, altura a mano de la casa en otro
##   mapa, vista previa sin colisión, renombrar y borrar.
## JUG-154 (C-3, D350):
## - ME-37: la rejilla ajusta al colocar, arrastrar uno, arrastrar el grupo y pegar; G la prende y
##   apaga (el HUD se entera); se dibuja alrededor del ratón; repetir en rejilla (también girada) es un
##   deshacer y tiene tope; «variar» da otra semilla a las casas copiadas; alinear, repartir e igualar el giro son un deshacer cada uno.

## JUG-184 (mapas grandes):
## - ME-51: el creador ofrece 1024 m; un mapa nuevo de 1024 m tiene la colisión en teselas que coinciden con
##   `MapData.height_at` (también sobre la unión de dos teselas); subir el terreno en una esquina tarda poco
##   por paso y solo cambia esa tesela; pintar con una textura nueva no rehace todo el mapa; guardar y cargar
##   da las mismas alturas y pesos de suelo.
## - ME-52: en la partida de un mapa de 512 m la navegación va por teselas (y la de pareja): un soldado cruza
##   de una tesela a otra por orden; tras un cráter solo se vuelven a hornear las teselas que toca.
## JUG-185 (zoom lejano e imagen de fondo):
## - ME-53: «Ver todo el mapa» encuadra el mapa entero (1024 y 64 m) casi desde arriba y vuelve; la partida no cambia.
## - ME-54: imagen de fondo cargada, movida, girada, escalada y calibrada con deshacer; guardada y vuelta a abrir
##   con su transformación; sin el archivo el mapa abre con aviso.
## - ME-55: la partida no dibuja la imagen de fondo.
## JUG-186 (rendimiento del creador):
## - ME-56: cada edición construye solo los nodos de objetos que cambiaron (colocar, valla, mover, girar,
##   borrar, deshacer, rehacer, trazo de terreno); deshacer un objeto no rehace los caminos; el resultado es
##   igual a rehacer todo.
const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const TEST_ID: String = "prueba_me"
const HILL: Vector3 = Vector3(0, 0, -20)
const HILL_RADIUS: float = 14.0
const HILL_HEIGHT: float = 5.0
const CLIMB_SECONDS: int = 40


func run() -> void:
	_check_round_trip()
	_check_brushes()
	await _check_history()
	await _check_collision()
	await _check_play()
	_check_object_round_trip()
	await _check_object_editing()
	_check_object_on_slope()
	await _check_objects_in_play()
	_check_texture_library()
	await _check_procedural_ground()
	await _check_house_editing()
	await _check_house_flatten()
	await _check_house_in_play()
	await _check_ground_paint()
	await _check_grass()
	await _check_interior_door()
	await _check_ukrainian_houses()
	await _check_deep_room()
	await _check_fence_line()
	await _check_two_storey()
	await _check_cellar()
	await _check_terrain_independence()
	await _check_paint_near_houses()
	await _check_pit_does_not_block_play()
	await _check_damage_states()
	await _check_breach_entry()
	await _check_saved_field()
	await _check_hud()
	await _check_layers()
	await _check_eraser_and_bucket()
	await _check_ruler()
	await _check_group_selection()
	await _check_repeat_align_snap()
	await _check_axes_and_templates()
	await _check_scatter()
	await _check_auto_paint()
	await _check_auto_paint_more()
	await _check_auto_rules_saved()
	await _check_viewshed()
	await _check_stamps()
	await _check_road_select()
	await _check_bridge_panel()
	await _check_plot()
	await _check_plot_more()
	await _check_plot_refit()
	await _check_cover_map()
	await _check_large_map()
	await _check_large_map_play()
	await _check_overview()
	await _check_backdrop()
	await _check_backdrop_not_in_play()
	await _check_incremental_objects()
	DirAccess.remove_absolute(MapData.path_for(TEST_ID))


## JUG-185: «Ver todo el mapa» en uno de 1024 m (y en uno de 64): la rueda llega hasta ahí, la cámara queda
## casi cenital, las cuatro esquinas caen en la zona libre de paneles, el plano lejano las alcanza, las
## sombras se apagan y el pasto (que se ve hasta 140 m de la cámara) no se dibuja; otra vez vuelve a la
## vista de antes. La cámara de la partida no cambia.
func _check_overview() -> void:
	var view := SubViewport.new()
	view.size = LabHarness.VIEWPORT_SIZE
	tree.root.add_child(view)
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	view.add_child(editor)
	await tree.physics_frame
	var results: Array[String] = []
	var ok := true
	for size: int in [1024, 64]:
		editor.new_map(size, TEST_ID)
		await tree.process_frame
		var cam := editor.camera
		cam.center_on(Vector3(30, 0, -20))
		cam.rotation.y = 0.7
		cam.distance = TacticalCamera.DEFAULT_DISTANCE
		var before_position := cam.position
		var wheel_max := true
		for k in 60:
			cam.zoom(-1)
		wheel_max = is_equal_approx(cam.distance, cam.max_distance)
		var wheel_steps := 0
		cam.distance = TacticalCamera.DEFAULT_DISTANCE
		while cam.distance < cam.max_distance - 0.01 and wheel_steps < 100:
			cam.zoom(-1)
			wheel_steps += 1
		cam.distance = TacticalCamera.DEFAULT_DISTANCE
		editor.toggle_overview()
		await tree.process_frame
		var free := editor._free_view_rect()
		var half := editor.map.half_size()
		var inside := true
		var reach := 0.0
		for corner: Vector3 in [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(-half, 0, half), Vector3(half, 0, half)]:
			var point := editor.map.on_ground(corner)
			inside = inside and not cam.camera.is_position_behind(point) and free.has_point(cam.camera.unproject_position(point))
			reach = maxf(reach, cam.camera.global_position.distance_to(point))
		var no_grass := MapGrass.VISIBLE_DISTANCE + 30.0 < cam.camera.global_position.y
		var pitch := cam.pitch_degrees()
		var top_down := pitch > 87.0
		var shadows_off := not editor._sun.shadow_enabled or size < 300
		var overview := editor.is_overview() and editor.hud._overview_button.text == "Volver a la vista"
		var far := cam.camera.far
		editor.toggle_overview()
		await tree.process_frame
		var back := cam.position.is_equal_approx(before_position) and is_equal_approx(cam.rotation.y, 0.7) \
			and is_equal_approx(cam.distance, TacticalCamera.DEFAULT_DISTANCE) and not editor.is_overview() and editor._sun.shadow_enabled
		var good := wheel_max and inside and reach < far and top_down and shadows_off and overview and back and (size < 300 or no_grass)
		ok = ok and good
		results.append("%d m: rueda hasta %.0f m %s (%d pasos), esquinas en la zona libre %s, plano lejano %.0f m > %.0f m, %.1f° de inclinación, sombras apagadas %s, sin pasto %s, vuelve %s" % [
			size, cam.max_distance, wheel_max, wheel_steps, inside, far, reach, pitch, shadows_off, no_grass, back])
	# La cámara sin configurar: máximo 75 m, 60° y el paso de rueda de siempre (la partida pone 250 m, JUG-324).
	var game_camera: TacticalCamera = TacticalCamera.new()
	var game_cam := Camera3D.new()
	game_cam.name = "Camera"
	game_camera.add_child(game_cam)
	view.add_child(game_camera)
	game_camera.distance = TacticalCamera.MAX_DISTANCE
	game_camera.zoom(-3)
	var game_far := game_camera.distance
	var game_pitch := game_camera.pitch_degrees()
	game_camera.distance = TacticalCamera.DEFAULT_DISTANCE
	game_camera.zoom(1)
	var game_step := game_camera.distance
	var game_same := is_equal_approx(game_far, TacticalCamera.MAX_DISTANCE) and is_equal_approx(game_pitch, TacticalCamera.FAR_PITCH_DEG) \
		and is_equal_approx(game_step, TacticalCamera.DEFAULT_DISTANCE / TacticalCamera.ZOOM_STEP)
	check(ok and game_same, "ME-53: ver todo el mapa: %s; la partida sigue igual %s (máx. %.0f m, %.0f°)" % [" | ".join(results), game_same, game_far, game_pitch])
	view.queue_free()
	await tree.process_frame


const CALCO_TEST_PNG: String = "user://prueba_me_calco_origen.png"


## JUG-185: imagen de fondo: se carga de un PNG del disco y cubre el mapa; mover, girar, escalar y calibrar
## con dos puntos (con deshacer y rehacer); se guarda con el mapa (copia junto al mapa, campo opcional sin
## cambiar la versión) y se vuelve a abrir con su transformación; sin la imagen, el mapa abre igual con aviso;
## un archivo que no es imagen no se carga.
func _check_backdrop() -> void:
	var view := SubViewport.new()
	view.size = LabHarness.VIEWPORT_SIZE
	tree.root.add_child(view)
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	view.add_child(editor)
	await tree.physics_frame
	editor.new_map(256, TEST_ID)
	var image := Image.create(64, 32, false, Image.FORMAT_RGB8)
	image.fill(Color(0.2, 0.5, 0.9))
	image.save_png(CALCO_TEST_PNG)
	var loaded := editor.load_backdrop(ProjectSettings.globalize_path(CALCO_TEST_PNG))
	var fitted := loaded and is_equal_approx(float(editor.map.backdrop["width"]), 256.0) and is_equal_approx(float(editor.map.backdrop["height"]), 128.0) \
		and editor.backdrop.is_drawn() and editor.backdrop.image_size == Vector2i(64, 32)
	editor.hud.open_page("backdrop")
	var page_mode := editor.backdrop_mode == "move" and editor.hud._backdrop_box.visible
	editor.set_backdrop_value("x", 12.0)
	editor.set_backdrop_value("z", -7.0)
	editor.set_backdrop_value("yaw", 30.0)
	editor.set_backdrop_value("width", 200.0)
	editor.set_backdrop_value("opacity", 0.4)
	var kept_aspect := is_equal_approx(float(editor.map.backdrop["height"]), 100.0)
	# Calibrar: entre (0, 0) y (50, 0) hay 100 m de verdad: el doble, alrededor del primer punto.
	editor.set_backdrop_mode("calibrate")
	editor.backdrop.mark(Vector3(0, 0, 0))
	editor.backdrop.mark(Vector3(50, 0, 0))
	var calibrated := editor.apply_backdrop_calibration(100.0)
	var after_calibration := editor.map.backdrop.duplicate()
	var scaled := calibrated and is_equal_approx(float(after_calibration["width"]), 400.0) and is_equal_approx(float(after_calibration["x"]), 24.0) \
		and is_equal_approx(float(after_calibration["z"]), -14.0) and editor.backdrop_mode == "move"
	editor.undo()
	var undone := is_equal_approx(float(editor.map.backdrop["width"]), 200.0) and is_equal_approx(float(editor.map.backdrop["x"]), 12.0) \
		and is_equal_approx(editor.backdrop.decal().size.x, 200.0)
	editor.redo()
	var redone := editor.map.backdrop == after_calibration and is_equal_approx(editor.backdrop.decal().size.x, 400.0)
	var saved := editor.save_map(TEST_ID) == OK
	var copy_path := MapBackdrop.path_for(TEST_ID, "png")
	var copied := FileAccess.file_exists(copy_path)
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MapData.path_for(TEST_ID)))
	var same_version := raw is Dictionary and int(raw.get("schema_version", 0)) == MapData.SCHEMA_VERSION and (raw as Dictionary).has("backdrop")
	var reopened := editor.load_map(TEST_ID)
	var restored := reopened and editor.map.backdrop == after_calibration and editor.backdrop.has_image() and editor.backdrop.is_drawn() \
		and is_equal_approx(editor.backdrop.decal().size.z, 200.0) and is_equal_approx(editor.backdrop.decal().modulate.a, 0.4) \
		and is_equal_approx(editor.backdrop.decal().rotation.y, deg_to_rad(-30.0))
	# Sin la copia de la imagen: abre igual, sin dibujarla, con aviso y conservando los datos.
	var image_bytes := FileAccess.get_file_as_bytes(copy_path)
	DirAccess.remove_absolute(copy_path)
	var reopened_missing := editor.load_map(TEST_ID)
	var missing_ok := reopened_missing and not editor.backdrop.is_drawn() and editor.map.backdrop == after_calibration \
		and editor._status.text.contains("No se encontró la imagen de fondo") and not editor.hud._backdrop_box.visible
	# Un mapa sin imagen (como los de antes) no tiene el campo.
	var plain := MapData.create(64, "x").to_dict()
	var old_maps_ok := not plain.has("backdrop") and MapData.from_dict(plain).backdrop.is_empty()
	# Lo que no es una imagen no se carga.
	var text_path := "user://prueba_me_no_imagen.png"
	var bad := FileAccess.open(text_path, FileAccess.WRITE)
	bad.store_string("no soy una imagen")
	bad.close()
	var rejected := not editor.load_backdrop(ProjectSettings.globalize_path(text_path))
	DirAccess.remove_absolute(text_path)
	# Deja la copia para la prueba de la partida.
	var restore := FileAccess.open(copy_path, FileAccess.WRITE)
	restore.store_buffer(image_bytes)
	restore.close()
	check(fitted and page_mode and kept_aspect and scaled and undone and redone and saved and copied and same_version and restored and missing_ok
		and old_maps_ok and rejected,
		"ME-54: imagen cargada y ajustada al mapa %s, página Calco %s, alto sigue al ancho %s, calibrada ×2 alrededor del primer punto %s, deshacer %s rehacer %s; guardada %s con copia junto al mapa %s y la misma versión %s; reabierta con su transformación %s; sin la copia abre con aviso %s; mapas sin imagen sin el campo %s; archivo que no es imagen rechazado %s" % [
			fitted, page_mode, kept_aspect, scaled, undone, redone, saved, copied, same_version, restored, missing_ok, old_maps_ok, rejected])
	DirAccess.remove_absolute(CALCO_TEST_PNG)
	view.queue_free()
	await tree.process_frame


## JUG-185: la partida de un mapa con imagen de fondo no la dibuja (no hay calco ni su Decal).
func _check_backdrop_not_in_play() -> void:
	var map := MapData.load_file(MapData.path_for(TEST_ID))
	var has_backdrop := map != null and not map.backdrop.is_empty() and FileAccess.file_exists(MapBackdrop.path_for(TEST_ID, "png"))
	map.add_spawn("A", Vector3(0, 0, 25), 180.0, 1)
	map.add_spawn("B", Vector3(55, 0, -58), 180.0, 1)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var calcos := 0
	for node in lab.find_children("*", "", true, false):
		if node is MapBackdrop or (node is Decal and is_equal_approx((node as Decal).size.y, MapBackdrop.PROJECTION_HEIGHT)):
			calcos += 1
	check(has_backdrop and calcos == 0, "ME-55: mapa con imagen de fondo %s; en la partida hay %d calcos (0)" % [has_backdrop, calcos])
	await h.dispose()
	MapLab.map_path = ""
	DirAccess.remove_absolute(MapBackdrop.path_for(TEST_ID, "png"))


## JUG-184: lo que tarda como mucho un paso del pincel en un mapa de 1024 m (antes: 85 ms; 250 en 2048 m).
const LARGE_STEP_BUDGET_MS: float = 40.0
## Primer paso del pincel de suelo con una textura nueva (antes rehacía todo el mapa: 6 s en 1024 m).
const LARGE_GROUND_BUDGET_MS: float = 300.0


func _check_large_map() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(1024, TEST_ID)
	var offered := MapEditor.SIZES.has(1024) and editor.map.size_m == 1024
	var tiles := 0
	for child in editor.terrain.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is HeightMapShape3D:
			tiles += 1
	var corner := Vector3(490, 0, 490)
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.radius = 8.0
	editor.strength = 4.0
	editor.begin_paint(corner)
	var worst := 0.0
	for k in 8:
		var start := Time.get_ticks_usec()
		editor.paint(corner, 0.1)
		worst = maxf(worst, (Time.get_ticks_usec() - start) / 1000.0)
	editor.end_paint()
	editor.terrain.flush_collision()
	# Una loma sobre la unión de cuatro teselas (x = z = 0 es borde de tesela).
	editor.begin_paint(Vector3.ZERO)
	for k in 8:
		editor.paint(Vector3(0.4, 0, 0.3), 0.1)
	editor.end_paint()
	editor.terrain.flush_collision()
	for i in 3:
		await tree.physics_frame
	var space := editor.get_world_3d().direct_space_state
	var worst_error := 0.0
	for point: Vector3 in [corner, corner + Vector3(3.3, 0, -2.6), Vector3.ZERO, Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, -0.5),
			Vector3(-3.1, 0, 2.2), Vector3(-511.5, 0, -511.5)]:
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 100.0, point + Vector3.DOWN * 100.0, MapTerrain.WORLD_LAYER)
		var hit := space.intersect_ray(query)
		var error := absf((hit["position"] as Vector3).y - editor.map.height_at(point)) if not hit.is_empty() else 99.0
		worst_error = maxf(worst_error, error)
	var raised := editor.map.height_at(corner) > 1.0 and editor.map.height_at(Vector3.ZERO) > 1.0
	editor.ground_texture = "rubble"
	editor.select_tool(MapEditor.Tool.PAINT_GROUND)
	editor.radius = 4.0
	editor.begin_paint(Vector3(20, 0, 20))
	var start_ground := Time.get_ticks_usec()
	editor.paint(Vector3(20, 0, 20), 0.2)
	var first_ground := (Time.get_ticks_usec() - start_ground) / 1000.0
	editor.ground_texture = "brown_mud"
	start_ground = Time.get_ticks_usec()
	editor.paint(Vector3(22, 0, 20), 0.2)
	first_ground = maxf(first_ground, (Time.get_ticks_usec() - start_ground) / 1000.0)
	editor.end_paint()
	var painted := editor.map.ground_layers.size() >= 2 and editor.map.ground_weight(editor.map.index_of(532, 532), editor.map.ground_layers.find("rubble")) > 0
	var saved := editor.save_map(TEST_ID) == OK
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var same := loaded != null and loaded.size_m == 1024 and loaded.heights == editor.map.heights and loaded.ground_weights == editor.map.ground_weights
	var reopened := editor.load_map(TEST_ID) and editor.map.size_m == 1024
	check(offered and tiles == 64 and worst < LARGE_STEP_BUDGET_MS and worst_error < 0.02 and raised and first_ground < LARGE_GROUND_BUDGET_MS
		and painted and saved and same and reopened,
		"ME-51: 1024 m ofrecido %s, %d teselas de colisión (64), paso del pincel en la esquina %.1f ms (límite %.0f), colisión = alturas (peor %.3f m, también en la unión), suelo con texturas nuevas %.1f ms (límite %.0f) pintado %s; guardado %s, cargado igual %s, reabierto %s" % [
			offered, tiles, worst, LARGE_STEP_BUDGET_MS, worst_error, first_ground, LARGE_GROUND_BUDGET_MS, painted, saved, same, reopened])
	editor.queue_free()
	await tree.process_frame


func _check_large_map_play() -> void:
	var map := MapData.create(512, TEST_ID)
	# Una loma suave que cruza la unión de las teselas de navegación (x = 0 y x = 64 son bordes).
	for iz in map.side():
		for ix in map.side():
			var point := map.vertex_position(ix, iz)
			map.set_height(ix, iz, 2.0 * exp(-pow((point.x - 30.0) / 25.0, 2.0)))
	map.add_spawn("A", Vector3(-10, 0, 20), 90.0, 2)
	map.add_spawn("B", Vector3(150, 0, -150), 180.0, 1)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	# Primero las teselas junto a las apariciones; el resto llega ya jugando.
	var first_tiles := lab.nav_tiles.region_rids().size() if lab.nav_tiles != null else 0
	var deadline := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < deadline:
		if lab.nav_tiles != null and lab.nav_tiles.is_complete() and lab._pair_tiles.is_complete() and not lab.is_navigation_baking():
			break
		await tree.physics_frame
	var tiled := lab.nav_tiles != null and lab.nav_tiles.region_rids().size() == 64 and first_tiles > 0
	var pair_ok := lab.pair_map.is_valid() and NavigationServer3D.map_get_regions(lab.pair_map).size() == 64
	var walker := lab.player_units[0]
	var target := map.on_ground(Vector3(75, 0, 24))
	var command := h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], target)
	var accepted := not lab.dispatcher.submit(command).accepted_actor_ids.is_empty()
	var reached := false
	for frame in 40 * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		if GroundMath.flat_distance(walker.global_position, target) < 1.5 and not walker.locomotion.is_moving:
			reached = true
			break
	# Un cráter (como lo avisa CraterService): solo se vuelven a hornear las teselas que toca.
	var before := lab.nav_tiles.tiles_baked
	var rebakes := lab.nav_rebakes
	var finished := [false]
	var on_baked := func() -> void: finished[0] = true
	lab.navigation_region.bake_finished.connect(on_baked)
	lab.craters.crater_made.emit("prueba", map.on_ground(Vector3(-100, 0, -100)), 3.0, 1.0)
	lab.craters.navigation_dirty.emit()
	for frame in 600:
		await tree.physics_frame
		if finished[0]:
			break
	lab.navigation_region.bake_finished.disconnect(on_baked)
	var rebaked := lab.nav_tiles.tiles_baked - before
	check(tiled and pair_ok and accepted and reached and finished[0] and lab.nav_rebakes == rebakes + 1 and rebaked >= 1 and rebaked <= 4,
		"ME-52: 512 m con navegación por teselas %s (%d al empezar; de pareja %s); cruza de tesela por orden %s (a %.1f m); tras un cráter se hornearon %d teselas (1-4) y se avisó %s" % [
			tiled, first_tiles, pair_ok, reached, GroundMath.flat_distance(walker.global_position, target), rebaked, finished[0]])
	await h.dispose()
	MapLab.map_path = ""


## JUG-103: pintar el terreno junto a una casa con muchas casas en el mapa no congela el editor:
## cada paso del pincel rehace solo las plantas cercanas (antes, todas: 250 ms por paso con 8 casas
## y el editor se congelaba) y lo rehecho por partes es igual que rehacerlo todo.
const PAINT_STEP_BUDGET_MS: float = 120.0


func _check_paint_near_houses() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(256, TEST_ID)
	editor.house_seed = HOUSE_SEED
	var first: MapData.MapObject = null
	for i in 8:
		var item := editor.place_object(Vector3(-90.0 + (i % 4) * 22.0, 0, -90.0 + (i / 4) * 22.0), MapObjectCatalog.HOUSE_ID, 0.0)
		if first == null:
			first = item
	await tree.physics_frame
	var half := MapObjectBuilder.footprint_half(first)
	var edge := Vector3(first.x + half.x + 0.8, 0, first.z)
	var worst := 0.0
	for tool: int in [MapEditor.Tool.RAISE, MapEditor.Tool.LOWER]:
		editor.select_tool(tool)
		editor.radius = 3.0
		editor.strength = 4.0
		editor.begin_paint(edge)
		for k in 6:
			var start := Time.get_ticks_usec()
			editor.paint(edge, 0.1)
			worst = maxf(worst, (Time.get_ticks_usec() - start) / 1000.0)
		editor.end_paint()
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.begin_paint(edge)
	editor.paint(edge, 0.3)
	var partial := editor.terrain.collision_heights().duplicate()
	var partial_faces := editor.terrain.patch_faces().size()
	editor.terrain._update_collision(Rect2i())
	var same := partial == editor.terrain.collision_heights() and partial_faces == editor.terrain.patch_faces().size()
	editor.end_paint()
	check(worst < PAINT_STEP_BUDGET_MS and same and partial_faces > 0,
		"ME-28: con 8 casas en 256 m, el paso del pincel junto a una pared tarda como mucho %.1f ms (límite %.0f); colisión por partes igual que entera %s (%d caras de parche)" % [
			worst, PAINT_STEP_BUDGET_MS, same, partial_faces / 3])
	editor.queue_free()
	await tree.physics_frame


## JUG-104: un hoyo hondo junto a la pared de una casa (lo que pidió el usuario en JUG-102) no
## impide probar el mapa: solo avisa (antes el validador lo bloqueaba y no se podía jugar).
func _check_pit_does_not_block_play() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.house_seed = HOUSE_SEED
	var house := editor.place_object(Vector3.ZERO, MapObjectCatalog.HOUSE_ID, 0.0)
	editor.place_spawn("A", Vector3(0, 0, -24))
	var half := MapObjectBuilder.footprint_half(house)
	var pit_at := Vector3(half.x + 1.2, 0, 0)
	editor.select_tool(MapEditor.Tool.LOWER)
	editor.radius = 2.5
	editor.strength = 6.0
	editor.begin_paint(pit_at)
	for k in 14:
		editor.paint(pit_at, 0.1)
	editor.end_paint()
	var exposure := MapObjectBuilder.max_exposure(editor.map, house)
	var problems := editor.validate()
	var warnings := editor.warnings()
	check(exposure > MapEditor.MAX_HOUSE_EXPOSURE and problems.is_empty() and not warnings.is_empty(),
		"ME-29: hoyo junto a la pared (el suelo queda %.2f m sobre él): se puede probar %s %s; avisa %s" % [
			exposure, problems.is_empty(), problems, warnings])
	editor.queue_free()
	await tree.physics_frame


## Una colina suave: `HILL_HEIGHT` m en el centro, con caída coseno hasta `HILL_RADIUS`.
static func _hill_map(size: int) -> MapData:
	var map := MapData.create(size, TEST_ID)
	for iz in map.side():
		for ix in map.side():
			var point := map.vertex_position(ix, iz)
			var distance := Vector2(point.x - HILL.x, point.z - HILL.z).length()
			if distance < HILL_RADIUS:
				map.set_height(ix, iz, HILL_HEIGHT * (0.5 + 0.5 * cos(PI * distance / HILL_RADIUS)))
	return map


func _check_round_trip() -> void:
	var map := _hill_map(64)
	map.add_spawn("A", Vector3(0, 0, 20), 180.0)
	map.add_spawn("B", Vector3(10, 0, -25), 0.0, 6)
	var error := map.save()
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var same := loaded != null and loaded.heights == map.heights and loaded.spawns.size() == 2 \
		and loaded.spawns[1].count == 6 and loaded.spawns[1].faction_id == "B" and is_equal_approx(loaded.spawns[0].yaw_degrees, 180.0) \
		and loaded.next_id == map.next_id
	check(error == OK and same, "ME-01: guardado %s y cargado igual (%s): %d alturas, %d apariciones" % [error_string(error), same,
		loaded.heights.size() if loaded != null else 0, loaded.spawns.size() if loaded != null else 0])


func _check_brushes() -> void:
	var map := MapData.create(64)
	var center := Vector3(4, 0, 4)
	var raise := TerrainBrush.apply(map, center, 5.0, 2.0, TerrainBrush.Mode.RAISE)
	var peak := map.height_at(center)
	var outside := map.height_at(center + Vector3(6, 0, 0))
	var raised := peak > 1.9 and is_zero_approx(outside) and raise.size != Vector2i.ZERO
	TerrainBrush.apply(map, center, 5.0, 1.0, TerrainBrush.Mode.LOWER)
	var lowered := absf(map.height_at(center) - (peak - 1.0)) < 0.05
	var before_smooth := map.height_at(center)
	TerrainBrush.apply(map, center, 5.0, 1.0, TerrainBrush.Mode.SMOOTH)
	var smoothed := map.height_at(center) < before_smooth
	TerrainBrush.apply(map, center, 5.0, 1.0, TerrainBrush.Mode.FLATTEN, 3.0)
	var flattened := absf(map.height_at(center) - 3.0) < 0.05 and is_zero_approx(map.height_at(center + Vector3(6, 0, 0)))
	check(raised and lowered and smoothed and flattened,
		"ME-02: subir %.2f m en el centro y nada a 6 m (%s); bajar %s; alisar %s; aplanar a 3 m %s" % [peak, raised, lowered, smoothed, flattened])


func _check_history() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64)
	var start := editor.map.heights.duplicate()
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.begin_paint(Vector3.ZERO)
	for i in 10:
		editor.paint(Vector3(i * 0.5, 0, 0), 0.1)
	editor.end_paint()
	var painted := editor.map.heights.duplicate()
	var spawn := editor.place_spawn("A", Vector3(10, 0, 10))
	editor.undo()
	var spawn_undone := editor.map.spawns.is_empty()
	editor.undo()
	var back := editor.map.heights == start
	editor.redo()
	var again := editor.map.heights == painted
	editor.redo()
	var spawn_back := editor.map.spawns.size() == 1 and editor.map.spawns[0].spawn_id == spawn.spawn_id
	check(painted != start and spawn_undone and back and again and spawn_back,
		"ME-03: trazo y aparición: deshacer aparición %s, deshacer trazo exacto %s, rehacer trazo %s, rehacer aparición %s" % [
			spawn_undone, back, again, spawn_back])
	editor.queue_free()
	await tree.physics_frame


func _check_collision() -> void:
	var map := _hill_map(64)
	TerrainBrush.apply(map, Vector3(15, 0, 15), 4.0, 3.0, TerrainBrush.Mode.RAISE)
	var root := Node3D.new()
	tree.root.add_child(root)
	var terrain := MapTerrain.new()
	root.add_child(terrain)
	terrain.build(map)
	for i in 3:
		await tree.physics_frame
	var space := root.get_world_3d().direct_space_state
	var worst := 0.0
	var worst_at := Vector3.ZERO
	var points: Array[Vector3] = []
	for x: float in [-6.25, -3.75, -0.3, 0.7, 2.2, 13.25, 14.75, 15.6]:
		for z: float in [-24.75, -20.25, -17.6, 13.3, 15.8, 16.4]:
			points.append(Vector3(x, 0, z))
	for point in points:
		var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 50.0, point + Vector3.DOWN * 50.0, 1)
		var hit := space.intersect_ray(query)
		var error := absf((hit["position"] as Vector3).y - map.height_at(point)) if not hit.is_empty() else INF
		if error > worst:
			worst = error
			worst_at = point
	check(worst < 0.02, "ME-04: colisión y alturas coinciden en %d puntos (peor diferencia %.3f m en %s)" % [points.size(), worst, worst_at])
	root.queue_free()
	await tree.physics_frame


func _check_play() -> void:
	var map := _hill_map(128)
	map.add_spawn("A", Vector3(0, 0, 25), 180.0)
	map.add_spawn("B", Vector3(55, 0, -58), 180.0, 2)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var on_ground := true
	for unit in lab.registry.soldiers():
		# JUG-258: la tripulación del Bradley va sentada adentro, no en el suelo.
		if unit.is_aboard():
			continue
		on_ground = on_ground and absf(unit.global_position.y - map.height_at(unit.global_position)) < 0.15
	var climber := lab.player_units[0]
	var top := map.on_ground(HILL)
	var command := h.command(Command.Kind.MOVE, [climber.entity_id] as Array[String], top)
	var result := lab.dispatcher.submit(command)
	var reached := false
	for frame in CLIMB_SECONDS * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		if GroundMath.flat_distance(climber.global_position, top) < 1.5 and not climber.locomotion.is_moving:
			reached = true
			break
	check(lab.player_units.size() == 4 and lab.hostile_units.size() == 2 and on_ground and not result.accepted_actor_ids.is_empty() and reached
		and climber.global_position.y > HILL_HEIGHT - 0.6,
		"ME-05: %d azules y %d rojos sobre el terreno (%s); sube a la colina: %s, a %.1f m de la cima y a %.2f m de altura (cima %.2f)" % [
			lab.player_units.size(), lab.hostile_units.size(), on_ground, reached, GroundMath.flat_distance(climber.global_position, top),
			climber.global_position.y, top.y])
	await h.dispose()
	MapLab.map_path = ""


func _check_object_round_trip() -> void:
	var map := MapData.create(64, TEST_ID)
	map.add_object("sandbags", Vector3(3, 0, 4), 30.0)
	map.add_object("addon_bunker", Vector3(-5, 0, 2), 0.0)
	map.save()
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var same := loaded != null and loaded.objects.size() == 2 and loaded.objects[0].to_dict() == map.objects[0].to_dict() 		and loaded.objects[1].definition_id == "addon_bunker" and loaded.next_id == map.next_id
	check(same, "ME-06: objetos guardados y cargados igual (%s), con la definición desconocida conservada" % same)


func _check_object_editing() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64)
	editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
	var item := editor.place_object(Vector3(5, 0, 5), "concrete_wall", 0.0)
	var placed := item.to_dict()
	var picked := editor.select_object_at(Vector3(7.5, 0, 5.2))
	editor.move_selected(Vector3(10, 0, -4))
	var moved := item.to_dict()
	editor.rotate_selected(45.0)
	var rotated := item.to_dict()
	editor.delete_selected()
	var deleted := editor.map.objects.is_empty()
	editor.undo()
	var back_rotated := editor.map.objects.size() == 1 and editor.map.objects[0].to_dict() == rotated
	editor.undo()
	var back_moved := editor.map.objects[0].to_dict() == moved
	editor.undo()
	var back_placed := editor.map.objects[0].to_dict() == placed
	editor.undo()
	var none := editor.map.objects.is_empty()
	for i in 4:
		editor.redo()
	var redone := editor.map.objects.is_empty()
	editor.undo()
	var nodes := editor.get_node("Objects").get_child_count()
	var history_ok := picked != null and picked.object_id == item.object_id and deleted and back_rotated and back_moved 		and back_placed and none and redone and nodes == 1
	# Validador: una aparición sobre el muro y un objeto de un addon que no está.
	editor.map.add_spawn("A", Vector3(10, 0, -4), 0.0)
	editor.map.add_object("addon_bunker", Vector3(-20, 0, -20), 0.0)
	var problems := editor.validate()
	var inside := problems.any(func(text: String) -> bool: return text.contains("dentro de"))
	var unknown := problems.any(func(text: String) -> bool: return text.contains("addon_bunker"))
	check(history_ok and inside and unknown,
		"ME-07: elegir %s, borrar %s, deshacer girar/mover/colocar %s/%s/%s, rehacer todo %s, nodos %d; validador: dentro %s, desconocida %s" % [
			picked != null, deleted, back_rotated, back_moved, back_placed, redone, nodes, inside, unknown])
	editor.queue_free()
	await tree.physics_frame


func _check_object_on_slope() -> void:
	var map := _hill_map(64)
	var item := map.add_object("concrete_wall", HILL + Vector3(6, 0, 3), 30.0)
	var base := MapObjectBuilder.base_height(map, item)
	var half := MapObjectBuilder.footprint_half(item)
	var basis := Basis(Vector3.UP, deg_to_rad(item.yaw_degrees))
	var lowest := INF
	var highest := -INF
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var ground := map.height_at(Vector3(item.x, 0, item.z) + basis * Vector3(corner.x * half.x, 0, corner.y * half.y))
		lowest = minf(lowest, ground)
		highest = maxf(highest, ground)
	check(base <= lowest + 0.001 and is_equal_approx(base, MapObjectBuilder.ground_range(map, item).x) and highest - lowest > 0.3,
		"ME-08: en cuesta (%.2f m de desnivel bajo el muro) la base está a %.2f m, la esquina más baja a %.2f m" % [highest - lowest, base, lowest])


func _check_objects_in_play() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(20, 0, 16), 180.0)
	map.add_spawn("B", Vector3(55, 0, -58), 180.0, 1)
	var wall := map.add_object("concrete_wall", Vector3(20, 0, 12), 0.0)
	var bags := map.add_object("sandbags", Vector3(-10, 0, 20), 0.0)
	map.add_object("tree", Vector3(-20, 0, 10), 0.0)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var wall_faces := 0
	var bag_faces := 0
	for surface in lab.cover.surfaces():
		if surface["owner_id"] == wall.object_id:
			wall_faces += 1
		elif surface["owner_id"] == bags.object_id:
			bag_faces += 1
	var vault_links := 0
	for vault in lab.find_children("*", "VaultVolume", true, false):
		vault_links += (vault as VaultVolume).links().size()
	var walker := lab.player_units[1]
	var target := Vector3(20, 0, 8.5)
	lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], target))
	var reached := false
	var went_through := false
	for frame in 30 * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		if wall.covers(walker.global_position, -0.05):
			went_through = true
		if GroundMath.flat_distance(walker.global_position, target) < 1.0 and not walker.locomotion.is_moving:
			reached = true
			break
	check(wall_faces >= 2 and bag_faces >= 2 and vault_links > 0 and reached and not went_through,
		"ME-09: caras de cobertura del muro %d y de los sacos %d; enlaces de salto %d; rodea el muro y llega detrás: %s (lo atravesó: %s)" % [
			wall_faces, bag_faces, vault_links, reached, went_through])
	await h.dispose()
	MapLab.map_path = ""


const HOUSE_SEED: int = 7
const WALL_TEXTURE: String = "wall_bricks_plaster"
const OTHER_WALL_TEXTURE: String = "concrete_layers"
const FLOOR_TEXTURE: String = "concrete_wall_003"


func _check_texture_library() -> void:
	TextureLibrary.rescan()
	var categories: Array[String] = []
	for id in TextureLibrary.ids():
		var category := TextureLibrary.get_entry(id).category
		if not categories.has(category):
			categories.append(category)
	var walls := TextureLibrary.ids("wall")
	var mat := TextureLibrary.material(WALL_TEXTURE)
	var entry := TextureLibrary.get_entry(WALL_TEXTURE)
	var complete := mat != null and mat.albedo_texture != null and mat.normal_texture != null and mat.roughness_texture != null \
		and entry.normal_path.ends_with(".png")
	var expected := ["wall", "grass", "mud", "dirt", "asphalt"].all(func(c: String) -> bool: return categories.has(c))
	check(walls.size() >= 3 and expected and complete,
		"ME-10: %d texturas en %s; de pared %s; %s con color, normal (%s) y rugosidad: %s" % [TextureLibrary.ids().size(), categories,
			walls, WALL_TEXTURE, entry.normal_path.get_file() if entry != null else "-", complete])


## ME-31 (JUG-144, D338): los diez suelos procedurales están en la biblioteca antes que los descargados,
## con nombre, normal y rugosidad; el pasto procedural es la base del pincel; el barro de los cráteres
## sigue siendo el descargado; el giro de una capa se guarda; el material del suelo lleva el tamaño de
## repetición de cada capa, el giro, y sin lectura girada los de dibujo regular.
func _check_procedural_ground() -> void:
	TextureLibrary.rescan()
	var procedural: Array[String] = []
	var complete := true
	for id in TextureLibrary.ids():
		var entry := TextureLibrary.get_entry(id)
		if entry.procedural:
			procedural.append(id)
			complete = complete and not entry.label.is_empty() and not entry.normal_path.is_empty() 				and not entry.roughness_path.is_empty() and load(entry.albedo_path) is Texture2D
	var first := TextureLibrary.ids().slice(0, procedural.size()) == procedural
	var base := TextureLibrary.ids("grass")[0]
	var crater_soil := TextureLibrary.first_downloaded("mud")
	var map := MapData.create(32, "prueba_suelos")
	map.ground_layer_index("proc_grass")
	map.ground_layer_index("proc_gravel")
	map.ground_layer_index("proc_concrete")
	map.set_ground_angle(2, 195.0)
	var loaded := MapData.from_dict(map.to_dict())
	var angle_kept := loaded != null and is_equal_approx(loaded.ground_angle(2), 15.0) and is_zero_approx(loaded.ground_angle(0))
	var root := Node3D.new()
	tree.root.add_child(root)
	var terrain := MapTerrain.new()
	root.add_child(terrain)
	terrain.build(map)
	await tree.process_frame
	var shader := terrain.terrain_material() as ShaderMaterial
	var tiles: Vector4 = shader.get_shader_parameter("layer_tile") if shader != null else Vector4.ZERO
	var angles: Vector4 = shader.get_shader_parameter("layer_angle") if shader != null else Vector4.ZERO
	var breakup: Vector4 = shader.get_shader_parameter("layer_breakup") if shader != null else Vector4.ZERO
	var material_ok := tiles.is_equal_approx(Vector4(4.0, 2.0, 4.0, MapTerrain.GROUND_TILE_M)) 		and is_equal_approx(angles.z, deg_to_rad(15.0)) and breakup.x == 1.0 and breakup.z == 0.0
	root.queue_free()
	# JUG-265: microrrelieve solo en lo blando: pasto con grumos, grava menos, hormigón liso.
	var relief: Vector4 = shader.get_shader_parameter("layer_relief") if shader != null else Vector4(-1, -1, -1, -1)
	check(relief.x > 0.5 and relief.y > 0.0 and relief.y < relief.x and relief.z == 0.0 and relief.w == 0.0
			and MapTerrain.relief_of(TextureLibrary.get_entry("proc_asphalt")) == 0.0
			and MapTerrain.relief_of(TextureLibrary.get_entry("proc_ploughed")) > MapTerrain.relief_of(TextureLibrary.get_entry("proc_grass"))
			and MapTerrain.relief_of(TextureLibrary.get_entry("proc_dirt_road")) < MapTerrain.relief_of(TextureLibrary.get_entry("proc_mud")),
		"JUG-265: microrrelieve por capa %s (pasto, grava, hormigón, vacía); asfalto liso, arado más que pasto, camino de tierra menos que barro" % relief)
	check(procedural.size() == 10 and complete and first and base == "proc_grass" and crater_soil == "brown_mud" and angle_kept and material_ok,
		"ME-31: %d suelos procedurales completos %s, primeros en la lista %s; base del pincel %s; barro de cráteres %s; giro guardado %s; material: repetición %s, giro %.2f, lectura girada %s" % [
			procedural.size(), complete, first, base, crater_soil, angle_kept, tiles, angles.z, breakup])


## Material de la primera parte de la pared `wall_key` de la casa `node`.
static func _wall_material(node: Node, wall_key: String) -> Material:
	for body in node.find_children("*", "StaticBody3D", true, false):
		if HouseBuilder.wall_key_of(body) == wall_key:
			for mesh in body.get_children():
				if mesh is MeshInstance3D:
					return (mesh as MeshInstance3D).material_override
	return null


## JUG-100: en la casa ucraniana el cimiento es el zócalo (su color) y el suelo es la malla «Floor»
## encima; en la de laboratorio, el suelo es la cara de arriba del cimiento.
static func _first_floor_material(node: Node) -> Material:
	for body in node.find_children("*Foundation", "StaticBody3D", true, false):
		var floor_mesh := body.get_node_or_null("Floor") as MeshInstance3D
		if floor_mesh != null:
			return floor_mesh.material_override
		for mesh in body.get_children():
			if mesh is MeshInstance3D:
				return (mesh as MeshInstance3D).material_override
	return null


func _check_house_editing() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.house_seed = HOUSE_SEED
	editor.wall_texture = WALL_TEXTURE
	editor.floor_texture = FLOOR_TEXTURE
	var house := editor.place_object(Vector3(0, 0, 0), MapObjectCatalog.HOUSE_ID, 0.0)
	var node := editor.get_node("Objects").get_node(NodePath(house.object_id))
	var brick := TextureLibrary.material(WALL_TEXTURE)
	var all_walls := _wall_material(node, "L0S") == brick and _wall_material(node, "L0N") == brick
	var floor_ok := _first_floor_material(node) == TextureLibrary.material(FLOOR_TEXTURE)
	editor.paint_wall(house.object_id, "L0N", OTHER_WALL_TEXTURE)
	node = editor.get_node("Objects").get_node(NodePath(house.object_id))
	var painted := _wall_material(node, "L0N") == TextureLibrary.material(OTHER_WALL_TEXTURE) and _wall_material(node, "L0S") == brick
	editor.undo()
	node = editor.get_node("Objects").get_node(NodePath(house.object_id))
	var undone := _wall_material(node, "L0N") == brick
	editor.redo()
	editor.save_map(TEST_ID)
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var kept := loaded != null and loaded.objects.size() == 1 and int(loaded.objects[0].params["seed"]) == HOUSE_SEED \
		and str((loaded.objects[0].params["wall_textures"] as Dictionary).get("L0N", "")) == OTHER_WALL_TEXTURE \
		and str(loaded.objects[0].params["floor_texture"]) == FLOOR_TEXTURE
	check(all_walls and floor_ok and painted and undone and kept,
		"ME-11: todas las paredes %s, suelo %s; pintar una pared %s, deshacer %s; guardado y cargado con sus texturas %s" % [
			all_walls, floor_ok, painted, undone, kept])
	# ME-12: un rayo desde fuera hacia la fachada sur de la planta baja, con la casa elegida.
	editor.select_object_at(Vector3(0, 0, 0))
	for i in 3:
		await tree.physics_frame
	node = editor.get_node("Objects").get_node(NodePath(house.object_id))
	var south := HouseBuilder.outer_half(MapObjectBuilder.house_layout(HOUSE_SEED)).y
	var target := Vector3.ZERO
	for body in node.find_children("*", "StaticBody3D", true, false):
		if HouseBuilder.wall_key_of(body) == "L0S" and String(body.name).contains("L0SA"):
			target = (body as Node3D).global_position
			break
	var origin := Vector3(target.x, target.y + 6.0, -south - 8.0)
	var found := editor.wall_under(origin, (target - origin).normalized())
	check(found.get("object_id", "") == house.object_id and found.get("wall_key", "") == "L0S",
		"ME-12: el rayo hacia la fachada sur da %s" % [found])
	editor.queue_free()
	await tree.physics_frame


func _check_house_flatten() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.open_map(_hill_map(64))
	editor.house_seed = HOUSE_SEED
	var house := editor.place_object(HILL + Vector3(7, 0, 6), MapObjectCatalog.HOUSE_ID, 0.0)
	editor.map.add_spawn("A", Vector3(0, 0, 25), 0.0)
	var before := MapObjectBuilder.unevenness(editor.map, house)
	var warned := editor.warnings().any(func(text: String) -> bool: return text.contains("desnivel"))
	editor.select_object_at(Vector3(house.x, 0, house.z))
	var flattened := editor.flatten_under_selected()
	var after := MapObjectBuilder.unevenness(editor.map, house)
	var clean := not editor.warnings().any(func(text: String) -> bool: return text.contains("desnivel"))
	editor.undo()
	var restored := is_equal_approx(MapObjectBuilder.unevenness(editor.map, house), before)
	check(before > MapEditor.MAX_HOUSE_UNEVENNESS and warned and flattened and after < 0.01 and clean and restored,
		"ME-13: desnivel bajo la casa %.2f m (aviso %s); aplanar %s → %.3f m (sin aviso %s); deshacer lo devuelve %s" % [
			before, warned, flattened, after, clean, restored])
	editor.queue_free()
	await tree.physics_frame


func _check_house_in_play() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -22), 0.0)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(0, 0, 0), 0.0,
		{"seed": HOUSE_SEED, "wall_texture": WALL_TEXTURE, "floor_texture": FLOOR_TEXTURE, "wall_textures": {}})
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var building: Building = null
	for candidate in lab.dispatcher.buildings:
		if candidate.building_id == house.object_id:
			building = candidate
	var valid := building != null and building.validate().is_empty()
	var faces := 0
	for surface in lab.cover.surfaces():
		if str(surface["owner_id"]).begins_with(house.object_id + "_"):
			faces += 1
	# Una habitación de la planta baja que no sea el pasillo.
	var room_id := ""
	if building != null:
		for id in building.room_ids():
			var room := building.room(id)
			if room.level == 0 and not room.display_name.contains("asillo"):
				room_id = id
				break
	var reached := false
	var roof_hidden := false
	var walker := lab.player_units[0]
	var target := Vector3.INF
	if not room_id.is_empty():
		# Un punto del suelo de la habitación alcanzable desde fuera (el centro puede caer en un mueble).
		target = _reachable_floor_point(lab, building, room_id, walker.global_position)
	if target.is_finite():
		lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], target))
		for frame in 45 * SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame
			if building.room_at(walker.global_position) == room_id and not walker.locomotion.is_moving:
				reached = true
				break
	# JUG-173 (D370): los tejados los oculta el jugador (R / botón): con el soldado dentro siguen puestos
	# hasta que los oculta, y vuelven al mostrarlos.
	await tree.physics_frame
	var kept := building != null and not building.is_roof_hidden()
	lab.set_roofs_hidden(true)
	await tree.physics_frame
	await tree.physics_frame
	roof_hidden = building != null and building.is_roof_hidden()
	var button := lab.find_child("RoofToggle", true, false) as Button
	var button_ok := button != null and button.button_pressed and button.text.contains("ocultos")
	lab.set_roofs_hidden(false)
	await tree.physics_frame
	await tree.physics_frame
	var back := building != null and not building.is_roof_hidden()
	check(valid and faces > 0 and reached and kept and roof_hidden and back and button_ok,
		"ME-14: casa %s registrada y válida %s; caras de cobertura %d; un soldado entra en %s (punto %s): %s; con el soldado dentro el tejado sigue %s; el jugador lo oculta %s (botón %s) y lo vuelve a mostrar %s" % [
			house.object_id, valid, faces, room_id, target, reached, kept, roof_hidden, button_ok, back])
	await h.dispose()
	MapLab.map_path = ""


## Punto del suelo de `room_id` (rejilla de 0,5 m, a 0,5 m de las paredes) al que hay ruta desde
## `from` por el navmesh y que está a la altura del suelo (no encima de un mueble). INF si no hay.
static func _reachable_floor_point(lab: Lab, building: Building, room_id: String, from: Vector3) -> Vector3:
	var bounds := building.room(room_id).bounds
	var nav_map := lab.navigation_region.get_navigation_map()
	var x := bounds.position.x + 0.5
	while x <= bounds.end.x - 0.5:
		var z := bounds.position.z + 0.5
		while z <= bounds.end.z - 0.5:
			var point := building.to_global(Vector3(x, bounds.position.y, z))
			var snapped := NavigationServer3D.map_get_closest_point(nav_map, point)
			# El navmesh queda hasta ~0,4 m por encima del suelo (celdas de 0,25 m de alto); un mueble, más.
			if absf(snapped.y - point.y) < 0.5 and GroundMath.flat_distance(snapped, point) < 0.1 \
					and FormationPlanner.is_reachable(nav_map, from, snapped):
				return snapped
			z += 0.5
		x += 0.5
	return Vector3.INF


const MUD_TEXTURE: String = "brown_mud"


func _check_ground_paint() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.map.add_spawn("A", Vector3(0, 0, 25), 0.0)
	editor.select_tool(MapEditor.Tool.PAINT_GROUND)
	editor.ground_texture = MUD_TEXTURE
	editor.radius = 6.0
	var center := Vector3(-5, 0, 3)
	editor.begin_paint(center)
	for i in 10:
		editor.paint(center, 0.1)
	editor.end_paint()
	var map := editor.map
	var base := TextureLibrary.ids("grass")[0]
	var layers_ok := map.ground_layers == ([base, MUD_TEXTURE] as Array[String])
	var middle := map.index_of(roundi(map.grid_of(center).x), roundi(map.grid_of(center).y))
	var far := map.index_of(roundi(map.grid_of(center + Vector3(10, 0, 0)).x), roundi(map.grid_of(center).y))
	var sums_ok := true
	for index in [middle, far, middle + 3, middle - 2 * map.side()]:
		var total := 0
		for k in MapData.MAX_GROUND_LAYERS:
			total += map.ground_weight(index, k)
		sums_ok = sums_ok and total == MapData.FULL_WEIGHT
	var weights_ok := map.ground_weight(middle, 1) > 200 and map.ground_weight(far, 0) == MapData.FULL_WEIGHT
	var shader := editor.terrain.terrain_material() as ShaderMaterial
	var mud_entry := TextureLibrary.get_entry(MUD_TEXTURE)
	var material_ok: bool = shader != null and shader.get_shader_parameter("albedo1") == load(mud_entry.albedo_path)
	var painted := map.ground_weights.duplicate()
	editor.undo()
	var undone: bool = map.ground_layers.is_empty() and map.ground_weights.is_empty() and editor.terrain.terrain_material() is ShaderMaterial \
		and (editor.terrain.terrain_material() as ShaderMaterial).get_shader_parameter("layered") == false
	editor.redo()
	var redone := map.ground_weights == painted and map.ground_layers.size() == 2
	editor.save_map(TEST_ID)
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var kept := loaded != null and loaded.ground_layers == map.ground_layers and loaded.ground_weights == map.ground_weights
	check(layers_ok and sums_ok and weights_ok and material_ok and undone and redone and kept,
		"ME-15: capas %s (%s); barro en el centro %d/255, base lejos %d/255, suman 255 %s; shader con el barro %s; deshacer %s, rehacer %s; guardado %s" % [
			map.ground_layers, layers_ok, map.ground_weight(middle, 1), map.ground_weight(far, 0), sums_ok, material_ok, undone, redone, kept])
	editor.queue_free()
	await tree.physics_frame
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var play_shader := lab.terrain.terrain_material() as ShaderMaterial
	check(play_shader != null and play_shader.get_shader_parameter("albedo1") == load(mud_entry.albedo_path),
		"ME-16: la partida dibuja el suelo con el shader de capas (%s)" % [play_shader != null])
	await h.dispose()
	MapLab.map_path = ""


func _check_grass() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.map.add_spawn("A", Vector3(0, 0, 25), 0.0)
	var grass := editor.terrain.grass
	var empty_ok := grass.clump_count() == 0
	editor.select_tool(MapEditor.Tool.PAINT_GRASS)
	editor.radius = 5.0
	var center := Vector3(8, 0, -6)
	editor.begin_paint(center)
	for i in 20:
		editor.paint(center, 0.1)
	editor.end_paint()
	var painted := grass.clump_count()
	# Ninguna mata a más del radio (más una celda) del centro.
	var inside := true
	for origin in grass.clump_positions():
		inside = inside and GroundMath.flat_distance(origin, center) <= editor.radius + 1.5
	var density := editor.map.grass_density.duplicate()
	editor.select_tool(MapEditor.Tool.ERASE_GRASS)
	editor.radius = 2.0
	editor.begin_paint(center)
	for i in 30:
		editor.paint(center, 0.1)
	editor.end_paint()
	var erased := grass.clump_count()
	editor.undo()
	var undo_erase := grass.clump_count() == painted
	editor.undo()
	var undo_paint := grass.clump_count() == 0 and editor.map.grass_density.is_empty()
	editor.redo()
	var redo_paint := grass.clump_count() == painted and editor.map.grass_density == density
	editor.save_map(TEST_ID)
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var kept := loaded != null and loaded.grass_density == density
	check(empty_ok and painted > 100 and inside and erased < painted and undo_erase and undo_paint and redo_paint and kept,
		"ME-17: matas %d (solo cerca del pincel %s); tras borrar el centro %d; deshacer borrar %s, deshacer pintar %s, rehacer %s; guardado %s" % [
			painted, inside, erased, undo_erase, undo_paint, redo_paint, kept])
	editor.queue_free()
	await tree.physics_frame
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	check(lab.terrain.grass.clump_count() == painted,
		"ME-18: la partida dibuja las mismas matas (%d de %d)" % [lab.terrain.grass.clump_count(), painted])
	await h.dispose()
	MapLab.map_path = ""


## ME-19 (JUG-099): la primera semilla con una puerta interior cerrada en la planta baja.
func _check_interior_door() -> void:
	var door_seed := -1
	for candidate in range(1, 80):
		for spec in MapObjectBuilder.house_layout(candidate).portals:
			if spec.closed and spec.portal_id.begins_with("L0_") and not spec.portal_id.ends_with("_outer"):
				door_seed = candidate
				break
		if door_seed >= 0:
			break
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -22), 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(0, 0, 0), 0.0,
		{"seed": maxi(door_seed, 1), "wall_texture": "", "floor_texture": "", "wall_textures": {}})
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var building: Building = null
	for candidate in lab.dispatcher.buildings:
		if candidate.building_id == house.object_id:
			building = candidate
	var walker := lab.player_units[0]
	# Primero dentro de la casa, en una habitación de la planta baja que dé a esa puerta.
	var door_id := ""
	var here := ""
	var beyond := ""
	if building != null:
		for pid in building.portal_ids():
			var portal := building.portal(pid)
			if building.door_state(pid) == Building.DoorState.CLOSED and not portal.sides.has(Building.OUTSIDE) 					and building.portal_level(pid) == 0:
				door_id = pid
				# El lado alcanzable desde fuera es «aquí»; el otro, «más allá».
				for side: String in portal.sides:
					if here.is_empty() and _reachable_floor_point(lab, building, side, walker.global_position).is_finite():
						here = side
				beyond = building.other_side(pid, here) if not here.is_empty() else ""
				if not beyond.is_empty():
					break
	var broken := false
	var arrived := false
	var door_target := Vector3.INF
	if not beyond.is_empty():
		var near := _reachable_floor_point(lab, building, here, walker.global_position)
		lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], near))
		for frame in 45 * SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame
			if building.room_at(walker.global_position) == here and not walker.locomotion.is_moving:
				break
		# Al otro lado: el navmesh pasa por el marco (la hoja no se hornea).
		door_target = _reachable_floor_point(lab, building, beyond, walker.global_position)
	if door_target.is_finite():
		lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], door_target))
		for frame in 45 * SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame
			broken = broken or building.door_state(door_id) == Building.DoorState.BROKEN
			if building.room_at(walker.global_position) == beyond and not walker.locomotion.is_moving:
				arrived = true
				break
	check(door_seed >= 0 and broken and arrived,
		"ME-19: casa de semilla %d, puerta interior cerrada %s de %s a %s: tumbada %s, llega %s" % [
			door_seed, door_id, here, beyond, broken, arrived])
	await h.dispose()
	MapLab.map_path = ""


const UA_SEEDS: int = 40


func _check_ukrainian_houses() -> void:
	var problems: Array[String] = []
	var holder := Node3D.new()
	tree.root.add_child(holder)
	for house_seed in range(1, UA_SEEDS + 1):
		var layout := MapObjectBuilder.house_layout(house_seed, "ua")
		if layout == null:
			problems.append("%d: sin casa" % house_seed)
			continue
		var has_veranda := false
		for room in layout.rooms:
			has_veranda = has_veranda or room.room_id == "L0_veranda"
		var has_front := false
		for portal in layout.portals:
			has_front = has_front or portal.portal_id == "front"
		var street := 0
		for window in layout.windows:
			street += 1 if window.normal.z < -0.5 else 0
		var overlaps := false
		for wall in layout.walls:
			for i in range(1, wall.holes.size()):
				var a := wall.holes[i - 1]
				var b := wall.holes[i]
				overlaps = overlaps or a.at + a.width * 0.5 > b.at - b.width * 0.5
		if layout.floors != 1 or not has_veranda or not has_front or street < 2 or overlaps or layout.roof_kind == "flat" \
				or layout.floor_raise < 0.3:
			problems.append("%d: plantas %d, veranda %s, entrada %s, ventanas a la calle %d, huecos pisados %s, tejado %s, zócalo %.2f" % [
				house_seed, layout.floors, has_veranda, has_front, street, overlaps, layout.roof_kind, layout.floor_raise])
		var region := Node3D.new()
		holder.add_child(region)
		var builder := HouseBuilder.new()
		builder.layout = layout
		builder.region = region
		builder.prefix = "UA%d_" % house_seed
		builder.gameplay = false
		builder.foundation_depth = layout.floor_raise + 0.3
		var building := builder.build(region, "UA-%d" % house_seed, Transform3D.IDENTITY)
		var invalid := building.validate()
		if not invalid.is_empty():
			problems.append("%d: %s" % [house_seed, invalid])
		builder.free_all()
		region.queue_free()
	var lab_layout := MapObjectBuilder.house_layout(7, "lab")
	var lab_ok := lab_layout != null and lab_layout.roof_kind == "flat" and lab_layout.style == "lab"
	holder.queue_free()
	await tree.physics_frame
	check(problems.is_empty() and lab_ok, "ME-20: %d casas ucranianas sin problemas %s; la de laboratorio sigue igual %s" % [
		UA_SEEDS, problems if not problems.is_empty() else "(ninguno)", lab_ok])


## ME-21: entrar por los escalones y llegar a la habitación más lejana de la entrada.
func _check_deep_room() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -22), 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(0, 0, 0), 0.0,
		{"seed": HOUSE_SEED, "style": "ua", "wall_texture": "", "floor_texture": "", "wall_textures": {}})
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var building: Building = null
	for candidate in lab.dispatcher.buildings:
		if candidate.building_id == house.object_id:
			building = candidate
	var walker := lab.player_units[0]
	# La habitación cuyo centro queda más lejos de la puerta de entrada.
	var room_id := ""
	var far := -1.0
	if building != null:
		var front := building.portal_center("front")
		for id in building.room_ids():
			var distance := GroundMath.flat_distance(building.to_global(building.room(id).bounds.get_center()), front)
			if distance > far:
				far = distance
				room_id = id
	var target := Vector3.INF
	if not room_id.is_empty():
		target = _reachable_floor_point(lab, building, room_id, walker.global_position)
	var reached := false
	var floor_y := building.global_position.y if building != null else 0.0
	if target.is_finite():
		lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], target))
		for frame in 60 * SimulationClock.TICKS_PER_SECOND:
			await tree.physics_frame
			if building.room_at(walker.global_position) == room_id and not walker.locomotion.is_moving:
				reached = true
				break
	var raised := building != null and floor_y - map.height_at(walker.global_position * Vector3(1, 0, 1)) > -1.0
	check(reached and absf(walker.global_position.y - floor_y) < 0.3,
		"ME-21: llega a %s (la más lejana de la entrada, a %.1f m): %s; a la altura del suelo de la casa (%.2f m, el soldado a %.2f m) %s" % [
			room_id, far, reached, floor_y, walker.global_position.y, raised])
	await h.dispose()
	MapLab.map_path = ""


## --- JUG-101: pueblo ---------------------------------------------------------------------------

func _check_fence_line() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.select_object_definition("fence_sheet")
	editor.select_tool(MapEditor.Tool.FENCE_LINE)
	var picked := editor.fence_definition_id == "fence_sheet"
	var straight := editor.place_fence_line(Vector3(-10, 0, 5), Vector3(8, 0, 5))
	var diagonal := editor.place_fence_line(Vector3(0, 0, -20), Vector3(9, 0, -11))
	var piece := MapObjectCatalog.get_definition("fence_sheet").size.x
	var straight_ok := straight.size() == 6
	for i in straight.size():
		var item := straight[i]
		straight_ok = straight_ok and is_equal_approx(item.x, -10 + piece * (i + 0.5)) and is_equal_approx(item.z, 5.0) \
			and absf(angle_difference(deg_to_rad(item.yaw_degrees), 0.0)) < 0.01
	# El eje largo del tramo (x local) va a lo largo de la línea, en el nodo construido.
	var direction := Vector3(9, 0, 9).normalized()
	var diagonal_ok := diagonal.size() == ceili(Vector3(9, 0, 9).length() / piece - 0.15)
	for item in diagonal:
		var node := editor.get_node("Objects").get_node_or_null(NodePath(item.object_id)) as Node3D
		diagonal_ok = diagonal_ok and node != null and (node.global_basis.x.normalized()).dot(direction) > 0.999
	var count := editor.map.objects.size()
	editor.undo()
	var undone := editor.map.objects.size() == count - diagonal.size()
	editor.redo()
	var redone := editor.map.objects.size() == count
	var too_short := editor.place_fence_line(Vector3(0, 0, 0), Vector3(0.2, 0, 0)).is_empty()
	check(picked and straight_ok and diagonal_ok and undone and redone and too_short,
		"ME-22: valla elegida %s; recta 18 m → %d tramos en línea %s; diagonal → %d girados %s; deshacer todos %s, rehacer %s; muy corta, nada %s" % [
			picked, straight.size(), straight_ok, diagonal.size(), diagonal_ok, undone, redone, too_short])
	editor.queue_free()
	await tree.physics_frame


## Partida con un edificio (`definition_id`, `params`) en el origen y las apariciones dadas. El
## primer soldado va a `target(lab, building, walker)` (Vector3; INF: no hay) y se espera a que
## llegue a la habitación de ese punto y pare (con ME_DEBUG=1 imprime los avisos de la partida).
## Devuelve {lab, harness, building, walker, target, room, reached, closest (lo más cerca que pasó
## de `watch`, en planta)}.
func _walk_in_play(definition_id: String, params: Dictionary, spawn: Vector3, target: Callable, watch: Vector3 = Vector3.INF,
		seconds: int = 60) -> Dictionary:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", spawn, 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	var item := map.add_object(definition_id, Vector3.ZERO, 0.0, params)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var result := {"lab": lab, "harness": h, "building": null, "reached": false, "target": Vector3.INF, "closest": INF}
	var building: Building = null
	for candidate in lab.dispatcher.buildings:
		if candidate.building_id == item.object_id:
			building = candidate
	result["building"] = building
	var walker := lab.player_units[0]
	result["walker"] = walker
	if building == null:
		return result
	var point: Vector3 = target.call(lab, building, walker)
	result["target"] = point
	if not point.is_finite():
		return result
	if OS.get_environment("ME_DEBUG") == "1":
		lab.dispatcher.message.connect(func(text: String) -> void: print("[ME-DEBUG] ", text))
	lab.dispatcher.submit(h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], point))
	var room_id := building.room_at(point)
	result["room"] = room_id
	var closest := INF
	for frame in seconds * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		if watch.is_finite():
			closest = minf(closest, GroundMath.flat_distance(walker.global_position, watch))
		# Al entrar despejando, cada uno acaba en su sector de la habitación (no en el punto pedido).
		if building.room_at(walker.global_position) == room_id and absf(walker.global_position.y - point.y) < 0.8 				and not walker.locomotion.is_moving:
			result["reached"] = true
			break
	result["closest"] = closest
	return result


func _end_play(result: Dictionary) -> void:
	await (result["harness"] as LabHarness).dispose()
	MapLab.map_path = ""


const TWO_STOREY_SEEDS: int = 30


func _check_two_storey() -> void:
	var problems: Array[String] = []
	var holder := Node3D.new()
	tree.root.add_child(holder)
	for house_seed in range(1, TWO_STOREY_SEEDS + 1):
		var layout := MapObjectBuilder.house_layout(house_seed, "ua", 2)
		if layout == null:
			problems.append("%d: sin casa" % house_seed)
			continue
		var upper := 0
		var halls := 0
		for room in layout.rooms:
			upper += 1 if room.level == 1 and not room.is_hall else 0
			halls += 1 if room.room_id.ends_with("_hall") else 0
		var invalid := _build_and_validate(holder, layout, "TS%d" % house_seed)
		if layout.floors != 2 or layout.stairs.size() != 1 or upper < 1 or halls != 2 or not invalid.is_empty() or _overlapping_holes(layout):
			problems.append("%d: plantas %d, escaleras %d, arriba %d, recibidor y rellano %d, %s" % [house_seed, layout.floors,
				layout.stairs.size(), upper, halls, invalid])
	holder.queue_free()
	var params := {"seed": HOUSE_SEED, "style": "ua", "floors": 2, "wall_texture": "", "floor_texture": "", "wall_textures": {}}
	var room_id := [""]
	var result := await _walk_in_play(MapObjectCatalog.HOUSE_ID, params, Vector3(0, 0, -22), func(lab: Lab, building: Building, walker: Soldier) -> Vector3:
		var front := building.portal_center("front")
		var far := -1.0
		for id in building.room_ids():
			var room := building.room(id)
			var distance := GroundMath.flat_distance(building.to_global(room.bounds.get_center()), front)
			if room.level == 1 and not id.ends_with("_hall") and distance > far:
				far = distance
				room_id[0] = id
		return _reachable_floor_point(lab, building, room_id[0], walker.global_position) if not room_id[0].is_empty() else Vector3.INF)
	var building: Building = result["building"]
	var walker: Soldier = result["walker"]
	var upstairs: bool = building != null and building.room_at(walker.global_position) == room_id[0] \
		and walker.global_position.y - building.global_position.y > HouseGenerator.FLOOR_HEIGHT - 0.4
	check(problems.is_empty() and result["reached"] and upstairs,
		"ME-23: %d casas de dos plantas sin problemas %s; sube a %s: %s (a %.2f m sobre el suelo de la casa) %s" % [TWO_STOREY_SEEDS,
			problems if not problems.is_empty() else "(ninguno)", room_id[0], result["reached"],
			walker.global_position.y - (building.global_position.y if building != null else 0.0), upstairs])
	await _end_play(result)


func _check_cellar() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var problems: Array[String] = []
	for cellar_seed in range(0, 10):
		var layout := MapObjectBuilder.house_layout(cellar_seed, "cellar")
		var invalid := _build_and_validate(holder, layout, "C%d" % cellar_seed)
		if layout == null or layout.floors != 2 or layout.rooms.size() != 2 or layout.stairs.size() != 1 or not invalid.is_empty():
			problems.append("%d: %s" % [cellar_seed, invalid])
	holder.queue_free()
	var result := await _walk_in_play("cellar", {"seed": 3}, Vector3(0, 0, -20), func(lab: Lab, building: Building, walker: Soldier) -> Vector3:
		return _reachable_floor_point(lab, building, "L0_cellar", walker.global_position))
	var building: Building = result["building"]
	var walker: Soldier = result["walker"]
	var lab := result["lab"] as MapLab
	var inside: bool = building != null and building.room_at(walker.global_position) == "L0_cellar"
	# Enterrada: el suelo de la bóveda, una planta por debajo del terreno; encima, el montículo (JUG-308).
	var ground := lab.map.height_at(Vector3.ZERO) if building != null else 0.0
	var depth := ground - (building.global_position.y if building != null else 0.0)
	var cap_y := NAN
	if building != null:
		var layout := MapObjectBuilder.house_layout(3, "cellar")
		var above := building.to_global(Vector3(layout.half_x - 0.6, 6.0, 0.0))
		var hit := lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 12.0))
		cap_y = float((hit.get("position", Vector3.INF) as Vector3).y) - ground if not hit.is_empty() else NAN
	var buried := depth > HouseGenerator.FLOOR_HEIGHT - 0.3 and cap_y > 0.3 and cap_y < 1.6
	check(problems.is_empty() and result["reached"] and inside and buried,
		"ME-24: bodegas válidas %s; baja a la bóveda %s (dentro %s, puerta %s); bóveda %.2f m bajo el terreno y tierra encima a %.2f m del terreno: %s" % [
			problems if not problems.is_empty() else "(todas)", result["reached"], inside,
			Building.DoorState.keys()[building.door_state("front") if building != null else Building.DoorState.NONE], depth, cap_y, buried])
	await _end_play(result)


## JUG-102: la casa no sigue al terreno. Se sube un montículo contra la pared este y se cava al oeste:
## la casa no se mueve, el terreno no asoma dentro y por fuera se pisa el montículo.
func _check_terrain_independence() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.house_seed = HOUSE_SEED
	var house := editor.place_object(Vector3.ZERO, MapObjectCatalog.HOUSE_ID, 0.0)
	var y0 := house.y
	var half := MapObjectBuilder.footprint_half(house)
	var mound_at := Vector3(half.x + 1.0, 0, 0)
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.radius = 2.5
	editor.strength = 4.0
	editor.begin_paint(mound_at)
	for k in 12:
		editor.paint(mound_at, 0.1)
	editor.end_paint()
	var pit_at := Vector3(-half.x - 1.5, 0, 0)
	editor.select_tool(MapEditor.Tool.LOWER)
	editor.begin_paint(pit_at)
	for k in 12:
		editor.paint(pit_at, 0.1)
	editor.end_paint()
	await tree.physics_frame
	await tree.physics_frame
	var node := editor.get_node("Objects").get_node(NodePath(house.object_id)) as Node3D
	var still := is_equal_approx(house.y, y0) and is_equal_approx(node.position.y, y0)
	var mound := editor.map.height_at(Vector3(half.x + 0.3, 0, 0)) - y0
	var dug := y0 - editor.map.height_at(pit_at)
	# Colisión: dentro, el suelo de la casa; fuera, junto a la pared, el montículo (parche).
	var space := editor.get_world_3d().direct_space_state
	# Sin el tejado (elegida, la casa lo oculta; los rayos no lo cuentan, como al pintar paredes).
	editor.select_object_at(Vector3.ZERO)
	var roofs := Building.hidden_roof_rids([MapObjectBuilder.building_of(node)] as Array[Building])
	var inner := Vector3(half.x - 0.7, y0 + 6.0, 0)
	var inner_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(inner, inner + Vector3.DOWN * 12.0, 0xFFFFFFFF, roofs))
	var floor_ok := not inner_hit.is_empty() and absf((inner_hit["position"] as Vector3).y - y0) < 0.05
	var outer := Vector3(half.x + 0.4, y0 + 8.0, 0.3)
	var outer_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(outer, outer + Vector3.DOWN * 16.0, 0xFFFFFFFF, roofs))
	var expected := editor.map.height_at(outer)
	var mound_ok := not outer_hit.is_empty() and absf((outer_hit["position"] as Vector3).y - expected) < 0.05
	var cut := editor.terrain.cutouts.size() == 1 and not editor.terrain.patch_faces().is_empty()
	var center_index := editor.map.index_of(32, 32)
	var pit := editor.terrain.collision_heights()[center_index] < editor.map.heights[center_index] - MapTerrain.PIT_DEPTH + 0.01
	# Dibujo: el trozo que tiene la casa la recorta.
	var chunk := editor.terrain.chunk_at(Vector3(-1, 0, -1))
	var shader := chunk.material_override as ShaderMaterial
	var drawn := shader != null and int(shader.get_shader_parameter("cut_count")) >= 1
	# Altura y giro con los ejes (y deshacer).
	editor.select_object_at(Vector3.ZERO)
	editor.set_selected_height(y0 + 0.5)
	var raised := is_equal_approx(house.y, y0 + 0.5)
	editor.undo()
	var lowered_back := is_equal_approx(house.y, y0)
	editor.set_selected_yaw(30.0)
	var turned := is_equal_approx(house.yaw_degrees, 30.0) and is_equal_approx(float(editor.terrain.cutouts[0]["yaw"]), deg_to_rad(30.0))
	var axis := MapEditor.axis_height(Vector3(0, 2, 0), Vector3(10, 5, 0), Vector3(-1, 0, 0))
	var east := MapEditor.ring_angle(Vector3.ZERO, 0.0, Vector3(3, 10, 0), Vector3.DOWN)
	var north := MapEditor.ring_angle(Vector3.ZERO, 0.0, Vector3(0, 10, -3), Vector3.DOWN)
	var gizmo := is_equal_approx(axis, 5.0) and is_equal_approx(east, 0.0) and is_equal_approx(north, PI * 0.5)
	# Guardado: la altura se conserva.
	editor.save_map(TEST_ID)
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var kept := loaded != null and loaded.objects.size() == 1 and is_equal_approx(loaded.objects[0].y, y0)
	check(still and mound > 1.0 and dug > 1.0 and floor_ok and mound_ok and cut and pit and drawn and raised and lowered_back and turned \
		and gizmo and kept,
		"ME-27: montículo de %.2f m contra la pared y hoyo de %.2f m al lado: la casa no se mueve %s; dentro, el suelo de la casa %s; fuera se pisa el montículo %s; recorte %s, pozo %s, dibujo %s; altura %s y deshacer %s; giro %s; ejes %s; guardada %s" % [
			mound, dug, still, floor_ok, mound_ok, cut, pit, drawn, raised, lowered_back, turned, gizmo, kept])
	editor.queue_free()
	await tree.physics_frame
	# En la partida: con el montículo contra la pared, se entra igual y se puede subir a él.
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -22), 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	var item := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3.ZERO, 0.0, {"seed": HOUSE_SEED})
	item.y = MapObjectBuilder.auto_base_height(map, item)
	var house_half := MapObjectBuilder.footprint_half(item)
	for iz in map.side():
		for ix in map.side():
			var point := map.vertex_position(ix, iz)
			var distance := point.x - house_half.x
			if distance > -2.0 and distance < 4.0 and absf(point.z) < house_half.y + 1.0:
				map.set_height(ix, iz, item.y + 1.2 * clampf(1.0 - maxf(distance, 0.0) / 4.0, 0.0, 1.0))
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var building: Building = lab.dispatcher.buildings[0] if not lab.dispatcher.buildings.is_empty() else null
	var nav := lab.navigation_region.get_navigation_map()
	var on_mound := Vector3(house_half.x + 0.8, item.y + 1.0, 0.0)
	var snapped := NavigationServer3D.map_get_closest_point(nav, on_mound)
	var walkable := GroundMath.flat_distance(snapped, on_mound) < 0.3 and absf(snapped.y - map.height_at(on_mound)) < 0.5
	var inside := NavigationServer3D.map_get_closest_point(nav, building.to_global(Vector3(house_half.x - 1.2, 0.3, 0.0))) if building != null else Vector3.INF
	var no_bump := inside.is_finite() and absf(inside.y - item.y) < 0.6
	check(building != null and building.validate().is_empty() and walkable and no_bump,
		"ME-27b: partida con montículo contra la pared: casa válida %s; el montículo se pisa (navmesh a %.2f m de su suelo) %s; dentro, el navmesh sigue en el suelo de la casa (%.2f m) %s" % [
			building != null and building.validate().is_empty(), snapped.y - map.height_at(on_mound), walkable,
			inside.y - item.y if inside.is_finite() else INF, no_bump])
	await h.dispose()
	MapLab.map_path = ""


const DAMAGE_SEEDS: int = 20


func _check_damage_states() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var problems: Array[String] = []
	var tally := {}
	var cases: Array = [["ua", 1], ["ua", 2], ["lab", 1]]
	for case: Array in cases:
		# JUG-111: las casas en ruinas ya no existen; solo la dañada.
		for state: String in [HouseDamage.DAMAGED]:
			for house_seed in range(1, DAMAGE_SEEDS + 1):
				var layout := MapObjectBuilder.house_layout(house_seed, case[0], case[1], state)
				var again := HouseDamage.apply(UkrainianHouseGenerator.create(house_seed, case[1]) if case[0] == "ua"
					else HouseGenerator.generate(house_seed), state)
				var breaches := 0
				for portal in layout.portals:
					breaches += 1 if portal.breach else 0
				var notches := 0
				var shots := 0
				for window in layout.windows:
					shots += 1 if window.window_id.begins_with("breach_shot") else 0
				var above := false
				for wall in layout.walls:
					for hole in wall.holes:
						notches += 1 if hole.top >= wall.height - 0.001 and hole.bottom > 0.5 else 0
						above = above or hole.top > wall.height + 0.001 and hole.bottom >= wall.height
				var same := again.portals.size() == layout.portals.size() and again.furniture.size() == layout.furniture.size()
				var invalid := _build_and_validate(holder, layout, "D%d" % house_seed)
				var ruined := state == HouseDamage.RUINED
				# JUG-102 (D292): la dañada conserva el tejado (con agujeros si es inclinado) y tiene impactos
				# en las paredes; la brecha por la que se entra es opcional.
				var pitched := layout.roof_kind == "hip" or layout.roof_kind == "gable"
				var damaged_ok := shots >= 2 and (not pitched or not layout.roof_holes.is_empty()) and not layout.window_states.is_empty()
				var ok := invalid.is_empty() and not _overlapping_holes(layout) and not above and same and layout.damage == state \
					and (breaches >= 2 and notches > 0 if ruined else damaged_ok) and (layout.roof_kind == "none") == ruined
				var key := "%s%d %s" % [case[0], case[1], state]
				tally[key] = int(tally.get(key, 0)) + breaches
				if not ok:
					problems.append("%s %d: brechas %d, impactos %d, muescas %d, techo %s (agujeros %d), igual %s, %s" % [key, house_seed,
						breaches, shots, notches, layout.roof_kind, layout.roof_holes.size(), same, invalid])
	holder.queue_free()
	check(problems.is_empty(), "ME-25: casas dañadas sin problemas %s; brechas por caso %s" % [
		problems if not problems.is_empty() else "(ninguno)", tally])


## Casa dañada con una brecha a ras de suelo a la calle; el soldado aparece delante de ella.
## JUG-111: antes era una casa en ruinas (ya no existen); la dañada a veces tiene brecha.
func _check_breach_entry() -> void:
	var chosen_seed := -1
	var breach: HouseGenerator.PortalSpec = null
	for candidate in range(1, 120):
		var layout := MapObjectBuilder.house_layout(candidate, "ua", 1, HouseDamage.DAMAGED)
		for portal in layout.portals:
			var outside := Vector2(portal.center.x + portal.normal.x, portal.center.z + portal.normal.z)
			if portal.breach and portal.center.y < 0.01 and (absf(outside.x) > layout.half_x or absf(outside.y) > layout.half_z):
				breach = portal
				break
		if breach != null:
			chosen_seed = candidate
			break
	if breach == null:
		check(false, "ME-26: ninguna casa dañada con brecha a la calle en 119 semillas")
		return
	var params := {"seed": chosen_seed, "style": "ua", "floors": 1, "damage": HouseDamage.DAMAGED, "wall_texture": "", "floor_texture": "",
		"wall_textures": {}}
	var spawn := breach.center + breach.normal * 14.0
	var watch := Vector3(breach.center.x, 0, breach.center.z)
	var result := await _walk_in_play(MapObjectCatalog.HOUSE_ID, params, Vector3(spawn.x, 0, spawn.z),
		func(lab: Lab, building: Building, walker: Soldier) -> Vector3:
			# JUG-111: el primer punto del navmesh detrás de la brecha (de 1,3 a 2,8 m hacia dentro y hasta
			# 1,5 m a cada lado).
			var nav_map := lab.navigation_region.get_navigation_map()
			var across := Vector3(-breach.normal.z, 0.0, breach.normal.x)
			for k in 28:
				var depth := 1.3 + 0.5 * (k / 7)
				var lateral := [0.0, -0.5, 0.5, -1.0, 1.0, -1.5, 1.5][k % 7] as float
				var inside := building.to_global(breach.center - breach.normal * depth + across * lateral)
				var snapped := NavigationServer3D.map_get_closest_point(nav_map, inside)
				if GroundMath.flat_distance(snapped, inside) < 0.3:
					return snapped
			return Vector3.INF, watch)
	var building: Building = result["building"]
	var walker: Soldier = result["walker"]
	var through: bool = float(result["closest"]) < 0.9
	check(result["reached"] and through,
		"ME-26: casa dañada de semilla %d, brecha %s: entra %s (pasa a %.2f m del centro de la brecha: %s); el soldado a %.2f m sobre el suelo de la casa" % [
			chosen_seed, breach.portal_id, result["reached"], float(result["closest"]), through,
			walker.global_position.y - (building.global_position.y if building != null else 0.0)])
	await _end_play(result)


## Construye `layout` (sin juego) bajo `holder` y devuelve los problemas de Building.validate.
func _build_and_validate(holder: Node3D, layout: HouseGenerator.HouseLayout, prefix: String) -> Array[String]:
	if layout == null:
		return ["sin casa"] as Array[String]
	var region := Node3D.new()
	holder.add_child(region)
	var builder := HouseBuilder.new()
	builder.layout = layout
	builder.region = region
	builder.prefix = prefix + "_"
	builder.gameplay = false
	builder.foundation_depth = layout.floor_raise + 0.3
	var building := builder.build(region, prefix, Transform3D.IDENTITY)
	var invalid := building.validate()
	builder.free_all()
	region.queue_free()
	return invalid


static func _overlapping_holes(layout: HouseGenerator.HouseLayout) -> bool:
	for wall in layout.walls:
		for i in range(1, wall.holes.size()):
			var a := wall.holes[i - 1]
			var b := wall.holes[i]
			# Se pueden tocar (los escalones de una pared desmoronada), no pisar.
			if a.at + a.width * 0.5 > b.at - b.width * 0.5 + 0.001:
				return true
	return false


func _house_damage(structure: DestructibleStructure) -> Vector2i:
	var graph := structure.graph
	var holes := 0
	for i in graph.element_count():
		if graph.alive[i] == 0:
			continue
		for c in graph.cell_count(i):
			if graph.cells[graph.cell_start[i] + c] == 0:
				holes += 1
	return Vector2i(graph.alive_count(), holes)


func _check_saved_field() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, 34), 180.0)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(0, 0, 0), 0.0, {"seed": 4, "floors": 2})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	map.save()
	var crater_at := Vector3(12, 0, 14)
	var flat := map.height_at(crater_at)
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var structure: DestructibleStructure = lab.structures.structures[0] if not lab.structures.structures.is_empty() else null
	if structure == null:
		check(false, "ME-30: la casa del mapa no es destructible")
		await h.dispose()
		return
	var total := structure.graph.element_count()
	lab.craters.make_crater("me30", lab.map.on_ground(crater_at), 2.0, 0.8)
	var bounds := lab.structures._bounds(structure)
	for x: float in [-1.5, 1.8]:
		var point := structure.global_transform * Vector3(bounds.get_center().x + x, bounds.position.y + 1.3, bounds.end.z + 0.6)
		lab.structures.blast(point, 8.0)
	for frame in 1200:
		await tree.physics_frame
		if frame > 60 and lab.structures.is_settled():
			break
	var before := _house_damage(structure)
	var rubble_before := lab.structures.rubble_count()
	var fragments_before := lab.structures.fragments.capture_resting().size() / 13
	var cratered := lab.map.height_at(crater_at)
	var message := lab.save_field_to_map()
	await h.dispose()
	# Se vuelve a cargar el archivo.
	var saved := MapData.load_file(MapData.path_for(TEST_ID))
	var in_file := saved != null and not saved.battle.is_empty()
	h = LabHarness.new(tree, PLAY_SCENE)
	lab = await h.open() as MapLab
	structure = lab.structures.structures[0]
	var after := _house_damage(structure)
	var rubble_after := lab.structures.rubble_count()
	var fragments_after := lab.structures.fragments.capture_resting().size() / 13
	var valid := lab.dispatcher.buildings.size() == 1 and lab.dispatcher.buildings[0].validate().is_empty()
	for frame in 180:
		await tree.physics_frame
	var rubble_later := lab.structures.rubble_count()
	var same_house := lab.restored_houses == 1 and after == before and before.x < total
	var same_rubble := rubble_after == rubble_before and rubble_later >= rubble_before * 0.9 and rubble_before > 0
	var same_fragments := fragments_after == fragments_before and fragments_before > 0
	var reloaded := lab.map.height_at(crater_at)
	var same_crater := absf(reloaded - cratered) < 0.01 and cratered < flat - 0.2
	var cleared := lab.clear_saved_field()
	await h.dispose()
	h = LabHarness.new(tree, PLAY_SCENE)
	lab = await h.open() as MapLab
	structure = lab.structures.structures[0]
	var whole := _house_damage(structure).x == total and lab.restored_houses == 0 and lab.map.battle.is_empty() 		and absf(lab.map.height_at(crater_at) - flat) < 0.01
	await h.dispose()
	MapLab.map_path = ""
	check(in_file and same_house and same_rubble and same_fragments and same_crater and valid and whole,
		"ME-30: %s (en el archivo %s); casa en pie %d de %d con %d celdas arrancadas -> al cargar %d con %d (igual %s); escombros %d -> %d, tras 3 s %d (%s); cascotes posados %d -> %d (%s); cráter %.2f -> %.2f (llano %.2f) %s; edificio válido %s; tras «Borrar el campo»: entera y llana %s" % [
			message, in_file, before.x, total, before.y, after.x, after.y, same_house, rubble_before, rubble_after, rubble_later,
			same_rubble, fragments_before, fragments_after, same_fragments, cratered, reloaded,
			flat, same_crater, valid, whole])


func _key(view: SubViewport, keycode: Key, unicode: int = 0) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.unicode = unicode
		event.pressed = pressed
		view.push_input(event)
	await tree.process_frame


func _tab(view: SubViewport, back: bool) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.shift_pressed = back
		event.pressed = pressed
		view.push_input(event)
	await tree.process_frame


func _screen_click(view: SubViewport, at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	view.push_input(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		view.push_input(event)
	await tree.physics_frame


func _check_hud() -> void:
	var view := SubViewport.new()
	view.size = LabHarness.VIEWPORT_SIZE
	tree.root.add_child(view)
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	view.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	await tree.process_frame
	var hud := editor.hud
	var parts_ok := hud != null and editor._name_edit != null
	for part in ["Root/TopBar", "Root/ToolBar", "Root/RightPanel", "Root/StatusBar"]:
		parts_ok = parts_ok and hud.get_node_or_null(part) != null
	# Cada herramienta: su página y su botón marcado (y visible).
	var unmarked: Array[String] = []
	for which in MapEditor.TOOL_NAMES.size():
		editor.select_object_definition(MapEditor.DEFAULT_OBJECT)
		editor.select_tool(which as MapEditor.Tool)
		# Seleccionar y Camino son páginas de una sola herramienta: basta el botón de la página.
		var marked := not hud._tool_buttons.any(func(pair: Array) -> bool: return int(pair[1]) == which)
		for pair in hud._tool_buttons:
			if int(pair[1]) == which and (pair[0] as Button).button_pressed and (pair[0] as Button).is_visible_in_tree():
				marked = true
		var page_button := hud._page_buttons[hud.page]["button"] as Button
		if not marked or not page_button.button_pressed or hud.page != hud.page_for_tool(which as MapEditor.Tool):
			unmarked.append(MapEditor.TOOL_NAMES[which])
	editor.select_object_definition(MapObjectCatalog.HOUSE_ID)
	editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
	var house_button := hud._building_buttons[MapObjectCatalog.HOUSE_ID] as Button
	var house_page := hud.page == "buildings" and house_button.button_pressed and house_button.is_visible_in_tree()
	editor.select_object_definition(MapEditor.DEFAULT_OBJECT)
	# Atajos.
	var wrong_keys: Array[String] = []
	for i in MapEditor.TOOL_KEYS.size():
		editor.select_tool(MapEditor.Tool.SELECT if i != MapEditor.Tool.SELECT else MapEditor.Tool.RAISE)
		await _key(view, OS.find_keycode_from_string(MapEditor.TOOL_KEYS[i]))
		if editor.tool != i:
			wrong_keys.append(MapEditor.TOOL_KEYS[i])
	# Escribiendo en el nombre: ni atajos ni cámara.
	editor.select_tool(MapEditor.Tool.RAISE)
	editor._name_edit.text = "mapa"
	editor._name_edit.grab_focus()
	editor._name_edit.caret_column = 4
	await _key(view, KEY_2, "2".unicode_at(0))
	await tree.process_frame
	var typing_kept := editor.tool == MapEditor.Tool.RAISE and editor._name_edit.text == "mapa2" and not editor.camera.is_processing()
	editor.select_tool(MapEditor.Tool.SELECT)
	var free := Vector2(LabHarness.VIEWPORT_SIZE) * Vector2(0.4, 0.5)
	await _screen_click(view, free)
	await _key(view, KEY_2, "2".unicode_at(0))
	await tree.process_frame
	var keys_back := editor.tool == MapEditor.Tool.LOWER and editor.camera.is_processing()
	# Tab y Mayús+Tab: orden fijo del HUD.
	editor._name_edit.grab_focus()
	var order := hud.focus_order()
	var at := order.find(editor._name_edit)
	await _tab(view, false)
	var tab_next := at >= 0 and view.gui_get_focus_owner() == order[at + 1]
	await _tab(view, true)
	var tab_back := view.gui_get_focus_owner() == editor._name_edit
	await _screen_click(view, free)
	var tab_ok := tab_next and tab_back and view.gui_get_focus_owner() == null
	# Los paneles paran el ratón solo dentro de su rectángulo.
	editor.select_tool(MapEditor.Tool.SPAWN_A)
	var panel := hud.get_node("Root/RightPanel") as Control
	# Sobre un texto del panel (no un botón, que abriría su diálogo).
	await _screen_click(view, hud._target_label.get_global_rect().get_center())
	var over_panel := view.gui_get_hovered_control() != null and panel.get_global_rect().has_point(hud._target_label.get_global_rect().get_center()) 		and not hud._rename_dialog.visible and not hud._delete_dialog.visible
	var none_on_panel := editor.map.spawns.is_empty()
	await _screen_click(view, free)
	var over_map := view.gui_get_hovered_control() == null
	var placed_on_map := editor.map.spawns.size() == 1
	# Capas: bloqueo (también del grupo) y visibilidad.
	editor.set_layer_locked("spawns", true)
	var locked_spawn := editor.place_spawn("B", Vector3(10, 0, 10)) == null
	editor.set_layer_locked("spawns", false)
	editor.set_layer_locked("poblado", true)
	var locked_house := editor.place_object(Vector3(-15, 0, -15), MapObjectCatalog.HOUSE_ID) == null
	var locked_box := editor.place_object(Vector3(15, 0, -15), MapEditor.DEFAULT_OBJECT) == null
	editor.set_layer_locked("poblado", false)
	var unlocked := editor.place_spawn("B", Vector3(10, 0, 10)) != null
	editor.set_layer_hidden("grass", true)
	var grass_hidden := not editor.terrain.grass.visible
	editor.set_layer_hidden("entorno", true)
	var roads_hidden := not editor.is_layer_visible("roads") and not editor.is_layer_visible("grass")
	editor.show_all_layers()
	var layers_ok := locked_spawn and locked_house and locked_box and unlocked and grass_hidden and roads_hidden \
		and editor.terrain.grass.visible and editor.is_layer_visible("roads")
	# «Sin guardar», guardar e Historial.
	await tree.process_frame
	var dirty := editor.is_dirty() and hud._dirty_chip.text == "Sin guardar"
	editor.save_map(TEST_ID)
	var clean := not editor.is_dirty() and hud._dirty_chip.text == "Guardado"
	await tree.process_frame
	var rows := hud._history_list.item_count == editor.history.entries().size() and editor.history.entries().size() == 2
	# Borrar el campo guardado pide confirmación.
	editor.map.battle = {"houses": {}, "rubble": [], "undo": {}}
	hud._confirm_clear_field()
	var asked := hud._confirm.visible and not editor.map.battle.is_empty()
	hud._confirm_action.call()
	hud._confirm.hide()
	var cleared := editor.map.battle.is_empty()
	# Volver de probar: cámara, herramienta, capas y página.
	editor.camera.position = Vector3(5, 0, -7)
	editor.camera.distance = 41.0
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.set_layer_hidden("grass", true)
	MapEditor.resume_state = editor.capture_session()
	MapEditor.resume_state["map_ref"] = editor.map
	MapEditor.resume_history = editor.history
	var steps_before := editor.history.done_count()
	MapEditor.pending_map = editor.map
	editor.queue_free()
	await tree.physics_frame
	var again: MapEditor = EDITOR_SCENE.instantiate()
	view.add_child(again)
	await tree.physics_frame
	await tree.process_frame
	var resumed := again.camera.position.is_equal_approx(Vector3(5, 0, -7)) and is_equal_approx(again.camera.distance, 41.0) \
		and again.tool == MapEditor.Tool.ROAD_LINE and not again.terrain.grass.visible and again.hud.page == "roads" \
		and steps_before > 0 and again.history.done_count() == steps_before and not again.is_dirty()
	check(parts_ok and unmarked.is_empty() and house_page and wrong_keys.is_empty() and typing_kept and keys_back and over_panel
		and none_on_panel and over_map and placed_on_map and layers_ok and dirty and clean and rows and asked and cleared and resumed
		and tab_ok,
		"ME-32: Tab %s; partes %s; herramientas sin página o botón %s; casa %s; atajos mal %s; escribiendo %s, vuelven %s; panel para %s/no pone %s, mapa libre %s/pone %s; capas %s (bloqueos %s %s %s, oculto %s %s); sin guardar %s, guardado %s; historial %s; campo: pregunta %s, borra %s; vuelta de probar %s" % [
			tab_ok, parts_ok, unmarked, house_page, wrong_keys, typing_kept, keys_back, over_panel, none_on_panel, over_map, placed_on_map,
			layers_ok, locked_spawn, locked_house, locked_box, grass_hidden, roads_hidden, dirty, clean, rows, asked, cleared, resumed])
	view.queue_free()
	await tree.physics_frame


## JUG-151 (D345): capas guardadas en el mapa.
func _check_layers() -> void:
	# Un mapa de la versión 1 (sin capas ni layer_id) carga con las capas por defecto.
	var old := MapData.create(64, TEST_ID)
	old.add_object(MapObjectCatalog.HOUSE_ID, Vector3(5, 0, 5), 0.0, {"seed": 1})
	old.add_object(MapEditor.DEFAULT_OBJECT, Vector3(-5, 0, 5), 0.0)
	old.add_spawn("A", Vector3(0, 0, -20), 0.0)
	var raw := old.to_dict()
	raw["schema_version"] = 1
	raw.erase("layers")
	for list_key in ["objects", "spawns", "roads"]:
		for entry: Dictionary in raw[list_key]:
			entry.erase("layer_id")
	var loaded := MapData.from_dict(JSON.parse_string(JSON.stringify(raw)))
	var migrated := loaded != null and loaded.layers.size() == 9 and loaded.layer_of_object(loaded.objects[0]) == "buildings" \
		and loaded.layer_of_object(loaded.objects[1]) == "objects" and loaded.layer_of_spawn(loaded.spawns[0]) == "spawns"
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	# Capa nueva como destino; en automático, cada cosa a la de su tipo.
	var north := editor.add_layer("Norte")
	editor.choose_item_layer(north)
	var crate := editor.place_object(Vector3(-10, 0, -10), MapEditor.DEFAULT_OBJECT)
	var spawn := editor.place_spawn("A", Vector3(-15, 0, -15))
	editor.choose_item_layer("")
	var other := editor.place_object(Vector3(10, 0, 10), MapEditor.DEFAULT_OBJECT)
	var targets := crate.layer_id == north and spawn.layer_id == north and other.layer_id == "" \
		and map.layer_of_object(other) == "objects" and editor.layer_count(north) == 2
	# Grupo: ocultar y bloquear se heredan.
	var group := editor.add_layer("Pueblo", "", true)
	var moved := editor.move_layer_to_group(north, group)
	editor.set_layer_hidden(group, true)
	var node := editor._objects_root.get_node(NodePath(crate.object_id)) as Node3D
	var hidden_ok := not node.visible and not editor.is_layer_visible(north) and editor._visible_object_at(Vector3(-10, 0, -10)) == null
	editor.set_layer_hidden(group, false)
	editor.set_layer_locked(group, true)
	editor.choose_item_layer(north)
	var locked_ok := editor.place_object(Vector3(-12, 0, -12), MapEditor.DEFAULT_OBJECT) == null
	editor.set_layer_locked(group, false)
	editor.choose_item_layer("")
	# Renombrar, ordenar y deshacer.
	editor.rename_layer(north, "Norte del pueblo")
	var renamed := map.find_layer(north).name == "Norte del pueblo"
	editor.undo()
	var rename_undone := map.find_layer(north).name == "Norte"
	editor.redo()
	var before_order := map.layers.find(map.find_layer("roads"))
	var shifted := editor.shift_layer("roads", -1) and map.layers.find(map.find_layer("roads")) < before_order
	# Copiar y pegar como capa nueva con IDs nuevos.
	editor.copy_layer(north)
	var pasted := editor.paste_layer(north)
	var copies := map.objects.filter(func(o: MapData.MapObject) -> bool: return o.layer_id == pasted)
	var paste_ok: bool = not pasted.is_empty() and editor.layer_count(pasted) == 2 and copies.size() == 1 \
		and copies[0].object_id != crate.object_id and map.find_layer(pasted).parent_id == group
	editor.undo()
	var paste_undone := map.find_layer(pasted) == null and map.objects.size() == 2
	editor.redo()
	# Borrar una capa pasando lo que tiene a su tipo; deshacer.
	var deleted := editor.delete_layer(pasted, false)
	var moved_out := deleted and map.find_layer(pasted) == null and map.objects.size() == 3 \
		and map.objects.all(func(o: MapData.MapObject) -> bool: return map.find_layer(o.layer_id) != null or o.layer_id.is_empty())
	editor.undo()
	var delete_undone := map.find_layer(pasted) != null and editor.layer_count(pasted) == 2
	var default_kept := not editor.delete_layer("buildings", true) and not editor.can_delete_layer("terrain")
	# Pasar el elegido a otra capa.
	editor.select_tool(MapEditor.Tool.SELECT)
	editor.select_object_at(Vector3(10, 0, 10))
	# Deshacer y rehacer rehacen los objetos: se buscan por ID.
	var to_layer := editor.move_selected_to_layer(north) and map.find_object(other.object_id).layer_id == north
	# Guardar y cargar: capas (con ocultas y bloqueadas) y destino de cada cosa.
	editor.set_layer_hidden("grass", true)
	editor.set_layer_locked(north, true)
	editor.save_map(TEST_ID)
	var again := MapData.load_file(MapData.path_for(TEST_ID))
	var saved := again != null and JSON.stringify(again.to_dict()["layers"]) == JSON.stringify(map.to_dict()["layers"]) \
		and again.find_object(crate.object_id).layer_id == north and again.find_layer("grass").hidden and again.find_layer(north).locked
	check(migrated and targets and moved and hidden_ok and locked_ok and renamed and rename_undone and shifted and paste_ok
		and paste_undone and moved_out and delete_undone and default_kept and to_layer and saved,
		"ME-33: versión 1 migrada %s; destino de lo nuevo %s; grupo %s, oculto heredado %s, bloqueado heredado %s; renombrar %s/deshacer %s; ordenar %s; pegar con IDs nuevos %s/deshacer %s; borrar pasando a su tipo %s/deshacer %s; por defecto no se borran %s; pasar el elegido %s; guardado %s" % [
			migrated, targets, moved, hidden_ok, locked_ok, renamed, rename_undone, shifted, paste_ok, paste_undone, moved_out,
			delete_undone, default_kept, to_layer, saved])
	editor.queue_free()
	await tree.physics_frame


## JUG-151 (D346): borrador de cosas, borrar suelo y cubo.
func _check_eraser_and_bucket() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	for p: Vector3 in [Vector3(1, 0, 1), Vector3(-1.5, 0, 0.5), Vector3(0.5, 0, -2)]:
		editor.place_object(p, MapEditor.DEFAULT_OBJECT)
	var house := editor.place_object(Vector3(20, 0, 20), MapObjectCatalog.HOUSE_ID)
	editor.place_spawn("A", Vector3(-1, 0, -1))
	editor.road_flatten = false
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	for x: float in [-20.0, -10.0, 0.0, 10.0, 20.0]:
		editor.add_road_point(Vector3(x, 0, 6))
	editor.finish_road()
	# Primer trazo con los objetos bloqueados: solo se van la aparición y el punto del camino.
	editor.set_layer_locked("objects", true)
	editor.select_tool(MapEditor.Tool.ERASE_ITEMS)
	editor.radius = 4.0
	var steps := editor.history.done_count()
	editor.begin_paint(Vector3.ZERO)
	editor.erase_items_at(Vector3.ZERO)
	editor.erase_items_at(Vector3(0, 0, 4))
	editor.end_paint()
	var locked_kept := map.objects.size() == 4 and map.spawns.is_empty() and map.roads.size() == 2 \
		and editor.history.done_count() == steps + 1
	editor.set_layer_locked("objects", false)
	editor.begin_paint(Vector3.ZERO)
	editor.erase_items_at(Vector3.ZERO)
	editor.end_paint()
	var erased := map.objects.size() == 1 and map.objects[0] == house
	editor.undo()
	editor.undo()
	var restored := map.objects.size() == 4 and map.spawns.size() == 1 and map.roads.size() == 1 and map.roads[0].points.size() == 5
	# Borrar suelo: el barro pintado vuelve a la base.
	editor.select_tool(MapEditor.Tool.PAINT_GROUND)
	editor.ground_texture = MUD_TEXTURE
	editor.radius = 5.0
	var mud_at := Vector3(-15, 0, -15)
	editor.begin_paint(mud_at)
	for i in 10:
		editor.paint(mud_at, 0.1)
	editor.end_paint()
	var middle := map.index_of(roundi(map.grid_of(mud_at).x), roundi(map.grid_of(mud_at).y))
	var muddy := map.ground_weight(middle, 1) > 200
	editor.select_tool(MapEditor.Tool.ERASE_GROUND)
	editor.radius = 2.0
	editor.begin_paint(mud_at)
	for i in 10:
		editor.paint(mud_at, 0.1)
	editor.end_paint()
	var ground_erased := map.ground_weight(middle, 0) > 200
	# Cubo contiguo con tolerancia 0 desde lejos: rellena la base y no el barro que queda.
	editor.select_tool(MapEditor.Tool.FILL)
	editor.fill_target = MapEditor.FILL_GROUND
	editor.fill_mode = MapEditor.FillMode.CONTIGUOUS
	editor.fill_tolerance = 0.0
	var dirt := TextureLibrary.ids("dirt")[0]
	editor.fill_texture = dirt
	var filled := editor.fill_at(Vector3(25, 0, -25))
	var dirt_layer := map.ground_layers.find(dirt)
	var far := map.index_of(roundi(map.grid_of(Vector3(-25, 0, 25)).x), roundi(map.grid_of(Vector3(-25, 0, 25)).y))
	var ring := map.index_of(roundi(map.grid_of(mud_at + Vector3(3.5, 0, 0)).x), roundi(map.grid_of(mud_at).y))
	var contiguous := filled > 3000 and dirt_layer > 0 and map.ground_weight(far, dirt_layer) == MapData.FULL_WEIGHT \
		and map.ground_weight(ring, dirt_layer) < MapData.FULL_WEIGHT
	editor.undo()
	var fill_undone := map.ground_layers.find(dirt) < 0 and map.ground_weight(far, 0) == MapData.FULL_WEIGHT
	# Rectángulo y pasto en todo el mapa.
	var in_rect := editor.fill_rect(Vector3(-4, 0, -4), Vector3(4, 0, 4))
	var rect_ok := in_rect == 81 and map.ground_weight(map.index_of(32, 32), map.ground_layers.find(dirt)) == MapData.FULL_WEIGHT
	editor.fill_target = MapEditor.FILL_GRASS
	editor.fill_mode = MapEditor.FillMode.ALL
	editor.fill_grass = 0.5
	var grass_cells := editor.fill_at(Vector3.ZERO)
	var grass_ok := grass_cells == map.side() * map.side() and map.grass_density[far] == roundi(0.5 * MapData.FULL_WEIGHT)
	editor.undo()
	var grass_undone := map.grass_density.is_empty() or map.grass_density[far] == 0
	check(locked_kept and erased and restored and muddy and ground_erased and contiguous and fill_undone and rect_ok and grass_ok
		and grass_undone,
		"ME-34: borrador con objetos bloqueados (quedan, se va la aparición y el camino se parte en 2, un deshacer) %s; sin bloqueo borra cerca y deja la casa %s; deshacer todo %s; borrar suelo %s→%s; cubo contiguo %d vértices sin pasar al barro %s/deshacer %s; rectángulo %d %s; pasto en todo el mapa %d %s/deshacer %s" % [
			locked_kept, erased, restored, muddy, ground_erased, filled, contiguous, fill_undone, in_rect, rect_ok, grass_cells,
			grass_ok, grass_undone])
	editor.queue_free()
	await tree.physics_frame


## JUG-152 (C-1, D348): regla.
func _check_ruler() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	# Una loma en el medio del tramo.
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.radius = 6.0
	editor.begin_paint(Vector3.ZERO)
	for i in 12:
		editor.paint(Vector3.ZERO, 0.1)
	editor.end_paint()
	var peak := editor.map.height_at(Vector3.ZERO)
	var steps := editor.history.done_count()
	editor.save_map(TEST_ID)
	editor.select_tool(MapEditor.Tool.MEASURE)
	var ruler := editor.ruler
	var shown := ruler.visible and editor.hud.page == "analysis"
	ruler.add_point(Vector3(-20, 0, 0))
	ruler.set_hover(Vector3(20, 0, 0))
	var live: Dictionary = ruler.summary(true)
	ruler.add_point(Vector3(20, 0, 0))
	var one: Dictionary = ruler.summary(false)
	var hill := is_equal_approx(one["horizontal"], 40.0) and float(one["surface"]) > 40.05 and float(one["climb"]) > peak * 0.9 \
		and absf(float(one["climb"]) - float(one["descent"])) < 0.05 and absf(float(one["rise"])) < 0.05 \
		and float(one["max_slope"]) > 5.0 and is_equal_approx(live["horizontal"], 40.0)
	ruler.add_point(Vector3(20, 0, 20))
	var two: Dictionary = ruler.summary(false)
	var segments: Array[float] = two["segments"]
	var summed := segments.size() == 2 and is_equal_approx(two["horizontal"], 60.0)
	# Terminada: sin la punta provisoria que sigue al ratón.
	ruler.finish()
	await tree.process_frame
	var labels := ruler.get_node("Labels").get_child_count()
	var hud_text := editor.hud._measure_info.text
	var hud_ok := hud_text.contains("Largo: 60,0 m") and hud_text.contains("40,0 m + 20,0 m")
	# Teclas por la entrada real del editor.
	_editor_key(editor, KEY_BACKSPACE)
	var removed := ruler.points.size() == 2
	var reopened := not ruler.finished
	_editor_key(editor, KEY_ENTER)
	var finished := ruler.finished and reopened
	ruler.add_point(Vector3(5, 0, 5))
	var restarted := ruler.points.size() == 1 and not ruler.finished
	_editor_key(editor, KEY_ESCAPE)
	var cleared := not ruler.is_measuring() and editor.hud._measure_info.text.begins_with("Hacé clic")
	ruler.add_point(Vector3(-5, 0, -5))
	editor.select_tool(MapEditor.Tool.SELECT)
	var hidden_kept := not ruler.visible and ruler.points.size() == 1
	var untouched := editor.history.done_count() == steps and not editor.is_dirty()
	check(shown and hill and summed and labels == 6 and hud_ok and removed and finished and restarted and cleared and hidden_kept
		and untouched,
		"ME-35: página Análisis %s; loma de %.1f m: planta %.1f, terreno %.2f, sube %.2f, baja %.2f, pendiente %d %% %s; tramos %s; carteles %d; HUD %s («%s»); Retroceso %s, Enter %s, otro clic empieza %s, Esc %s; oculta y conservada %s; sin deshacer ni «Sin guardar» %s" % [
			shown, peak, one["horizontal"], one["surface"], one["climb"], one["descent"], roundi(one["max_slope"]), hill, summed, labels,
			hud_ok, hud_text.replace("\n", " | "), removed, finished, restarted, cleared, hidden_kept, untouched])
	editor.queue_free()
	await tree.physics_frame


func _editor_key(editor: MapEditor, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	editor._unhandled_input(event)


## JUG-153 (C-2, D349): selección múltiple.
func _check_group_selection() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.select_tool(MapEditor.Tool.SELECT)
	var a := editor.place_object(Vector3(-10, 0, -10), MapEditor.DEFAULT_OBJECT)
	var b := editor.place_object(Vector3(-6, 0, -10), MapEditor.DEFAULT_OBJECT)
	var c := editor.place_object(Vector3(12, 0, 8), MapEditor.DEFAULT_OBJECT)
	editor.place_object(Vector3(20, 0, -20), MapEditor.DEFAULT_OBJECT)
	editor.camera.center_on(Vector3(-8, 0, -10))
	await tree.process_frame
	# Caja que encierra a y b.
	var view_camera := editor.get_viewport().get_camera_3d()
	var pa := view_camera.unproject_position(Vector3(a.x, 0.5, a.z))
	var pb := view_camera.unproject_position(Vector3(b.x, 0.5, b.z))
	var box := Rect2(pa, Vector2.ZERO).expand(pb).grow(12.0)
	var boxed := editor.select_in_screen_rect(box) == 2 and editor.selected_ids.has(a.object_id) and editor.selected_ids.has(b.object_id)
	# Clics con Mayús y Ctrl; clic en vacío suelta.
	editor._select_press(Vector3(c.x, 0, c.z), _mouse_event(true, false))
	var added := editor.selection_count() == 3
	editor._select_press(Vector3(c.x, 0, c.z), _mouse_event(false, true))
	var toggled := editor.selection_count() == 2 and not editor.selected_ids.has(c.object_id)
	await tree.process_frame
	var hud_ok: bool = editor.hud._selection_title.text == "Elegidos: 2 objetos" and editor._group_rings.get_child(0).visible
	# Mover y deshacer.
	var steps := editor.history.done_count()
	var moved := editor.move_selection_by(Vector3(2, 0, 1)) and is_equal_approx(editor.map.find_object(a.object_id).x, -8.0) \
		and is_equal_approx(editor.map.find_object(b.object_id).z, -9.0) and editor.history.done_count() == steps + 1
	editor.undo()
	var move_undone := is_equal_approx(editor.map.find_object(a.object_id).x, -10.0) and editor.selection_count() == 2
	# Girar 90° alrededor del centro (-8, -10): a pasa a (-8, -8) o (-8, -12) según el sentido, con giro +90.
	editor.rotate_selection(90.0)
	var ra := editor.map.find_object(a.object_id)
	var turned := absf(ra.x + 8.0) < 0.01 and absf(absf(ra.z + 10.0) - 2.0) < 0.01 and is_equal_approx(ra.yaw_degrees, 90.0)
	editor.undo()
	# Arrastrar el grupo agarrando uno.
	editor._select_press(Vector3(-10, 0, -10), _mouse_event(false, false))
	var dragging := editor._group_dragging
	editor._group_drag_to(Vector3(-7, 0, -10))
	editor._end_group_drag()
	var dragged := dragging and is_equal_approx(editor.map.find_object(b.object_id).x, -3.0) and editor.selection_count() == 2
	editor.undo()
	# Capa bloqueada frena al grupo.
	editor.set_layer_locked("objects", true)
	var blocked := not editor.move_selection_by(Vector3(1, 0, 0)) and editor.delete_selection() == 0
	editor.set_layer_locked("objects", false)
	# Pasar de capa.
	var north := editor.add_layer("Norte")
	var layered := editor.move_selected_to_layer(north) and editor.map.find_object(a.object_id).layer_id == north \
		and editor.map.find_object(b.object_id).layer_id == north
	# Copiar, pegar y duplicar.
	var copied := editor.copy_selection() == 2
	var pasted := editor.paste_selection(Vector3(0, 0, 20))
	var paste_ok: bool = pasted.size() == 2 and editor.selection_count() == 2 and editor.selected_ids.has(pasted[0].object_id) \
		and pasted[0].object_id != a.object_id and pasted[0].layer_id == north and absf(pasted[0].z - 20.0) < 0.01
	editor.undo()
	var paste_undone := editor.map.objects.size() == 4
	editor.select_ids([a.object_id, b.object_id])
	var copies := editor.duplicate_selection()
	var duplicated := copies.size() == 2 and editor.map.objects.size() == 6
	editor.undo()
	# Borrar el grupo con un deshacer.
	editor.select_ids([a.object_id, b.object_id])
	var deleted := editor.delete_selected() and editor.map.objects.size() == 2 and editor.selection_count() == 0
	editor.undo()
	var delete_undone := editor.map.objects.size() == 4
	# Uno solo, como antes; clic en vacío suelta.
	editor.select_object_at(Vector3(12, 0, 8))
	var single := editor.selected_ids == ([c.object_id] as Array[String])
	editor._select_press(Vector3.INF, _mouse_event(false, false))
	editor._end_box(editor._box_start + Vector2(1, 1))
	var released := editor.selection_count() == 0
	# Pegar en otro mapa: va a la capa de su tipo (la capa «Norte» no existe ahí).
	editor.new_map(64, TEST_ID)
	var other_map := editor.paste_selection(Vector3(5, 0, 5))
	var cross := other_map.size() == 2 and other_map[0].layer_id == ""
	check(boxed and added and toggled and hud_ok and moved and move_undone and turned and dragged and blocked and layered and copied
		and paste_ok and paste_undone and duplicated and deleted and delete_undone and single and released and cross,
		"ME-36: caja %s; Mayús suma %s; Ctrl saca %s; HUD %s; mover %s/deshacer %s; girar 90° %s; arrastrar grupo %s; bloqueada %s; capa %s; copiar %s, pegar %s/deshacer %s, duplicar %s; borrar %s/deshacer %s; uno solo %s; clic en vacío suelta %s; pegar en otro mapa %s" % [
			boxed, added, toggled, hud_ok, moved, move_undone, turned, dragged, blocked, layered, copied, paste_ok, paste_undone,
			duplicated, deleted, delete_undone, single, released, cross])
	MapEditor.object_clipboard.clear()
	editor.queue_free()
	await tree.physics_frame


func _mouse_event(shift: bool, ctrl: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = Vector2(400, 300)
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	return event


## JUG-154 (C-3, D350): repetir, alinear y rejilla.
func _check_repeat_align_snap() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.select_tool(MapEditor.Tool.SELECT)
	var a := editor.place_object(Vector3(-10, 0, -10), MapEditor.DEFAULT_OBJECT)
	var b := editor.place_object(Vector3(-4, 0, -12), MapEditor.DEFAULT_OBJECT)
	var c := editor.place_object(Vector3(0, 0, -5), MapEditor.DEFAULT_OBJECT)
	# Rejilla de 2 m.
	editor.set_snap(true, 2.0)
	var snapped_item := editor.place_object(Vector3(3.3, 0, 4.9), MapEditor.DEFAULT_OBJECT)
	var placed_ok := is_equal_approx(snapped_item.x, 4.0) and is_equal_approx(snapped_item.z, 4.0)
	editor._begin_drag(Vector3(4, 0, 4))
	editor._drag_to(Vector3(7.2, 0, 4.1))
	editor._end_drag()
	var dragged_ok := is_equal_approx(editor.map.find_object(snapped_item.object_id).x, 8.0)
	editor.select_ids([a.object_id, b.object_id])
	editor._select_press(Vector3(-4, 0, -12), _mouse_event(false, false))
	editor._group_drag_to(Vector3(-0.7, 0, -12.2))
	editor._end_group_drag()
	var group_ok := is_equal_approx(editor.map.find_object(b.object_id).x, -0.0) and is_equal_approx(editor.map.find_object(a.object_id).x, -6.0)
	editor.undo()
	editor.copy_selection()
	var pasted := editor.paste_selection(Vector3(10.9, 0, 20.6))
	var center := Vector2.ZERO
	for item in pasted:
		center += Vector2(item.x, item.z) / pasted.size()
	var paste_ok := pasted.size() == 2 and center.distance_to(Vector2(10, 20)) < 0.01
	editor.undo()
	editor._update_grid_overlay(Vector3(1, 0, 1))
	var overlay_ok: bool = editor._grid_overlay != null and editor._grid_overlay.visible and (editor._grid_overlay.mesh as ImmediateMesh).get_surface_count() == 1
	_editor_key(editor, KEY_G)
	var toggled: bool = not editor.snap_enabled and not editor.hud._snap_check.button_pressed and not editor._grid_overlay.visible
	var steps := editor.history.done_count()
	# Repetir a en 3 × 2 cada 5 × 4 m; luego girada 90°.
	editor.select_ids([a.object_id])
	var copies := editor.repeat_selection(3, 2, Vector2(5, 4))
	var has := func(x: float, z: float) -> bool:
		return editor.map.objects.any(func(o: MapData.MapObject) -> bool: return absf(o.x - x) < 0.01 and absf(o.z - z) < 0.01)
	var repeat_ok: bool = copies.size() == 5 and editor.selection_count() == 6 and has.call(0.0, -10.0) and has.call(-5.0, -6.0) \
		and editor.history.done_count() == steps + 1
	editor.undo()
	var repeat_undone := editor.map.objects.size() == 4
	editor.select_ids([a.object_id])
	var turned := editor.repeat_selection(2, 1, Vector2(5, 4), 90.0)
	var turned_ok: bool = turned.size() == 1 and has.call(-10.0, -15.0)
	editor.undo()
	var capped := editor.repeat_selection(50, 50, Vector2(1, 1)).is_empty() and editor.map.objects.size() == 4
	# Casas: iguales sin «variar», con otra semilla con «variar».
	var house := editor.place_object(Vector3(14, 0, 14), MapObjectCatalog.HOUSE_ID)
	editor.select_ids([house.object_id])
	var same := editor.repeat_selection(2, 1, Vector2(16, 0))
	var same_seed: bool = same.size() == 1 and int(same[0].params["seed"]) == int(house.params["seed"])
	editor.undo()
	editor.select_ids([house.object_id])
	var varied := editor.repeat_selection(2, 1, Vector2(16, 0), 0.0, true)
	var varied_seed: bool = varied.size() == 1 and int(varied[0].params["seed"]) != int(house.params["seed"])
	editor.undo()
	editor.select_ids([house.object_id])
	editor.delete_selected()
	var seeds_ok := same_seed and varied_seed
	# Alinear, repartir e igualar giro.
	editor.select_ids([a.object_id, b.object_id, c.object_id])
	steps = editor.history.done_count()
	var aligned := editor.align_selection("x", "min") and editor.selection().all(func(o: MapData.MapObject) -> bool: return is_equal_approx(o.x, -10.0))
	editor.undo()
	editor.align_selection("z", "center")
	var centered := editor.selection().all(func(o: MapData.MapObject) -> bool: return is_equal_approx(o.z, -8.5))
	editor.undo()
	editor.distribute_selection("x")
	var spread := is_equal_approx(editor.map.find_object(b.object_id).x, -5.0) and is_equal_approx(editor.map.find_object(a.object_id).x, -10.0)
	editor.undo()
	editor.select_object_at(Vector3(-4, 0, -12))
	editor.set_selected_yaw(30.0)
	editor.select_ids([a.object_id, b.object_id])
	var matched := editor.match_selection_rotation() and is_equal_approx(editor.map.find_object(a.object_id).yaw_degrees, 30.0)
	var one_step_each := editor.history.done_count() == steps + 2
	check(placed_ok and dragged_ok and group_ok and paste_ok and overlay_ok and toggled and repeat_ok and repeat_undone and turned_ok
		and capped and seeds_ok and aligned and centered and spread and matched and one_step_each,
		"ME-37: rejilla al colocar %s, arrastrar %s, grupo %s, pegar %s; dibujada %s; G y HUD %s; repetir 3×2 %s/deshacer %s; girada 90° %s; tope %s; casas variadas %s; alinear X mín %s; Z centro %s; repartir X %s; igualar giro %s; un paso cada uno %s" % [
			placed_ok, dragged_ok, group_ok, paste_ok, overlay_ok, toggled, repeat_ok, repeat_undone, turned_ok, capped, seeds_ok, aligned, centered,
			spread, matched, one_step_each])
	MapEditor.object_clipboard.clear()
	editor.queue_free()
	await tree.physics_frame


## JUG-155 (D351, D352): ejes propios, lugares ocupados y plantillas.
func _check_axes_and_templates() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.select_tool(MapEditor.Tool.SELECT)
	# Huellas.
	var a := editor.place_object(Vector3(0, 0, 0), MapEditor.DEFAULT_OBJECT)
	var probe := MapData.MapObject.from_dict(a.to_dict())
	var same_spot := MapEditor.footprints_overlap(a, probe)
	probe.x = 6.0
	var apart := not MapEditor.footprints_overlap(a, probe)
	var half := MapObjectBuilder.footprint_half(a)
	probe.x = half.x + half.y * 0.5
	probe.yaw_degrees = 90.0
	var turned_touch := MapEditor.footprints_overlap(a, probe) == (half.y + half.x > probe.x + MapEditor.OVERLAP_MARGIN)
	var overlap_ok := same_spot and apart and turned_touch
	# Repetir salteando lo ocupado.
	var blocker := editor.place_object(Vector3(5, 0, 0), MapEditor.DEFAULT_OBJECT)
	editor.select_ids([a.object_id])
	var skipped := editor.repeat_selection(3, 1, Vector2(5, 0), 0.0, false, true)
	var skip_ok := skipped.size() == 1 and absf(skipped[0].x - 10.0) < 0.01
	editor.undo()
	editor.select_ids([a.object_id])
	var plain := editor.repeat_selection(3, 1, Vector2(5, 0))
	var plain_ok := plain.size() == 2
	editor.undo()
	# Ejes del elegido: rejilla y alinear.
	var turned := editor.place_object(Vector3(-12, 0, 8), MapEditor.DEFAULT_OBJECT, 30.0)
	editor.select_ids([turned.object_id])
	var took := editor.axes_from_selection()
	editor.set_snap(true, 2.0)
	var local := editor.to_axes(editor.snap_point(editor.from_axes(Vector2(2.7, 1.2))))
	var snap_ok := took and local.distance_to(Vector2(2, 2)) < 0.01 and editor.hud._axes_label.text.contains("30")
	editor.set_snap(false)
	editor.select_ids([a.object_id, blocker.object_id])
	editor.align_selection("x", "min")
	var la := editor.to_axes(Vector3(editor.map.find_object(a.object_id).x, 0, editor.map.find_object(a.object_id).z))
	var lb := editor.to_axes(Vector3(editor.map.find_object(blocker.object_id).x, 0, editor.map.find_object(blocker.object_id).z))
	var align_ok := absf(la.x - lb.x) < 0.01 and absf(la.y - lb.y) > 1.0
	editor.undo()
	editor.axes_from_map()
	var back_to_map := not editor.uses_object_axes() and editor.hud._axes_label.text == "Ejes: del mapa"
	editor.set_snap(true, 1.0)
	editor._update_grid_overlay(Vector3(1, 0, 1))
	var depth_ok: bool = not (editor._grid_overlay.material_override as StandardMaterial3D).no_depth_test
	editor.set_snap(false)
	# Plantilla con dos objetos y una casa levantada a mano.
	var house := editor.place_object(Vector3(14, 0, -14), MapObjectCatalog.HOUSE_ID)
	editor.select_object_at(Vector3(14, 0, -14))
	var raised := house.y + 1.5
	editor.set_selected_height(raised)
	editor.select_ids([a.object_id, blocker.object_id, house.object_id])
	var template_id := editor.save_selection_as_template("Prueba ME")
	var listed := MapTemplates.list().any(func(e: Dictionary) -> bool: return e["template_id"] == template_id and int(e["count"]) == 3)
	await tree.process_frame
	var hud_listed := false
	for i in editor.hud._template_list.item_count:
		hud_listed = hud_listed or str(editor.hud._template_list.get_item_metadata(i)) == template_id
	var chosen := editor.choose_template(template_id) and editor.tool == MapEditor.Tool.PLACE_TEMPLATE and editor.hud.page == "objects"
	editor._update_template_ghost(Vector3(-20, 0, 20))
	var ghost_ok: bool = editor._template_ghost != null and editor._template_ghost.get_child_count() == 3 \
		and editor._template_ghost.find_children("*", "CollisionObject3D", true, false).all(func(b: Node) -> bool: return (b as CollisionObject3D).collision_layer == 0)
	# Otro mapa: poner girada 90°.
	editor.new_map(64, TEST_ID)
	editor.choose_template(template_id)
	editor.place_yaw = 90.0
	var steps := editor.history.done_count()
	var placed := editor.place_template(Vector3(0, 0, 0))
	var placed_house: MapData.MapObject = null
	for item in placed:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			placed_house = item
	var auto := MapObjectBuilder.auto_base_height(editor.map, MapEditor._without_height(placed_house)) if placed_house != null else 0.0
	var place_ok: bool = placed.size() == 3 and editor.history.done_count() == steps + 1 and editor.selection_count() == 3 \
		and placed_house != null and is_equal_approx(placed_house.yaw_degrees, fposmod(house.yaw_degrees + 90.0, 360.0)) \
		and absf(placed_house.y - auto - 1.5) < 0.05 and placed.all(func(o: MapData.MapObject) -> bool: return o.layer_id == "")
	editor.undo()
	var undone := editor.map.objects.is_empty()
	# Renombrar y borrar.
	var renamed := editor.rename_template(template_id, "Prueba ME 2") and str(MapTemplates.load_template(template_id)["name"]) == "Prueba ME 2"
	var deleted := editor.delete_template(template_id) and MapTemplates.load_template(template_id).is_empty() and editor.template_id_chosen.is_empty()
	check(overlap_ok and skip_ok and plain_ok and snap_ok and align_ok and back_to_map and depth_ok and listed and hud_listed and chosen
		and ghost_ok and place_ok and undone and renamed and deleted,
		"ME-38: huellas %s; saltear ocupados %s (sin saltear %s); rejilla en ejes del elegido %s; alinear en sus ejes %s; vuelta al mapa %s; rejilla con profundidad %s; plantilla guardada %s, en la lista del HUD %s; elegida %s; vista previa %s; puesta girada en otro mapa con altura a mano %s/deshacer %s; renombrar %s; borrar %s" % [
			overlap_ok, skip_ok, plain_ok, snap_ok, align_ok, back_to_map, depth_ok, listed, hud_listed, chosen, ghost_ok, place_ok, undone,
			renamed, deleted])
	editor.place_yaw = 0.0
	editor.queue_free()
	await tree.physics_frame


## JUG-156 (C-5, D353): pincel de dispersión y tamaño de objetos.
func _check_scatter() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	editor.road_flatten = false
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.add_road_point(Vector3(-30, 0, 0))
	editor.add_road_point(Vector3(30, 0, 0))
	editor.finish_road()
	var well := editor.place_object(Vector3(3, 0, 4), "well")
	editor.select_tool(MapEditor.Tool.SCATTER)
	editor.scatter_ids = ["crate"] as Array[String]
	editor.scatter_density = 4.0
	editor.scatter_spacing = 1.0
	editor.scatter_size_jitter = 0.2
	editor.radius = 8.0
	editor.strength = 1.0
	var target := roundi(4.0 * PI * 64.0 / 100.0)
	var steps := editor.history.done_count()
	editor.begin_paint(Vector3.ZERO)
	for i in 3:
		editor.paint(Vector3.ZERO, 1.0)
	editor.end_paint()
	var crates := editor.map.objects.filter(func(o: MapData.MapObject) -> bool: return o.definition_id == "crate")
	var apart := true
	for i in crates.size():
		for k in range(i + 1, crates.size()):
			apart = apart and not MapEditor.footprints_overlap(crates[i], crates[k])
		apart = apart and not MapEditor.footprints_overlap(crates[i], well) and editor.road_at(Vector3(crates[i].x, 0, crates[i].z)).is_empty()
	var inside := crates.all(func(o: MapData.MapObject) -> bool: return Vector2(o.x, o.z).length() <= 8.01)
	var sized := crates.all(func(o: MapData.MapObject) -> bool:
		var factor := float(o.params.get("scale", 1.0))
		return factor >= 0.8 - 0.001 and factor <= 1.2 + 0.001)
	var nodes := crates.all(func(o: MapData.MapObject) -> bool: return editor._objects_root.has_node(NodePath(o.object_id)))
	var filled := crates.size() == target and apart and inside and sized and nodes and editor.history.done_count() == steps + 1
	# Otra pasada en el mismo lugar no pasa de la densidad.
	editor.begin_paint(Vector3.ZERO)
	editor.paint(Vector3.ZERO, 1.0)
	editor.end_paint()
	var capped := editor.map.objects.filter(func(o: MapData.MapObject) -> bool: return o.definition_id == "crate").size() == target \
		and editor.history.done_count() == steps + 1
	# Mayús: saca solo los de la lista (el pozo queda).
	editor.begin_paint(Vector3.ZERO)
	editor._scatter_erasing = true
	editor.paint(Vector3.ZERO, 1.0)
	editor.end_paint()
	var erased: bool = editor.map.objects.filter(func(o: MapData.MapObject) -> bool: return o.definition_id == "crate").is_empty() \
		and editor.map.find_object(well.object_id) != null and str(editor.history.entries()[editor.history.done_count() - 1]["text"]).contains("Quitar dispersos")
	editor.undo()
	var restored := editor.map.objects.filter(func(o: MapData.MapObject) -> bool: return o.definition_id == "crate").size() == target
	editor.undo()
	var undone := editor.map.objects.size() == 1
	# Donde aparecen soldados no se dispersa: el mapa sigue siendo válido.
	editor.place_spawn("A", Vector3(-15, 0, -15))
	editor.scatter_density = 20.0
	editor.begin_paint(Vector3(-15, 0, -15))
	for i in 3:
		editor.paint(Vector3(-15, 0, -15), 1.0)
	editor.end_paint()
	var spawn_problems := editor.validate().filter(func(problem: String) -> bool: return problem.contains("aparecería dentro"))
	var spawn_clear := spawn_problems.is_empty() and editor.map.objects.size() > 2
	editor.undo()
	editor.scatter_density = 4.0
	# Capa bloqueada.
	editor.set_layer_locked("objects", true)
	editor.begin_paint(Vector3(-15, 0, 15))
	editor.paint(Vector3(-15, 0, 15), 1.0)
	editor.end_paint()
	var locked := editor.map.objects.size() == 1
	editor.set_layer_locked("objects", false)
	# Tamaño: huella y colisión escaladas.
	var big := editor.place_object(Vector3(-20, 0, -20), "crate")
	big.params["scale"] = 1.5
	var definition := MapObjectCatalog.get_definition("crate")
	var holder := Node3D.new()
	editor.add_child(holder)
	var node := MapObjectBuilder.add(holder, editor.map, big, true)
	var box := ((node.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size
	var scale_ok := MapObjectBuilder.footprint_half(big).is_equal_approx(definition.footprint_half() * 1.5) and box.is_equal_approx(definition.size * 1.5)
	holder.queue_free()
	await tree.process_frame
	var hud_ok: bool = editor.hud.page == "objects" and editor.hud._scatter_list.select_mode == ItemList.SELECT_MULTI
	check(filled and capped and erased and restored and undone and spawn_clear and locked and scale_ok and hud_ok,
		"ME-39: llena %d de %d sin pisarse ni pisar camino o pozo %s, dentro %s, tamaños %s, nodos %s → %s; no pasa la densidad %s; Mayús saca solo la lista %s; deshacer %s/%s; respeta apariciones %s; bloqueada %s; tamaño 1,5 en huella y colisión %s; HUD %s" % [
			crates.size(), target, apart, inside, sized, nodes, filled, capped, erased, restored, undone, spawn_clear, locked, scale_ok, hud_ok])
	editor.queue_free()
	await tree.physics_frame


## JUG-157 (C-6, D354): pintado automático del suelo por pendiente y altura.
func _check_auto_paint() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	# Perfil en x: bajo (−3), rampa suave, llano (0), pared empinada, alto (8).
	for iz in map.side():
		for ix in map.side():
			var h := -3.0
			if ix > 20 and ix <= 30:
				h = -3.0 + (ix - 20) * 0.3
			elif ix > 30 and ix <= 44:
				h = 0.0
			elif ix > 44 and ix <= 48:
				h = (ix - 44) * 2.0
			elif ix > 48:
				h = 8.0
			map.set_height(ix, iz, h)
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	var dominant := func(ix: int, iz: int) -> String:
		var best := 0
		for layer in map.ground_layers.size():
			if map.ground_weight(map.index_of(ix, iz), layer) > map.ground_weight(map.index_of(ix, iz), best):
				best = layer
		return map.ground_layers[best] if not map.ground_layers.is_empty() else ""
	var steps := editor.history.done_count()
	var changed := editor.auto_paint_map()
	var base: String = map.ground_layers[0] if not map.ground_layers.is_empty() else ""
	var low: String = dominant.call(8, 32)
	var high: String = dominant.call(58, 32)
	var flat: String = dominant.call(38, 32)
	var steep: String = dominant.call(46, 32)
	var sums := true
	for index in range(0, map.side() * map.side(), 97):
		var total := 0
		for layer in MapData.MAX_GROUND_LAYERS:
			total += map.ground_weight(index, layer)
		sums = sums and total == MapData.FULL_WEIGHT
	var label := str(editor.history.entries()[editor.history.done_count() - 1]["text"])
	var rules_ok: bool = changed > 0 and low == "brown_mud" and high == "proc_dry_grass" and flat == base and steep == "proc_gravel" \
		and map.ground_weight(map.index_of(38, 32), 0) == MapData.FULL_WEIGHT and sums \
		and editor.history.done_count() == steps + 1 and label == "Pintado automático"
	# Corregir pintando encima con pasto; «No tocar lo ya pintado» lo respeta, si no lo pisa.
	editor.ground_texture = base
	editor.select_tool(MapEditor.Tool.PAINT_GROUND)
	editor.radius = 3.0
	editor.strength = 1.0
	var spot := map.vertex_position(58, 32)
	editor.begin_paint(spot)
	for i in 3:
		editor.paint(spot, 1.0)
	editor.end_paint()
	var corrected: bool = dominant.call(58, 32) == base and map.ground_weight(map.index_of(58, 32), 0) == MapData.FULL_WEIGHT \
		and map.is_ground_manual(map.index_of(58, 32)) and not map.is_ground_manual(map.index_of(8, 32))
	# La marca se guarda en el mapa.
	var saved := MapData.from_dict(map.to_dict())
	corrected = corrected and saved != null and saved.is_ground_manual(map.index_of(58, 32)) and not saved.is_ground_manual(map.index_of(8, 32))
	editor.auto_keep_painted = true
	editor.auto_paint_map()
	var kept: bool = dominant.call(58, 32) == base and dominant.call(8, 32) == "brown_mud"
	editor.auto_keep_painted = false
	editor.auto_paint_map()
	var overwritten: bool = dominant.call(58, 32) == "proc_dry_grass" and not map.is_ground_manual(map.index_of(58, 32))
	editor.undo()
	overwritten = overwritten and map.is_ground_manual(map.index_of(58, 32)) and dominant.call(58, 32) == base
	# Deshacer todo: vuelve el suelo de antes (sin capas).
	while editor.history.done_count() > steps:
		editor.undo()
	var undone := (map.ground_layers.is_empty() or map.ground_weight(map.index_of(8, 32), 0) == MapData.FULL_WEIGHT) \
		and not map.is_ground_manual(map.index_of(58, 32))
	# Pincel «Auto»: solo cambia dentro del radio.
	editor.select_tool(MapEditor.Tool.AUTO_PAINT)
	editor.radius = 4.0
	var high_spot := map.vertex_position(58, 32)
	editor.begin_paint(high_spot)
	for i in 4:
		editor.paint(high_spot, 1.0)
	editor.end_paint()
	var brush_label := str(editor.history.entries()[editor.history.done_count() - 1]["text"])
	var brushed: bool = dominant.call(58, 32) == "proc_dry_grass" and dominant.call(8, 32) == map.ground_layers[0] \
		and dominant.call(58, 10) == map.ground_layers[0] and brush_label == "Pintado automático (pincel)"
	# Capa de suelo bloqueada.
	var ground_layer := editor.layer_for_tool(MapEditor.Tool.AUTO_PAINT)
	editor.set_layer_locked(ground_layer, true)
	var count := editor.history.done_count()
	var locked := editor.auto_paint_map() == 0 and editor.history.done_count() == count
	editor.set_layer_locked(ground_layer, false)
	await tree.process_frame
	var hud_ok: bool = editor.hud.page == "paint" and editor.hud._auto_rows.size() == editor.auto_rules.size()
	check(rules_ok and corrected and kept and overwritten and undone and brushed and locked and hud_ok,
		"ME-40: reglas → bajo %s, alto %s, llano %s (base %s), empinado %s, suman 255 %s, paso «%s» (%d vértices) → %s; corregido pintando %s; respeta lo pintado %s, si no lo pisa %s; deshacer %s; pincel %s («%s»); bloqueada %s; HUD %s" % [
			low, high, flat, base, steep, sums, label, changed, rules_ok, corrected, kept, overwritten, undone, brushed, brush_label, locked, hud_ok])
	editor.queue_free()
	await tree.physics_frame


## JUG-158 (D355): más reglas del pintado automático y borrar pasto con «Borrar cosas».
func _check_auto_paint_more() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.AUTO_PAINT)
	await tree.process_frame
	# Agregar, sacar y reordenar.
	var first := str(editor.auto_rules[0]["texture"])
	editor.add_auto_rule()
	var added: bool = editor.auto_rules.size() == 4 and editor.hud._auto_rows.size() == 4
	editor.move_auto_rule(0, 1)
	var moved: bool = str(editor.auto_rules[1]["texture"]) == first and editor.hud._auto_rows.size() == 4 \
		and (editor.hud._auto_rows[0]["up"] as Button).disabled and (editor.hud._auto_rows[3]["down"] as Button).disabled
	editor.remove_auto_rule(3)
	editor.move_auto_rule(1, -1)
	var removed: bool = editor.auto_rules.size() == 3 and str(editor.auto_rules[0]["texture"]) == first and editor.hud._auto_rows.size() == 3
	# Cerca de un camino: tierra hasta 2 m del borde.
	editor.road_flatten = false
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.add_road_point(Vector3(-30, 0, 0))
	editor.add_road_point(Vector3(30, 0, 0))
	editor.finish_road()
	var road_width := map.roads[0].width
	editor.select_tool(MapEditor.Tool.AUTO_PAINT)
	editor.auto_rules = [{"enabled": true, "texture": "proc_dirt_road", "mode": MapEditor.AutoMode.ROAD_NEAR, "value": 2.0,
		"blend": 0.5, "rough": 0.0, "grass": -1.0}] as Array[Dictionary]
	editor.auto_paint_map()
	var dirt := map.ground_layers.find("proc_dirt_road")
	var near_index := map.index_of(32, 32 + roundi(road_width * 0.5 + 1.0))
	var far_index := map.index_of(32, 32 + 20)
	var road_ok: bool = dirt > 0 and map.ground_weight(near_index, dirt) > 200 and map.ground_weight(far_index, dirt) == 0 \
		and editor.road_distance(far_index) > 15.0
	# El historial guarda solo lo cambiado.
	var step = editor.history._done[editor.history._done.size() - 1]
	var only_changed: bool = step.weights_before.size() < map.side() * map.side() / 2 and step.weights_before.size() > 0
	# Borde irregular sobre una rampa (altura = 0,25 × x): el límite cambia de fila a fila.
	for iz in map.side():
		for ix in map.side():
			map.set_height(ix, iz, ix * 0.25)
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	var borders := func() -> Dictionary:
		var found := {}
		for iz in range(4, 60, 3):
			for ix in map.side():
				if map.ground_weight(map.index_of(ix, iz), map.ground_layers.find("proc_dry_grass")) > 127:
					found[ix] = true
					break
		return found
	editor.auto_rules = [{"enabled": true, "texture": "proc_dry_grass", "mode": MapEditor.AutoMode.HEIGHT_ABOVE, "value": 8.0,
		"blend": 0.5, "rough": 0.0, "grass": -1.0}] as Array[Dictionary]
	editor.auto_paint_map()
	var straight: Dictionary = borders.call()
	editor.auto_rules[0]["rough"] = 3.0
	editor.auto_paint_map()
	var rough: Dictionary = borders.call()
	var rough_ok := straight.size() == 1 and rough.size() >= 3
	# Pasto alto sin textura: no toca el suelo.
	var words_before := map.ground_weights.duplicate()
	editor.auto_rules = [{"enabled": true, "texture": "", "mode": MapEditor.AutoMode.HEIGHT_BELOW, "value": 4.0,
		"blend": 0.5, "rough": 0.0, "grass": 0.8}] as Array[Dictionary]
	var count := editor.history.done_count()
	editor.auto_paint_map()
	var low_index := map.index_of(4, 40)
	var high_index := map.index_of(40, 40)
	var grass_ok: bool = absi(map.grass_density[low_index] - 204) <= 2 and map.grass_density[high_index] == 0 \
		and map.ground_weights == words_before and editor.history.done_count() == count + 1
	editor.undo()
	grass_ok = grass_ok and map.grass_density[low_index] == 0
	editor.redo()
	grass_ok = grass_ok and absi(map.grass_density[low_index] - 204) <= 2
	# «Borrar cosas» saca el pasto alto del pincel.
	editor.select_tool(MapEditor.Tool.ERASE_ITEMS)
	editor.radius = 2.0
	var spot := map.vertex_position(6, 40)
	var center := map.index_of(6, 40)
	var outside := map.index_of(6, 50)
	editor.begin_paint(spot)
	editor.paint(spot, 0.1)
	editor.end_paint()
	var erased: bool = map.grass_density[center] == 0 and map.grass_density[outside] > 200 \
		and str(editor.history.entries()[editor.history.done_count() - 1]["text"]) == "Borrar cosas"
	editor.undo()
	erased = erased and map.grass_density[center] > 200
	editor.erase_filter["grass"] = false
	editor.begin_paint(spot)
	editor.paint(spot, 0.1)
	editor.end_paint()
	var filtered: bool = map.grass_density[center] > 200
	editor.erase_filter["grass"] = true
	var hud_ok: bool = editor.hud._auto_rows.size() == 3
	check(added and moved and removed and road_ok and only_changed and rough_ok and grass_ok and erased and filtered,
		"ME-41: agregar %s, mover %s, sacar %s; cerca del camino %s; historial solo lo cambiado %s (%d vértices); borde recto %d límites, irregular %d → %s; pasto sin textura %s; borrador saca pasto %s, con filtro apagado no %s; HUD %s" % [
			added, moved, removed, road_ok, only_changed, step.weights_before.size(), straight.size(), rough.size(), rough_ok,
			grass_ok, erased, filtered, hud_ok])
	editor.queue_free()
	await tree.physics_frame


## JUG-159 (D356): reglas guardadas con el mapa y cálculo en hilos igual al de a un vértice.
func _check_auto_rules_saved() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var defaults := editor.auto_rules.size() == 3 and editor.map.auto_rules == editor.auto_rules
	editor.save_map(TEST_ID)
	var clean := not editor.is_dirty()
	editor.set_auto_rule(0, "rough", 2.5)
	var dirty := editor.is_dirty()
	editor.add_auto_rule()
	editor.set_auto_rule(3, "mode", MapEditor.AutoMode.ROAD_NEAR)
	editor.set_auto_rule(3, "grass", 0.4)
	editor.set_auto_rule(3, "texture", "no_existe_textura")
	editor.save_map(TEST_ID)
	editor.new_map(64, "otro_mapa_reglas")
	var fresh := editor.auto_rules.size() == 3 and float(editor.auto_rules[0]["rough"]) == 0.0
	editor.load_map(TEST_ID)
	await tree.process_frame
	var loaded: bool = editor.auto_rules.size() == 4 and is_equal_approx(float(editor.auto_rules[0]["rough"]), 2.5) \
		and int(editor.auto_rules[3]["mode"]) == MapEditor.AutoMode.ROAD_NEAR and is_equal_approx(float(editor.auto_rules[3]["grass"]), 0.4) \
		and str(editor.auto_rules[3]["texture"]) == "" and editor.hud._auto_rows.size() == 4 and editor.map.auto_rules == editor.auto_rules
	# Hilos = de a un vértice (mismas reglas, mismo terreno).
	var map := editor.map
	for iz in map.side():
		for ix in map.side():
			map.set_height(ix, iz, 5.0 * sin(ix * 0.3) + 0.15 * iz)
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor.auto_rules = MapEditor.default_auto_rules()
	editor.auto_rules[0]["rough"] = 1.5
	editor.auto_rules.append({"enabled": true, "texture": "", "mode": MapEditor.AutoMode.SLOPE_BELOW, "value": 10.0, "blend": 3.0, "rough": 2.0, "grass": 0.6})
	var heights_before := map.heights.duplicate()
	editor.auto_paint_map()
	var threaded_words := map.ground_weights.duplicate()
	var threaded_grass := map.grass_density.duplicate()
	var layers := map.ground_layers.duplicate()
	editor.undo()
	var heights_same := map.heights == heights_before
	editor.history.begin_ground_stroke(map)
	editor._prepare_auto()
	for iz in map.side():
		for ix in map.side():
			editor._auto_vertex(ix, iz, 1.0)
	editor.history.end_ground_stroke(map)
	var same: bool = map.ground_layers == layers and map.ground_weights == threaded_words and map.grass_density == threaded_grass
	check(defaults and clean and dirty and fresh and loaded and same and heights_same,
		"ME-42: de fábrica %s; guardado limpio %s, cambiar deja sin guardar %s; otro mapa trae las de fábrica %s; cargado con 4 reglas, irregular, camino, pasto y textura perdida vacía %s; hilos = de a un vértice %s; deshacer no toca alturas %s" % [
			defaults, clean, dirty, fresh, loaded, same, heights_same])
	editor.queue_free()
	await tree.physics_frame


## JUG-160 (C-7, D357): línea de visión desde un punto.
func _check_viewshed() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(128, TEST_ID)
	var map := editor.map
	# Loma de 4 m entre x = −24 y −20 (mundo).
	for iz in map.side():
		for ix in map.side():
			var x := ix * MapData.CELL_M - map.half_size()
			map.set_height(ix, iz, 4.0 if x >= -24.0 and x <= -20.0 else 0.0)
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor.place_object(Vector3(0, 0, 10), "concrete_wall")
	editor.place_object(Vector3(0, 0, -10), "low_wall")
	editor.select_tool(MapEditor.Tool.VIEWSHED)
	var shed := editor.viewshed
	shed.range_m = 60.0
	editor.place_viewshed(Vector3.ZERO)
	for i in 4:
		await tree.physics_frame
	var S := MapViewshed.SEEN
	var H := MapViewshed.HIDDEN
	var wall_ok := shed.state_at(Vector3(0, 0, 14)) == H and shed.state_at(Vector3(0, 0, 5)) == S and shed.state_at(Vector3(20, 0, 0)) == S
	var standing_low := shed.state_at(Vector3(0, 0, -14)) == S
	var ridge := shed.state_at(Vector3(-30, 0, 0)) == H and shed.state_at(Vector3(-10, 0, 0)) == S
	var step_ok := is_equal_approx(shed.step, 1.0) and shed.cells_per_side == 121 and shed.state_at(Vector3(0, 0, 61)) == MapViewshed.OUTSIDE
	var fraction := shed.visible_fraction()
	var counts := shed.seen_count > 0 and shed.hidden_count > 0 and fraction > 0.5 and fraction < 1.0
	# Acostado detrás del muro bajo: tapado.
	shed.target_stance = Posture.Stance.PRONE
	editor.compute_viewshed()
	var prone_low := shed.state_at(Vector3(0, 0, -14)) == H
	shed.target_stance = Posture.Stance.STANDING
	# Ojos 15 m más arriba (16,6 m): la línea a la cabeza pasa a 4,7 m sobre la loma de 4 m (con 10 m pasaría a 3,7 m: tapada).
	shed.extra_height = 15.0
	shed.set_observer(shed.observer)
	editor.compute_viewshed()
	var tower := shed.state_at(Vector3(-30, 0, 0)) == S
	shed.extra_height = 0.0
	shed.set_observer(shed.observer)
	editor.compute_viewshed()
	# Una pared nueva al costado: se recalcula sola (un paso de historial).
	var side_before := shed.state_at(Vector3(24, 0, 0))
	editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
	var new_wall := editor.place_object(Vector3(12, 0, 0), "concrete_wall")
	new_wall.yaw_degrees = 90.0
	editor._refresh_object(new_wall)
	editor.history.changed.emit()
	for i in 4:
		await tree.physics_frame
	var recomputed := side_before == S and shed.state_at(Vector3(24, 0, 0)) == H
	# Alcance grande: paso más largo.
	shed.range_m = 400.0
	editor.compute_viewshed()
	var wide := is_equal_approx(shed.step, 4.0) and shed.cells_per_side == 201
	editor.select_tool(MapEditor.Tool.VIEWSHED)
	await tree.process_frame
	var hud_ok: bool = editor.hud.page == "analysis" and editor.hud._viewshed_info.is_visible_in_tree() \
		and editor.hud._viewshed_info.text.begins_with("Ve el")
	editor.clear_viewshed()
	var cleared := not shed.is_active() and shed.cells_per_side == 0
	check(wall_ok and standing_low and ridge and step_ok and counts and prone_low and tower and recomputed and wide and hud_ok and cleared,
		"ME-43: pared tapa atrás y no adelante ni costado %s; muro bajo: parado visto %s, acostado tapado %s; loma tapa %s, con 15 m más ve %s; paso 1 m, 121 casillas %s; visto %d %% %s; pared nueva recalcula %s; 400 m → paso 4 %s; HUD %s; quitar %s" % [
			wall_ok, standing_low, prone_low, ridge, tower, step_ok, roundi(fraction * 100.0), counts, recomputed, wide, hud_ok, cleared])
	editor.queue_free()
	await tree.physics_frame


## JUG-161 (C-8, D358): sellos de relieve.
func _check_stamps() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(128, TEST_ID)
	var map := editor.map
	var crate := editor.place_object(Vector3(2, 0, 0), "crate")
	var crate_y_before := (editor._objects_root.get_node(NodePath(crate.object_id)) as Node3D).global_position.y
	editor.select_tool(MapEditor.Tool.STAMP)
	editor.place_yaw = 0.0
	# Loma 20 × 20, 3 m.
	editor.stamp_shape = TerrainStamp.Shape.HILL
	editor.stamp_size = Vector2(20, 20)
	editor.stamp_height = 3.0
	var steps := editor.history.done_count()
	editor.place_stamp(Vector3.ZERO)
	var h := func(x: float, z: float) -> float: return map.height_at(Vector3(x, 0, z))
	var label := str(editor.history.entries()[editor.history.done_count() - 1]["text"])
	var hill_heights := [h.call(0, 0), h.call(3, 0), h.call(6, 0), h.call(9, 0)]
	var hill: bool = is_equal_approx(h.call(0, 0), 3.0) and is_zero_approx(h.call(10.5, 0)) and h.call(3, 0) > h.call(6, 0) \
		and h.call(6, 0) > h.call(9, 0) and h.call(9, 0) > 0.0 and is_equal_approx(h.call(0, 5), h.call(5, 0)) \
		and editor.history.done_count() == steps + 1 and label == "Sello: loma"
	await tree.process_frame
	var crate_y_after := (editor._objects_root.get_node(NodePath(crate.object_id)) as Node3D).global_position.y
	var follows := crate_y_after > crate_y_before + 2.0
	# Otra loma igual encima: se suman.
	editor.place_stamp(Vector3.ZERO)
	var adds: bool = is_equal_approx(h.call(0, 0), 6.0)
	editor.undo()
	editor.undo()
	var undone: bool = is_zero_approx(h.call(0, 0)) and is_zero_approx(h.call(3, 0))
	# Hondonada de 2 m.
	editor.stamp_shape = TerrainStamp.Shape.HOLLOW
	editor.stamp_height = 2.0
	editor.place_stamp(Vector3(30, 0, 30))
	var hollow: bool = is_equal_approx(h.call(30, 30), -2.0) and is_zero_approx(h.call(41, 30))
	# Meseta de 30 m, 4 m de alto, 40 % de talud: plana hasta r = 9 m.
	editor.stamp_shape = TerrainStamp.Shape.PLATEAU
	editor.stamp_size = Vector2(30, 30)
	editor.stamp_height = 4.0
	editor.stamp_soft = 0.4
	editor.place_stamp(Vector3(-30, 0, -30))
	var plateau: bool = is_equal_approx(h.call(-30, -30), 4.0) and is_equal_approx(h.call(-22, -30), 4.0) \
		and h.call(-18, -30) < 4.0 and h.call(-18, -30) > 0.0 and is_zero_approx(h.call(-14, -30))
	# Terraplén 6 × 40 girado 90° (lo largo va en x), 2 m.
	editor.stamp_shape = TerrainStamp.Shape.EMBANKMENT
	editor.stamp_size = Vector2(6, 40)
	editor.stamp_height = 2.0
	editor.stamp_soft = 0.5
	editor.place_yaw = 90.0
	editor.place_stamp(Vector3(0, 0, 40))
	var bank: bool = is_equal_approx(h.call(0, 40), 2.0) and is_equal_approx(h.call(8, 40), 2.0) and is_zero_approx(h.call(0, 44)) \
		and is_zero_approx(h.call(22, 40)) and h.call(0, 41.5) < 2.0
	editor.place_yaw = 0.0
	# Capa de terreno bloqueada: nada.
	var terrain_layer := editor.layer_for_tool(MapEditor.Tool.STAMP)
	editor.set_layer_locked(terrain_layer, true)
	var count := editor.history.done_count()
	editor.stamp_shape = TerrainStamp.Shape.HILL
	editor.stamp_size = Vector2(10, 10)
	editor.stamp_height = 3.0
	var locked: bool = editor.place_stamp(Vector3(-40, 0, 30)).size == Vector2i.ZERO and editor.history.done_count() == count \
		and is_zero_approx(h.call(-40, 30))
	editor.set_layer_locked(terrain_layer, false)
	# Rejilla de 4 m: el centro se ajusta.
	editor.set_snap(true, 4.0)
	editor.place_stamp(Vector3(-41.2, 0, 30.9))
	var snapped: bool = is_equal_approx(h.call(-40, 32), 3.0)
	editor.set_snap(false)
	await tree.process_frame
	var hud_ok: bool = editor.hud.page == "terrain" and editor.hud._stamp_shape.is_visible_in_tree()
	editor.hud._stamp_shape.select(TerrainStamp.Shape.DITCH)
	editor.hud._stamp_shape.item_selected.emit(TerrainStamp.Shape.DITCH)
	hud_ok = hud_ok and editor.stamp_shape == TerrainStamp.Shape.DITCH and editor.hud._stamp_height_label.text == "Profundidad"
	check(hill and follows and adds and undone and hollow and plateau and bank and locked and snapped and hud_ok,
		"ME-44: loma %s («%s», centro %.2f, a 3/6/9 m %.2f/%.2f/%.2f); caja sube %s (%.2f → %.2f); se suman %s; deshacer %s; hondonada %s; meseta plana %s; terraplén girado %s; bloqueada %s; rejilla %s; HUD %s" % [
			hill, label, hill_heights[0], hill_heights[1], hill_heights[2], hill_heights[3], follows, crate_y_before, crate_y_after, adds, undone,
			hollow, plateau, bank, locked, snapped, hud_ok])
	editor.queue_free()
	await tree.physics_frame



## JUG-162 (D359): elegir caminos y nodos, panel de terraplén y borrador.
func _check_road_select() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(96, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_elevation = 2.0
	for p: Vector3 in [Vector3(-30, 0, 0), Vector3(-10, 0, 0), Vector3(10, 0, 0), Vector3(30, 0, 0)]:
		editor.add_road_point(p)
	var road := editor.finish_road()
	editor.choose_road("")
	# «Seleccionar»: clic (sin arrastrar) sobre el camino.
	editor.select_tool(MapEditor.Tool.SELECT)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(300, 300)
	editor._select_press(Vector3(5, 0, 1), press)
	editor._end_box(Vector2(301, 300))
	var picked: bool = editor.tool == MapEditor.Tool.ROAD_LINE and editor.chosen_road_id == road.road_id and editor.chosen_road_point == -1
	# Nodo elegido y su altura desde el panel.
	editor.choose_road_point(road.road_id, 1)
	await tree.process_frame
	var hud_ok: bool = editor._road_elevation_slider.is_visible_in_tree() and editor._road_slope_slider.is_visible_in_tree() \
		and editor._road_berm_slider.is_visible_in_tree() and absf(editor._road_elevation_slider.value - 2.0) < 0.001 \
		and editor._road_node_label.text.begins_with("Nodo 2 de 4")
	editor._road_elevation_slider.value = 4.0
	editor._flush_earth()
	var node_set: bool = absf(road.elevation_at(1) - 4.0) < 0.001 and absf(road.elevation_at(2) - 2.0) < 0.001 \
		and map.height_at(Vector3(-10, 0, 0)) > 3.5
	# Supr quita el nodo elegido.
	var steps := editor.history.done_count()
	var key := InputEventKey.new()
	key.keycode = KEY_DELETE
	key.pressed = true
	editor._unhandled_input(key)
	var removed: bool = road.points.size() == 3 and road.elevations.size() == 3 and editor.history.done_count() == steps + 1 \
		and editor.chosen_road_point == -1 and absf(map.height_at(Vector3(-10, 0, 0)) - 2.0) < 0.1
	editor.undo()
	var back: bool = road.points.size() == 4 and absf(road.elevation_at(1) - 4.0) < 0.001
	# Borrador sobre el nodo de la punta este: el camino se acorta y el terreno de ahí vuelve.
	editor.select_tool(MapEditor.Tool.ERASE_ITEMS)
	editor.radius = 3.0
	var before_far := map.height_at(Vector3(28, 0, 0))
	editor.begin_paint(Vector3(30, 0, 0))
	editor.paint(Vector3(30, 0, 0), 0.1)
	editor.end_paint()
	var erased: bool = road.points.size() == 3 and absf(map.height_at(Vector3(28, 0, 0))) < 0.001 and before_far > 1.9
	editor.undo()
	road = map.find_road(road.road_id)
	var unerased: bool = road != null and road.points.size() == 4 and absf(map.height_at(Vector3(28, 0, 0)) - before_far) < 0.001
	editor.queue_free()
	await tree.physics_frame
	check(picked and hud_ok and node_set and removed and back and erased and unerased,
		"ME-45: caminos: clic con «Seleccionar» elige el camino %s; panel de terraplén %s; altura del nodo %s; Supr quita el nodo %s (deshecho %s); borrador sobre el terraplén %s (deshecho %s)" % [
			picked, hud_ok, node_set, removed, back, erased, unerased])



## JUG-163 (D360): casilla «Puente» y aviso al pegar.
func _check_bridge_panel() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(96, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_elevation = 2.0
	for p: Vector3 in [Vector3(-30, 0, 0), Vector3(0, 0, 0), Vector3(30, 0, 0)]:
		editor.add_road_point(p)
	var road := editor.finish_road()
	editor.choose_road_point(road.road_id, 1)
	await tree.process_frame
	var shown: bool = editor._road_bridge_check != null and editor._road_bridge_check.is_visible_in_tree() and not editor._road_bridge_check.button_pressed
	var steps := editor.history.done_count()
	editor._road_bridge_check.button_pressed = true
	await tree.physics_frame
	await tree.physics_frame
	var set_span: bool = road.bridges == PackedByteArray([0, 1]) and editor.history.done_count() == steps + 1 and editor._road_bridge_check.button_pressed
	editor.undo()
	var undone: bool = road.bridges == PackedByteArray([0, 0])
	# Copiar la capa de los caminos y pegarla: cae sobre el mismo terraplén.
	editor.choose_road("")
	editor.copy_layer(map.layer_of_road(road))
	editor.paste_layer()
	var warned: bool = editor._status != null and editor._status.text.contains("caen sobre el terraplén")
	editor.queue_free()
	await tree.physics_frame
	check(shown and set_span and undone and warned,
		"ME-46: puente desde el panel: casilla visible %s; marca el tramo del nodo en un paso %s; deshacer %s; aviso al pegar sobre otra obra %s" % [
			shown, set_span, undone, warned])



## JUG-164 (C-9, D361) y JUG-165 (D362): parcela.
func _check_plot() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(160, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.PLOT)
	editor.place_yaw = 0.0
	var before := map.objects.size()
	var layers_before: Array[String] = map.ground_layers.duplicate()
	var steps := editor.history.done_count()
	var placed := editor.place_plot(Vector3(0, 0, 0))
	var counts := {}
	for item in placed:
		counts[item.definition_id] = int(counts.get(item.definition_id, 0)) + 1
	# 24 × 42 m: frente 8 − 1 tramos, fondo 8, costados 14 + 14 = 43 tramos; 2 hojas; casa; 4 anexos; frutales.
	var pieces: bool = int(counts.get("fence_boards", 0)) == 43 and int(counts.get("gate_leaf_boards", 0)) == 2 \
		and int(counts.get(MapObjectCatalog.HOUSE_ID, 0)) == 1 and int(counts.get("summer_kitchen", 0)) == 1 \
		and int(counts.get("shed", 0)) == 1 and int(counts.get("cellar", 0)) == 1 and int(counts.get("well", 0)) == 1 \
		and int(counts.get("tree", 0)) >= 2
	var one_step: bool = editor.history.done_count() == steps + 1 and str(editor.history.entries()[steps]["text"]) == "Parcela"
	var house: MapData.MapObject = null
	for item in placed:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			house = item
	var half := MapObjectBuilder.footprint_half(house) if house != null else Vector2.ZERO
	# Fachada (−z) a 6 m de la valla del frente (z = −21), del lado izquierdo (el portón a la derecha).
	var facing: bool = house != null and is_zero_approx(house.yaw_degrees) and absf(house.z - half.y - (-21.0 + 6.0)) < 0.01 and house.x < 0.0
	# Hueco del portón en x = 7,5: ningún tramo ahí; las hojas en las bisagras (6 y 9), giradas hacia adentro.
	var gap := true
	var leaves := 0
	for item in placed:
		if item.definition_id == "fence_boards" and Vector2(item.x, item.z).distance_to(Vector2(7.5, -21.0)) < 1.0:
			gap = false
		if item.definition_id == "gate_leaf_boards" and absf(item.z + 21.0) < 0.01:
			var open := float(item.params.get("open", 0.0))
			if (absf(item.x - 6.0) < 0.01 and is_zero_approx(item.yaw_degrees) and is_equal_approx(open, -90.0)) \
					or (absf(item.x - 9.0) < 0.01 and is_equal_approx(item.yaw_degrees, 180.0) and is_equal_approx(open, 90.0)):
				leaves += 1
	# Casa y anexos sin pisarse y adentro de la valla.
	var boxes: Array[Rect2] = []
	for item in placed:
		if not (item.definition_id in [MapObjectCatalog.HOUSE_ID, "cellar", "well", "summer_kitchen", "shed"]):
			continue
		var h := MapObjectBuilder.footprint_half(item)
		boxes.append(Rect2(Vector2(item.x, item.z) - h, h * 2.0))
	var apart := boxes.size() == 5
	for a in boxes.size():
		if not Rect2(-12, -21, 24, 42).encloses(boxes[a]):
			apart = false
		for b in range(a + 1, boxes.size()):
			if boxes[a].intersects(boxes[b]):
				apart = false
	# Patio de tierra en la entrada (7,5; −18) y huerta arada al fondo (0; 18), pintados a mano.
	var dirt := map.ground_layers.find(MapEditor.PLOT_YARD_TEXTURE)
	var ploughed := map.ground_layers.find(MapEditor.PLOT_GARDEN_TEXTURE)
	var drive := _vertex_index(map, Vector3(7.5, 0, -18))
	var bed := _vertex_index(map, Vector3(0, 0, 18))
	var painted: bool = dirt >= 0 and ploughed >= 0 and map.ground_weight(drive, dirt) == MapData.FULL_WEIGHT \
		and map.ground_weight(bed, ploughed) == MapData.FULL_WEIGHT and map.is_ground_manual(drive) and map.is_ground_manual(bed)
	editor.undo()
	var undone: bool = map.objects.size() == before and map.ground_layers == layers_before and not map.is_ground_manual(drive)
	editor.redo()
	var redone: bool = map.objects.size() == before + placed.size() and map.ground_layers.find(MapEditor.PLOT_YARD_TEXTURE) == dirt \
		and dirt >= 0 and map.ground_weight(drive, dirt) == MapData.FULL_WEIGHT
	# Girada 90° y espejada.
	editor.place_yaw = 90.0
	editor.plot_mirror = true
	var turned := editor.place_plot(Vector3(0, 0, 50))
	var turned_house: MapData.MapObject = null
	for item in turned:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			turned_house = item
	# Con giro 90°, la derecha de la parcela es −z del mundo: espejada, la casa queda a la derecha (z < 50).
	var rotated: bool = turned_house != null and absf(turned_house.yaw_degrees - 90.0) < 0.01 and turned_house.z < 50.0
	# Parcela chica: no entra todo y avisa.
	editor.place_yaw = 0.0
	editor.plot_mirror = false
	editor.plot_width = 12.0
	editor.plot_depth = 18.0
	var small := editor.place_plot(Vector3(-50, 0, -50))
	var warned: bool = not small.is_empty() and editor._status != null and editor._status.text.contains("no entraron")
	await tree.process_frame
	var hud_ok: bool = editor.hud != null and editor.hud.page_for_tool(MapEditor.Tool.PLOT) == "buildings"
	editor.queue_free()
	await tree.physics_frame
	check(pieces and one_step and facing and gap and leaves == 2 and apart and painted and undone and redone and rotated and warned and hud_ok,
		"ME-47: parcela: piezas %s %s; un paso «Parcela» %s; casa con la fachada a 6 m de la calle, lado contrario al portón %s; hueco del portón %s, hojas en sus bisagras abiertas hacia adentro %d; casa y anexos sin pisarse y adentro %s; patio y huerta pintados %s; deshacer %s, rehacer %s; girada y espejada %s; parcela chica avisa %s; HUD %s" % [
			pieces, counts, one_step, facing, gap, leaves, apart, painted, undone, redone, rotated, warned, hud_ok])


static func _vertex_index(map: MapData, point: Vector3) -> int:
	var grid := map.grid_of(point)
	return map.index_of(roundi(grid.x), roundi(grid.y))


## JUG-165 (D362): aplanado, lo que ya había, calle con casas y portón en la partida.
func _check_plot_more() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(200, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.PLOT)
	editor.place_yaw = 0.0
	# Aplanado: ladera de 10 % hacia +x.
	for index in map.heights.size():
		map.heights[index] = map.vertex_position(index % map.side(), index / map.side()).x * 0.1
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	var original := map.heights.duplicate()
	editor.place_plot(Vector3(40, 0, 40))
	var yard_a := map.height_at(Vector3(33, 0, 25))
	var yard_b := map.height_at(Vector3(47, 0, 30))
	var outside_a := map.height_at(Vector3(26, 0, 30))
	var flat: bool = absf(yard_a - yard_b) < 0.02 and absf(yard_a - 4.0) < 0.3 and absf(outside_a - 2.6) < 0.01
	var house_ok := false
	for item in map.objects:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			var ground := MapObjectBuilder.ground_range(map, item)
			house_ok = ground.y - ground.x < 0.05
	editor.undo()
	var heights_back: bool = map.heights == original
	for index in map.heights.size():
		map.heights[index] = 0.0
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor.history.clear()
	# Lo que ya había: un árbol donde va la casa (parcela en 0,0: casa a la izquierda), un muro sobre la
	# valla del costado izquierdo y un camino que cruza el fondo.
	map.objects.clear()
	var tree_item := map.add_object("tree", Vector3(-4, 0, -10), 0.0)
	map.add_object("concrete_wall", Vector3(-12, 0, 0), 90.0)
	var road := map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(0, 10), Vector2(0, 40)]))
	editor.roads.rebuild(road.road_id)
	var placed := editor.place_plot(Vector3(0, 0, 0))
	var tree_gone: bool = map.find_object(tree_item.object_id) == null
	var house_there := false
	var side_gap := true
	var back_gap := true
	for item in placed:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			house_there = true
		if item.definition_id == "fence_boards" and absf(item.x + 12.0) < 0.1 and absf(item.z) < 2.0:
			side_gap = false
		if item.definition_id == "fence_boards" and absf(item.z - 21.0) < 0.1 and absf(item.x) < 3.0:
			back_gap = false
	var status := editor._status.text
	var respected: bool = tree_gone and house_there and side_gap and back_gap and status.contains("salteados") and status.contains("quitados")
	editor.undo()
	var tree_back: bool = map.find_object(tree_item.object_id) != null
	editor.plot_clear = false
	var kept := editor.place_plot(Vector3(0, 0, 0))
	var house_blocked := true
	for item in kept:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			house_blocked = false
	house_blocked = house_blocked and editor._status.text.contains("ya estaba: casa")
	editor.undo()
	editor.plot_clear = true
	map.roads.clear()
	editor.roads.rebuild_all()
	map.objects.clear()
	editor.history.clear()
	# Calle arrastrada: 120 m, parcelas de 24 m a los dos lados, camino de tierra.
	var before_roads := map.roads.size()
	var steps := editor.history.done_count()
	var street := editor.place_street(PackedVector2Array([Vector2(-60, -40), Vector2(60, -40)]), true)
	var houses := 0
	var facing := true
	for item in street:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			houses += 1
			var to_street := -1.0 if item.z > -40.0 else 1.0
			var facade := Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(item.yaw_degrees))
			facing = facing and facade.z * to_street > 0.9
	var seen := {}
	var repeated := 0
	for item in street:
		if item.definition_id.begins_with("fence"):
			var key := Vector2i(roundi(item.x * 2.0), roundi(item.z * 2.0))
			if seen.has(key):
				repeated += 1
			seen[key] = true
	var street_ok: bool = map.roads.size() == before_roads + 1 and houses == 10 and facing and repeated == 0 \
		and editor.history.done_count() == steps + 1
	editor.undo()
	var street_undone: bool = map.roads.size() == before_roads and map.objects.is_empty()
	# A lo largo de un camino curvo.
	var curve := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-80, 30), Vector2(0, 60), Vector2(80, 30)]))
	editor.roads.rebuild(curve.road_id)
	var along := editor.place_street_along_road(curve.road_id)
	var buildings: Array[PackedVector2Array] = []
	for item in along:
		if MapObjectBuilder.is_building(item):
			buildings.append(MapEditor._oriented_rect(Vector2(item.x, item.z), MapObjectBuilder.footprint_half(item) - Vector2(0.05, 0.05), deg_to_rad(item.yaw_degrees)))
	var overlaps := 0
	for a in buildings.size():
		for b in range(a + 1, buildings.size()):
			if not Geometry2D.intersect_polygons(buildings[a], buildings[b]).is_empty():
				overlaps += 1
	var along_ok: bool = buildings.size() >= 4 and overlaps == 0
	editor.queue_free()
	await tree.physics_frame
	# Portón cerrado en la partida.
	var world := Node3D.new()
	world.name = "GateWorld"
	tree.root.add_child(world)
	var region := Node3D.new()
	region.name = "Region"
	world.add_child(region)
	var gate_map := MapData.new()
	gate_map.size_m = 64
	gate_map.heights = PackedFloat32Array()
	gate_map.heights.resize(gate_map.side() * gate_map.side())
	var gate_item := gate_map.add_object("gate_leaf_boards", Vector3(0, 0, 0), 0.0, {"open": 0.0})
	var root := MapObjectBuilder.add(region, gate_map, gate_item, true, world)
	var leaf := MapObjectBuilder.gate_of(root)
	var outside_region: bool = leaf != null and leaf.get_parent() == world and not region.is_ancestor_of(leaf)
	var ground_body := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(20, 0.2, 20)
	ground_shape.shape = ground_box
	ground_shape.position.y = -0.1
	ground_body.add_child(ground_shape)
	world.add_child(ground_body)
	var walker := CharacterBody3D.new()
	var capsule := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.3
	capsule_shape.height = 1.8
	capsule.shape = capsule_shape
	capsule.position.y = 0.9
	walker.add_child(capsule)
	world.add_child(walker)
	walker.global_position = Vector3(0.75, 0.05, -3.0)
	var closed_before: bool = leaf != null and is_zero_approx(leaf.angle())
	# Una hoja cerrada sin quien la abra (como en el creador) frena: la colisión es real.
	var still_item := gate_map.add_object("gate_leaf_boards", Vector3(5, 0, 0), 0.0, {"open": 0.0})
	MapObjectBuilder.add(world, gate_map, still_item, false)
	var blocked_walker := walker.duplicate() as CharacterBody3D
	world.add_child(blocked_walker)
	blocked_walker.global_position = Vector3(5.75, 0.05, -3.0)
	for frame in 180:
		walker.velocity = Vector3(0, -1, 2.0)
		walker.move_and_slide()
		blocked_walker.velocity = Vector3(0, -1, 2.0)
		blocked_walker.move_and_slide()
		await tree.physics_frame
	var blocks: bool = blocked_walker.global_position.z < -0.2
	var swung: bool = leaf != null and leaf.is_open and absf(leaf.angle() + 90.0) < 1.0
	var walker_z := walker.global_position.z
	var passed: bool = walker_z > 1.5
	var angle := leaf.angle() if leaf != null else NAN
	world.queue_free()
	await tree.physics_frame
	check(flat and house_ok and heights_back and respected and tree_back and house_blocked and street_ok and street_undone and along_ok \
			and outside_region and closed_before and swung and passed and blocks,
		"ME-48: aplanado: patio parejo %s (%.2f / %.2f, afuera %.2f), casa asentada pareja %s, deshacer exacto %s; lo que ya había: árbol quitado, hueco por el muro y por el camino %s («%s»), deshacer devuelve el árbol %s, sin quitar no hay casa %s; calle: %d casas mirando a la calle %s, vallas repetidas %d, camino y un paso %s, deshacer %s; a lo largo del camino curvo %d edificios, encimados %d; portón: fuera de la región %s, cerrado %s, abierto hacia adentro %s (%.1f°), pasó %s (z %.2f); sin abrirse frena %s" % [
			flat, yard_a, yard_b, outside_a, house_ok, heights_back, respected, status, tree_back, house_blocked, houses, facing, repeated, street_ok,
			street_undone, buildings.size(), overlaps, outside_region, closed_before, swung, angle, passed, walker_z, blocks])


## JUG-166 (C-10, D363): mapa de cobertura.
func _check_cover_map() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(160, TEST_ID)
	var map := editor.map
	map.add_object("concrete_wall", Vector3(0, 0, 0), 0.0)
	map.add_object("fence_boards", Vector3(12, 0, 0), 0.0)
	map.add_object("sandbags", Vector3(-12, 0, 0), 0.0)
	# Un pozo redondo de 1,5 m de hondo y 3 m de radio en (20, 20), como un cráter.
	for iz in range(map.side()):
		for ix in range(map.side()):
			var p := map.vertex_position(ix, iz)
			if Vector2(p.x - 20.0, p.z - 20.0).length() <= 3.0:
				map.heights[map.index_of(ix, iz)] = -1.5
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor._refresh_objects()
	editor.select_tool(MapEditor.Tool.COVER)
	editor.cover_map.stance = Posture.Stance.CROUCHED
	editor.cover_map.range_m = 40.0
	editor.place_cover(Vector3(0, 0, 0))
	for frame in 4:
		await tree.physics_frame
	var cover := editor.cover_map
	var behind_wall := cover.class_at(Vector3(0, 0, 1))
	var in_wall := cover.class_at(Vector3(0, 0, 0))
	var behind_fence := cover.class_at(Vector3(12, 0, 1))
	var open_field := cover.class_at(Vector3(0, 0, 25))
	var pit := cover.class_at(Vector3(20, 0, 20))
	var bags_crouched := cover.class_at(Vector3(-12, 0, 1))
	var hover := cover.describe_at(Vector3(0, 0, 1))
	var classes_ok: bool = behind_wall == MapCoverMap.SIDE and in_wall == MapCoverMap.OUTSIDE and behind_fence == MapCoverMap.CONCEALED \
		and open_field == MapCoverMap.OPEN and pit == MapCoverMap.COVERED and bags_crouched == MapCoverMap.SIDE and hover.contains("Protegido")
	var summary_ok: bool = cover.total_cells() > 4000 and cover.fraction(MapCoverMap.OPEN) > 0.9 and editor._status.text.begins_with("Cobertura")
	# Parado, los sacos (1 m) ya no lo cubren.
	editor.cover_map.stance = Posture.Stance.STANDING
	editor.compute_cover()
	var bags_standing := cover.class_at(Vector3(-12, 0, 1))
	# Una ladera pareja del 12 % no protege (el fuego de arriba la ve).
	for iz in range(map.side()):
		for ix in range(map.side()):
			var q := map.vertex_position(ix, iz)
			if q.x >= 40.0:
				map.heights[map.index_of(ix, iz)] = (q.x - 40.0) * 0.12
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor.cover_map.stance = Posture.Stance.CROUCHED
	editor.place_cover(Vector3(62, 0, -40))
	for frame in 4:
		await tree.physics_frame
	var slope := cover.class_at(Vector3(62, 0, -40))
	classes_ok = classes_ok and slope == MapCoverMap.OPEN
	# Un cambio del mapa pide recalcular.
	editor.place_object(Vector3(30, 0, -30), "crate")
	var requested: bool = editor._cover_wait > 0
	await tree.process_frame
	var hud_ok: bool = editor.hud != null and editor.hud.page_for_tool(MapEditor.Tool.COVER) == "analysis" and not editor.hud._cover_legend.is_empty()
	var cells := cover.total_cells()
	var open_share := roundi(cover.fraction(MapCoverMap.OPEN) * 100.0)
	editor.clear_cover()
	var cleared: bool = not cover.is_active() and cover.class_at(Vector3(0, 0, 1)) == MapCoverMap.OUTSIDE
	editor.queue_free()
	await tree.physics_frame
	check(classes_ok and summary_ok and bags_standing == MapCoverMap.OPEN and requested and hud_ok and cleared,
		"ME-49: cobertura (agachado): ladera pareja %d, detrás del muro %d, dentro del muro %d, detrás de la valla %d, campo abierto %d, pozo %d, detrás de los sacos %d (parado %d), puntero «%s»; %d casillas, abierto %d %%, barra %s; recalcula al cambiar %s; HUD %s; quitar %s" % [
			slope, behind_wall, in_wall, behind_fence, open_field, pit, bags_crouched, bags_standing, hover, cells,
			open_share, summary_ok, requested, hud_ok, cleared])


## JUG-173 (D372, D373): cambiar el tipo de la casa de una parcela la reacomoda (un deshacer); variante de
## los objetos con modelo en el creador.
func _check_plot_refit() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(160, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.PLOT)
	editor.place_yaw = 0.0
	editor.house_type = "khata"
	var placed := editor.place_plot(Vector3(0, 0, 0))
	var house: MapData.MapObject = null
	for item in placed:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			house = item
	var tagged := house != null and house.params.has("plot_spec") and placed.all(func(item: MapData.MapObject) -> bool:
		return str(item.params.get("plot", "")) == str(house.params["plot"]))
	var count_before := map.objects.size()
	var half_before := MapObjectBuilder.footprint_half(house) if house != null else Vector2.ZERO
	var x_before := house.x if house != null else 0.0
	editor.select_tool(MapEditor.Tool.SELECT)
	editor.select_ids([house.object_id])
	var steps := editor.history.done_count()
	editor.set_house_type("square")
	var half_after := MapObjectBuilder.footprint_half(house) if house != null else Vector2.ZERO
	var same_house := house != null and map.objects.has(house) and str(house.params.get("type", "")) == "square"
	var one_step := editor.history.done_count() == steps + 1
	# La fachada sigue a 6 m de la calle y ninguna pieza de la parcela pisa la casa nueva.
	var front_ok := house != null and absf(house.z - half_after.y - (-21.0 + 6.0)) < 0.01
	var house_rect := Rect2(Vector2(house.x, house.z) - half_after, half_after * 2.0) if house != null else Rect2()
	var overlaps := 0
	var pieces := 0
	for item in map.objects:
		if item == house or str(item.params.get("plot", "")) != str(house.params.get("plot", "?")):
			continue
		pieces += 1
		var h := MapObjectBuilder.footprint_half(item)
		var r := Rect2(Vector2(item.x, item.z) - h, h * 2.0).grow(-0.05)
		overlaps += 1 if r.intersects(house_rect) and item.definition_id != "tree" else 0
	var changed := not half_after.is_equal_approx(half_before)
	editor.undo()
	await tree.physics_frame
	var restored: MapData.MapObject = null
	for item in map.objects:
		if item.definition_id == MapObjectCatalog.HOUSE_ID:
			restored = item
	var undone := map.objects.size() == count_before and restored != null and str(restored.params.get("type", "")) == "khata" \
		and is_equal_approx(restored.x, x_before)
	# Variante: el desplegable aparece al poner un muro bajo; la variante elegida va en el objeto nuevo y se
	# cambia en el elegido (con deshacer).
	editor.select_ids([])
	editor.select_object_definition("low_wall")
	editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
	await tree.process_frame
	var target_ok := editor.variant_target() == "low_wall"
	editor.set_object_variant(2)
	var wall := editor.map.add_object("low_wall", Vector3(30, 0, 30), 0.0, editor._params_for("low_wall"))
	var new_ok := int(wall.params.get("variant", -1)) == 2
	editor.select_tool(MapEditor.Tool.SELECT)
	editor.select_ids([wall.object_id])
	editor.set_object_variant(0)
	var set_ok := int(wall.params.get("variant", -1)) == 0 and editor.current_variant() == 0
	var wall_id := wall.object_id
	editor.undo()
	var wall_back := editor.map.find_object(wall_id)
	var variant_undo := wall_back != null and int(wall_back.params.get("variant", -1)) == 2
	var list := editor.find_child("VariantList", true, false) as OptionButton
	var list_ok := list != null and list.item_count == 1 + PropStructures.VARIANTS["low_wall"]
	editor.queue_free()
	await tree.physics_frame
	check(tagged and same_house and one_step and front_ok and overlaps == 0 and pieces > 40 and changed and undone
		and target_ok and new_ok and set_ok and variant_undo and list_ok,
		"ME-50: piezas de la parcela marcadas %s; cambiar la jata por casa cuadrada reacomoda (misma casa %s, un paso %s, huella cambia %s, fachada a 6 m %s, %d piezas, %d pisan la casa); deshacer vuelve %s; variante: desplegable %s (%s), objeto nuevo %s, cambio %s, deshacer %s" % [
			tagged, same_house, one_step, changed, front_ok, pieces, overlaps, undone, target_ok, list_ok, new_ok, set_ok, variant_undo])


## JUG-186 (rendimiento del creador): con 200 objetos (20 casas, un campo minado, un pozo, árboles y muros) y un
## camino, cada edición construye solo los nodos que cambiaron (antes se rehacían todos en cada clic):
## colocar un árbol o una casa = 1, una valla de N tramos = N, mover / girar = 1, borrar = 0, deshacer el
## borrado = 1, rehacerlo = 0, un trazo de terreno lejos de todo = 0 y uno sobre una casa = solo lo que pisa;
## deshacer un objeto no rehace el camino. Al final, tirar todo y rehacerlo entero da los mismos nodos
## (posición, giro, visibilidad, piezas) y los mismos recortes del terreno.
func _check_incremental_objects() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	var data := MapData.create(256, TEST_ID)
	var rng := RandomNumberGenerator.new()
	rng.seed = 186
	var kinds: Array[String] = ["tree", "concrete_wall", "sandbags", "tree"]
	for k in 200:
		var point := Vector3(rng.randf_range(-110, 110), 0, rng.randf_range(-110, 110))
		if absf(point.x) < 40.0 and absf(point.z) < 40.0:
			point.x += 70.0 * signf(point.x if point.x != 0.0 else 1.0)
		if k % 10 == 0:
			editor.house_seed = k + 1
			var house := data.add_object(MapObjectCatalog.HOUSE_ID, point, rng.randf_range(0, 360), editor.new_house_params())
			house.y = MapObjectBuilder.auto_base_height(data, house)
		else:
			data.add_object(kinds[k % kinds.size()], point, rng.randf_range(0, 360))
	data.add_object("minefield_small", Vector3(-30, 0, 30), 0.0)
	data.add_object("foxhole", Vector3(30, 0, 30), 0.0)
	editor.open_map(data)
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.add_road_point(Vector3(-35, 0, -35))
	editor.add_road_point(Vector3(35, 0, -35))
	var road := editor.finish_road()
	await tree.process_frame
	var road_node_id := editor.roads.road_node(road.road_id).get_instance_id() if road != null else 0
	var builds: Array[String] = []
	# Las lambdas copian las variables locales: el resultado va en un diccionario.
	var flags := {"ok": true}
	# Se cuentan los nodos construidos (contador del editor) y, por separado, los hijos de «Objects» nuevos
	# (otro identificador de instancia): los dos tienen que dar lo esperado.
	var objects_root := editor.get_node("Objects")
	var count := func(label: String, expected: int, action: Callable) -> void:
		var before := editor.object_builds
		var old_ids := {}
		for child in objects_root.get_children():
			old_ids[child.get_instance_id()] = true
		action.call()
		var made := editor.object_builds - before
		var fresh := 0
		for child in objects_root.get_children():
			if not old_ids.has(child.get_instance_id()):
				fresh += 1
		builds.append("%s %d" % [label, made] if fresh == made else "%s %d (nodos nuevos %d)" % [label, made, fresh])
		if made != expected or fresh != expected:
			flags["ok"] = false
	editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
	var got := {}
	count.call("árbol", 1, func() -> void: got["tree"] = editor.place_object(Vector3(5, 0, 5), "tree", 0.0))
	count.call("casa", 1, func() -> void: got["house"] = editor.place_object(Vector3(-15, 0, 12), MapObjectCatalog.HOUSE_ID, 0.0))
	var fence_before := editor.map.objects.size()
	var fence_builds := editor.object_builds
	editor.place_fence_line(Vector3(8, 0, -10), Vector3(20, 0, -10))
	var pieces := editor.map.objects.size() - fence_before
	builds.append("valla %d/%d" % [editor.object_builds - fence_builds, pieces])
	var ok: bool = flags["ok"] and pieces > 1 and editor.object_builds - fence_builds == pieces
	var item: MapData.MapObject = got["tree"]
	editor.select_tool(MapEditor.Tool.SELECT)
	editor.select_ids([item.object_id])
	count.call("mover", 1, func() -> void: editor.move_selected(Vector3(6, 0, 3)))
	count.call("girar", 1, func() -> void: editor.rotate_selected(30.0))
	count.call("borrar", 0, func() -> void: editor.delete_selected())
	count.call("deshacer", 1, func() -> void: editor.undo())
	count.call("rehacer", 0, func() -> void: editor.redo())
	count.call("deshacer otra", 1, func() -> void: editor.undo())
	var house: MapData.MapObject = got["house"]
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.radius = 3.0
	count.call("terreno vacío", 0, func() -> void:
		editor.begin_paint(Vector3(0, 0, -15))
		editor.paint(Vector3(0, 0, -15), 0.2)
		editor.end_paint())
	# Sobre la casa nueva: se rehace ella (cimiento y escalones) y nada lejano.
	var near_before := editor.object_builds
	editor.begin_paint(Vector3(house.x + 6, 0, house.z))
	editor.paint(Vector3(house.x + 6, 0, house.z), 0.2)
	editor.end_paint()
	var near := editor.object_builds - near_before
	builds.append("terreno junto a la casa %d" % near)
	ok = ok and near >= 1 and near <= 4
	count.call("deshacer terreno", near, func() -> void: editor.undo())
	ok = ok and flags["ok"]
	await tree.process_frame
	await tree.process_frame
	var road_kept := road != null and editor.roads.road_node(road.road_id) != null \
		and editor.roads.road_node(road.road_id).get_instance_id() == road_node_id
	# Lo mismo que rehacer todo.
	var incremental := _object_nodes_state(editor)
	var cuts_incremental := editor.terrain.cutouts.size()
	editor._clear_object_nodes()
	editor._refresh_objects()
	editor._apply_terrain_cutouts()
	var whole := _object_nodes_state(editor)
	var same := incremental == whole and incremental.size() == editor.map.objects.size()
	var cuts_same := cuts_incremental == editor.terrain.cutouts.size()
	check(ok and road_kept and same and cuts_same,
		"ME-56 (JUG-186): nodos construidos por edición [%s]; el camino sigue sin rehacerse %s; igual que rehacer todo %s (%d nodos); recortes iguales %s (%d)" % [
			", ".join(builds), road_kept, same, incremental.size(), cuts_same, cuts_incremental])
	editor.queue_free()
	await tree.physics_frame


## Estado de los nodos de objetos para comparar: nombre -> [posición, giro, visible, piezas].
func _object_nodes_state(editor: MapEditor) -> Dictionary:
	var state := {}
	for child in editor.get_node("Objects").get_children():
		var node := child as Node3D
		# JUG-189: sin las partes del sustituto lejano de las casas (se arman unos cuadros después).
		var descendants := 0
		for found in node.find_children("*", "", true, false):
			descendants += 0 if found.get_parent().name == HouseFarProxy.NODE_NAME else 1
		state[String(node.name)] = [node.position.snapped(Vector3.ONE * 0.001), snappedf(node.rotation_degrees.y, 0.001), node.visible,
			descendants]
	return state
