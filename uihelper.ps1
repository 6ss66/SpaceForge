$script:Hdc = "D:\school\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"

function Get-Layout {
  & $script:Hdc shell "uitest dumpLayout -p /data/local/tmp/l.json" | Out-Null
  & $script:Hdc file recv /data/local/tmp/l.json "D:\ss\SpaceForge\ui.json" | Out-Null
  return (Get-Content "D:\ss\SpaceForge\ui.json" -Raw | ConvertFrom-Json)
}

function Collect-Nodes($Node, $Acc) {
  if ($Node.attributes -and $Node.attributes.text) { $Acc.Add($Node) | Out-Null }
  if ($Node.children) { foreach ($c in $Node.children) { Collect-Nodes $c $Acc } }
  return $Acc
}

# 列出界面上所有文字与坐标
function Dump-Texts {
  $tree = Get-Layout
  $acc = New-Object System.Collections.ArrayList
  $all = Collect-Nodes $tree $acc
  foreach ($n in $all) { Write-Output ($n.attributes.text + " | " + $n.attributes.bounds) }
}

function Get-Center($Bounds) {
  if ($Bounds -match '\[(\d+),(\d+)\]\[(\d+),(\d+)\]') {
    $x = [int](([int]$matches[1] + [int]$matches[3]) / 2)
    $y = [int](([int]$matches[2] + [int]$matches[4]) / 2)
    return @($x, $y)
  }
  return $null
}

# 按文字点击；-Index 指定第几个匹配（默认最后一个，物件栏在树下层）
function Click-Text([string]$Text2, [int]$Index = -1) {
  $tree = Get-Layout
  $acc = New-Object System.Collections.ArrayList
  $all = Collect-Nodes $tree $acc
  $hits = @($all | Where-Object { $_.attributes.text -eq $Text2 })
  if ($hits.Count -eq 0) { Write-Output "NOT_FOUND: $Text2"; return $false }
  $target = if ($Index -lt 0) { $hits[$hits.Count - 1] } else { $hits[$Index] }
  $c = Get-Center $target.attributes.bounds
  if ($c -eq $null) { Write-Output "BAD_BOUNDS"; return $false }
  & $script:Hdc shell "uitest uiInput click $($c[0]) $($c[1])" | Out-Null
  Write-Output "click '$Text2' -> $($c[0]),$($c[1])"
  return $true
}

function Tap([int]$X, [int]$Y) {
  & $script:Hdc shell "uitest uiInput click $X $Y" | Out-Null
  Write-Output "tap $X,$Y"
}

function Drag([int]$X1, [int]$Y1, [int]$X2, [int]$Y2, [int]$Speed = 800) {
  & $script:Hdc shell "uitest uiInput drag $X1 $Y1 $X2 $Y2 $Speed" | Out-Null
  Write-Output "drag $X1,$Y1 -> $X2,$Y2"
}

function Shot([string]$Name) {
  & $script:Hdc shell "snapshot_display -f /data/local/tmp/shot.jpeg" | Out-Null
  & $script:Hdc file recv /data/local/tmp/shot.jpeg "D:\ss\SpaceForge\screenshots\$Name.jpeg" | Out-Null
  Write-Output "shot screenshots\$Name.jpeg"
}
