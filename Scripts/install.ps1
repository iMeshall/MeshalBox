# MeshalBox launcher - https://github.com/iMeshall/MeshalBox (open source, MIT license)
# This file only downloads MeshalBox from its own GitHub repository and starts it. You can read all of it before running it.
# Run this in PowerShell (it downloads the latest MeshalBox, then opens it as Administrator):
#
#   irm https://raw.githubusercontent.com/iMeshall/MeshalBox/main/Scripts/install.ps1 | iex
#
# What it does: there is no loading window. The launcher asks on every start which commit is the newest (one tiny request to
# the repository itself, the same one "git" makes: it has no hourly limit; the "app" release and GitHub's API are the fallbacks).
# Only when it changed, the ready-made MeshalBox.zip from that release (or the repository ZIP as a fallback) is downloaded
# into %LOCALAPPDATA%\MeshalBox\app, then MeshalBox.ps1 is started
# with Administrator rights and does not wait for it: the MeshalBox window opens by itself as soon as it is ready, and
# its logos and the installed-apps scan finish in the background. Nothing else is installed.
# To download the whole repository again even when nothing changed, set $env:MESHALBOX_FORCE_UPDATE = '1' before running this script.

function Get-MeshalGitSha {
    param([string]$repo, [string]$branch, [string]$knownSha)   # a param block (not inline) so the function can be copied into the background runspace
    # The newest commit id of the branch, read from the repository's own list of branches - what "git" itself reads first.
    # Unlike api.github.com (60 requests per hour for one internet address, which many homes behind the same provider share)
    # it has no such limit. When that limit was reached, the old launcher said "offline" and kept starting the old copy.
    # Returns @{ Sha; Status } - Status: 'changed' / 'same' / 'failed'
    $res = @{ Sha = $null; Status = 'failed' }
    $resp = $null
    try {
        $req = [Net.HttpWebRequest]::Create("https://github.com/$repo.git/info/refs?service=git-upload-pack")
        $req.UserAgent = 'git/2.40 MeshalBox-launcher'
        $req.Timeout = 8000; $req.ReadWriteTimeout = 8000
        $resp = $req.GetResponse()
        $sr = New-Object IO.StreamReader($resp.GetResponseStream())
        try { $c = $sr.ReadToEnd() } finally { $sr.Close() }
        $m = [regex]::Match($c, '([0-9a-f]{40}) refs/heads/' + [regex]::Escape($branch) + '\s')
        if ($m.Success) {
            $res.Sha = $m.Groups[1].Value
            if ($res.Sha -eq $knownSha) { $res.Status = 'same' } else { $res.Status = 'changed' }
        }
    } catch { }
    finally { if ($resp) { try { $resp.Close() } catch { } } }
    return $res
}

function Get-MeshalReleaseSha {
    param([string]$repo, [string]$knownSha)   # a param block (not inline) so the function can be copied into the background runspace
    # The commit id of the ready-made download (the "app" release that GitHub builds on every change, see
    # .github/workflows/release.yml): a tiny file on GitHub's fast download network. Returns @{ Sha; Status } like below.
    $res = @{ Sha = $null; Status = 'failed' }
    $resp = $null
    try {
        $req = [Net.HttpWebRequest]::Create("https://github.com/$repo/releases/download/app/version.txt")
        $req.UserAgent = 'MeshalBox-launcher'
        $req.Timeout = 8000; $req.ReadWriteTimeout = 8000
        $resp = $req.GetResponse()
        $sr = New-Object IO.StreamReader($resp.GetResponseStream())
        try { $c = $sr.ReadToEnd().Trim() } finally { $sr.Close() }
        if ($c -match '^[0-9a-f]{40}$') {
            $res.Sha = $c
            if ($c -eq $knownSha) { $res.Status = 'same' } else { $res.Status = 'changed' }
        }
    } catch { }
    finally { if ($resp) { try { $resp.Close() } catch { } } }
    return $res
}

function Get-MeshalLatestSha {
    param([string]$repo, [string]$branch, [string]$etagFile, [string]$knownSha)   # a param block (not inline) so the function can be copied into the background runspace
    # The newest commit id of the branch: one tiny request on EVERY start (no 6-hour wait any more).
    # The answer's ETag is remembered: when nothing changed GitHub answers "304 Not Modified" with no body, and a 304 does not
    # count against GitHub's limit of 60 requests per hour for anonymous callers. Short timeout: an offline PC starts at once.
    # Returns @{ Sha; Status } - Status: 'changed' / 'same' / 'failed'
    $res = @{ Sha = $null; Status = 'failed' }
    $resp = $null
    try {
        $req = [Net.HttpWebRequest]::Create("https://api.github.com/repos/$repo/commits/$branch")
        $req.Accept = 'application/vnd.github.sha'
        $req.UserAgent = 'MeshalBox-launcher'
        $req.Timeout = 6000; $req.ReadWriteTimeout = 6000
        $etag = ''
        # the file holds "<commit id>`n<ETag>": the ETag is only sent when it belongs to the commit that is really on this PC
        # (if a download failed half-way, version.txt still names the old commit and GitHub is asked normally)
        try {
            if ($knownSha -and (Test-Path -LiteralPath $etagFile)) {
                $parts = @(([IO.File]::ReadAllText($etagFile)) -split "`n")
                if (($parts.Count -ge 2) -and ($parts[0].Trim() -eq $knownSha)) { $etag = $parts[1].Trim() }
            }
        } catch { $etag = '' }
        if ($etag) { $req.Headers['If-None-Match'] = $etag }
        try { $resp = $req.GetResponse() }
        catch [Net.WebException] { if ($_.Exception.Response) { $resp = $_.Exception.Response } else { throw } }
        $code = [int]$resp.StatusCode
        if (($code -eq 304) -and $knownSha) { $res.Sha = $knownSha; $res.Status = 'same'; return $res }
        if ($code -eq 200) {
            $sr = New-Object IO.StreamReader($resp.GetResponseStream())
            try { $c = $sr.ReadToEnd().Trim() } finally { $sr.Close() }
            if ($c -match '^[0-9a-f]{40}$') {
                $res.Sha = $c
                if ($c -eq $knownSha) { $res.Status = 'same' } else { $res.Status = 'changed' }
                try { $newTag = [string]$resp.Headers['ETag']; if ($newTag) { [IO.File]::WriteAllText($etagFile, ($c + "`n" + $newTag)) } } catch { }
            }
        }
    } catch { }
    finally { if ($resp) { try { $resp.Close() } catch { } } }
    return $res
}

# ---------------------------------------------------------------------------------------------------------------------------
# Console look: the MeshalBox logo in a colour gradient, then a framed list of the real start-up steps (each one gets a tick
# when it is done) and a gradient loading bar with the percentage and the time. Colours use the console's 24-bit colour codes
# when it supports them (Windows 10 / 11 console and Windows Terminal); an older console gets the same layout in plain colours.
# Windows Terminal also gets the finer characters (spinner, tick, eighth-blocks); the classic console keeps characters that
# every console font has.
# ---------------------------------------------------------------------------------------------------------------------------
# Smooth gradients need a console that really draws millions of colours: Windows Terminal does. The classic console
# (conhost) accepts the colour codes but rounds every colour to one of its 16, which breaks a gradient into blocks - so
# there the logo, the bar and the text use the console's own colours (clean, no broken gradient).
$script:MbFancy = [bool]$env:WT_SESSION
$script:MbVT = $false
try { $script:MbVT = $script:MbFancy -and [bool]$Host.UI.SupportsVirtualTerminal } catch { }
$script:MbE = [string][char]27
if ($script:MbFancy) {
    $script:MbOk = [string][char]0x2714; $script:MbBad = [string][char]0x2716; $script:MbDot = [string][char]0x2022
    $script:MbSpinSet = @(0x280B, 0x2819, 0x2839, 0x2838, 0x283C, 0x2834, 0x2826, 0x2827, 0x2807, 0x280F) | ForEach-Object { [string][char]$_ }
    $script:MbEighths = @('', [string][char]0x258F, [string][char]0x258E, [string][char]0x258D, [string][char]0x258C, [string][char]0x258B, [string][char]0x258A, [string][char]0x2589)
}
else {
    $script:MbOk = [string][char]0x221A; $script:MbBad = 'x'; $script:MbDot = [string][char]0x2022
    $script:MbSpinSet = @('|', '/', [string][char]0x2500, '\')
    $script:MbEighths = @('')
}
$script:MbFull = [string][char]0x2588; $script:MbShade = [string][char]0x2591
$script:MbH = [string][char]0x2500; $script:MbV = [string][char]0x2502
$script:MbTL = [string][char]0x256D; $script:MbTR = [string][char]0x256E; $script:MbBL = [string][char]0x2570; $script:MbBR = [string][char]0x256F
$script:MbML = [string][char]0x251C; $script:MbMR = [string][char]0x2524
$script:MbC1 = @(34, 211, 238); $script:MbC2 = @(168, 85, 247)          # gradient: cyan -> violet
$script:MbInner = 58                                                   # width inside the frame
$script:MbSteps = @(
    @{ Key = 'check';    Text = 'Checking for updates';                State = 'wait'; Note = '' },
    @{ Key = 'download'; Text = 'Downloading the latest version';      State = 'wait'; Note = '' },
    @{ Key = 'admin';    Text = 'Waiting for administrator permission'; State = 'wait'; Note = '' },
    @{ Key = 'apps';     Text = 'Loading the apps';                    State = 'wait'; Note = '' },
    @{ Key = 'scan';     Text = 'Checking installed apps';             State = 'wait'; Note = '' },
    @{ Key = 'window';   Text = 'Opening the window';                  State = 'wait'; Note = '' })
$script:MbPct = 0.0; $script:MbTop = -1; $script:MbSpin = 0
$script:MbSw = [Diagnostics.Stopwatch]::StartNew()

function Get-MbMix([double]$t) {
    if ($t -lt 0) { $t = 0 } elseif ($t -gt 1) { $t = 1 }
    return @([int]($script:MbC1[0] + ($script:MbC2[0] - $script:MbC1[0]) * $t), [int]($script:MbC1[1] + ($script:MbC2[1] - $script:MbC1[1]) * $t), [int]($script:MbC1[2] + ($script:MbC2[2] - $script:MbC1[2]) * $t))
}
# a piece of text in one colour: 24-bit colour code when the console has them, the nearest console colour otherwise
function Out-MbSeg([string]$text, $rgb, [string]$fallback) {
    if ($text.Length -eq 0) { return }
    if ($script:MbVT) { [Console]::Write($script:MbE + '[38;2;' + $rgb[0] + ';' + $rgb[1] + ';' + $rgb[2] + 'm' + $text) }
    else { Write-Host $text -NoNewline -ForegroundColor $fallback }
}
function Out-MbGrad([string]$text, [string]$fallback) {
    if (-not $script:MbVT) { Write-Host $text -NoNewline -ForegroundColor $fallback; return }
    $sb = New-Object Text.StringBuilder
    $n = [Math]::Max(1, $text.Length - 1)
    for ($i = 0; $i -lt $text.Length; $i++) {
        $ch = $text[$i]
        if ($ch -ne ' ') { $c = Get-MbMix ($i / $n); [void]$sb.Append($script:MbE + '[38;2;' + $c[0] + ';' + $c[1] + ';' + $c[2] + 'm') }
        [void]$sb.Append($ch)
    }
    [Console]::Write($sb.ToString())
}
function Out-MbEnd { if ($script:MbVT) { [Console]::Write($script:MbE + '[0m') }; Write-Host '' }

function Show-MbBanner {
    $logo = @(
        '███╗   ███╗███████╗███████╗██╗  ██╗ █████╗ ██╗     ██████╗  ██████╗ ██╗  ██╗',
        '████╗ ████║██╔════╝██╔════╝██║  ██║██╔══██╗██║     ██╔══██╗██╔═══██╗╚██╗██╔╝',
        '██╔████╔██║█████╗  ███████╗███████║███████║██║     ██████╔╝██║   ██║ ╚███╔╝ ',
        '██║╚██╔╝██║██╔══╝  ╚════██║██╔══██║██╔══██║██║     ██╔══██╗██║   ██║ ██╔██╗ ',
        '██║ ╚═╝ ██║███████╗███████║██║  ██║██║  ██║███████╗██████╔╝╚██████╔╝██╔╝ ██╗',
        '╚═╝     ╚═╝╚══════╝╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚══════╝╚═════╝  ╚═════╝ ╚═╝  ╚═╝')
    $w = 120; try { $w = [Console]::WindowWidth } catch { }
    Write-Host ''
    if ($w -ge 82) { foreach ($l in $logo) { [Console]::Write('  '); Out-MbGrad $l 'Cyan'; Out-MbEnd } }
    else { [Console]::Write('  '); Out-MbGrad 'M E S H A L B O X' 'Cyan'; Out-MbEnd }
    Write-Host ''
    [Console]::Write('  ')
    Out-MbSeg 'Install hundreds of apps in one click' @(156, 163, 175) 'Gray'
    Out-MbSeg ('   ' + [char]0x00B7 + '   ') @(75, 85, 99) 'DarkGray'
    Out-MbSeg 'github.com/iMeshall/MeshalBox' @(107, 114, 128) 'DarkGray'
    Out-MbEnd
    Write-Host ''
}

function Set-MbStep([string]$key, [string]$state, [string]$note = '') {
    foreach ($s in $script:MbSteps) { if ($s.Key -eq $key) { $s.State = $state; if ($PSBoundParameters.ContainsKey('note')) { $s.Note = $note } } }
}
function Set-MbPct([double]$p) { if ($p -gt $script:MbPct) { $script:MbPct = [Math]::Min(100.0, $p) } }

# the frame is redrawn in place (same rows every time), so nothing scrolls and nothing flickers
function Show-MbFrame {
    $frameCol = @(55, 65, 81)
    try {
        if ($script:MbTop -lt 0) { $script:MbTop = [Console]::CursorTop }
        [Console]::SetCursorPosition(0, $script:MbTop)
    } catch { }
    $in = $script:MbInner
    [Console]::Write('  '); Out-MbSeg ($script:MbTL + ($script:MbH * $in) + $script:MbTR) $frameCol 'DarkGray'; Out-MbEnd
    $script:MbSpin++
    foreach ($s in $script:MbSteps) {
        switch ($s.State) {
            'ok'   { $ico = $script:MbOk;  $ic = @(52, 211, 153);  $icF = 'Green';    $tc = @(229, 231, 235); $tcF = 'White' }
            'skip' { $ico = $script:MbOk;  $ic = @(52, 211, 153);  $icF = 'Green';    $tc = @(156, 163, 175); $tcF = 'Gray' }
            'run'  { $ico = $script:MbSpinSet[$script:MbSpin % $script:MbSpinSet.Count]; $ic = @(34, 211, 238); $icF = 'Cyan'; $tc = @(229, 231, 235); $tcF = 'White' }
            'fail' { $ico = $script:MbBad; $ic = @(248, 113, 113); $icF = 'Red';      $tc = @(248, 113, 113); $tcF = 'Red' }
            default { $ico = $script:MbDot; $ic = @(75, 85, 99);   $icF = 'DarkGray'; $tc = @(107, 114, 128); $tcF = 'DarkGray' }
        }
        $note = [string]$s.Note
        $room = $in - 5 - $note.Length                                     # icon + two spaces (the tick is drawn a little wide)
        $txt = [string]$s.Text; if ($txt.Length -gt $room) { $txt = $txt.Substring(0, $room) }
        [Console]::Write('  '); Out-MbSeg ($script:MbV + ' ') $frameCol 'DarkGray'
        Out-MbSeg $ico $ic $icF
        Out-MbSeg ('  ' + $txt.PadRight($room)) $tc $tcF
        Out-MbSeg $note @(107, 114, 128) 'DarkGray'
        Out-MbSeg (' ' + $script:MbV) $frameCol 'DarkGray'; Out-MbEnd
    }
    [Console]::Write('  '); Out-MbSeg ($script:MbML + ($script:MbH * $in) + $script:MbMR) $frameCol 'DarkGray'; Out-MbEnd
    # the bar: 44 cells, coloured cyan -> violet along its length, eighth-blocks for a smooth front edge where the font has them
    $bw = 44
    $f = $script:MbPct / 100.0 * $bw
    $full = [int][Math]::Floor($f)
    $part = ''
    if (($full -lt $bw) -and ($script:MbEighths.Count -gt 1)) { $part = $script:MbEighths[[int][Math]::Floor(($f - $full) * 8)] }
    $bar = ($script:MbFull * $full) + $part
    $rest = $bw - $bar.Length
    [Console]::Write('  '); Out-MbSeg ($script:MbV + ' ') $frameCol 'DarkGray'
    Out-MbGrad $bar 'Cyan'
    Out-MbSeg ($script:MbShade * $rest) @(38, 42, 51) 'DarkGray'
    Out-MbSeg (' ' + ('{0,3}' -f [int]$script:MbPct) + '%') @(229, 231, 235) 'White'
    Out-MbSeg (('{0,6:N1}' -f $script:MbSw.Elapsed.TotalSeconds) + 's') @(107, 114, 128) 'DarkGray'
    Out-MbSeg (' ' + $script:MbV) $frameCol 'DarkGray'; Out-MbEnd
    [Console]::Write('  '); Out-MbSeg ($script:MbBL + ($script:MbH * $in) + $script:MbBR) $frameCol 'DarkGray'; Out-MbEnd
}
# Runs slow work (a network request, the download, the unzip, the Administrator prompt) in a background runspace while this
# console keeps redrawing the frame, so the spinner turns and the bar creeps forward instead of freezing until the work ends.
# Errors thrown by the work are thrown again here, so the callers' try / catch work exactly as before.
function Invoke-MbBusy([string]$code, [object[]]$argList = @(), [double]$toPct = -1, $progress = $null) {
    $ps = [PowerShell]::Create()
    try {
        [void]$ps.AddScript($code)
        foreach ($a in $argList) { [void]$ps.AddArgument($a) }
        $h = $ps.BeginInvoke()
        $from = $script:MbPct; $t0 = [Diagnostics.Stopwatch]::StartNew()
        while (-not $h.IsCompleted) {
            if ($progress -and ($progress.Done -gt 0)) {
                # a download: the note shows what really arrived and how fast, and the bar follows the bytes
                $done = [double]$progress.Done; $total = [double]$progress.Total
                $kbs = [int]($done / 1024 / [Math]::Max(0.5, $t0.Elapsed.TotalSeconds))
                if ($kbs -ge 1024) { $spd = ('{0:N1} MB/s' -f ($kbs / 1024.0)) } else { $spd = ([string]$kbs + ' KB/s') }
                if ($total -gt 0) {
                    $note = ('{0:N1} / {1:N1} MB  {2}' -f ($done / 1MB), ($total / 1MB), $spd)
                    if ($toPct -gt $from) { Set-MbPct ($from + ($toPct - $from) * [Math]::Min(1.0, $done / $total)) }
                } else { $note = ('{0:N1} MB  {1}' -f ($done / 1MB), $spd) }
                if (($t0.Elapsed.TotalSeconds -gt 15) -and ($kbs -lt 100)) { $note = $note + '  slow' }
                Set-MbStep 'download' 'run' $note
            }
            elseif ($toPct -gt $script:MbPct) { Set-MbPct ($script:MbPct + [Math]::Max(0.05, ($toPct - $script:MbPct) * 0.03)) }
            try { Show-MbFrame } catch { }
            Start-Sleep -Milliseconds 90
        }
        try { $out = $ps.EndInvoke($h) }
        catch { $e = $_.Exception; while (($e -is [Management.Automation.MethodInvocationException]) -and $e.InnerException) { $e = $e.InnerException }; throw $e }
        if ($ps.Streams.Error.Count -gt 0) { throw $ps.Streams.Error[0].Exception }
        return $out
    }
    finally { $ps.Dispose() }
}
# a message under the frame (errors, "ready", goodbye)
function Write-MbLine([string]$text, $rgb, [string]$fallback) {
    [Console]::Write('  '); Out-MbSeg $text $rgb $fallback; Out-MbEnd
}

function Show-MeshalLoadingBar($proc, [string]$statusFile) {
    # Steps 4 and 5 of the frame, until the MeshalBox window is on the screen. MeshalBox writes its start-up step to
    # $statusFile (start -> types -> catalog -> window -> scan -> ready); inside a step the bar keeps creeping forward slowly,
    # so it never looks frozen, but it only reaches the next step's mark when MeshalBox really gets there.
    $marks = @{ '' = @(50, 56); 'start' = @(56, 62); 'types' = @(62, 74); 'catalog' = @(74, 84); 'window' = @(84, 88); 'scan' = @(88, 99); 'ready' = @(100, 100) }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    Set-MbStep 'apps' 'run'
    while ($true) {
        $step = ''
        try { if (Test-Path -LiteralPath $statusFile) { $step = ([IO.File]::ReadAllText($statusFile)).Trim() } } catch { }
        if (-not $marks.ContainsKey($step)) { $step = '' }
        $lo = [double]$marks[$step][0]; $hi = [double]$marks[$step][1]
        if ($script:MbPct -lt $lo) { $script:MbPct = $lo }
        elseif ($script:MbPct -lt ($hi - 1)) { $script:MbPct += [Math]::Max(0.15, ($hi - 1 - $script:MbPct) * 0.06) }   # slow down near the step's end
        if (@('window', 'scan', 'ready') -contains $step) { Set-MbStep 'apps' 'ok'; Set-MbStep 'scan' 'run' }
        $done = ($step -eq 'ready')
        if ($done) { $script:MbPct = 100; Set-MbStep 'scan' 'ok'; Set-MbStep 'window' 'ok' }
        Show-MbFrame
        if ($done) { break }
        $exited = $false
        try { if ($proc -and $proc.HasExited) { $exited = $true } } catch { }
        if ($exited) { if ($step -eq 'scan') { Set-MbStep 'scan' 'fail' } else { Set-MbStep 'apps' 'fail' }; Show-MbFrame; Write-Host ''; Write-MbLine 'MeshalBox stopped while starting.' @(251, 191, 36) 'Yellow'; return $false }
        if ($sw.Elapsed.TotalSeconds -gt 90) { Set-MbStep 'apps' 'ok'; Set-MbStep 'scan' 'ok'; Set-MbStep 'window' 'ok'; Show-MbFrame; break }   # never keep the console busy forever
        Start-Sleep -Milliseconds 90
    }
    try { Remove-Item -LiteralPath $statusFile -Force -ErrorAction SilentlyContinue } catch { }
    return $true
}

function Invoke-MeshalBoxLauncher {
    # how long each part takes: MeshalBox writes it to its own log (only times)
    $t0 = [DateTime]::UtcNow; $msCheck = 0.0; $msDown = 0.0; $swL = [Diagnostics.Stopwatch]::StartNew()
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'

    $repo   = 'iMeshall/MeshalBox'
    $branch = 'main'

    if ($env:OS -ne 'Windows_NT') {
        Write-Host 'MeshalBox only runs on Windows 10 / 11.' -ForegroundColor Red
        return
    }
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

    # The console text is English on purpose: older consoles do not draw Arabic correctly.

    # Use the full (long) path of the profile folder: %TEMP% can be an 8.3 short path like C:\Users\5207~1
    # when the user name has Arabic / special characters, and that breaks Remove-Item and Expand-Archive.
    $local = [Environment]::GetFolderPath('LocalApplicationData')
    if (-not $local) { $local = $env:LOCALAPPDATA }
    $appDir = Join-Path $local 'MeshalBox\app'
    $script = Join-Path $appDir 'MeshalBox.ps1'
    $work   = Join-Path $local ('MeshalBox\tmp_' + [guid]::NewGuid().ToString('N'))
    $verFile = Join-Path $appDir 'version.txt'

    # GitHub is asked on EVERY start which commit is the newest (one tiny request, see Get-MeshalGitSha).
    # It used to be asked only once every 6 hours (lastcheck.txt), so a change pushed to GitHub reached the PC up to 6 hours late.
    # The copy on the PC is replaced only when GitHub reports a different commit than the one in version.txt.
    $checkFile = Join-Path $appDir 'lastcheck.txt'
    $etagFile  = Join-Path $appDir 'version.etag'
    try { if (Test-Path -LiteralPath $checkFile) { Remove-Item -LiteralPath $checkFile -Force -ErrorAction SilentlyContinue } } catch { }   # left by the old launcher

    $haveCopy = $false
    $knownSha = ''
    try {
        $haveCopy = (Test-Path -LiteralPath $script) -and (Test-Path -LiteralPath (Join-Path $appDir 'applications.json'))
        if ($haveCopy -and (Test-Path -LiteralPath $verFile)) { $knownSha = ([IO.File]::ReadAllText($verFile)).Trim() }
    } catch { $knownSha = '' }

    Set-MbStep 'check' 'run'; Set-MbPct 2; Show-MbFrame
    # the repository itself says which commit is the newest; the "app" release, then GitHub's API, only if it cannot be asked
    $fromRelease = $false
    $chk = $null
    $relCode = "function Get-MeshalReleaseSha {`n" + ${function:Get-MeshalReleaseSha}.ToString() + "`n}`nGet-MeshalReleaseSha @args"
    $gitCode = "function Get-MeshalGitSha {`n" + ${function:Get-MeshalGitSha}.ToString() + "`n}`nGet-MeshalGitSha @args"
    try { $chk = Invoke-MbBusy $gitCode @($repo, $branch, $knownSha) 6 | Select-Object -First 1 } catch { }
    if (($chk -is [hashtable]) -and ($chk.Status -ne 'failed')) {
        # something new: the ready-made ZIP of the "app" release is faster, but only when it was built from this very commit
        if (($chk.Status -ne 'same') -or $env:MESHALBOX_FORCE_UPDATE) {
            try { $rel = Invoke-MbBusy $relCode @($repo, $knownSha) 9 | Select-Object -First 1; if (($rel -is [hashtable]) -and $rel.Sha -and ($rel.Sha -eq $chk.Sha)) { $fromRelease = $true } } catch { }
        }
    }
    else {
        try { $chk = Invoke-MbBusy $relCode @($repo, $knownSha) 9 | Select-Object -First 1 } catch { }
        if (($chk -is [hashtable]) -and ($chk.Status -ne 'failed')) { $fromRelease = $true }
    }
    if ((-not ($chk -is [hashtable])) -or ($chk.Status -eq 'failed')) {
        $chkCode = "function Get-MeshalLatestSha {`n" + ${function:Get-MeshalLatestSha}.ToString() + "`n}`nGet-MeshalLatestSha @args"
        try { $chk = Invoke-MbBusy $chkCode @($repo, $branch, $etagFile, $knownSha) 9 | Select-Object -First 1 } catch { }
    }
    if (-not ($chk -is [hashtable])) { $chk = @{ Sha = $null; Status = 'failed' } }
    $sha = $chk.Sha
    $upToDate = $false
    $shortSha = ''; if ($sha) { $shortSha = $sha.Substring(0, 7) }
    if ($haveCopy -and ($chk.Status -eq 'same') -and (-not $env:MESHALBOX_FORCE_UPDATE)) { $upToDate = $true; Set-MbStep 'check' 'ok' 'up to date' }
    elseif ($haveCopy -and ($chk.Status -eq 'failed')) {
        # GitHub could not be asked (offline / request limit): start the copy that is already on this PC instead of
        # downloading the whole repository blindly on every start
        Set-MbStep 'check' 'ok' 'offline - using saved copy'
        $upToDate = $true
    }
    else { Set-MbStep 'check' 'ok' 'new version' }
    $msCheck = $swL.Elapsed.TotalMilliseconds
    Set-MbPct 10
    if ($upToDate) { Set-MbStep 'download' 'skip' 'not needed'; Set-MbPct 40 }
    Show-MbFrame

    if (-not $upToDate) {
    Set-MbStep 'download' 'run'; Set-MbPct 14; Show-MbFrame
    try {
        New-Item -ItemType Directory -Path $work -Force | Out-Null
        $zip = Join-Path $work 'src.zip'
        # the archive of the EXACT commit GitHub just reported (a branch archive can be served from a cache a little behind)
        if ($sha) { $zipUrl = "https://github.com/$repo/archive/$sha.zip" } else { $zipUrl = "https://github.com/$repo/archive/refs/heads/$branch.zip" }
        # read in pieces, so the frame can show the megabytes that arrived and the speed
        $dlCode = @'
param($u, $z, $p)
$ErrorActionPreference = 'Stop'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
$req = [Net.HttpWebRequest]::Create($u)
$req.UserAgent = 'MeshalBox-launcher'
$req.Timeout = 30000; $req.ReadWriteTimeout = 60000
$resp = $req.GetResponse()
try {
    $p.Total = [long]$resp.ContentLength
    $in = $resp.GetResponseStream()
    $out = [IO.File]::Create($z)
    try {
        $buf = New-Object byte[] 65536
        while (($n = $in.Read($buf, 0, $buf.Length)) -gt 0) { $out.Write($buf, 0, $n); $p.Done = [long]$p.Done + $n }
    } finally { $out.Close(); $in.Close() }
} finally { $resp.Close() }
'@
        $got = $false
        if ($fromRelease) {
            # the ready-made ZIP from GitHub's fast download network (built by .github/workflows/release.yml)
            $prog = [hashtable]::Synchronized(@{ Done = [long]0; Total = [long]-1 })
            try { $null = Invoke-MbBusy $dlCode @("https://github.com/$repo/releases/download/app/MeshalBox.zip", $zip, $prog) 32 $prog; $got = $true }
            catch { try { if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force } } catch { } }
        }
        if (-not $got) {
            $prog = [hashtable]::Synchronized(@{ Done = [long]0; Total = [long]-1 })
            $null = Invoke-MbBusy $dlCode @($zipUrl, $zip, $prog) 32 $prog
        }
        # unpacked with .NET's own ZIP reader: on some PCs the Expand-Archive command exists but its module
        # (Microsoft.PowerShell.Archive) cannot be loaded. Expand-Archive is only the fallback.
        $unzipCode = @'
param($z, $w)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
# (the ZIP itself sits in this folder, so the folder is not emptied first)
# three ways, one after another; if all fail, the message names the reason of each (not "check your internet")
$why = @()
try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($z, $w)
    return
} catch { $why += ('.NET: ' + $_.Exception.Message) }
try { Expand-Archive -LiteralPath $z -DestinationPath $w -Force; return } catch { $why += ('Expand-Archive: ' + $_.Exception.Message) }
try {
    # Windows' own ZIP folder support (Explorer), no PowerShell module needed. 0x14 = no dialogs, overwrite
    $sh = New-Object -ComObject Shell.Application
    $src = $sh.NameSpace([string]$z); $dst = $sh.NameSpace([string]$w)
    if (($null -eq $src) -or ($null -eq $dst)) { throw 'the ZIP could not be opened' }
    $dst.CopyHere($src.Items(), 0x14)
    $t = [Diagnostics.Stopwatch]::StartNew()
    while ((-not (Get-ChildItem -LiteralPath $w -Recurse -File -Filter 'MeshalBox.ps1' -ErrorAction SilentlyContinue)) -and ($t.Elapsed.TotalSeconds -lt 60)) { Start-Sleep -Milliseconds 300 }
    Start-Sleep -Milliseconds 800
    if (Get-ChildItem -LiteralPath $w -Recurse -File -Filter 'MeshalBox.ps1' -ErrorAction SilentlyContinue) { return }
    throw 'nothing was unpacked'
} catch { $why += ('Shell: ' + $_.Exception.Message) }
throw ('Could not unpack the download. ' + ($why -join ' | '))
'@
        $null = Invoke-MbBusy $unzipCode @($zip, $work) 37

        # the app files may sit in the repository root or in a sub-folder: the folder that holds MeshalBox.ps1 is the source
        $found = Get-ChildItem -LiteralPath $work -Recurse -File -Filter 'MeshalBox.ps1' | Select-Object -First 1
        if (-not $found) { throw 'The download is missing MeshalBox.ps1 or applications.json.' }
        $src = $found.Directory
        $srcScript = $found.FullName
        try {
            $vIn = Join-Path $src.FullName 'version.txt'
            if (Test-Path -LiteralPath $vIn) { $vt = ([IO.File]::ReadAllText($vIn)).Trim(); if ($vt -match '^[0-9a-f]{40}$') { $sha = $vt; $shortSha = $sha.Substring(0, 7) } }
        } catch { }
        # applications.json / vendors.json may sit next to the script or inside a Data\ sub-folder: search the whole download
        $catFile = Get-ChildItem -LiteralPath $work -Recurse -File -Filter 'applications.json' | Select-Object -First 1
        if (-not $catFile) { throw 'The download is missing applications.json.' }
        $srcCatalog = $catFile.FullName
        # make sure the catalog is valid before replacing the working copy
        $catText = Get-Content -LiteralPath $srcCatalog -Raw -Encoding UTF8
        try { $null = $catText | ConvertFrom-Json }
        catch {
            $head = $catText.Substring(0, [Math]::Min(60, $catText.Length)) -replace '\s+', ' '
            throw ('applications.json on GitHub is not valid JSON. It starts with: "' + $head + '"')
        }

        New-Item -ItemType Directory -Path $appDir -Force | Out-Null
        # Windows PowerShell 5.1 needs UTF-8 WITH BOM to read the Arabic text correctly
        $text = [IO.File]::ReadAllText($srcScript, [Text.Encoding]::UTF8)
        [IO.File]::WriteAllText($script, $text, (New-Object Text.UTF8Encoding($true)))
        Copy-Item -LiteralPath $srcCatalog -Destination (Join-Path $appDir 'applications.json') -Force
        # official maker drivers list (optional file)
        $vendFile = Get-ChildItem -LiteralPath $work -Recurse -File -Filter 'vendors.json' | Select-Object -First 1
        if ($vendFile) { Copy-Item -LiteralPath $vendFile.FullName -Destination (Join-Path $appDir 'vendors.json') -Force }
        # ready-made profiles (optional file)
        $profFile = Get-ChildItem -LiteralPath $work -Recurse -File -Filter 'profiles.json' | Select-Object -First 1
        if ($profFile) { Copy-Item -LiteralPath $profFile.FullName -Destination (Join-Path $appDir 'profiles.json') -Force }
        # device fingerprints for the fingerprint engine (optional file)
        $fpFile = Get-ChildItem -LiteralPath $work -Recurse -File -Filter 'fingerprints.json' | Select-Object -First 1
        if ($fpFile) { Copy-Item -LiteralPath $fpFile.FullName -Destination (Join-Path $appDir 'fingerprints.json') -Force }

        $logosOld = Join-Path $appDir 'logos'
        $logosDir = Get-ChildItem -LiteralPath $work -Recurse -Directory -Filter 'logos' | Select-Object -First 1
        if ($logosDir) {
            # a logo that is in use (MeshalBox still open) must not stop the update: the rest is copied over it
            try { if (Test-Path -LiteralPath $logosOld) { Remove-Item -LiteralPath $logosOld -Recurse -Force } } catch { }
            New-Item -ItemType Directory -Path $logosOld -Force | Out-Null
            Get-ChildItem -LiteralPath $logosDir.FullName -File | Copy-Item -Destination $logosOld -Force -ErrorAction SilentlyContinue
        }
        Get-ChildItem -LiteralPath $appDir -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
        # remember which version is installed (a missing id simply means "download again next time")
        try { if ($sha) { [IO.File]::WriteAllText($verFile, $sha) } elseif (Test-Path -LiteralPath $verFile) { Remove-Item -LiteralPath $verFile -Force } } catch { }
        $dlNote = 'done'; if ($shortSha) { $dlNote = 'build ' + $shortSha }
        Set-MbStep 'download' 'ok' $dlNote; Set-MbPct 40; Show-MbFrame
    }
    catch {
        if ((Test-Path -LiteralPath $script) -and (Test-Path -LiteralPath (Join-Path $appDir 'applications.json'))) {
            Set-MbStep 'download' 'skip' 'using saved copy'; Set-MbPct 40; Show-MbFrame
        }
        else {
            Set-MbStep 'download' 'fail' 'failed'; Show-MbFrame
            Write-Host ''
            $em = [string]$_.Exception.Message
            Write-MbLine ('Could not download MeshalBox: ' + $em) @(248, 113, 113) 'Red'
            if ($em -notmatch 'unpack') { Write-MbLine 'Check your internet connection and try again.' @(248, 113, 113) 'Red' }
            return
        }
    }
    finally {
        try { if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue } } catch { }
    }
    }

    $msDown = $swL.Elapsed.TotalMilliseconds - $msCheck
    try { [IO.File]::WriteAllText((Join-Path $appDir 'launch.times'), ('{0}|{1}|{2}' -f $t0.Ticks, [long]$msCheck, [long]$msDown)) } catch { }
    # start it with Windows PowerShell 5.1 (STA, no console window), as Administrator. The window style is Hidden only so that
    # no empty console window stays behind MeshalBox's own window. RemoteSigned (not Bypass): the downloaded files were
    # unblocked above, so they run as local files.
    # No -SignalFile: MeshalBox opens its window by itself as soon as it is ready (it does not hide it while logos and the scan load).
    $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $psExe)) { $psExe = (Get-Process -Id $PID).Path }
    # MeshalBox writes each start-up step to this file; the console shows them as a loading bar
    $statusFile = Join-Path $appDir 'startup.status'
    try { if (Test-Path -LiteralPath $statusFile) { Remove-Item -LiteralPath $statusFile -Force -ErrorAction SilentlyContinue } } catch { }
    $argLine = '-NoProfile -ExecutionPolicy RemoteSigned -STA -WindowStyle Hidden -File "{0}" -NoUpdateCheck -StatusFile "{1}"' -f $script, $statusFile
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $proc = $null
    Set-MbStep 'admin' 'run'; Set-MbPct 42; Show-MbFrame
    try {
        # in the background too: the Administrator prompt can stay open for a while and the spinner keeps turning
        $proc = Invoke-MbBusy 'param($exe, $a, $adm) $ErrorActionPreference = ''Stop''; if ($adm) { Start-Process -FilePath $exe -ArgumentList $a -PassThru } else { Start-Process -FilePath $exe -ArgumentList $a -Verb RunAs -PassThru }' @($psExe, $argLine, $isAdmin) 48 | Select-Object -First 1
        if (-not $proc) { throw 'MeshalBox did not start.' }
    }
    catch {
        Set-MbStep 'admin' 'fail' 'not granted'; Show-MbFrame
        Write-Host ''
        Write-MbLine 'Administrator permission was not granted, so MeshalBox did not start.' @(251, 191, 36) 'Yellow'
        return
    }
    $admNote = 'granted'; if ($isAdmin) { $admNote = 'already admin' }
    Set-MbStep 'admin' 'ok' $admNote; Set-MbPct 50; Show-MbFrame
    $started = Show-MeshalLoadingBar $proc $statusFile
    Write-Host ''
    if (-not $started) {
        # MeshalBox did not reach its window: this console stays, so the message can be read
        try { [Console]::CursorVisible = $true } catch { }
        Write-MbLine 'Press Enter to close this window.' @(107, 114, 128) 'DarkGray'
        try { [void][Console]::ReadLine() } catch { }
        return
    }
    [Console]::Write('  '); Out-MbSeg ($script:MbOk + '  MeshalBox is ready') @(52, 211, 153) 'Green'; Out-MbSeg ('  ' + [char]0x2014 + '  this window closes now.') @(107, 114, 128) 'DarkGray'; Out-MbEnd
    # MeshalBox runs in its own process: the console is no longer needed, it closes (after the clean-up in Start-MeshalBoxLauncher)
    Start-Sleep -Milliseconds 1200
    $script:MbCloseConsole = $true
}

# The classic console (and Windows PowerShell's window) has "Quick Edit": one mouse click starts a text selection and PAUSES
# the program until Enter / Esc - the spinner and MeshalBox's start-up then look frozen. It is switched off for this window
# while MeshalBox starts, and put back as it was at the end. (Windows Terminal has no such pause: nothing changes there.)
# The Windows functions are declared at run time without compiling (Add-Type would add 1-2 s to every start).
function Get-MbConsoleApi {
    if ($script:MbConApi) { return $script:MbConApi }
    $ab = [AppDomain]::CurrentDomain.DefineDynamicAssembly((New-Object Reflection.AssemblyName 'MbConsoleApi'), [Reflection.Emit.AssemblyBuilderAccess]::Run)
    $tb = $ab.DefineDynamicModule('MbConsoleApi').DefineType('MbConsoleApi.K32', 'Public, Class')
    foreach ($d in @(@('GetStdHandle', [IntPtr], @([int])), @('GetConsoleMode', [bool], @([IntPtr], [uint32].MakeByRefType())), @('SetConsoleMode', [bool], @([IntPtr], [uint32])))) {
        $m = $tb.DefinePInvokeMethod($d[0], 'kernel32.dll', [Reflection.MethodAttributes]'Public, Static, PinvokeImpl', [Reflection.CallingConventions]::Standard,
            $d[1], [Type[]]$d[2], [Runtime.InteropServices.CallingConvention]::Winapi, [Runtime.InteropServices.CharSet]::Auto)
        $m.SetImplementationFlags([Reflection.MethodImplAttributes]::PreserveSig)
    }
    $script:MbConApi = $tb.CreateType()
    return $script:MbConApi
}
function Disable-MbQuickEdit {
    try {
        $k = Get-MbConsoleApi
        $h = $k::GetStdHandle(-10)                                        # the console's input
        $mode = [uint32]0
        if ($k::GetConsoleMode($h, [ref]$mode)) {
            $script:MbConMode = $mode
            $new = [uint32]$mode
            if (($new -band 0x40) -ne 0) { $new = [uint32]($new - 0x40) }    # no Quick Edit (0x40)
            if (($new -band 0x80) -eq 0) { $new = [uint32]($new + 0x80) }    # 0x80: makes Windows apply that flag
            if ($new -ne $mode) { [void]$k::SetConsoleMode($h, $new) }
        }
    } catch { }
}
function Restore-MbQuickEdit {
    try {
        if ($null -eq $script:MbConMode) { return }
        $k = Get-MbConsoleApi
        [void]$k::SetConsoleMode($k::GetStdHandle(-10), [uint32]$script:MbConMode)
    } catch { }
}

function Start-MeshalBoxLauncher {
    $script:MbCloseConsole = $false
    # the banner uses block characters: switch the console to UTF-8 while we run, then restore it
    $prevEnc = $null
    try { $prevEnc = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
    # clear the console first (the 'irm ... | iex' line) so only MeshalBox messages are shown
    try { Clear-Host } catch { }
    # some hosts (Windows Terminal) keep the old lines in the scroll-back: also clear the screen and the scroll-back with VT codes
    try { [Console]::Write(([string][char]27) + '[2J' + ([string][char]27) + '[3J' + ([string][char]27) + '[H') } catch { }
    try { [Console]::CursorVisible = $false } catch { }
    Disable-MbQuickEdit
    try { Show-MbBanner } catch { }
    try { Invoke-MeshalBoxLauncher }
    finally {
        try { if ($script:MbVT) { [Console]::Write($script:MbE + '[0m') } } catch { }
        try { [Console]::CursorVisible = $true } catch { }
        try { if ($prevEnc) { [Console]::OutputEncoding = $prevEnc } } catch { }
        Restore-MbQuickEdit
    }
    # MeshalBox is on the screen: close this console window (Windows Terminal closes the tab)
    if ($script:MbCloseConsole) { [Environment]::Exit(0) }
}

Start-MeshalBoxLauncher
