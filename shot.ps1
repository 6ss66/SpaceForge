param(
  [string]$Shot = "",         # 截图文件名（不含扩展名，放到 screenshots/）
  [string]$Wait = "2"         # 截图前等待秒数
)

$hdc = "D:\school\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
$hap = "D:\ss\SpaceForge\entry\build\default\outputs\default\entry-default-unsigned.hap"

if ($Shot -ne "") {
  Start-Sleep -Seconds ([int]$Wait)
  & $hdc shell "snapshot_display -f /data/local/tmp/shot.jpeg" | Out-Null
  & $hdc file recv /data/local/tmp/shot.jpeg "D:\ss\SpaceForge\screenshots\$Shot.jpeg" | Out-Null
  Write-Output "saved screenshots\$Shot.jpeg"
}
