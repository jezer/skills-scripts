<#
merge_indices.ps1
Mescla arquivos index-<user>.json de C:\\codes\\skills\\indices em C:\\codes\\skills\\skills.json
Copia o resultado para C:\\codes\\skills\\dist\\copilot (cria dist se necessário)
#>
param(
    [string]$SourceDir = 'C:\\codes\\skills\\indices',
    [string]$TargetFile = 'C:\\codes\\skills\\skills.json',
    [string]$DistCopilot = 'C:\\codes\\skills\\dist\\copilot'
)

Set-StrictMode -Version Latest
if(-not (Test-Path $SourceDir)) { Write-Error "SourceDir not found: $SourceDir"; exit 2 }
$timestamp = Get-Date -Format 'yyyyMMddHHmmss'
$backup = "$TargetFile.from-merge-$timestamp.json"
if(Test-Path $TargetFile){ Copy-Item -Path $TargetFile -Destination $backup -Force }

$all = @()
Get-ChildItem -Path $SourceDir -Filter 'index-*.json' -File -ErrorAction SilentlyContinue | ForEach-Object {
    try{
        $json = Get-Content -Raw -Path $_.FullName | ConvertFrom-Json -ErrorAction Stop
        if($json -is [System.Array]){ $all += $json } elseif($json){ $all += ,$json }
    } catch {
        Write-Warning "Falha ao ler $($_.FullName): $($_.Exception.Message)"
    }
}

# Deduplicar por id, manter o mais recente por last_reviewed se disponível, senão primeiro encontrado
$byId = @{}
foreach($item in $all){
    if(-not $item.id){ continue }
    if(-not $byId.ContainsKey($item.id)){
        $byId[$item.id] = $item
    } else {
        $existing = $byId[$item.id]
        $a = $null; $b = $null
        if($item.last_reviewed){ $a = [datetime]::Parse($item.last_reviewed) -as [datetime] }
        if($existing.last_reviewed){ $b = [datetime]::Parse($existing.last_reviewed) -as [datetime] }
        if($a -and $b){ if($a -gt $b){ $byId[$item.id] = $item } }
        elseif($a -and -not $b){ $byId[$item.id] = $item }
        # else keep existing
    }
}

$result = $byId.Values | Sort-Object -Property id
$result | ConvertTo-Json -Depth 10 | Out-File -FilePath $TargetFile -Encoding UTF8
Write-Output "Merged $($result.Count) skills into $TargetFile"

# Atualizar dist/copilot
if(-not (Test-Path $DistCopilot)){ New-Item -ItemType Directory -Path $DistCopilot -Force | Out-Null }
$distTarget = Join-Path $DistCopilot 'skills.json'
Copy-Item -Path $TargetFile -Destination $distTarget -Force
Copy-Item -Path $TargetFile -Destination "$TargetFile.from-dist-$timestamp.json" -Force
Write-Output "Copied merged skills to $distTarget"

# Saída de verificação simples
if((Test-Path $distTarget) -and (Get-Content $distTarget -Raw).Length -gt 2){ Write-Output 'OK' ; exit 0 } else { Write-Error 'Dist target invalid'; exit 3 }
