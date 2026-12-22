# 바탕화면 바로가기와 로그인 자동 실행을 만들고 위젯을 켠다. 이미 켜져 있으면 새로 켠다(업데이트).
# 제거: -Uninstall
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$widget = Join-Path $PSScriptRoot 'cpu-ram-widget.ps1'
$name = 'CPU RAM Widget.lnk'
$targets = @((Join-Path ([Environment]::GetFolderPath('Desktop')) $name), (Join-Path ([Environment]::GetFolderPath('Startup')) $name))

# 바로가기로 켠 위젯만 끈다. 다른 PowerShell 창은 건드리지 않는다(conhost가 경로의 따옴표를 떼기도 한다)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -match '-File\s+"?[^"]*\\cpu-ram-widget\.ps1"?\s*$' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue; "종료: 실행 중이던 위젯($($_.ProcessId))" }

if ($Uninstall) {
    $targets | Where-Object { Test-Path $_ } | ForEach-Object { Remove-Item $_; "삭제: $_" }
    "제거했습니다. 이 폴더는 직접 지우세요: $PSScriptRoot"
    exit
}
if (-not (Test-Path $widget)) { throw "cpu-ram-widget.ps1이 없습니다. ZIP을 모두 푼 뒤 다시 실행하세요: $PSScriptRoot" }

$shell = New-Object -ComObject WScript.Shell
foreach ($path in $targets) {
    $s = $shell.CreateShortcut($path)
    # --headless: Windows 터미널 창이 작업표시줄에 남지 않게 한다
    $s.TargetPath = "$env:WINDIR\System32\conhost.exe"
    # Bypass는 이 위젯 프로세스에만 적용된다. PC의 실행 정책은 바꾸지 않는다
    $s.Arguments = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$widget`""
    $s.WorkingDirectory = $PSScriptRoot
    $s.IconLocation = "$env:WINDIR\System32\imageres.dll,144"
    $s.WindowStyle = 7
    $s.Save()
    "만듦: $path"
}
# 탐색기가 켜게 해야 이 창이나 설치를 실행한 프로그램이 닫혀도 위젯이 남는다
Start-Process explorer.exe "`"$($targets[0])`""
'설치했습니다. 작업표시줄 시계 왼쪽을 확인하세요.'
