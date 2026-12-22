# AI용 설치 안내

이 문서는 사용자 PC에서 명령을 실행할 수 있는 AI 도구(Claude Code, Codex 등)를 위한 것입니다.
사람이 직접 설치할 때는 [README](README.md#설치)를 보세요.

## 시작하기 전에

- **Windows 전용**입니다. Windows가 아니면 설치하지 말고 사용자에게 알리세요. Windows 11에서만 시험했습니다.
- 관리자 권한은 필요 없습니다. PC의 PowerShell 실행 정책도 바꾸지 마세요.
- 설치하면 아래 항목이 생깁니다. 사용자에게 알리고 진행하세요.
  - `%USERPROFILE%\cpu-ram-widget` 폴더
  - 바탕화면 바로가기 `CPU RAM Widget`
  - 로그인할 때 자동 실행되는 시작 프로그램 바로가기

## 1. 받아서 설치

Windows PowerShell에서 실행합니다. 최신 릴리스를 받아 SHA-256을 확인한 뒤 설치합니다.

```powershell
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
$dir  = Join-Path $env:USERPROFILE 'cpu-ram-widget'
$base = 'https://github.com/kindsusu/cpu-ram-widget/releases/latest/download'
$tmp  = Join-Path $env:TEMP ('cpu-ram-widget-' + [guid]::NewGuid())
New-Item -ItemType Directory $tmp | Out-Null
Invoke-WebRequest "$base/cpu-ram-widget.zip" -OutFile "$tmp\w.zip" -UseBasicParsing
Invoke-WebRequest "$base/cpu-ram-widget.zip.sha256" -OutFile "$tmp\w.sha256" -UseBasicParsing
$want = ((Get-Content "$tmp\w.sha256" -Raw).Trim() -split '\s+')[0]
if ((Get-FileHash "$tmp\w.zip" -Algorithm SHA256).Hash -ne $want) { throw 'SHA-256이 다릅니다. 설치를 멈춥니다.' }
Expand-Archive "$tmp\w.zip" $tmp
New-Item -ItemType Directory -Force $dir | Out-Null
Copy-Item "$tmp\cpu-ram-widget\*" $dir -Recurse -Force

# AI 도구의 셸 밖에서 실행해야 도구가 닫혀도 위젯이 남고, 시작 프로그램에도 제대로 등록됩니다.
$cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dir\install.ps1`""
$r = Invoke-CimMethod Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd }
if ($r.ReturnValue -ne 0) { throw "설치 프로그램을 실행하지 못했습니다: $($r.ReturnValue)" }
Start-Sleep 12
```

`Start-Process`나 `.\cpu-ram-widget.ps1`로 위젯을 직접 켜지 마세요. AI 도구가 닫힐 때 위젯도 함께 꺼질 수 있습니다.

## 2. 확인

```powershell
$dir = Join-Path $env:USERPROFILE 'cpu-ram-widget'
$run = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like "*$dir\cpu-ram-widget.ps1*" })
"실행 중인 위젯: $($run.Count)"
foreach ($f in 'Desktop', 'Startup') { "$f 바로가기: $(Test-Path (Join-Path ([Environment]::GetFolderPath($f)) 'CPU RAM Widget.lnk'))" }
if (Test-Path "$env:TEMP\cpu-ram-widget.err") { Get-Content "$env:TEMP\cpu-ram-widget.err" }
```

위젯이 1개이고 바로가기가 둘 다 `True`면 정상입니다. 사용자에게 **작업표시줄 시계 왼쪽**에 CPU·RAM이 보이는지 확인을 부탁하세요.

## 3. 문제가 있을 때

| 증상 | 할 일 |
|---|---|
| 실행 중인 위젯이 0개 | 5초 뒤 다시 확인합니다. 그래도 0이면 바탕화면의 `CPU RAM Widget`을 사용자에게 더블클릭해 달라고 합니다. |
| 회사 정책으로 스크립트가 막힘 | 정책을 우회하지 말고 사용자에게 알립니다. |
| 다른 위젯이나 아이콘과 겹침 | 막대를 끌어서 옮기라고 안내합니다. |
| SHA-256이 다름 | 설치하지 말고 사용자에게 알립니다. |

## 업데이트

1번을 다시 실행합니다. 켜져 있던 위젯은 자동으로 새 버전으로 바뀌고, 옮겨 둔 자리는 유지됩니다.

## 제거

```powershell
$dir = Join-Path $env:USERPROFILE 'cpu-ram-widget'
$cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$dir\install.ps1`" -Uninstall"
Invoke-CimMethod Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd }
```

2번으로 위젯이 0개이고 바로가기가 `False`인지 확인합니다. 그다음 `%USERPROFILE%\cpu-ram-widget` 폴더를 지워도 되는지 사용자에게 묻고 지우세요.
