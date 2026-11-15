param(
  [Parameter(Mandatory=$true)]
  [string]$HtmlPath,

  [Parameter(Mandatory=$true)]
  [string]$OneNoteUrl,

  [string]$PageTitle = "",

  [switch]$AllowPageReplacement,

  [double]$ClickXRatio = 0.58,
  [double]$ClickYRatio = 0.42
)

$ErrorActionPreference = 'Stop'

if (-not $AllowPageReplacement) {
  throw "Refusing page-body replacement without -AllowPageReplacement. Back up and verify the exact target page and obtain explicit approval before using this whole-page fallback; use native OneNote XML for incremental updates."
}

if (-not (Test-Path -LiteralPath $HtmlPath)) {
  throw "HtmlPath not found: $HtmlPath"
}

if (-not $PageTitle) {
  $m = [regex]::Match($OneNoteUrl, '#([^&]+)')
  if ($m.Success) {
    $PageTitle = [System.Uri]::UnescapeDataString($m.Groups[1].Value)
  }
}

if (-not $PageTitle) {
  throw "PageTitle is required when it cannot be inferred from the OneNote URL fragment."
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class Win32 {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int count);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);
}
public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
"@

function Get-ForegroundInfo {
  $h = [Win32]::GetForegroundWindow()
  $sb = New-Object System.Text.StringBuilder 512
  [Win32]::GetWindowText($h, $sb, $sb.Capacity) | Out-Null
  $pid32 = 0
  [Win32]::GetWindowThreadProcessId($h, [ref]$pid32) | Out-Null
  $p = $null
  try { $p = Get-Process -Id $pid32 -ErrorAction Stop } catch {}
  [pscustomobject]@{
    Handle = $h
    Pid = $pid32
    ProcessName = if ($p) { $p.ProcessName } else { "" }
    Title = $sb.ToString()
  }
}

function Assert-OneNoteForeground([string]$Step) {
  $fg = Get-ForegroundInfo
  if ($fg.ProcessName -notmatch '^ONENOTE$' -or $fg.Title -notlike "*$PageTitle*") {
    throw "Refusing $Step; foreground is Process='$($fg.ProcessName)' Title='$($fg.Title)' Pid=$($fg.Pid), not target OneNote page '$PageTitle'."
  }
}

function Activate-OneNoteTarget {
  Start-Process $OneNoteUrl
  Start-Sleep -Seconds 4
  $ws = New-Object -ComObject WScript.Shell

  for ($i = 0; $i -lt 20; $i++) {
    $p = Get-Process ONENOTE -ErrorAction SilentlyContinue |
      Where-Object { $_.MainWindowTitle -like "*$PageTitle*" } |
      Select-Object -First 1

    if ($p) {
      [Win32]::ShowWindow($p.MainWindowHandle, 9) | Out-Null
      [Win32]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
      [Win32]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
      [Win32]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
      $ws.AppActivate($p.Id) | Out-Null
      Start-Sleep -Milliseconds 500
      $fg = Get-ForegroundInfo
      if ($fg.ProcessName -eq 'ONENOTE' -and $fg.Title -like "*$PageTitle*") {
        return $p
      }
    }

    $ws.AppActivate("$PageTitle - OneNote") | Out-Null
    Start-Sleep -Milliseconds 500
  }

  $fg = Get-ForegroundInfo
  throw "Could not activate OneNote page '$PageTitle'. Foreground is Process='$($fg.ProcessName)' Title='$($fg.Title)'."
}

# Use Word as the HTML renderer because OneNote may treat raw CF_HTML as plain
# text. Word produces an Office-native table and preserves <a href> links.
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$doc = $word.Documents.Open($HtmlPath, $false, $true)
Start-Sleep -Seconds 1
$doc.Range().Copy()
Start-Sleep -Seconds 1
$doc.Close($false)
$word.Quit()
[System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null

$p = Activate-OneNoteTarget
$rect = New-Object RECT
[Win32]::GetWindowRect($p.MainWindowHandle, [ref]$rect) | Out-Null
$x = [int]($rect.Left + (($rect.Right - $rect.Left) * $ClickXRatio))
$y = [int]($rect.Top + (($rect.Bottom - $rect.Top) * $ClickYRatio))

[Win32]::SetCursorPos($x, $y) | Out-Null
Start-Sleep -Milliseconds 300
Assert-OneNoteForeground "mouse click"
[Win32]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
Start-Sleep -Milliseconds 100
[Win32]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
Start-Sleep -Milliseconds 700

Assert-OneNoteForeground "Ctrl+A"
[System.Windows.Forms.SendKeys]::SendWait('^a')
Start-Sleep -Milliseconds 350
# OneNote's first Ctrl+A can select only the current paragraph/table/outline.
# A second Ctrl+A expands the selection to all page-body content.
Assert-OneNoteForeground "second Ctrl+A"
[System.Windows.Forms.SendKeys]::SendWait('^a')
Start-Sleep -Milliseconds 700

Assert-OneNoteForeground "Delete"
[System.Windows.Forms.SendKeys]::SendWait('{DELETE}')
Start-Sleep -Milliseconds 700

Assert-OneNoteForeground "Ctrl+V"
[System.Windows.Forms.SendKeys]::SendWait('^v')
Start-Sleep -Seconds 8

$fg = Get-ForegroundInfo
Write-Output "Safely pasted Word-rendered HTML table into OneNote. Foreground after paste: Process='$($fg.ProcessName)' Title='$($fg.Title)'"
