param([string]$Destination = 'logs/jug005/perf_ab')
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$snapshotRoot = [System.IO.Path]::GetFullPath((Join-Path $projectRoot $Destination))
if (-not $snapshotRoot.StartsWith($projectRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'El destino debe quedar dentro del proyecto'
}
if (Test-Path -LiteralPath $snapshotRoot) { throw 'El destino ya existe: no se sobrescribe evidencia' }
New-Item -ItemType Directory -Path $snapshotRoot | Out-Null
New-Item -ItemType File -Path (Join-Path $snapshotRoot '.gdignore') | Out-Null
foreach ($variant in @('braking', 'immediate')) {
    $variantRoot = Join-Path $snapshotRoot $variant
    New-Item -ItemType Directory -Path $variantRoot | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectRoot 'project.godot') -Destination $variantRoot
    foreach ($folder in @('game', 'content', 'tests')) {
        Copy-Item -LiteralPath (Join-Path $projectRoot $folder) -Destination $variantRoot -Recurse
    }
    New-Item -ItemType Directory -Path (Join-Path $variantRoot 'tools') | Out-Null
    Copy-Item -LiteralPath (Join-Path $projectRoot 'tools/benchmark_units.gd') -Destination (Join-Path $variantRoot 'tools')
    New-Item -ItemType Junction -Path (Join-Path $variantRoot 'assets') -Target (Join-Path $projectRoot 'assets') | Out-Null
    $cacheRoot = Join-Path $variantRoot '.godot'
    New-Item -ItemType Directory -Path $cacheRoot | Out-Null
    foreach ($cacheFile in @('global_script_class_cache.cfg', 'uid_cache.bin')) {
        Copy-Item -LiteralPath (Join-Path $projectRoot ".godot/$cacheFile") -Destination $cacheRoot
    }
    New-Item -ItemType Junction -Path (Join-Path $cacheRoot 'imported') -Target (Join-Path $projectRoot '.godot/imported') | Out-Null
    if ($variant -eq 'immediate') {
        $locomotionPath = Join-Path $variantRoot 'game/units/locomotion.gd'
        $source = [System.IO.File]::ReadAllText($locomotionPath)
        $needle = "`t_finish(outcome, brake)"
        if (($source.Split($needle, [System.StringSplitOptions]::None)).Count -ne 2) { throw 'Contrato stop distinto del esperado' }
        [System.IO.File]::WriteAllText($locomotionPath, $source.Replace($needle, "`t_finish(outcome, false)"))
    }
    Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $variantRoot 'game/units/locomotion.gd'), (Join-Path $variantRoot 'tools/benchmark_units.gd') |
        Select-Object Path,Hash | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $variantRoot 'manifest.json')
}
Write-Output $snapshotRoot
Write-Output 'No importar los snapshots: assets e imported son junctions de lectura; ejecutar solo runtime.'
