# MeshalBox launcher
# Run this in PowerShell (it downloads the latest MeshalBox, then opens it as Administrator):
#
#   irm https://raw.githubusercontent.com/iMeshall/MeshalBox/main/Scripts/install.ps1 | iex
#
# What it does: there is no loading window. The launcher asks GitHub on every start which commit is the newest (one tiny
# request; the repository ZIP is downloaded only when it changed) into %LOCALAPPDATA%\MeshalBox\app, then starts MeshalBox.ps1
# with Administrator rights and does not wait for it: the MeshalBox window opens by itself as soon as it is ready, and
# its logos and the installed-apps scan finish in the background. Nothing else is installed.
# To download the whole repository again even when nothing changed, set $env:MESHALBOX_FORCE_UPDATE = '1' before running this script.

# ---- loading window (own thread, so it keeps animating while the launcher works) ----
$script:MbSplashScript = {
    param($sync)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="380" Height="190" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="NoResize" WindowStartupLocation="CenterScreen" Topmost="True" ShowInTaskbar="True" Title="MeshalBox">
  <Border CornerRadius="18" Background="#FF1A1113" BorderBrush="#FF3B2528" BorderThickness="1" Margin="14">
    <Border.Effect><DropShadowEffect BlurRadius="22" ShadowDepth="0" Opacity="0.55" Color="Black"/></Border.Effect>
    <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
      <Grid Width="50" Height="50" HorizontalAlignment="Center" Margin="0,0,0,14">
        <Ellipse Stroke="#33FFFFFF" StrokeThickness="4"/>
        <Ellipse x:Name="spin" Stroke="#FFE5484D" StrokeThickness="4" StrokeDashArray="8 25" StrokeDashCap="Round" RenderTransformOrigin="0.5,0.5">
          <Ellipse.RenderTransform><RotateTransform x:Name="rot" Angle="0"/></Ellipse.RenderTransform>
        </Ellipse>
      </Grid>
      <TextBlock Text="MeshalBox" Foreground="#FFFFFFFF" FontSize="22" FontWeight="SemiBold" FontFamily="Segoe UI" HorizontalAlignment="Center"/>
      <TextBlock x:Name="txt" Text="" Foreground="#FFCDBFC1" FontSize="13" FontFamily="Segoe UI" HorizontalAlignment="Center" Margin="0,8,0,0" TextAlignment="Center"/>
    </StackPanel>
  </Border>
</Window>
'@
    $w = [Windows.Markup.XamlReader]::Parse($xaml)
    $txt = $w.FindName('txt'); $rot = $w.FindName('rot')
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation(0, 360, [TimeSpan]::FromSeconds(1.1))
    $anim.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $rot.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $anim)
    $w.Add_MouseLeftButtonDown({ try { $w.DragMove() } catch { } })
    $w.Add_Closed({ [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() })
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(150)
    $timer.Add_Tick({
            if ($sync.Close) { $timer.Stop(); $w.Close(); return }
            if ($txt.Text -ne [string]$sync.Text) { $txt.Text = [string]$sync.Text }
        })
    $timer.Start()
    $sync.Shown = $true
    $w.Show()
    [System.Windows.Threading.Dispatcher]::Run()
}

function Start-MeshalSplash {
    # returns a small state object, or $null when the window cannot be shown (the launcher then works silently as before)
    try {
        $sync = [hashtable]::Synchronized(@{ Text = ''; Close = $false; Shown = $false })
        $rs = [runspacefactory]::CreateRunspace()
        $rs.ApartmentState = 'STA'
        $rs.ThreadOptions = 'ReuseThread'
        $rs.Open()
        $ps = [powershell]::Create()
        $ps.Runspace = $rs
        [void]$ps.AddScript($script:MbSplashScript).AddArgument($sync)
        $h = $ps.BeginInvoke()
        return [pscustomobject]@{ Sync = $sync; Ps = $ps; Rs = $rs; Handle = $h }
    }
    catch { return $null }
}

function Stop-MeshalSplash($sp) {
    if (-not $sp) { return }
    try { $sp.Sync.Close = $true } catch { }
    try { [void]$sp.Handle.AsyncWaitHandle.WaitOne(3000) } catch { }
    try { $sp.Ps.Dispose(); $sp.Rs.Close(); $sp.Rs.Dispose() } catch { }
}

function Get-MeshalLatestSha([string]$repo, [string]$branch, [string]$etagFile, [string]$knownSha) {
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

function Show-MeshalLoadingBar($proc, [string]$statusFile) {
    # A loading bar in the console until the MeshalBox window is on the screen. MeshalBox writes its start-up step to
    # $statusFile (start -> types -> catalog -> window -> ready); inside a step the bar keeps creeping forward slowly,
    # so it never looks frozen, but it only reaches the next step's mark when MeshalBox really gets there.
    $steps = @{ ''        = @(0, 12, 'Starting MeshalBox...')
                'start'   = @(12, 22, 'Starting MeshalBox...')
                'types'   = @(22, 48, 'Preparing...')
                'catalog' = @(48, 75, 'Loading the apps...')
                'window'  = @(75, 96, 'Opening the window...')
                'ready'   = @(100, 100, 'MeshalBox is ready') }
    $width = 30
    $pct = 0.0
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $full = [string][char]0x2588; $empty = [string][char]0x2591
    $canBlock = $true
    try { $null = [Console]::OutputEncoding.GetBytes($full) } catch { $canBlock = $false }
    if (-not $canBlock) { $full = '#'; $empty = '-' }
    $last = ''
    while ($true) {
        $step = ''
        try { if (Test-Path -LiteralPath $statusFile) { $step = ([IO.File]::ReadAllText($statusFile)).Trim() } } catch { }
        if (-not $steps.ContainsKey($step)) { $step = '' }
        $st = $steps[$step]
        $lo = [double]$st[0]; $hi = [double]$st[1]
        if ($pct -lt $lo) { $pct = $lo }
        elseif ($pct -lt ($hi - 1)) { $pct += [Math]::Max(0.15, ($hi - 1 - $pct) * 0.06) }      # slow down near the step's end
        $done = ($step -eq 'ready')
        if ($done) { $pct = 100 }
        $n = [int][Math]::Round($width * $pct / 100.0)
        $bar = ($full * $n) + ($empty * ($width - $n))
        $line = ('  [{0}] {1,3}%  {2}' -f $bar, [int]$pct, $st[2])
        if ($line -ne $last) { Write-Host ("`r" + $line.PadRight(70)) -NoNewline -ForegroundColor Cyan; $last = $line }
        if ($done) { break }
        $exited = $false
        try { if ($proc -and $proc.HasExited) { $exited = $true } } catch { }
        if ($exited) { Write-Host ''; Write-Host '  MeshalBox stopped while starting.' -ForegroundColor Yellow; return }
        if ($sw.Elapsed.TotalSeconds -gt 90) { break }      # never keep the console busy forever
        Start-Sleep -Milliseconds 120
    }
    Write-Host ''
    try { Remove-Item -LiteralPath $statusFile -Force -ErrorAction SilentlyContinue } catch { }
}

function Invoke-MeshalBoxLauncher {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'

    $repo   = 'iMeshall/MeshalBox'
    $branch = 'main'

    if ($env:OS -ne 'Windows_NT') {
        Write-Host 'MeshalBox only runs on Windows 10 / 11.' -ForegroundColor Red
        return
    }
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

    # texts of the loading window (English, or Arabic on an Arabic Windows)
    $ar = $false
    try { $ar = ([Globalization.CultureInfo]::CurrentUICulture.Name -like 'ar*') } catch { }
    if ($ar) {
        $msg = @{
        check = [regex]::Unescape('\u062C\u0627\u0631\u064D \u0627\u0644\u062A\u062D\u0642\u0642 \u0645\u0646 \u0627\u0644\u062A\u062D\u062F\u064A\u062B\u0627\u062A...')
        download = [regex]::Unescape('\u062C\u0627\u0631\u064D \u062A\u0646\u0632\u064A\u0644 \u0623\u062D\u062F\u062B \u0646\u0633\u062E\u0629...')
        admin = [regex]::Unescape('\u0628\u0627\u0646\u062A\u0638\u0627\u0631 \u0645\u0648\u0627\u0641\u0642\u062A\u0643 \u0639\u0644\u0649 \u0635\u0644\u0627\u062D\u064A\u0627\u062A \u0627\u0644\u0645\u0633\u0624\u0648\u0644...')
        start = [regex]::Unescape('\u062C\u0627\u0631\u064D \u062A\u0634\u063A\u064A\u0644 MeshalBox...')
        logos = [regex]::Unescape('\u062C\u0627\u0631\u064D \u062A\u062D\u0645\u064A\u0644 \u0627\u0644\u0634\u0639\u0627\u0631\u0627\u062A...')
        scan = [regex]::Unescape('\u062C\u0627\u0631\u064D \u0641\u062D\u0635 \u0627\u0644\u0628\u0631\u0627\u0645\u062C \u0627\u0644\u0645\u062B\u0628\u0651\u062A\u0629...')
        finish = [regex]::Unescape('\u0627\u0644\u0644\u0645\u0633\u0627\u062A \u0627\u0644\u0623\u062E\u064A\u0631\u0629...')
        }
    }
    else {
        $msg = @{
            check    = 'Checking for updates...'
            download = 'Downloading the latest version...'
            admin    = 'Waiting for administrator permission...'
            start    = 'Starting MeshalBox...'
            logos    = 'Loading logos...'
            scan     = 'Checking installed apps...'
            finish   = 'Almost ready...'
        }
    }
    # No loading window any more (Start-MeshalSplash stays in the file but is not used): short progress lines go to the console.
    # They are English on purpose: older consoles do not draw Arabic correctly.
    $splash = $null
    $consoleMsg = @{ check = 'Checking for updates...'; download = 'Downloading the latest version...'; admin = 'Waiting for administrator permission...'; start = 'Starting MeshalBox - its window opens in a moment...' }
    function Set-SplashText([string]$key) { if ($consoleMsg.ContainsKey($key)) { Write-Host ('  ' + $consoleMsg[$key]) -ForegroundColor DarkGray } }

    # Use the full (long) path of the profile folder: %TEMP% can be an 8.3 short path like C:\Users\5207~1
    # when the user name has Arabic / special characters, and that breaks Remove-Item and Expand-Archive.
    $local = [Environment]::GetFolderPath('LocalApplicationData')
    if (-not $local) { $local = $env:LOCALAPPDATA }
    $appDir = Join-Path $local 'MeshalBox\app'
    $script = Join-Path $appDir 'MeshalBox.ps1'
    $work   = Join-Path $local ('MeshalBox\tmp_' + [guid]::NewGuid().ToString('N'))
    $verFile = Join-Path $appDir 'version.txt'

    # GitHub is asked on EVERY start which commit is the newest (one tiny request, see Get-MeshalLatestSha).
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

    Set-SplashText 'check'
    $chk = Get-MeshalLatestSha $repo $branch $etagFile $knownSha
    $sha = $chk.Sha
    $upToDate = $false
    if ($haveCopy -and ($chk.Status -eq 'same') -and (-not $env:MESHALBOX_FORCE_UPDATE)) { $upToDate = $true }
    elseif ($haveCopy -and ($chk.Status -eq 'failed')) {
        # GitHub could not be asked (offline / request limit): start the copy that is already on this PC instead of
        # downloading the whole repository blindly on every start
        Write-Host '  Could not check GitHub for a new version right now - starting the copy on this PC.' -ForegroundColor Yellow
        $upToDate = $true
    }

    if (-not $upToDate) {
    Set-SplashText 'download'
    try {
        New-Item -ItemType Directory -Path $work -Force | Out-Null
        $zip = Join-Path $work 'src.zip'
        # the archive of the EXACT commit GitHub just reported (a branch archive can be served from a cache a little behind)
        if ($sha) { $zipUrl = "https://github.com/$repo/archive/$sha.zip" } else { $zipUrl = "https://github.com/$repo/archive/refs/heads/$branch.zip" }
        Invoke-WebRequest -UseBasicParsing -Uri $zipUrl -OutFile $zip
        Expand-Archive -LiteralPath $zip -DestinationPath $work -Force

        # the app files may sit in the repository root or in a sub-folder: the folder that holds MeshalBox.ps1 is the source
        $found = Get-ChildItem -LiteralPath $work -Recurse -File -Filter 'MeshalBox.ps1' | Select-Object -First 1
        if (-not $found) { throw 'The download is missing MeshalBox.ps1 or applications.json.' }
        $src = $found.Directory
        $srcScript = $found.FullName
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

        $logosOld = Join-Path $appDir 'logos'
        $logosDir = Get-ChildItem -LiteralPath $work -Recurse -Directory -Filter 'logos' | Select-Object -First 1
        if ($logosDir) {
            if (Test-Path -LiteralPath $logosOld) { Remove-Item -LiteralPath $logosOld -Recurse -Force }
            Copy-Item -LiteralPath $logosDir.FullName -Destination $logosOld -Recurse -Force
        }
        Get-ChildItem -LiteralPath $appDir -Recurse -File | Unblock-File -ErrorAction SilentlyContinue
        # remember which version is installed (a missing id simply means "download again next time")
        try { if ($sha) { [IO.File]::WriteAllText($verFile, $sha) } elseif (Test-Path -LiteralPath $verFile) { Remove-Item -LiteralPath $verFile -Force } } catch { }
    }
    catch {
        if ((Test-Path -LiteralPath $script) -and (Test-Path -LiteralPath (Join-Path $appDir 'applications.json'))) {
            Write-Host ('Could not download the latest version (' + $_.Exception.Message + '). Using the last downloaded copy.') -ForegroundColor Yellow
        }
        else {
            Stop-MeshalSplash $splash
            Write-Host ('Could not download MeshalBox: ' + $_.Exception.Message) -ForegroundColor Red
            Write-Host 'Check your internet connection and try again.' -ForegroundColor Red
            return
        }
    }
    finally {
        try { if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue } } catch { }
    }
    }

    # start it with Windows PowerShell 5.1 (STA, no console window), as Administrator.
    # No -SignalFile: MeshalBox opens its window by itself as soon as it is ready (it does not hide it while logos and the scan load).
    $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $psExe)) { $psExe = (Get-Process -Id $PID).Path }
    # MeshalBox writes each start-up step to this file; the console shows them as a loading bar
    $statusFile = Join-Path $appDir 'startup.status'
    try { if (Test-Path -LiteralPath $statusFile) { Remove-Item -LiteralPath $statusFile -Force -ErrorAction SilentlyContinue } } catch { }
    $argLine = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "{0}" -NoUpdateCheck -StatusFile "{1}"' -f $script, $statusFile
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $proc = $null
    Set-SplashText 'admin'
    try {
        if ($isAdmin) { $proc = Start-Process -FilePath $psExe -ArgumentList $argLine -PassThru }
        else          { $proc = Start-Process -FilePath $psExe -ArgumentList $argLine -Verb RunAs -PassThru }
    }
    catch {
        Stop-MeshalSplash $splash
        Write-Host 'Administrator permission was not granted, so MeshalBox did not start.' -ForegroundColor Yellow
        return
    }
    Show-MeshalLoadingBar $proc $statusFile
    Write-Host '  Close the MeshalBox window to finish.' -ForegroundColor Green

    # keep this console open until MeshalBox is closed, then say goodbye
    try { if ($proc) { $proc.WaitForExit() } } catch { return }
    Write-Host ''
    Write-Host '  MeshalBox closed. Thanks for using MeshalBox - see you next time!' -ForegroundColor Cyan
    Write-Host ''
}

function Start-MeshalBoxLauncher {
    # the banner uses block characters: switch the console to UTF-8 while we run, then restore it
    $prevEnc = $null
    try { $prevEnc = [Console]::OutputEncoding; [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
    # clear the console first (the 'irm ... | iex' line) so only MeshalBox messages are shown
    try { Clear-Host } catch { }
    # some hosts (Windows Terminal) keep the old lines in the scroll-back: also clear the screen and the scroll-back with VT codes
    try { [Console]::Write(([string][char]27) + '[2J' + ([string][char]27) + '[3J' + ([string][char]27) + '[H') } catch { }
    try {
        $banner = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('4paI4paI4paI4pWXICAg4paI4paI4paI4pWX4paI4paI4paI4paI4paI4paI4paI4pWX4paI4paI4paI4paI4paI4paI4paI4pWX4paI4paI4pWXICDilojilojilZcg4paI4paI4paI4paI4paI4pWXIOKWiOKWiOKVlyAgICAg4paI4paI4paI4paI4paI4paI4pWXICDilojilojilojilojilojilojilZcg4paI4paI4pWXICDilojilojilZcK4paI4paI4paI4paI4pWXIOKWiOKWiOKWiOKWiOKVkeKWiOKWiOKVlOKVkOKVkOKVkOKVkOKVneKWiOKWiOKVlOKVkOKVkOKVkOKVkOKVneKWiOKWiOKVkSAg4paI4paI4pWR4paI4paI4pWU4pWQ4pWQ4paI4paI4pWX4paI4paI4pWRICAgICDilojilojilZTilZDilZDilojilojilZfilojilojilZTilZDilZDilZDilojilojilZfilZrilojilojilZfilojilojilZTilZ0K4paI4paI4pWU4paI4paI4paI4paI4pWU4paI4paI4pWR4paI4paI4paI4paI4paI4pWXICDilojilojilojilojilojilojilojilZfilojilojilojilojilojilojilojilZHilojilojilojilojilojilojilojilZHilojilojilZEgICAgIOKWiOKWiOKWiOKWiOKWiOKWiOKVlOKVneKWiOKWiOKVkSAgIOKWiOKWiOKVkSDilZrilojilojilojilZTilZ0gCuKWiOKWiOKVkeKVmuKWiOKWiOKVlOKVneKWiOKWiOKVkeKWiOKWiOKVlOKVkOKVkOKVnSAg4pWa4pWQ4pWQ4pWQ4pWQ4paI4paI4pWR4paI4paI4pWU4pWQ4pWQ4paI4paI4pWR4paI4paI4pWU4pWQ4pWQ4paI4paI4pWR4paI4paI4pWRICAgICDilojilojilZTilZDilZDilojilojilZfilojilojilZEgICDilojilojilZEg4paI4paI4pWU4paI4paI4pWXIArilojilojilZEg4pWa4pWQ4pWdIOKWiOKWiOKVkeKWiOKWiOKWiOKWiOKWiOKWiOKWiOKVl+KWiOKWiOKWiOKWiOKWiOKWiOKWiOKVkeKWiOKWiOKVkSAg4paI4paI4pWR4paI4paI4pWRICDilojilojilZHilojilojilojilojilojilojilojilZfilojilojilojilojilojilojilZTilZ3ilZrilojilojilojilojilojilojilZTilZ3ilojilojilZTilZ0g4paI4paI4pWXCuKVmuKVkOKVnSAgICAg4pWa4pWQ4pWd4pWa4pWQ4pWQ4pWQ4pWQ4pWQ4pWQ4pWd4pWa4pWQ4pWQ4pWQ4pWQ4pWQ4pWQ4pWd4pWa4pWQ4pWdICDilZrilZDilZ3ilZrilZDilZ0gIOKVmuKVkOKVneKVmuKVkOKVkOKVkOKVkOKVkOKVkOKVneKVmuKVkOKVkOKVkOKVkOKVkOKVnSAg4pWa4pWQ4pWQ4pWQ4pWQ4pWQ4pWdIOKVmuKVkOKVnSAg4pWa4pWQ4pWd'))
        Write-Host ''
        Write-Host $banner -ForegroundColor Cyan
        Write-Host ''
    } catch { }
    try { Invoke-MeshalBoxLauncher }
    finally { try { if ($prevEnc) { [Console]::OutputEncoding = $prevEnc } } catch { } }
}

Start-MeshalBoxLauncher
