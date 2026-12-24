"""Read-only diagnosis of native AnimGraph authoring support in UE 5.8."""
import json
from pathlib import Path
import unreal

report = {'control_rig_node_class': str(unreal.load_class(None, '/Script/ControlRigDeveloper.AnimGraphNode_ControlRig'))}
for path in (
    '/Game/AnimationLab/Runtime/ABP_ArmedLocomotionRed',
    '/Game/Characters/UEFN_Mannequin/Rigs/ABP_UEFN_Mannequin_PostProcess',
):
    bp = unreal.load_asset(path)
    graphs = unreal.BlueprintEditorLibrary.list_graphs(bp)
    rows = []
    for graph in graphs:
        editor = unreal.BlueprintGraphEditor.get_graph_editor(graph)
        rows.append({
            'path': graph.get_path_name(),
            'class': graph.get_class().get_name(),
            'nodes': [{'path': n.get_path_name(), 'class': n.get_class().get_name()}
                      for n in editor.list_all_nodes()],
            'rig_actions': [str(n) for n in editor.list_available_nodes([])
                            if 'rig' in str(n).lower()],
        })
    report[path] = rows
out = Path(unreal.Paths.project_dir()) / 'Evidence/ArmedRuntime/graph_diagnosis.json'
out.write_text(json.dumps(report, indent=2), encoding='utf-8')
unreal.log('RUNTIME_GRAPH_DIAGNOSIS_PASS')
