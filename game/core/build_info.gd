class_name BuildInfo
extends RefCounted

## Datos del entorno que exige registrar el plan: motor, renderer, backend físico y hardware.


static func collect() -> Dictionary:
	var version := Engine.get_version_info()
	return {
		"engine": "%d.%d.%d-%s" % [version.major, version.minor, version.patch, version.status],
		"engine_hash": str(version.hash).left(9),
		"renderer_setting": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"physics_3d": str(ProjectSettings.get_setting("physics/3d/physics_engine")),
		"physics_ticks": Engine.physics_ticks_per_second,
		"display_server": DisplayServer.get_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"cpu": OS.get_processor_name(),
		"cpu_threads": OS.get_processor_count(),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
	}


static func describe(info: Dictionary) -> String:
	var lines := PackedStringArray()
	for key: String in info:
		lines.append("%s: %s" % [key, info[key]])
	return "\n".join(lines)
