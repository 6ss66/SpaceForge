# 连续截帧（用于合成演示视频）
param([string]$OutDir = "D:\ss\SpaceForge\frames")

$hdc = "D:\school\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
$stop = "D:\ss\SpaceForge\stop.flag"
if (Test-Path $stop) { Remove-Item $stop -Force }
if (Test-Path $OutDir) { Remove-Item "$OutDir\*" -Force -ErrorAction SilentlyContinue } else { New-Item -ItemType Directory -Path $OutDir | Out-Null }

$i = 0
while (-not (Test-Path $stop)) {
  $i++
  $name = "f{0:d4}.jpeg" -f $i
  & $hdc shell "snapshot_display -f /data/local/tmp/cap.jpeg" 2>&1 | Out-Null
  & $hdc file recv /data/local/tmp/cap.jpeg "$OutDir\$name" 2>&1 | Out-Null
}
Write-Output "captured $i frames"
