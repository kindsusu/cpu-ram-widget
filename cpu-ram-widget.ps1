# CPU·RAM 사용률을 Windows 작업표시줄 막대에 표시한다. GitHub 조회와 팝업 창은 없다.
# kindsusu/ci-status-widget v2.1.0(54c231a)의 작업표시줄 막대에서 CPU·RAM 부분만 가져왔다.
# 끌면 옮겨지고(다른 화면 포함) 자리를 기억한다. 오른쪽 클릭하면 메뉴(옮기기·위치 초기화·종료)가 나온다.
# -Snapshot <png>: 막대를 띄우지 않고 그림만 저장한다(확인용).
param([string]$Snapshot)

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
Add-Type -Namespace CpuRamWidget -Name Native -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string name);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int index);
[DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int index, IntPtr value);
[DllImport("user32.dll")] public static extern IntPtr SetParent(IntPtr child, IntPtr parent);
[DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr h);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll", SetLastError = true)] public static extern bool UpdateLayeredWindow(IntPtr h, IntPtr dst, IntPtr pptDst, ref SIZE size, IntPtr src, ref POINT pptSrc, uint key, ref BLENDFUNCTION blend, uint flags);
[DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
[DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
[DllImport("gdi32.dll")] public static extern IntPtr CreateCompatibleDC(IntPtr dc);
[DllImport("gdi32.dll")] public static extern IntPtr SelectObject(IntPtr dc, IntPtr obj);
[DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr obj);
[DllImport("gdi32.dll")] public static extern bool DeleteDC(IntPtr dc);
[DllImport("gdi32.dll")] public static extern IntPtr CreateDIBSection(IntPtr dc, ref BITMAPINFOHEADER bi, uint usage, out IntPtr bits, IntPtr section, uint offset);
public struct SIZE { public int cx, cy; }
public struct POINT { public int x, y; }
public struct BLENDFUNCTION { public byte BlendOp, BlendFlags, SourceConstantAlpha, AlphaFormat; }
public struct BITMAPINFOHEADER { public int biSize, biWidth, biHeight; public short biPlanes, biBitCount; public int biCompression, biSizeImage, biXPelsPerMeter, biYPelsPerMeter, biClrUsed, biClrImportant; }
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
// Sample time deltas across all logical processors. Kernel time includes idle.
[DllImport("kernel32.dll")] private static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
private static long oldIdle, oldTotal;
public static int CpuPercent() {
    long idle, kernel, user;
    if (!GetSystemTimes(out idle, out kernel, out user)) return -1;
    long total = kernel + user;
    long elapsed = total - oldTotal;
    long rest = idle - oldIdle;
    bool ready = oldTotal > 0 && elapsed > 0 && rest >= 0 && rest <= elapsed;
    oldIdle = idle;
    oldTotal = total;
    return ready ? (int)Math.Round(100.0 * (elapsed - rest) / elapsed) : -1;
}
[DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
[DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
[StructLayout(LayoutKind.Sequential)] private struct MEMORYSTATUSEX { public uint dwLength, dwMemoryLoad; public ulong total, avail, a, b, c, d, e; }
[DllImport("kernel32.dll")] private static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX m);
public static int RamPercent() {
    var m = new MEMORYSTATUSEX(); m.dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
    return GlobalMemoryStatusEx(ref m) && m.total > 0 ? (int)Math.Round(100.0 * (m.total - m.avail) / m.total) : -1;
}
public struct RECT { public int Left, Top, Right, Bottom; }
'@
# 작업표시줄과 같은 실제 픽셀 좌표를 쓴다(배율 100% 초과 화면에서 자리가 어긋나지 않게)
[void][CpuRamWidget.Native]::SetThreadDpiAwarenessContext([IntPtr](-4))

# 하나만 띄운다
$mutex = New-Object Threading.Mutex($false, 'Local\CpuRamWidget')
if (-not $Snapshot -and -not $mutex.WaitOne(0)) { exit }

function C($hex) { [Drawing.ColorTranslator]::FromHtml($hex) }
$T = @{ bg = C '#0F172A'; muted = C '#94A3B8'; failure = C '#F87171' }
$fontStrip = New-Object Drawing.Font('Malgun Gothic', 11.33, [Drawing.FontStyle]::Bold, [Drawing.GraphicsUnit]::Pixel)
$form = New-Object Windows.Forms.Form   # 보이지 않는다. BeginInvoke용 창 핸들만 쓴다
$errFile = Join-Path $env:TEMP 'cpu-ram-widget.err'

Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;
public class CpuRamStripWindow : NativeWindow {
    [StructLayout(LayoutKind.Sequential)] struct PT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct RC { public int L, T, R, B; }
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] static extern IntPtr SetCapture(IntPtr h);
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("user32.dll")] static extern bool GetCursorPos(out PT p);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RC r);
    [DllImport("user32.dll")] static extern IntPtr GetParent(IntPtr h);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int hh, uint f);
    [DllImport("user32.dll")] static extern IntPtr LoadCursor(IntPtr inst, int id);
    [DllImport("user32.dll")] static extern IntPtr SetCursor(IntPtr c);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr p, EnumProc f, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);

    public event EventHandler LeftClick, RightClick, Dropped, DragStarted;
    public int MinX, MaxX, Y;          // 끌 수 있는 범위(작업표시줄 안 좌표)
    public int DroppedX, DropScreenX, DropScreenY, GrabOffset, GrabY;   // 놓은 자리(작업표시줄 안 x), 놓을 때 커서(화면), 막대 안에서 잡은 위치
    public IntPtr GhostHandle;      // 끄는 동안 커서를 따라다니는 반투명 막대(PowerShell 쪽에서 만들어 넣는다)
    int startCursorY;
    bool pressed, dragging;
    int startCursor, startX;

    public CpuRamStripWindow() {
        var cp = new CreateParams();
        cp.Caption = "CPU RAM strip";
        cp.Style = unchecked((int)0x80000000);                 // WS_POPUP, 아직 숨김
        cp.ExStyle = 0x00080000 | 0x08000000 | 0x00000080;     // WS_EX_LAYERED | NOACTIVATE | TOOLWINDOW
        cp.Width = 1; cp.Height = 1;
        IntPtr old = SetThreadDpiAwarenessContext(new IntPtr(-4));   // 작업표시줄과 같은 실제 픽셀 좌표계
        try { CreateHandle(cp); } finally { SetThreadDpiAwarenessContext(old); }
    }

    int CurrentX() {
        RC me, parent; GetWindowRect(Handle, out me); GetWindowRect(GetParent(Handle), out parent);
        return me.L - parent.L;
    }

    // 작업표시줄에 붙은 사용량 위젯 막대(codex/claude-usage-widget)의 가로 구간. [왼쪽, 오른쪽, 왼쪽, 오른쪽, ...]
    public static int[] SiblingSpans(IntPtr taskbar, IntPtr self) {
        var spans = new List<int>();
        RC tb; GetWindowRect(taskbar, out tb);
        EnumChildWindows(taskbar, (h, l) => {
            if (h == self || GetParent(h) != taskbar) return true;
            var sb = new StringBuilder(256); GetClassName(h, sb, 256);
            string c = sb.ToString();
            if (c.StartsWith("CodexUsageTaskbar") || c.StartsWith("ClaudeUsageTaskbarSurface")) {
                RC r; GetWindowRect(h, out r); spans.Add(r.L - tb.L); spans.Add(r.R - tb.L);
            }
            return true;
        }, IntPtr.Zero);
        return spans.ToArray();
    }

    void Drop() {
        PT c; GetCursorPos(out c);
        DroppedX = CurrentX(); DropScreenX = c.X; DropScreenY = c.Y;
        if (Dropped != null) Dropped(this, EventArgs.Empty);
    }

    protected override void WndProc(ref Message m) {
        switch (m.Msg) {
            case 0x0021: m.Result = new IntPtr(3); return;     // WM_MOUSEACTIVATE → MA_NOACTIVATE
            case 0x0020:                                        // WM_SETCURSOR: 화살표
                SetCursor(LoadCursor(IntPtr.Zero, 32512)); m.Result = new IntPtr(1); return;
            case 0x0201: {                                      // WM_LBUTTONDOWN: 누른 자리 기억
                PT c; GetCursorPos(out c);
                pressed = true; dragging = false; startCursor = c.X; startX = CurrentX();
                RC me; GetWindowRect(Handle, out me); GrabOffset = c.X - me.L; GrabY = c.Y - me.T; startCursorY = c.Y;
                SetCapture(Handle);
                return;
            }
            case 0x0200:                                        // WM_MOUSEMOVE: 4px 넘게 움직이면 끌기. 원래 막대는 제자리, 고스트가 커서를 따라간다
                if (pressed) {
                    PT c; GetCursorPos(out c);
                    if (!dragging && Math.Max(Math.Abs(c.X - startCursor), Math.Abs(c.Y - startCursorY)) >= 4) {
                        dragging = true;
                        SetCursor(LoadCursor(IntPtr.Zero, 32512));
                        if (DragStarted != null) DragStarted(this, EventArgs.Empty);
                    }
                    if (dragging && GhostHandle != IntPtr.Zero)
                        SetWindowPos(GhostHandle, new IntPtr(-1), c.X - GrabOffset, c.Y - GrabY, 0, 0, 0x0001 | 0x0010);   // HWND_TOPMOST, NOSIZE|NOACTIVATE
                }
                break;
            case 0x0202:                                        // WM_LBUTTONUP: 끌었으면 놓기, 아니면 클릭
                if (pressed) {
                    pressed = false; bool wasDrag = dragging; dragging = false;
                    ReleaseCapture();
                    if (wasDrag) { Drop(); }
                    else if (LeftClick != null) LeftClick(this, EventArgs.Empty);
                }
                return;
            case 0x0215:                                        // WM_CAPTURECHANGED: 끌다가 포커스를 잃으면 그 자리에 놓는다
                if (pressed) {
                    pressed = false; bool wasDrag = dragging; dragging = false;
                    if (wasDrag) Drop();
                }
                break;
            case 0x0205:                                        // WM_RBUTTONUP
                if (RightClick != null) RightClick(this, EventArgs.Empty);
                break;
        }
        base.WndProc(ref m);
    }
}
// 끄는 동안 커서를 따라다니는 반투명 막대: 최상위·클릭 통과 계층 창(모든 화면으로 따라간다)
public class CpuRamGhostWindow : NativeWindow {
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    public CpuRamGhostWindow() {
        var cp = new CreateParams();
        cp.Caption = "CPU RAM strip ghost";
        cp.Style = unchecked((int)0x80000000);                                      // WS_POPUP, 아직 숨김
        cp.ExStyle = 0x00080000 | 0x00000020 | 0x00000080 | 0x08000000 | 0x00000008;  // LAYERED|TRANSPARENT|TOOLWINDOW|NOACTIVATE|TOPMOST
        cp.Width = 1; cp.Height = 1;
        IntPtr old = SetThreadDpiAwarenessContext(new IntPtr(-4));
        try { CreateHandle(cp); } finally { SetThreadDpiAwarenessContext(old); }
    }
}
"@
$BaseW = 66; $BaseH = 40   # 100% 배율 기준 크기
$script:scale = 1.0; $script:StripW = $BaseW; $script:StripH = $BaseH
$stripPosFile = Join-Path $PSScriptRoot 'strip.pos'   # 옮긴 막대 자리 "화면장치|x"
$script:stripDevice = $null
# 작업표시줄 목록: 주(Shell_TrayWnd)와 다른 화면의 보조(Shell_SecondaryTrayWnd). 화면 장치 이름으로 구분한다
function Get-Taskbars {
    $N = [CpuRamWidget.Native]
    foreach ($cls in 'Shell_TrayWnd', 'Shell_SecondaryTrayWnd') {
        $h = [IntPtr]::Zero
        while (($h = $N::FindWindowEx([IntPtr]::Zero, $h, $cls, $null)) -ne [IntPtr]::Zero) {
            $r = New-Object CpuRamWidget.Native+RECT; [void]$N::GetWindowRect($h, [ref]$r)
            [pscustomobject]@{ Handle = $h; Rect = $r; Primary = ($cls -eq 'Shell_TrayWnd'); Device = [Windows.Forms.Screen]::FromHandle($h).DeviceName }
        }
    }
}
function Read-StripPos {
    $pos = @{ Device = $null; X = $null }
    if (-not (Test-Path $stripPosFile)) { return $pos }
    $parts = (Get-Content $stripPosFile -Raw).Trim() -split '\|'
    $v = 0
    if ($parts.Count -ge 2) { $pos.Device = $parts[0]; if ([int]::TryParse($parts[1], [ref]$v)) { $pos.X = $v } }
    elseif ([int]::TryParse($parts[0], [ref]$v)) { $pos.X = $v }   # 예전 형식(x만): 주 작업표시줄
    $pos
}
function Save-StripPos($device, $x) { try { [IO.File]::WriteAllText($stripPosFile, "$device|$x") } catch {} }
$script:stripParent = [IntPtr]::Zero
$script:stripBack = $T.bg
$stripMenu = New-Object Windows.Forms.ContextMenuStrip
$moveMenu = New-Object Windows.Forms.ToolStripMenuItem('작업표시줄 옮기기')
[void]$moveMenu.DropDownItems.Add('…')   # 열 때 채운다(빈 하위 메뉴는 화살표가 안 보인다)
$moveMenu.add_DropDownOpening({
    $moveMenu.DropDownItems.Clear()
    foreach ($bar in @(Get-Taskbars)) {
        $label = "$(if ($bar.Primary) { '주 화면' } else { '보조 화면' }) ($($bar.Device -replace '^\\\\\.\\', ''))"
        $item = $moveMenu.DropDownItems.Add($label)
        $item.Tag = $bar.Device
        $item.Checked = ($bar.Device -eq $script:stripDevice)
        $item.add_Click({ param($s, $e) Save-StripPos $s.Tag ''; [void]$form.BeginInvoke([Action]{ Attach-Strip }) })
    }
})
[void]$stripMenu.Items.Add($moveMenu)
[void]$stripMenu.Items.Add('막대 위치 초기화', $null, { Remove-Item $stripPosFile -ErrorAction SilentlyContinue; [void]$form.BeginInvoke([Action]{ Attach-Strip }) })
[void]$stripMenu.Items.Add((New-Object Windows.Forms.ToolStripSeparator))
[void]$stripMenu.Items.Add('종료', $null, { Exit-App })
function New-StripWindow {
    $w = New-Object CpuRamStripWindow
    $w.add_DragStarted({ Start-Ghost })
    $w.add_Dropped({
        End-Ghost
        # 고스트를 놓은 화면의 작업표시줄, 고스트가 있던 가로 위치로 옮긴다(작업표시줄 위가 아니어도 그 화면이면 된다)
        $pt = New-Object Drawing.Point($script:sw.DropScreenX, $script:sw.DropScreenY)
        $dev = [Windows.Forms.Screen]::FromPoint($pt).DeviceName
        $target = @(Get-Taskbars) | Where-Object Device -eq $dev | Select-Object -First 1
        if (-not $target) { $target = @(Get-Taskbars) | Where-Object Handle -eq $script:stripParent | Select-Object -First 1 }
        if ($target) { Save-StripPos $target.Device ($pt.X - $target.Rect.Left - $script:sw.GrabOffset) }
        # 막대 창의 메시지 처리 도중에 그 창을 지우면 안 되므로 메시지 큐 뒤로 미룬다
        [void]$form.BeginInvoke([Action]{ Attach-Strip })
    })
    $w.add_RightClick({
        $stripMenu.Show([Windows.Forms.Cursor]::Position)
        # 활성화하지 않는 창에서 띄운 메뉴는 바깥을 눌러도 안 닫힌다. 메뉴를 전경으로 올린다
        [void][CpuRamWidget.Native]::SetForegroundWindow($stripMenu.Handle)
    })
    $w
}
$script:sw = $null

# 바탕은 거의 투명(알파 1)해서 작업표시줄이 비쳐 보이고, 클릭은 그대로 받는다. -Solid: 고스트용 바탕
$script:cpu = [CpuRamWidget.Native]::CpuPercent()
$script:ram = [CpuRamWidget.Native]::RamPercent()
function Draw-UsageBadge($g, [int]$x, [int]$cy, [int]$n, [bool]$memory, [bool]$light, $dim) {
    $ink = if ($n -lt 0) { $dim }
           elseif ($n -ge 90) { if ($light) { C '#B91C1C' } else { $T.failure } }
           elseif ($n -ge 75) { if ($light) { C '#A54B04' } else { C '#FFAB47' } }
           elseif ($memory) { if ($light) { C '#6D28D9' } else { C '#C4A3FF' } }
           elseif ($light) { C '#0369A1' } else { C '#67D6FF' }
    $label = if ($memory) { 'RAM' } else { 'CPU' }
    $value = if ($n -lt 0) { '—' } else { "$n%" }
    $brush = [Drawing.SolidBrush]::new($ink)
    $format = [Drawing.StringFormat]::new([Drawing.StringFormat]::GenericTypographic)   # 원본은 공용 객체라 복사해서 바꾼다
    try {
        $format.LineAlignment = 'Center'
        $format.FormatFlags = $format.FormatFlags -bor [Drawing.StringFormatFlags]::NoWrap
        $g.DrawString($label, $fontStrip, $brush, [Drawing.RectangleF]::new($x,($cy-9),28,18), $format)
        $format.Alignment = 'Far'
        $g.DrawString($value, $fontStrip, $brush, [Drawing.RectangleF]::new(($x+27),($cy-9),30,18), $format)
    } finally { $format.Dispose(); $brush.Dispose() }
}
function Draw-Strip([Drawing.Graphics]$g, [switch]$Solid) {
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear([Drawing.Color]::FromArgb(1, 0, 0, 0))
    $g.ScaleTransform($script:scale, $script:scale)
    $w = $BaseW; $h = $BaseH
    if ($Solid) {
        $path = New-Object Drawing.Drawing2D.GraphicsPath
        $path.AddArc(0, 0, 12, 12, 180, 90); $path.AddArc(($w - 13), 0, 12, 12, 270, 90)
        $path.AddArc(($w - 13), ($h - 13), 12, 12, 0, 90); $path.AddArc(0, ($h - 13), 12, 12, 90, 90); $path.CloseFigure()
        $b = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(255, $script:stripBack)); $g.FillPath($b, $path); $b.Dispose()
        $pen = New-Object Drawing.Pen((C '#94A3B8')); $g.DrawPath($pen, $path); $pen.Dispose(); $path.Dispose()
    }
    # 작업표시줄이 밝은 테마면 글자색을 어둡게 바꿔 대비를 지킨다
    $light = $script:stripBack.GetBrightness() -gt 0.5
    $dim = if ($light) { C '#64748B' } else { $T.muted }
    Draw-UsageBadge $g 4 11 $script:cpu $false $light $dim
    Draw-UsageBadge $g 4 29 $script:ram $true $light $dim
}
$script:stripAlpha = 255   # 끄는 동안 원래 막대는 흐리게(90)
$script:ghost = $null
function Update-Strip {
    if (-not $script:sw -or $script:stripParent -eq [IntPtr]::Zero) { return }
    Publish-Strip $script:sw.Handle $script:stripAlpha
}
function Start-Ghost {
    End-Ghost
    $script:ghost = New-Object CpuRamGhostWindow
    Publish-Strip $script:ghost.Handle 153 -Solid   # 60% 반투명
    $c = [Windows.Forms.Cursor]::Position
    [void][CpuRamWidget.Native]::SetWindowPos($script:ghost.Handle, [IntPtr](-1), ($c.X - $script:sw.GrabOffset), ($c.Y - $script:sw.GrabY), $StripW, $StripH, 0x0010 -bor 0x0040)   # TOPMOST, NOACTIVATE|SHOWWINDOW
    $script:sw.GhostHandle = $script:ghost.Handle
    $script:stripAlpha = 90; Update-Strip
}
function End-Ghost {
    if ($script:sw) { $script:sw.GhostHandle = [IntPtr]::Zero }
    if ($script:ghost) { $script:ghost.DestroyHandle(); $script:ghost = $null }
    $script:stripAlpha = 255
}
function Publish-Strip([IntPtr]$hwnd, [int]$alpha, [switch]$Solid) {
    $N = [CpuRamWidget.Native]
    $w = $StripW; $h = $StripH
    $bmp = New-Object Drawing.Bitmap($w, $h, [Drawing.Imaging.PixelFormat]::Format32bppPArgb)
    $g = [Drawing.Graphics]::FromImage($bmp); Draw-Strip $g -Solid:$Solid; $g.Dispose()
    $screen = $N::GetDC([IntPtr]::Zero); $mem = $N::CreateCompatibleDC($screen)
    # GDI+ GetHbitmap은 알파를 잃는다. 미리 곱한(PArgb) 픽셀을 32비트 DIB에 그대로 옮긴다
    $bi = New-Object CpuRamWidget.Native+BITMAPINFOHEADER -Property @{ biSize = 40; biWidth = $w; biHeight = -$h; biPlanes = 1; biBitCount = 32 }
    $bits = [IntPtr]::Zero
    $hbmp = $N::CreateDIBSection($mem, [ref]$bi, 0, [ref]$bits, [IntPtr]::Zero, 0)
    $data = $bmp.LockBits((New-Object Drawing.Rectangle(0, 0, $w, $h)), 'ReadOnly', [Drawing.Imaging.PixelFormat]::Format32bppPArgb)
    $buf = New-Object byte[] ($w * $h * 4)
    [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $buf.Length)
    [Runtime.InteropServices.Marshal]::Copy($buf, 0, $bits, $buf.Length)
    $bmp.UnlockBits($data)
    $old = $N::SelectObject($mem, $hbmp)
    $size = New-Object CpuRamWidget.Native+SIZE -Property @{ cx = $w; cy = $h }
    $src = New-Object CpuRamWidget.Native+POINT
    $blend = New-Object CpuRamWidget.Native+BLENDFUNCTION -Property @{ SourceConstantAlpha = [byte]$alpha; AlphaFormat = 1 }   # AC_SRC_ALPHA
    [void]$N::UpdateLayeredWindow($hwnd, $screen, [IntPtr]::Zero, [ref]$size, $mem, [ref]$src, 0, [ref]$blend, 2)   # ULW_ALPHA
    [void]$N::SelectObject($mem, $old); [void]$N::DeleteObject($hbmp); [void]$N::DeleteDC($mem); [void]$N::ReleaseDC([IntPtr]::Zero, $screen)
    $bmp.Dispose()
}

# 사용량 위젯 막대([왼쪽, 오른쪽, ...])와 겹치면, 아무것과도 안 겹치는 자리 중 놓은 곳에서 가장 가까운 곳으로 비킨다
function Resolve-StripX([int]$x, [int[]]$spans, [int]$minX, [int]$maxX) {
    $x = [Math]::Max($minX, [Math]::Min($maxX, $x))
    $cands = @($x, $minX, $maxX)
    for ($i = 0; $i + 1 -lt $spans.Count; $i += 2) { $cands += $spans[$i] - $StripW - 4; $cands += $spans[$i + 1] + 4 }
    $best = $null
    foreach ($c in $cands) {
        if ($c -lt $minX -or $c -gt $maxX) { continue }
        $hit = $false
        for ($i = 0; $i + 1 -lt $spans.Count; $i += 2) { if ($c -lt $spans[$i + 1] -and ($c + $StripW) -gt $spans[$i]) { $hit = $true; break } }
        if (-not $hit -and ($null -eq $best -or [Math]::Abs($c - $x) -lt [Math]::Abs($best - $x))) { $best = $c }
    }
    if ($null -eq $best) { $x } else { $best }
}

function Attach-Strip {
    $N = [CpuRamWidget.Native]
    $bars = @(Get-Taskbars)
    $pos = Read-StripPos
    $bar = $bars | Where-Object { $pos.Device -and $_.Device -eq $pos.Device } | Select-Object -First 1
    # 저장한 화면이 없으면(모니터를 뺐을 때 등) 저장값은 그대로 두고 주 작업표시줄에 둔다
    $useSaved = [bool]$bar -or (-not $pos.Device)
    if (-not $bar) { $bar = $bars | Where-Object Primary | Select-Object -First 1 }
    if (-not $bar) { return }
    # 그 화면의 배율에 맞춰 막대 크기를 정한다
    $script:scale = [Math]::Max(1.0, $N::GetDpiForWindow($bar.Handle) / 96.0)
    $script:StripW = [int]($BaseW * $script:scale); $script:StripH = [int]($BaseH * $script:scale)
    $tb = $bar.Handle; $rb = $bar.Rect
    $script:stripDevice = $bar.Device
    $right = $rb.Right - 100   # 보조 작업표시줄은 알림 영역 창이 없고 오른쪽 끝에 시계만 있다
    $tray = $N::FindWindowEx($tb, [IntPtr]::Zero, 'TrayNotifyWnd', $null)
    if ($tray -ne [IntPtr]::Zero) { $rt = New-Object CpuRamWidget.Native+RECT; [void]$N::GetWindowRect($tray, [ref]$rt); $right = $rt.Left }
    $minX = 4; $maxX = $right - $rb.Left - $StripW - 8
    $x = if ($useSaved -and $null -ne $pos.X) { $pos.X } else { $maxX }
    $x = [Math]::Max($minX, [Math]::Min($maxX, $x))
    $self = if ($script:sw) { $script:sw.Handle } else { [IntPtr]::Zero }
    $x = Resolve-StripX $x ([CpuRamStripWindow]::SiblingSpans($tb, $self)) $minX $maxX
    $y = [int](($rb.Bottom - $rb.Top - $StripH) / 2)
    # 바탕색은 막대 바로 왼쪽 작업표시줄 한 점을 읽어 정한다(밝은/어두운 작업표시줄에 맞춰 글자색을 고르려고)
    try {
        $px = New-Object Drawing.Bitmap(1, 1)
        $pg = [Drawing.Graphics]::FromImage($px)
        $pg.CopyFromScreen(($rb.Left + $x - 4), ($rb.Top + 4), 0, 0, (New-Object Drawing.Size(1, 1)))
        $script:stripBack = $px.GetPixel(0, 0); $pg.Dispose(); $px.Dispose()
    } catch {}
    # 처음이거나 탐색기가 다시 시작돼 작업표시줄이 바뀌었으면(그때 막대 창도 함께 사라진다) 새로 만들어 붙인다
    if (-not $script:sw -or $script:sw.Handle -eq [IntPtr]::Zero -or $N::GetParent($script:sw.Handle) -ne $tb) {
        if ($script:sw -and $script:sw.Handle -ne [IntPtr]::Zero) { $script:sw.DestroyHandle() }
        $script:sw = New-StripWindow
        $h = $script:sw.Handle
        $script:sw.MinX = $minX; $script:sw.MaxX = $maxX; $script:sw.Y = $y
        $style = $N::GetWindowLongPtr($h, -16).ToInt64()
        $style = ($style -band -bnot 0x80000000L) -bor 0x40000000L -bor 0x04000000L   # WS_POPUP 빼고 WS_CHILD|WS_CLIPSIBLINGS
        [void]$N::SetWindowLongPtr($h, -16, [IntPtr]$style)
        [void]$N::SetParent($h, $tb)
        $script:stripParent = $tb
        [void]$N::SetWindowPos($h, [IntPtr]::Zero, $x, $y, $StripW, $StripH, 0x0010 -bor 0x0020)   # NOACTIVATE|FRAMECHANGED
        Update-Strip
        [void]$N::ShowWindow($h, 4)   # SW_SHOWNOACTIVATE
        return
    }
    $script:sw.MinX = $minX; $script:sw.MaxX = $maxX; $script:sw.Y = $y
    [void]$N::SetWindowPos($script:sw.Handle, [IntPtr]::Zero, $x, $y, $StripW, $StripH, 0x0010 -bor 0x0004)   # NOACTIVATE|NOZORDER
    Update-Strip
}

function Exit-App { $timer.Stop(); End-Ghost; if ($script:sw) { $script:sw.DestroyHandle() }; [Windows.Forms.Application]::Exit() }

if ($Snapshot) {
    $script:scale = 1.5; Start-Sleep -Milliseconds 1000; $script:cpu = [CpuRamWidget.Native]::CpuPercent()
    $bmp = New-Object Drawing.Bitmap([int]($BaseW * 1.5), [int]($BaseH * 1.5))
    $g = [Drawing.Graphics]::FromImage($bmp); Draw-Strip $g -Solid; $g.Dispose(); $bmp.Save($Snapshot); exit
}

function Try-Attach { try { Attach-Strip } catch { $_ | Out-File $errFile } }
$script:stripTick = 0
$timer = New-Object Windows.Forms.Timer -Property @{ Interval = 1000 }
$timer.Add_Tick({
    $cpu = [CpuRamWidget.Native]::CpuPercent(); $ram = [CpuRamWidget.Native]::RamPercent()
    if ($script:cpu -ne $cpu -or $script:ram -ne $ram) { $script:cpu = $cpu; $script:ram = $ram; Update-Strip }
    # 탐색기 재시작·해상도 변경에 대비해 10초마다 자리를 다시 맞춘다
    if (++$script:stripTick -ge 10) { $script:stripTick = 0; Try-Attach }
})
[void]$form.Handle
Try-Attach
$timer.Start()
[Windows.Forms.Application]::Run((New-Object Windows.Forms.ApplicationContext))
