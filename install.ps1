# 바탕화면 바로가기와 로그인 자동 실행을 만든다. 제거: -Uninstall
param([switch]$Uninstall)
$name = 'CPU RAM Widget.lnk'
$targets = @((Join-Path ([Environment]::GetFolderPath('Desktop')) $name), (Join-Path ([Environment]::GetFolderPath('Startup')) $name))
if ($Uninstall) { $targets | Where-Object { Test-Path $_ } | ForEach-Object { Remove-Item $_; "삭제: $_" }; exit }
$shell = New-Object -ComObject WScript.Shell
foreach ($path in $targets) {
    $s = $shell.CreateShortcut($path)
    $s.TargetPath = "$env:WINDIR\System32\conhost.exe"   # --headless: Windows 터미널 창이 작업표시줄에 남지 않게 한다
    $s.Arguments = "--headless powershell.exe -NoProfile -WindowStyle Hidden -File `"$(Join-Path $PSScriptRoot 'cpu-ram-widget.ps1')`""
    $s.WorkingDirectory = $PSScriptRoot
    $s.IconLocation = "$env:WINDIR\System32\imageres.dll,144"
    $s.WindowStyle = 7
    $s.Save()
    "만듦: $path"
}
