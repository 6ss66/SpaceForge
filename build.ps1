param(
  [string]$Target = "hap"   # hap | test
)

$env:PATH = "D:\school\DevEco Studio\tools\node;D:\school\DevEco Studio\tools\ohpm\bin;D:\school\DevEco Studio\jbr\bin;" + $env:PATH
$env:DEVECO_SDK_HOME = "D:\school\DevEco Studio\sdk"
$env:JAVA_HOME = "D:\school\DevEco Studio\jbr"
Set-Location "D:\ss\SpaceForge"

if ($Target -eq "test") {
  & "D:\school\DevEco Studio\tools\node\node.exe" "D:\school\DevEco Studio\tools\hvigor\bin\hvigorw.js" --mode module -p product=default -p module=entry@ohosTest -p buildMode=test assembleHap --no-daemon
} else {
  & "D:\school\DevEco Studio\tools\node\node.exe" "D:\school\DevEco Studio\tools\hvigor\bin\hvigorw.js" --mode module -p product=default -p module=entry@default assembleHap --no-daemon
}
