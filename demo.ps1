# 演示流程编排：新建方案 -> 摆物件 -> 拖动重叠 -> 撤销/重做 -> 保存 -> 杀进程 -> 重启恢复
$ErrorActionPreference = "SilentlyContinue"
. "D:\ss\SpaceForge\uihelper.ps1"

$hdc = $script:Hdc
$stop = "D:\ss\SpaceForge\stop.flag"
if (Test-Path $stop) { Remove-Item $stop -Force }

# 清空旧数据，保证演示从零开始
& $hdc shell aa force-stop com.ss.spaceforge | Out-Null
& $hdc shell bm uninstall com.ss.spaceforge | Out-Null
Start-Sleep -Seconds 1
& $hdc install "D:\ss\SpaceForge\entry\build\default\outputs\default\entry-default-unsigned.hap" | Out-Null
& $hdc shell aa start -a EntryAbility -b com.ss.spaceforge | Out-Null
Start-Sleep -Seconds 4

# 开始录帧
$cap = Start-Process powershell -ArgumentList "-NoProfile","-File","D:\ss\SpaceForge\capture.ps1" -PassThru -WindowStyle Hidden
Start-Sleep -Seconds 2

function Pause([int]$ms = 1200) { Start-Sleep -Milliseconds $ms }

Pause 800
Click-Text "宿舍四人间" | Out-Null
Pause 1500
Tap 630 1330
Pause 800
& $hdc shell "uitest uiInput inputText 630 1330 期末演示方案" | Out-Null
Pause 1200
Click-Text "确定" | Out-Null
Pause 2500

foreach ($name in @("单人床", "书桌", "椅子", "衣柜", "地毯", "绿植")) {
  Click-Text $name | Out-Null
  Pause 1400
}

# 拖动一个物件到别处，制造重叠反馈
Drag 1146 870 700 980 900 | Out-Null
Pause 2000

Click-Text "撤销" | Out-Null
Pause 1500
Click-Text "重做" | Out-Null
Pause 1500

# 选中并旋转
Tap 247 893
Pause 800
Click-Text "转90°" | Out-Null
Pause 1200
Click-Text "放大" | Out-Null
Pause 1200

Click-Text "保存" | Out-Null
Pause 2000

# 返回方案库
Click-Text "‹" | Out-Null
Pause 2500

# 杀进程，验证持久化恢复
& $hdc shell aa force-stop com.ss.spaceforge | Out-Null
Pause 2000
& $hdc shell aa start -a EntryAbility -b com.ss.spaceforge | Out-Null
Pause 4000
Click-Text "期末演示方案" | Out-Null
Pause 3000

# 停止截帧
New-Item -ItemType File -Path $stop -Force | Out-Null
Start-Sleep -Seconds 2
Write-Output "demo done"
