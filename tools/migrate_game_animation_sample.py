import unreal


SOURCE_PACKAGES = [
    "/Game/Characters/UEFN_Mannequin/Animations/Walk/M_Relaxed_Walk_Loop_F",
    "/Game/Characters/UEFN_Mannequin/Animations/Run/M_Relaxed_Run_Loop_F",
    "/Game/Characters/UEFN_Mannequin/Rigs/IK_UEFN_Mannequin",
]

DESTINATION_CONTENT = (
    "C:/Users/matyc/Desktop/juego/unreal/AnimationLab/Content"
)


asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
unreal.log("Migrating minimal Game Animation Sample locomotion set...")
result = asset_tools.migrate_packages(SOURCE_PACKAGES, DESTINATION_CONTENT)
unreal.log(f"Migration result: {result}")
if result is False:
    raise RuntimeError("Game Animation Sample migration failed")
