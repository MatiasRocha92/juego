param(
    [string]$Destination = 'logs/jug011/perf_ab',
    [ValidateSet('baseline','optimized')][string]$Variant = 'baseline'
)
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$snapshotRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot $Destination))
if (-not $snapshotRoot.StartsWith($projectRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'El destino debe quedar dentro del proyecto'
}
$variantRoot = Join-Path $snapshotRoot $Variant
if (Test-Path -LiteralPath $variantRoot) { throw 'No se sobrescribe evidencia existente' }
New-Item -ItemType Directory -Force -Path $snapshotRoot | Out-Null
New-Item -ItemType File -Force -Path (Join-Path $snapshotRoot '.gdignore') | Out-Null
New-Item -ItemType Directory -Path $variantRoot | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot 'project.godot') -Destination $variantRoot
foreach ($folder in @('game','content','tests')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot $folder) -Destination $variantRoot -Recurse
}
New-Item -ItemType Directory -Path (Join-Path $variantRoot 'tools') | Out-Null
foreach ($file in @('benchmark_units.gd','profile_soldier_cost.gd')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot "tools/$file") -Destination (Join-Path $variantRoot 'tools')
}
New-Item -ItemType Junction -Path (Join-Path $variantRoot 'assets') -Target (Join-Path $projectRoot 'assets') | Out-Null
$cacheRoot = Join-Path $variantRoot '.godot'
New-Item -ItemType Directory -Path $cacheRoot | Out-Null
foreach ($cacheFile in @('global_script_class_cache.cfg','uid_cache.bin')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot ".godot/$cacheFile") -Destination $cacheRoot
}
New-Item -ItemType Junction -Path (Join-Path $cacheRoot 'imported') -Target (Join-Path $projectRoot '.godot/imported') | Out-Null
Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $variantRoot 'game/units/soldier_visual.gd'),
    (Join-Path $variantRoot 'game/units/weapon_prop.gd'), (Join-Path $variantRoot 'game/combat/weapon_component.gd'),
    (Join-Path $variantRoot 'game/ai/perception_service.gd'),
    (Join-Path $variantRoot 'game/ui/cover_debug_view.gd'),
    (Join-Path $variantRoot 'tools/benchmark_units.gd') |
    Select-Object Path,Hash | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $variantRoot 'manifest.json')
Write-Output "$Variant preparado en $variantRoot. Ejecutar solo runtime; no importar."
