#include "belt_sim.h"
#include "blast_tools.h"
#include "chunk_raster.h"
#include "debris_sims.h"
#include "leaf_sim.h"
#include "litter_sim.h"
#include "streak_sim.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static void initialize(ModuleInitializationLevel level) {
	if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(StreakSim);
		GDREGISTER_CLASS(ChunkRaster);
		GDREGISTER_CLASS(BlastTools);
		GDREGISTER_CLASS(BeltSim);
		GDREGISTER_CLASS(GroundSampler);
		GDREGISTER_CLASS(LeafSim);
		GDREGISTER_CLASS(LitterSim);
		GDREGISTER_CLASS(ClodSim);
		GDREGISTER_CLASS(ImpactSim);
		GDREGISTER_CLASS(SplinterSim);
	}
}

static void uninitialize(ModuleInitializationLevel level) {}

extern "C" GDExtensionBool GDE_EXPORT juego_native_init(GDExtensionInterfaceGetProcAddress get_proc_address,
		GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
	GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
	init.register_initializer(initialize);
	init.register_terminator(uninitialize);
	init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init.init();
}
