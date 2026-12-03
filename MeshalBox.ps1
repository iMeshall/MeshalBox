<#
.SYNOPSIS
    MeshalBox - a bilingual (English / العربية) bulk software installer built on winget.

.DESCRIPTION
    - Browse apps in a categorized grid with logos (cards).
    - Tick as many apps as you like, then install them all in one go.
    - Switch between English and Arabic at any time (button in the top-right corner).
      The Arabic mode also flips the whole layout to right-to-left.
    - Uses winget under the hood, so every app is installed from its official source.

.PARAMETER Language
    'en', 'ar' or 'auto' (default). 'auto' uses your last choice, then the system language.
    (The dark / light theme is switched with the theme button in the header and is remembered.)

.PARAMETER AppsFile
    Path to the applications catalog (default: applications.json next to the script).

.PARAMETER NoElevate
    Do not try to relaunch as Administrator.

.PARAMETER NoUpdateCheck
    Skip the "new version" check (used by the one-line launcher install.ps1, which always fetches the latest files).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\MeshalBox.ps1
    powershell -ExecutionPolicy Bypass -File .\MeshalBox.ps1 -Language ar

.NOTES
    Requirements: Windows 10/11, Windows PowerShell 5.1 (or PowerShell 7 on Windows),
    winget (App Installer from the Microsoft Store). Internet access is required for
    installs and to fetch the logos (they are cached in %LOCALAPPDATA%\MeshalBox).
    Save this file as UTF-8 WITH BOM so Arabic text displays correctly in Windows PowerShell 5.1.
#>
param(
    [ValidateSet('auto', 'en', 'ar')][string]$Language = 'auto',
    [switch]$NoElevate,
    [switch]$NoUpdateCheck,
    [string]$AppsFile = '',
    [string]$SignalFile = ''     # set by the launcher: the window stays hidden until everything is loaded, then this file is written
)

$ErrorActionPreference = 'Stop'

# These placeholders are filled in by build.bat when compiling the portable EXE
# (the catalog is embedded and the self-relaunch is skipped; the EXE asks for admin itself).
$IsCompiledExe       = '__IS_EXE__' -eq 'yes'
$EmbeddedCatalogB64  = '__EMBED_CATALOG__'
$EmbeddedLogosB64    = '__EMBED_LOGOS__'     # zip of logos\*.png, embedded by build.bat
# Logos built into the script itself (no 'logos' folder needed): catalog Id -> PNG as base64. A PNG in a 'logos' folder still wins.
$InlineLogosB64 = @{ 'TCHelicon.GoXLR' = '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' }
# Apps whose logo tile is always black (or white) no matter what the automatic check says
$TileOverride = @{ 'Valve.Steam' = 'black'; 'TCHelicon.GoXLR' = 'black' }

# Self-update (GitHub Releases). Bump $AppVersion on every release - build.bat reads it for the EXE version.
$AppVersion = '1.0.0'
$UpdateRepo = 'iMeshall/MeshalBox'

# Set to $true to show a small "Preview" tag next to the app name in the header.
$ShowPreviewBadge = $false

# ----------------------------------------------------------------------------
# Console banner / goodbye message (only shown when MeshalBox is started from a PowerShell console)
# ----------------------------------------------------------------------------
$script:ConsoleOutput = (-not $IsCompiledExe) -and ($Host.Name -eq 'ConsoleHost')
$script:PrevOutEnc = $null
function Write-MeshalBanner {
    if (-not $script:ConsoleOutput) { return }
    try {
        $script:PrevOutEnc = [Console]::OutputEncoding
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8      # so the block characters are drawn correctly
        $banner = @'
███╗   ███╗███████╗███████╗██╗  ██╗ █████╗ ██╗     ██████╗  ██████╗ ██╗  ██╗
████╗ ████║██╔════╝██╔════╝██║  ██║██╔══██╗██║     ██╔══██╗██╔═══██╗╚██╗██╔╝
██╔████╔██║█████╗  ███████╗███████║███████║██║     ██████╔╝██║   ██║ ╚███╔╝ 
██║╚██╔╝██║██╔══╝  ╚════██║██╔══██║██╔══██║██║     ██╔══██╗██║   ██║ ██╔██╗ 
██║ ╚═╝ ██║███████╗███████║██║  ██║██║  ██║███████╗██████╔╝╚██████╔╝██╔╝ ██╗
╚═╝     ╚═╝╚══════╝╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚══════╝╚═════╝  ╚═════╝ ╚═╝  ╚═╝
'@
        Write-Host ''
        Write-Host $banner -ForegroundColor Cyan
        Write-Host ('  v' + $AppVersion) -ForegroundColor DarkGray
        Write-Host ''
    } catch { }
}
function Write-MeshalGoodbye {
    if (-not $script:ConsoleOutput) { return }
    try {
        Write-Host ''
        Write-Host '  MeshalBox closed. Thanks for using MeshalBox - see you next time!' -ForegroundColor Cyan
        Write-Host ''
        if ($script:PrevOutEnc) { [Console]::OutputEncoding = $script:PrevOutEnc }
    } catch { }
}
Write-MeshalBanner

# ----------------------------------------------------------------------------
# 0. Make sure we run in STA (required by WPF) and with Administrator rights
# ----------------------------------------------------------------------------
$isSta   = [Threading.Thread]::CurrentThread.GetApartmentState() -eq 'STA'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if ($PSCommandPath -and (-not $IsCompiledExe) -and ((-not $isSta) -or ((-not $isAdmin) -and (-not $NoElevate)))) {
    try {
        $exe     = (Get-Process -Id $PID).Path
        $argList = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$PSCommandPath`" -Language $Language"
        if ($AppsFile) { $argList += " -AppsFile `"$AppsFile`"" }
        if ($NoElevate) { $argList += ' -NoElevate' }
        if ($NoUpdateCheck) { $argList += ' -NoUpdateCheck' }
        if ($SignalFile) { $argList += " -SignalFile `"$SignalFile`"" }
        if ($isAdmin)   { $child = Start-Process -FilePath $exe -ArgumentList $argList -PassThru }
        else            { $child = Start-Process -FilePath $exe -ArgumentList $argList -Verb RunAs -PassThru }
        if ($script:ConsoleOutput -and $child) {
            # the app runs in a hidden elevated copy: keep this console waiting so the goodbye message shows when it closes
            Write-Host '  MeshalBox is running - close its window to finish.' -ForegroundColor Green
            try { $child.WaitForExit() } catch { }
            Write-MeshalGoodbye
        }
        exit
    }
    catch {
        # UAC was declined (or relaunch failed): continue in the current session.
    }
}

# Compiled EXE: no admin manifest (so no UAC shield on the icon) - ask for elevation here instead.
if ($IsCompiledExe -and (-not $isAdmin) -and (-not $NoElevate)) {
    try {
        $self    = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        $argList = "-Language $Language"
        if ($AppsFile) { $argList += " -AppsFile `"$AppsFile`"" }
        Start-Process -FilePath $self -ArgumentList $argList -Verb RunAs
        exit
    }
    catch {
        # UAC was declined: continue without admin rights (a warning is shown in the app).
    }
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# ----------------------------------------------------------------------------
# 1. Data classes (INotifyPropertyChanged so the grid updates live)
# ----------------------------------------------------------------------------
if (-not ('MeshalApp' -as [type])) {
    # full paths: Add-Type cannot find the WPF assemblies by short name
    $wpfRefs = @('System.dll', 'System.Drawing.dll',
                 [System.Windows.Media.Imaging.BitmapSource].Assembly.Location,
                 [System.Windows.DependencyObject].Assembly.Location)
    Add-Type -Language CSharp -ReferencedAssemblies $wpfRefs -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

public class MeshalApp : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler PropertyChanged;
    private void Raise(string name)
    {
        PropertyChangedEventHandler h = PropertyChanged;
        if (h != null) h(this, new PropertyChangedEventArgs(name));
    }

    public string Id { get; set; }
    public string NameEn { get; set; }
    public string NameAr { get; set; }
    public string DescEn { get; set; }
    public string DescAr { get; set; }
    private string _tip;
    public string Tip { get { return _tip; } set { _tip = value; Raise("Tip"); } }
    public string Category { get; set; }
    public string[] DetectKw { get; set; }   // MyPeripherals: words in a device name / maker that make this program show up
    public string[] DetectVid { get; set; }  // MyPeripherals: USB vendor ids (4 hex digits) that do the same
    public bool WebTool { get; set; }        // web-based configurator (VIA, AJAZZ web driver...): opening it is the whole job, nothing to install
    public string DetectGroup { get; set; }  // software family (e.g. "logitech"): programs of one family compete for a device, only the most relevant is shown
    public string[] DetectModels { get; set; } // regex list: device names this program officially supports (a model match beats a maker-only match)
    public int DetectPriority { get; set; }  // maker-only matches inside a family: the highest priority wins
    public string[] InstNames { get; set; }  // extra program names (as written in Programs and Features / Start Menu) that prove it is installed
    public string[] InstPaths { get; set; }  // files or folders (env variables and * allowed; %MYDOCUMENTS% = Documents) that prove it is installed
    public bool IsDevice { get; set; }       // MyPeripherals: temporary card for a connected device that no catalog program matches
    public object VendorRef { get; set; }    // vendor card: the entry of vendors.json it came from
    public bool IsVendor { get; set; }       // temporary card for an official maker driver found in vendors.json
    public bool IsWinget { get; set; }       // temporary card for a package found by the WinGet search (not in applications.json)
    public string WgVersion { get; set; }    // WinGet card: version shown in the card text
    private string _categoryName;
    public string CategoryName { get { return _categoryName; } set { _categoryName = value; Raise("CategoryName"); } }
    public string Domain { get; set; }
    public string Source { get; set; }
    public string Url { get; set; }          // 'direct' apps: official installer link
    public string Dir { get; set; }          // 'direct'/'portable' apps: folder under %LocalAppData%
    public string Repo { get; set; }         // 'portable' apps: GitHub owner/name that publishes the release archive
    public string Asset { get; set; }        // 'portable' apps: regex that picks the right file of the latest release
    public string Exe { get; set; }          // 'portable' apps: main program file inside Dir
    public string[] Keep { get; set; }       // 'portable' apps: user-data folders that uninstall must keep
    public object Extras { get; set; }       // emulators: desktop folder with what the program needs (README, official firmware...)
    public bool Cli { get; set; }            // command-line tool: no desktop shortcut (it would only flash a console window)
    public bool Lingers { get; set; }        // installer/uninstaller keeps running after it is done (e.g. Riot Client) -> finish by checking the real state
    public string Initial { get; set; }
    public string Color { get; set; }
    public string Pkg { get; set; }          // Microsoft Store package name (the logo is read from the installed package)
    public string IconKey { get; set; }      // cache key of the logo (website domain, or "icon-<name>")
    public string IconHost { get; set; }     // website to take the logo from
    public string IconSlug { get; set; }     // name in the open app-icon sets
    public bool IconExplicit { get; set; }   // icon name given in applications.json (tried first)
    public bool IconMono { get; set; }       // the current logo is black/white/grey -> look for a coloured original
    private string _statusKey;
    public string StatusKey { get { return _statusKey; } set { _statusKey = value; Raise("StatusKey"); } }

    private string _displayName;
    public string DisplayName { get { return _displayName; } set { _displayName = value; Raise("DisplayName"); } }

    private string _status;
    public string Status { get { return _status; } set { _status = value; Raise("Status"); } }

    private bool _isSelected;
    public bool IsSelected { get { return _isSelected; } set { _isSelected = value; Raise("IsSelected"); } }

    private object _icon;
    public object Icon { get { return _icon; } set { _icon = MeshalImg.CleanBackground(value); UpdateTile(); Raise("Icon"); Raise("HasIcon"); } }
    private string _tileForce = "";          // "black" or "white" = fixed tile colour for this app, "" = decide from the logo
    public string TileForce { get { return _tileForce; } set { _tileForce = value ?? ""; UpdateTile(); } }
    private void UpdateTile()
    {
        if (_tileForce == "black") TileBg = "#000000";
        else if (_tileForce == "white") TileBg = "#FFFFFF";
        else TileBg = MeshalImg.IsDarkLogo(_icon) ? "#FFFFFF" : "#000000";
    }
    private string _tileBg = "#000000";   // black tile behind the logo; white when the logo itself is dark
    public string TileBg { get { return _tileBg; } set { _tileBg = value; Raise("TileBg"); } }
    public bool HasIcon { get { return _icon != null; } }

    private double _iconSize = 32;
    public double IconSize { get { return _iconSize; } set { _iconSize = value; Raise("IconSize"); } }
}

public class MeshalLeft
{
    public bool Checked { get; set; }
    public string Kind { get; set; }        // Folder | Registry | Startup | Task
    public string Target { get; set; }      // folder path / registry key / task folder
    public string Extra { get; set; }       // Startup: value name, Task: task name
    public string AppName { get; set; }
    public bool Personal { get; set; }      // documents / saved games: not ticked by default
    public string Badge { get { return Personal ? "Personal" : Kind; } }
    public string Display
    {
        get
        {
            if (Kind == "Task") return Target + Extra;
            if (string.IsNullOrEmpty(Extra)) return Target;
            return Target + "  [" + Extra + "]";
        }
    }
}

public static class MeshalImg
{
    // Many logos come as a picture with a solid white square behind them. On the black tile that shows up as an ugly white box.
    // When the picture's border is (almost) all white, the white that is connected to the border is made transparent so the
    // logo sits on the tile directly. Anti-aliased edge pixels are un-mixed from white so they do not leave a light halo.
    // Pictures that do not look like "logo on a white box" (transparent already, white logos, white inside the logo...) are returned untouched.
    public static object CleanBackground(object o)
    {
        try
        {
            System.Windows.Media.Imaging.BitmapSource src = o as System.Windows.Media.Imaging.BitmapSource;
            if (src == null) return o;
            System.Windows.Media.Imaging.FormatConvertedBitmap fc = new System.Windows.Media.Imaging.FormatConvertedBitmap(src, System.Windows.Media.PixelFormats.Bgra32, null, 0);
            int w = fc.PixelWidth, h = fc.PixelHeight;
            if (w < 16 || h < 16 || w > 1024 || h > 1024) return o;
            int stride = w * 4;
            byte[] buf = new byte[stride * h];
            fc.CopyPixels(buf, stride, 0);

            // border statistics
            long borderN = 0, borderBg = 0, borderWhite = 0;
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    if (y != 0 && y != h - 1 && x != 0 && x != w - 1) { x = w - 2; continue; }
                    borderN++;
                    int i = y * stride + x * 4;
                    if (IsBg(buf, i)) borderBg++;
                    if (IsWhite(buf, i)) borderWhite++;
                }
            if (borderN == 0) return o;
            bool fullFrame = (borderBg * 100 >= borderN * 92) && (borderWhite * 100 >= borderN * 35);   // white (or transparent) all around the logo
            bool partFrame = !fullFrame && (borderWhite * 100 >= borderN * 18);                          // e.g. white strips only above and below the logo (WinRAR)
            if (!fullFrame && !partFrame) return o;

            // flood fill the background from the border (4-connected)
            bool[] bg = new bool[w * h];
            int[] stack = new int[w * h];
            int sp = 0;
            for (int x = 0; x < w; x++) { Seed(buf, stride, w, bg, stack, ref sp, x, 0); Seed(buf, stride, w, bg, stack, ref sp, x, h - 1); }
            for (int y = 0; y < h; y++) { Seed(buf, stride, w, bg, stack, ref sp, 0, y); Seed(buf, stride, w, bg, stack, ref sp, w - 1, y); }
            while (sp > 0)
            {
                int p = stack[--sp];
                int px = p % w, py = p / w;
                if (px > 0) Seed(buf, stride, w, bg, stack, ref sp, px - 1, py);
                if (px < w - 1) Seed(buf, stride, w, bg, stack, ref sp, px + 1, py);
                if (py > 0) Seed(buf, stride, w, bg, stack, ref sp, px, py - 1);
                if (py < h - 1) Seed(buf, stride, w, bg, stack, ref sp, px, py + 1);
            }

            long removed = 0, removedWhite = 0;
            for (int p = 0; p < w * h; p++)
                if (bg[p]) { removed++; if (IsWhite(buf, (p / w) * stride + (p % w) * 4)) removedWhite++; }
            long total = (long)w * h;
            if (removedWhite * 100 < total * (partFrame ? 3 : 8)) return o;   // hardly any white box: nothing to do
            if (partFrame)
            {
                // only thin white margins along the edge count as background; a big white area is part of the logo
                int maxDepth = 0;
                for (int q = 0; q < w * h; q++)
                    if (bg[q]) { int qx = q % w, qy = q / w; int dd = Math.Min(Math.Min(qx, qy), Math.Min(w - 1 - qx, h - 1 - qy)); if (dd > maxDepth) maxDepth = dd; }
                if (maxDepth > Math.Min(w, h) * 0.2) return o;
            }
            if (removed * 100 > total * 94) return o;            // almost everything is "background": a white logo, keep it as it was

            // build the result
            byte[] outb = new byte[buf.Length];
            long visible = 0;
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    int p = y * w + x, i = y * stride + x * 4;
                    if (bg[p]) continue;                          // stays 0,0,0,0 (transparent)
                    byte b = buf[i], g = buf[i + 1], r = buf[i + 2], a = buf[i + 3];
                    bool nearBg = false;
                    for (int dy = -2; dy <= 2 && !nearBg; dy++)
                        for (int dx = -2; dx <= 2; dx++)
                        {
                            int nx = x + dx, ny = y + dy;
                            if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
                            if (bg[ny * w + nx]) { nearBg = true; break; }
                        }
                    if (nearBg && a > 0)
                    {
                        // edge pixel: remove the white it was mixed with  (colour = alpha*fg + (1-alpha)*white)
                        double mn = Math.Min(r, Math.Min(g, b));
                        double al = 1.0 - mn / 255.0;
                        if (al < 0.05) continue;                  // pure fringe of white: transparent
                        double fr = (r - 255.0 * (1 - al)) / al, fg2 = (g - 255.0 * (1 - al)) / al, fb = (b - 255.0 * (1 - al)) / al;
                        outb[i]     = (byte)Math.Max(0, Math.Min(255, fb));
                        outb[i + 1] = (byte)Math.Max(0, Math.Min(255, fg2));
                        outb[i + 2] = (byte)Math.Max(0, Math.Min(255, fr));
                        outb[i + 3] = (byte)Math.Max(0, Math.Min(255, al * a));
                    }
                    else { outb[i] = b; outb[i + 1] = g; outb[i + 2] = r; outb[i + 3] = a; }
                    if (outb[i + 3] > 128) visible++;
                }
            if (visible * 100 < total * 2) return o;              // nothing meaningful would be left

            // the cleaned logo must stay clearly visible on the black tile, otherwise keep the picture with its white box
            long strong = 0, vis2 = 0, darkPx = 0;
            for (int k = 0; k < outb.Length; k += 4)
            {
                if (outb[k + 3] <= 128) continue;
                vis2++;
                double lum = 0.2126 * Lin(outb[k + 2]) + 0.7152 * Lin(outb[k + 1]) + 0.0722 * Lin(outb[k]);
                if (lum >= 0.12) strong++;
                double pl = (0.114 * outb[k] + 0.587 * outb[k + 1] + 0.299 * outb[k + 2]) / 255.0;
                int pmx = Math.Max(outb[k], Math.Max(outb[k + 1], outb[k + 2])), pmn = Math.Min(outb[k], Math.Min(outb[k + 1], outb[k + 2]));
                if (pl < 0.12 || (pl < 0.30 && (pmx - pmn) < 35)) darkPx++;
            }
            // dark logos go on a white tile anyway; everything else needs enough bright pixels to be seen on black
            if (vis2 > 0 && darkPx * 100 <= vis2 * 60 && strong * 100 < vis2 * 30) return o;
            System.Windows.Media.Imaging.BitmapSource res = System.Windows.Media.Imaging.BitmapSource.Create(w, h, 96, 96, System.Windows.Media.PixelFormats.Bgra32, null, outb, stride);
            res.Freeze();
            return res;
        }
        catch { return o; }
    }
    private static double Lin(byte v) { double c = v / 255.0; return c <= 0.04045 ? c / 12.92 : Math.Pow((c + 0.055) / 1.055, 2.4); }
    private static bool IsWhite(byte[] b, int i) { return b[i + 3] >= 200 && b[i] >= 236 && b[i + 1] >= 236 && b[i + 2] >= 236; }
    private static bool IsBg(byte[] b, int i) { return b[i + 3] < 40 || IsWhite(b, i); }
    private static void Seed(byte[] buf, int stride, int w, bool[] bg, int[] stack, ref int sp, int x, int y)
    {
        int p = y * w + x;
        if (bg[p]) return;
        if (!IsBg(buf, y * stride + x * 4)) return;
        bg[p] = true;
        stack[sp++] = p;
    }

    // true when most of the visible pixels of the logo are dark (it would vanish on a black tile)
    public static bool IsDarkLogo(object o)
    {
        try
        {
            System.Windows.Media.Imaging.BitmapSource src = o as System.Windows.Media.Imaging.BitmapSource;
            if (src == null) return false;
            System.Windows.Media.Imaging.FormatConvertedBitmap fc = new System.Windows.Media.Imaging.FormatConvertedBitmap(src, System.Windows.Media.PixelFormats.Bgra32, null, 0);
            int w = fc.PixelWidth, h = fc.PixelHeight;
            if (w < 1 || h < 1) return false;
            int stride = w * 4;
            byte[] buf = new byte[stride * h];
            fc.CopyPixels(buf, stride, 0);
            int step = Math.Max(1, (int)Math.Sqrt((double)w * h / 4096.0));
            long n = 0, dark = 0;
            for (int y = 0; y < h; y += step)
                for (int x = 0; x < w; x += step)
                {
                    int i = y * stride + x * 4;
                    if (buf[i + 3] < 128) continue;
                    double l = (0.114 * buf[i] + 0.587 * buf[i + 1] + 0.299 * buf[i + 2]) / 255.0;
                    int mx = Math.Max(buf[i], Math.Max(buf[i + 1], buf[i + 2])), mn = Math.Min(buf[i], Math.Min(buf[i + 1], buf[i + 2]));
                    n++;
                    // vanishes on a black tile: nearly black, or dark AND grey. Dark but coloured (purple, navy...) stays visible.
                    if (l < 0.12 || (l < 0.30 && (mx - mn) < 35)) dark++;
                }
            return n >= 10 && dark * 100 > n * 60;
        }
        catch { return false; }
    }

    // Share of the visible (non-white, non-black) pixels that carry real colour. ~0 = black/white/grey logo, > 0.15 = coloured logo.
    public static double Colorfulness(byte[] data)
    {
        using (System.IO.MemoryStream ms = new System.IO.MemoryStream(data)) return Colorfulness(ms);
    }
    public static double Colorfulness(string path)
    {
        using (System.IO.FileStream fs = System.IO.File.OpenRead(path)) return Colorfulness(fs);
    }
    public static double Colorfulness(System.IO.Stream st)
    {
        using (System.Drawing.Image src = System.Drawing.Image.FromStream(st, false, false))
        using (System.Drawing.Bitmap bmp = new System.Drawing.Bitmap(64, 64, System.Drawing.Imaging.PixelFormat.Format32bppArgb))
        {
            using (System.Drawing.Graphics g = System.Drawing.Graphics.FromImage(bmp))
            {
                g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
                g.DrawImage(src, 0, 0, 64, 64);
            }
            int n = 0, c = 0;
            for (int y = 0; y < 64; y++)
                for (int x = 0; x < 64; x++)
                {
                    System.Drawing.Color px = bmp.GetPixel(x, y);
                    if (px.A < 128) continue;
                    float b = px.GetBrightness();
                    if (b < 0.12f || b > 0.93f) continue;
                    n++;
                    if (px.GetSaturation() > 0.35f) c++;
                }
            return n < 20 ? 0.0 : (double)c / n;
        }
    }

    // Estimates the REAL resolution of a picture. A small icon that was only enlarged has soft edges
    // (each edge is spread over several pixels); a native icon has crisp edges. Returns <= the pixel width.
    public static int EffectiveWidth(string path)
    {
        using (System.IO.FileStream fs = System.IO.File.OpenRead(path))
        using (System.Drawing.Image src = System.Drawing.Image.FromStream(fs, false, false))
        {
            int w = src.Width, h = src.Height;
            if (w <= 48 || h <= 48) return w;
            using (System.Drawing.Bitmap bmp = new System.Drawing.Bitmap(w, h, System.Drawing.Imaging.PixelFormat.Format32bppArgb))
            {
                using (System.Drawing.Graphics g = System.Drawing.Graphics.FromImage(bmp)) { g.Clear(System.Drawing.Color.White); g.DrawImage(src, 0, 0, w, h); }
                System.Drawing.Imaging.BitmapData d = bmp.LockBits(new System.Drawing.Rectangle(0, 0, w, h), System.Drawing.Imaging.ImageLockMode.ReadOnly, System.Drawing.Imaging.PixelFormat.Format32bppArgb);
                int stride = d.Stride;
                byte[] buf = new byte[stride * h];
                Marshal.Copy(d.Scan0, buf, 0, buf.Length);
                bmp.UnlockBits(d);

                int[] lum = new int[w * h];
                int lo = 255, hi = 0;
                for (int y = 0; y < h; y++)
                    for (int x = 0; x < w; x++)
                    {
                        int o = y * stride + x * 4;
                        int l = (buf[o + 2] * 299 + buf[o + 1] * 587 + buf[o] * 114) / 1000;
                        lum[y * w + x] = l;
                        if (l < lo) lo = l;
                        if (l > hi) hi = l;
                    }
                int contrast = hi - lo;
                if (contrast < 70) return w;          // too flat to judge (e.g. white logo on transparent)

                int[] hist = new int[256];
                long n = 0;
                for (int y = 0; y < h; y++)
                    for (int x = 0; x < w; x++)
                    {
                        int i = y * w + x;
                        if (x + 1 < w) { hist[Math.Abs(lum[i] - lum[i + 1])]++; n++; }
                        if (y + 1 < h) { hist[Math.Abs(lum[i] - lum[i + w])]++; n++; }
                    }
                long want = (long)(n * 0.003);
                if (want < 20) want = 20;
                long acc = 0; int J = 1;
                for (int v = 255; v >= 1; v--) { acc += hist[v]; if (acc >= want) { J = v; break; } }
                double ratio = (J * 1.5) / contrast;   // 1.0 = native/crisp, 0.25 = enlarged about 4x
                if (ratio > 1.0) ratio = 1.0;
                return (int)(w * ratio);
            }
        }
    }
}

public static class MeshalWgSearch
{
    // Ranks the WinGet index for a typed text: exact name, name starts with, word starts with, name contains, id contains, all words present.
    public static int[] Find(string[] names, string[] ids, string q, int max)
    {
        if (names == null || ids == null || string.IsNullOrEmpty(q)) return new int[0];
        string[] words = q.Split(new char[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
        System.Collections.Generic.List<long> hits = new System.Collections.Generic.List<long>();
        for (int i = 0; i < names.Length; i++)
        {
            int s = Score(names[i], ids[i], q, words);
            if (s >= 0) hits.Add(((long)s << 32) + (long)(uint)i);
        }
        hits.Sort();
        int cnt = Math.Min(max, hits.Count);
        int[] r = new int[cnt];
        for (int k = 0; k < cnt; k++) r[k] = (int)(hits[k] & 0xFFFFFFFFL);
        return r;
    }

    private static int Score(string n, string d, string q, string[] words)
    {
        StringComparison ic = StringComparison.OrdinalIgnoreCase;
        int len = Math.Min(n.Length, 999);
        if (string.Equals(n, q, ic)) return len;
        if (n.StartsWith(q, ic)) return 1000 + len;
        int p = n.IndexOf(q, ic);
        if (p >= 0)
        {
            bool wordStart = (p == 0) || !char.IsLetterOrDigit(n[p - 1]);
            return (wordStart ? 2000 : 3000) + len;
        }
        if (d.IndexOf(q, ic) >= 0) return 4000 + len;
        if (words.Length > 1)
        {
            for (int w = 0; w < words.Length; w++)
            {
                if (n.IndexOf(words[w], ic) < 0 && d.IndexOf(words[w], ic) < 0) return -1;
            }
            return 5000 + len;
        }
        return -1;
    }
}

public class MeshalWebClient : System.Net.WebClient
{
    protected override System.Net.WebRequest GetWebRequest(Uri address)
    {
        System.Net.WebRequest r = base.GetWebRequest(address);
        r.Timeout = 6000;
        return r;
    }
}

public class MeshalCat : INotifyPropertyChanged
{
    public event PropertyChangedEventHandler PropertyChanged;
    private void Raise(string name)
    {
        PropertyChangedEventHandler h = PropertyChanged;
        if (h != null) h(this, new PropertyChangedEventArgs(name));
    }

    public string Key { get; set; }
    public string Glyph { get; set; }
    private string _color;
    public string Color { get { return _color; } set { _color = value; Raise("Color"); } }

    private string _name;
    public string Name { get { return _name; } set { _name = value; Raise("Name"); } }

    private int _count;
    private bool _showCount = true;
    public int Count { get { return _count; } set { _count = value; Raise("Count"); Raise("CountText"); } }
    // false = no number is written beside the category (Device Detection, until its scan has finished)
    public bool ShowCount { get { return _showCount; } set { _showCount = value; Raise("ShowCount"); Raise("CountText"); } }
    public string CountText { get { return _showCount ? _count.ToString() : ""; } }
}

public class MeshalRow
{
    public string Key { get; set; }
    public string Desc { get; set; }
}

public static class MeshalDwm
{
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);

    private static int ToColorRef(int r, int g, int b) { return r | (g << 8) | (b << 16); }

    public static void Apply(IntPtr hwnd, bool dark)
    {
        int useDark = dark ? 1 : 0;
        // 20 = DWMWA_USE_IMMERSIVE_DARK_MODE (Win10 20H1+/Win11), 19 = older Win10 builds
        if (DwmSetWindowAttribute(hwnd, 20, ref useDark, 4) != 0) DwmSetWindowAttribute(hwnd, 19, ref useDark, 4);

        int caption = dark ? ToColorRef(0x09, 0x09, 0x0B) : ToColorRef(0xF6, 0xF6, 0xF7);   // = window background
        int text    = dark ? ToColorRef(0xE6, 0xE6, 0xE9) : ToColorRef(0x11, 0x11, 0x14);   // title text
        int border  = dark ? ToColorRef(0x1C, 0x1C, 0x21) : ToColorRef(0xE4, 0xE4, 0xE7);   // = panel borders
        DwmSetWindowAttribute(hwnd, 35, ref caption, 4);  // DWMWA_CAPTION_COLOR (Win11)
        DwmSetWindowAttribute(hwnd, 36, ref text, 4);     // DWMWA_TEXT_COLOR    (Win11)
        DwmSetWindowAttribute(hwnd, 34, ref border, 4);   // DWMWA_BORDER_COLOR  (Win11)
    }

    private static int HexRef(string h)
    {
        h = h.TrimStart('#');
        return ToColorRef(Convert.ToInt32(h.Substring(0, 2), 16), Convert.ToInt32(h.Substring(2, 2), 16), Convert.ToInt32(h.Substring(4, 2), 16));
    }

    // sets only the title bar + border colours (used to fade them smoothly while the theme changes)
    public static void SetColors(IntPtr hwnd, string captionHex, string borderHex)
    {
        try
        {
            int caption = HexRef(captionHex), border = HexRef(borderHex);
            DwmSetWindowAttribute(hwnd, 35, ref caption, 4);
            DwmSetWindowAttribute(hwnd, 34, ref border, 4);
        }
        catch { }
    }

    // same as above, but the title bar + window border follow the colour palette
    public static void Apply(IntPtr hwnd, bool dark, string captionHex, string borderHex)
    {
        Apply(hwnd, dark);
        try
        {
            int caption = HexRef(captionHex), border = HexRef(borderHex);
            DwmSetWindowAttribute(hwnd, 35, ref caption, 4);
            DwmSetWindowAttribute(hwnd, 34, ref border, 4);
        }
        catch { }
    }
}
'@
}

# ----------------------------------------------------------------------------
# 2. Translations  (add another language by adding another key here)
# ----------------------------------------------------------------------------
$Strings = @{
    en = @{
        title         = 'MeshalBox'
        subtitle      = 'Install many programs in one go'
        search        = 'Search apps...'
        langBtn       = 'العربية'
        themeToLight  = 'Switch to light mode'
        themeToDark   = 'Switch to dark mode'
        appearance    = 'APPEARANCE'
        modeDark      = 'Dark'
        modeLight     = 'Light'
        atmosphere    = 'COLORS'
        refreshTip    = 'Rescan this PC'
        preview       = 'Preview'
        menuExport    = 'Export selection'
        menuImport    = 'Import selection'
        menuRescan    = 'Rescan this PC'
        menuShortcuts = 'Keyboard shortcuts'
        menuAbout     = 'About'
        moreTip       = 'More'
        viewGrid      = 'Grid view'
        viewList      = 'List view'
        shortcutsText = "Ctrl+K  /  Ctrl+F    Search`nEsc    Clear the search`nF5    Rescan installed apps`nCtrl+S    Export selection`nCtrl+O    Import selection"
        aboutText     = "MeshalBox  v{0}`nInstall many programs in one go, using winget.`n`nhttps://github.com/{1}"
        updBtn        = 'Update available'
        updTip        = 'A new version of MeshalBox is available'
        updTitle      = 'Update MeshalBox'
        updHead       = 'A new version of MeshalBox is available.'
        updVer        = 'Current version: {0}   >>   New version: {1}'
        updNotes      = 'What''s new:'
        updNoNotes    = 'No release notes were provided.'
        updAsk        = 'Do you want to update to the new version now? MeshalBox will close and reopen automatically.'
        updAskSrc     = 'Do you want to open the download page of the new version?'
        updBusy       = 'Please wait until the current operation finishes, then try again.'
        updDownloading = 'Downloading the update...'
        updFail       = 'The update failed:{0}{1}'
        selectVisible = 'Select shown'
        clearAll      = 'Clear'
        clearSel      = 'Clear selection'
        clearSearch   = 'Clear search'
        install       = 'Install'
        installNone   = 'Install apps'
        allInstalled  = 'all already installed'
        selectedNone  = 'No apps selected. Click a card to select it.'
        mixedShort    = 'Install is off: your selection includes installed apps'
        mixedSel      = 'Install is off because your selection mixes apps that are already installed with new ones. Select only new apps to install them, or only installed apps to uninstall them.'
        cancel        = 'Stop'
        selected      = 'Selected: {0}'
        ready         = 'Ready'
        noResults     = 'No matching apps.'
        appsCount     = '{0} apps'
        cat_All = 'All apps'; cat_Selected = 'Selected'; cat_Browsers = 'Browsers'; cat_Gaming = 'Gaming'
        cat_Communication = 'Communication'; cat_Media = 'Media'; cat_Development = 'Development'
        cat_Utilities = 'Utilities'; cat_Security = 'Security'; cat_Productivity = 'Productivity'
        cat_Design = 'Design'; cat_Cloud = 'Cloud'; cat_Runtimes = 'Runtimes'
        cat_ProTools = 'Pro Tools'; cat_Microsoft = 'Microsoft'; cat_Selfhosted = 'Self-hosted'; cat_Store = 'Store Apps'
        cat_Peripherals = 'Peripherals'; cat_Installed = 'Installed'; cat_Emulators = 'Emulators'
        cat_MyPeripherals = 'Device Detection'
        emptyDev      = 'No supported devices detected'
        emptyDevHint  = 'Connect a mouse, keyboard, headset or controller from a supported brand, then rescan.'
        emptyDevScan  = 'Checking connected devices...'
        devScanDone   = 'Matched {0} program(s) to your connected devices.'
        detectedLbl   = 'Detected'
        scanTitle     = 'Scanning your devices'
        scanSub       = 'Searching for compatible applications...'
        scanStatus    = 'Detecting available software'
        devSummary    = '{0} device(s) · {1} app(s)'
        upgradeAll    = [string][char]0x21BB + '  Upgrade all'
        uninstallBtn  = 'Uninstall'
        st_uninstalling = [string][char]0x2715 + ' Removing...'
        st_removed    = [string][char]0x2714 + ' Uninstalled'
        noInstalledSel = 'Select installed apps first (the ones with the green "Installed" badge).'
        confirmUninst = '{0} app(s) will be REMOVED from this PC. Continue?'
        confirmUninstTitle = 'Confirm uninstall'
        startUninst   = 'Starting removal of {0} app(s)...'
        uninstNow     = 'Uninstalling: {0}  ({1}/{2})'
        finishedUninst = 'Finished: {0} removed, {1} failed, {2} cancelled.'
        confirmUpgrade = 'Upgrade every app on this PC that has an update available?'
        confirmUpgradeTitle = 'Confirm upgrade'
        startUpgrade  = 'Checking for updates and upgrading all apps...'
        upgradingNow  = 'Upgrading all apps... please wait'
        upDone        = 'Upgrade finished: {0} app(s) updated.'
        upFinished    = 'Upgrade finished.'
        upNone        = 'Everything is already up to date.'
        upFailed      = 'Upgrade finished with some errors. Check the log.'
        upCancelled   = 'Upgrade stopped.'
        st_queued     = [string][char]0x25CB + ' Queued'
        st_installing = [string][char]0x2B07 + ' Installing...'
        st_done       = [string][char]0x2714 + ' Installed'
        st_already    = [string][char]0x2714 + ' Already installed'
        st_installed  = [string][char]0x2714 + ' Installed'
        st_failed     = [string][char]0x2716 + ' Failed'
        st_cancelled  = [string][char]0x25A0 + ' Cancelled'
        st_manual     = [string][char]0x2197 + ' Download page opened'
        st_webtool    = [string][char]0x2197 + ' Web app opened'
        webToolLog    = 'Web configurator opened: {0}'
        noSel         = 'Please select at least one app.'
        confirmTitle  = 'Confirm installation'
        confirmMsg    = '{0} app(s) will be installed. Continue?'
        confirmMore   = '...and {0} more'
        tipInstallNone   = 'Select at least one app to enable installation.'
        tipUninstallNone = 'Select apps that show the green "Installed" badge to enable removal.'
        emptyHint     = 'Try another name, or press Esc to clear the search.'
        emptySelected = 'Nothing selected yet. Click any app card and it will appear here.'
        emptyInstalled = 'None of the catalog apps were detected on this PC. Press F5 to re-scan.'
        catSkipped    = 'Skipped {0} invalid entries in applications.json.'
        exportTitle   = 'Save selection'
        importTitle   = 'Load selection'
        exportDone    = 'Saved {0} to: {1}'
        importDone    = 'Selected {0} from the file.'
        importMiss    = 'Selected {0} from the file. {1} not found in the catalog.'
        importFail    = 'Could not read that file. Use a selection file saved by MeshalBox.'
        exportNone    = 'Nothing is selected yet - tick some apps first.'
        noWinget      = 'winget was not found. Install "App Installer" from the Microsoft Store, then try again.'
        adminWarn     = 'Note: not running as Administrator. You may see extra permission prompts during installs.'
        wingetOk      = 'winget detected: {0}'
        startLog      = 'Starting installation of {0} app(s)...'
        finished      = 'Finished: {0} installed, {1} already installed, {2} failed, {3} cancelled, {4} opened for manual install.'
        manualLog     = 'Not available in winget - official download page opened: {0}'
        cancelling    = 'Stopping the installation...'
        scanStart     = 'Checking which apps are installed...'
        scanDone      = 'Detected {0} installed app(s).'
        busyClose     = 'An installation is running. Stop it first, then close the window.'
        installingNow = 'Installing: {0}  ({1}/{2})'
        reboot        = 'A restart may be required.'
        failedCode    = 'Failed (exit code {0})'
        logTitle      = 'Log'
        shortcutLog   = 'Desktop shortcut created: {0}'
        logosLog      = 'Logos loaded: {0} of {1}. Without logo:'
        undo          = 'Undo'
        dismiss       = 'Dismiss'
        showLog       = 'Show log'
        clearedN      = 'Cleared the selection ({0})'
        btnCancel2    = 'Cancel'
        btnClose      = 'Close'
        noWingetAct   = 'Get App Installer'
        dlgInstallTitle = 'Install {0}?'
        dlgInstallBody  = 'They install one after another. You can stop at any time.'
        btnInstallN   = 'Install {0}'
        dlgUninstTitle  = 'Uninstall {0}?'
        dlgUninstBody   = 'This removes them from this PC. You can install them again later.'
        btnUninstN    = 'Uninstall {0}'
        btnDeepUninst = 'Uninstall + deep clean'
        dlgUninstNote = 'Deep clean also looks for leftover folders, registry keys, startup entries and scheduled tasks afterwards. You review the list before anything is deleted.'
        dlgLeftTitle  = 'Leftovers found'
        dlgLeftBody   = '{0} leftover item(s) were found. Untick anything you want to keep. Folders go to the Recycle Bin and registry keys are saved to a backup file first.'
        dlgLeftPersonal = 'Items marked Personal (documents, saved games) are unticked by default.'
        btnLeftSkip   = 'Keep them'
        btnLeftDelete = 'Delete selected'
        leftNone      = 'Deep clean: no leftovers were found.'
        leftKept      = 'Deep clean: the leftovers were kept.'
        leftDone      = 'Deep clean finished: {0} removed, {1} failed.'
        leftBackup    = 'Registry backup saved in: {0}'
        dlgUpgTitle   = 'Upgrade all apps?'
        dlgUpgBody    = 'Every app on this PC that has an update will be upgraded, including apps that are not in MeshalBox.'
        btnUpgAll     = 'Upgrade all'
        updNow        = 'Update and restart'
        updLater      = 'Not now'
        updOpen       = 'Open download page'
        closeTitle    = 'Installation in progress'
        closeBody     = 'Closing now stops it, and the app being installed right now may be left incomplete.'
        btnKeep       = 'Keep going'
        btnStopClose  = 'Stop and close'
        closeUpdTitle = 'Update in progress'
        closeUpd      = 'The update is downloading. Wait a moment, then close the window.'
        aboutVersion  = 'Version {0}'
        aboutDesc     = 'Install many programs in one go, using winget.'
        aboutOpen     = 'Open GitHub page'
        shortcutRows  = @('Ctrl+K / Ctrl+F|Search apps', 'Esc|Clear the search, or close a menu', 'F5|Rescan this PC', 'Ctrl+S|Export selection', 'Ctrl+O|Import selection', 'Tab|Jump between sidebar, apps and actions', 'Arrow keys|Move between apps', 'Space|Select or unselect the focused app')
        emptyNoMatch  = 'No apps match "{0}"'
        wgMore        = 'More from WinGet'
        vdDescDl      = 'Official driver for {0} ({1} file, direct from the maker). Downloads it, unpacks it into its own folder on your desktop and opens that folder - run the setup inside.'
        vdDescWeb     = 'Official web tool for {0}: opens in the browser, nothing to install.'
        vdKeyboard    = 'keyboard'; vdMouse = 'mouse'; vdHeadset = 'headset'; vdOther = 'device'
        vdSaved       = [string][char]0x2193 + ' Unpacked to the desktop'
        vdLog         = 'Driver unpacked to: {0}'
        vdFailLog     = 'Could not download the driver file - the maker page was opened instead: {0}'
        wgCat         = 'WinGet'
        wgDesc        = 'From WinGet - {0}'
        wgDescVer     = 'From WinGet - {0} - version {1}'
        wgCount       = '{0} of {1} apps + {2} from WinGet'
        wgSearching   = 'Searching WinGet for "{0}"...'
        wgBuilding    = 'Preparing the WinGet search list (first run only, about a minute)...'
        wgNone        = 'Not in the catalog, and WinGet has nothing with this name either.'
        wgFail        = 'Could not search WinGet right now. Check your internet connection and try again.'
        wgTrFail      = 'Could not translate some WinGet descriptions right now; they stay in English.'
        emptyInCat    = 'Searching only in {0}.'
        emptyTip      = 'Check the spelling or try a shorter name.'
        actSearchAll  = 'Search all apps'
        emptySel2     = 'Nothing selected yet'
        emptySelHint  = 'Click an app card to add it here.'
        actBrowse     = 'Browse all apps'
        emptyScan     = 'Checking this PC...'
        emptyScanHint = 'Installed apps will appear here in a moment.'
        emptyInst     = 'No MeshalBox apps found on this PC'
        emptyInstHint = 'Install some, or rescan if you installed something recently.'
        actRescan     = 'Rescan this PC'
        resInstalled  = '{0} installed'
        resAlready    = '{0} already installed'
        resFailed     = '{0} failed'
        resCancelled  = '{0} cancelled'
        resManual     = '{0} opened for manual install'
        resRemoved    = '{0} removed'
    }
    ar = @{
        title         = 'MeshalBox'
        subtitle      = 'ثبّت عدة برامج دفعة واحدة'
        search        = 'ابحث عن برنامج...'
        langBtn       = 'English'
        themeToLight  = 'التبديل إلى الوضع الفاتح'
        themeToDark   = 'التبديل إلى الوضع الداكن'
        appearance    = 'المظهر'
        modeDark      = 'داكن'
        modeLight     = 'فاتح'
        atmosphere    = 'الألوان'
        refreshTip    = 'إعادة فحص الجهاز'
        preview       = 'معاينة'
        menuExport    = 'تصدير التحديد'
        menuImport    = 'استيراد التحديد'
        menuRescan    = 'إعادة فحص الجهاز'
        menuShortcuts = 'اختصارات لوحة المفاتيح'
        menuAbout     = 'حول البرنامج'
        moreTip       = 'المزيد'
        viewGrid      = 'عرض شبكي'
        viewList      = 'عرض قائمة'
        shortcutsText = "Ctrl+K  /  Ctrl+F    بحث`nEsc    مسح البحث`nF5    إعادة فحص البرامج المثبّتة`nCtrl+S    تصدير التحديد`nCtrl+O    استيراد التحديد"
        aboutText     = "MeshalBox  v{0}`nثبّت عدة برامج دفعة واحدة باستخدام winget.`n`nhttps://github.com/{1}"
        updBtn        = 'يتوفر تحديث'
        updTip        = 'يتوفر إصدار جديد من MeshalBox'
        updTitle      = 'تحديث MeshalBox'
        updHead       = 'يتوفر إصدار جديد من MeshalBox.'
        updVer        = 'الإصدار الحالي: {0}   >>   الإصدار الجديد: {1}'
        updNotes      = 'ما الجديد:'
        updNoNotes    = 'لا توجد ملاحظات لهذا الإصدار.'
        updAsk        = 'هل تريد التحديث إلى الإصدار الجديد الآن؟ سيُغلق MeshalBox ثم يُعاد فتحه تلقائيًا.'
        updAskSrc     = 'هل تريد فتح صفحة تحميل الإصدار الجديد؟'
        updBusy       = 'يرجى الانتظار حتى تنتهي العملية الحالية ثم أعد المحاولة.'
        updDownloading = 'جارٍ تحميل التحديث...'
        updFail       = 'فشل التحديث:{0}{1}'
        selectVisible = 'تحديد المعروض'
        clearAll      = 'مسح'
        clearSel      = 'إلغاء التحديد'
        clearSearch   = 'مسح البحث'
        install       = 'تثبيت'
        installNone   = 'تثبيت البرامج'
        allInstalled  = 'كلها مثبّتة بالفعل'
        selectedNone  = 'لم تحدد أي برنامج. اضغط على بطاقة لتحديدها.'
        mixedShort    = 'التثبيت متوقف: تحديدك يضم برامج مثبّتة'
        mixedSel      = 'التثبيت متوقف لأن تحديدك يجمع برامج مثبّتة بالفعل مع برامج جديدة. حدّد برامج جديدة فقط لتثبيتها، أو برامج مثبّتة فقط لإزالتها.'
        cancel        = 'إيقاف'
        selected      = 'المحدد: {0}'
        ready         = 'جاهز'
        noResults     = 'لا توجد برامج مطابقة.'
        appsCount     = '{0} برنامج'
        cat_All = 'كل البرامج'; cat_Selected = 'المحدد'; cat_Browsers = 'المتصفحات'; cat_Gaming = 'الألعاب'
        cat_Communication = 'التواصل'; cat_Media = 'الوسائط'; cat_Development = 'البرمجة'
        cat_Utilities = 'الأدوات'; cat_Security = 'الأمان'; cat_Productivity = 'الإنتاجية'
        cat_Design = 'التصميم'; cat_Cloud = 'السحابة'; cat_Runtimes = 'المكتبات'
        cat_ProTools = 'أدوات احترافية'; cat_Microsoft = 'مايكروسوفت'; cat_Selfhosted = 'استضافة ذاتية'; cat_Store = 'تطبيقات المتجر'
        cat_Peripherals = 'الملحقات'; cat_Installed = 'المثبّتة'; cat_Emulators = 'المحاكيات'
        cat_MyPeripherals = 'كشف الأجهزة'
        emptyDev      = 'لم يتم التعرّف على أجهزة مدعومة'
        emptyDevHint  = 'وصّل ماوس أو كيبورد أو سماعة أو ذراع ألعاب من شركة مدعومة، ثم أعد الفحص.'
        emptyDevScan  = 'جارٍ فحص الأجهزة الموصولة...'
        devScanDone   = 'تمت مطابقة {0} برنامج مع أجهزتك الموصولة.'
        detectedLbl   = 'تم اكتشاف'
        scanTitle     = 'جارٍ فحص أجهزتك'
        scanSub       = 'جارٍ البحث عن التطبيقات المتوافقة...'
        scanStatus    = 'جارٍ اكتشاف البرامج المتاحة'
        devSummary    = '{0} جهاز · {1} برنامج'
        upgradeAll    = [string][char]0x21BB + '  تحديث الكل'
        uninstallBtn  = 'إزالة'
        st_uninstalling = [string][char]0x2715 + ' جارٍ الإزالة...'
        st_removed    = [string][char]0x2714 + ' تمت الإزالة'
        noInstalledSel = 'اختر أولًا برامج مثبّتة (التي عليها علامة "مثبّت" الخضراء).'
        confirmUninst = 'سيتم حذف {0} برنامج من هذا الجهاز. هل تريد المتابعة؟'
        confirmUninstTitle = 'تأكيد الإزالة'
        startUninst   = 'بدء إزالة {0} برنامج...'
        uninstNow     = 'جارٍ إزالة: {0}  ({1}/{2})'
        finishedUninst = 'اكتمل: {0} تمت إزالته، {1} فشل، {2} أُلغي.'
        confirmUpgrade = 'سيتم تحديث كل البرامج على هذا الجهاز التي يتوفر لها تحديث. هل تريد المتابعة؟'
        confirmUpgradeTitle = 'تأكيد التحديث'
        startUpgrade  = 'جارٍ البحث عن التحديثات وتحديث كل البرامج...'
        upgradingNow  = 'جارٍ تحديث كل البرامج... الرجاء الانتظار'
        upDone        = 'اكتمل التحديث: تم تحديث {0} برنامج.'
        upFinished    = 'اكتمل التحديث.'
        upNone        = 'كل البرامج محدّثة بالفعل.'
        upFailed      = 'اكتمل التحديث مع بعض الأخطاء. راجع السجل.'
        upCancelled   = 'تم إيقاف التحديث.'
        st_queued     = [string][char]0x25CB + ' في الانتظار'
        st_installing = [string][char]0x2B07 + ' جارٍ التثبيت...'
        st_done       = [string][char]0x2714 + ' تم التثبيت'
        st_already    = [string][char]0x2714 + ' مثبّت مسبقًا'
        st_installed  = [string][char]0x2714 + ' مثبّت'
        st_failed     = [string][char]0x2716 + ' فشل'
        st_cancelled  = [string][char]0x25A0 + ' أُلغي'
        st_manual     = [string][char]0x2197 + ' فُتحت صفحة التحميل'
        st_webtool    = [string][char]0x2197 + ' فُتح تطبيق الويب'
        webToolLog    = 'تم فتح أداة الضبط عبر الويب: {0}'
        noSel         = 'اختر برنامجًا واحدًا على الأقل.'
        confirmTitle  = 'تأكيد التثبيت'
        confirmMsg    = 'سيتم تثبيت {0} برنامج. هل تريد المتابعة؟'
        confirmMore   = '...و{0} أخرى'
        tipInstallNone   = 'حدّد برنامجًا واحدًا على الأقل لتفعيل التثبيت.'
        tipUninstallNone = 'حدّد برامج عليها علامة "مثبّت" الخضراء لتفعيل الإزالة.'
        emptyHint     = 'جرّب اسمًا آخر، أو اضغط Esc لمسح البحث.'
        emptySelected = 'لم تحدد شيئًا بعد. اضغط على أي بطاقة برنامج لتظهر هنا.'
        emptyInstalled = 'لم يتم رصد أي برنامج من الكتالوج على هذا الجهاز. اضغط F5 لإعادة الفحص.'
        catSkipped    = 'تم تجاهل {0} عنصر غير صالح في ملف applications.json.'
        exportTitle   = 'حفظ التحديد'
        importTitle   = 'تحميل تحديد'
        exportDone    = 'تم حفظ {0} في: {1}'
        importDone    = 'تم تحديد {0} من الملف.'
        importMiss    = 'تم تحديد {0} من الملف. {1} غير موجود في الكتالوج.'
        importFail    = 'تعذّرت قراءة الملف. استخدم ملف تحديد محفوظًا من MeshalBox.'
        exportNone    = 'لم تحدد أي برنامج بعد - حدّد بعض البرامج أولًا.'
        noWinget      = 'لم يتم العثور على winget. ثبّت "App Installer" من متجر Microsoft ثم أعد المحاولة.'
        adminWarn     = 'تنبيه: السكربت لا يعمل بصلاحيات المسؤول، وقد تظهر نوافذ طلب صلاحيات إضافية أثناء التثبيت.'
        wingetOk      = 'تم العثور على winget: {0}'
        startLog      = 'بدء تثبيت {0} برنامج...'
        finished      = 'اكتمل: {0} تم تثبيته، {1} مثبّت مسبقًا، {2} فشل، {3} أُلغي، {4} فُتحت صفحة تحميله للتثبيت اليدوي.'
        manualLog     = 'غير متوفر في winget - تم فتح صفحة التحميل الرسمية: {0}'
        cancelling    = 'جارٍ إيقاف التثبيت...'
        scanStart     = 'جارٍ فحص البرامج المثبّتة...'
        scanDone      = 'تم التعرّف على {0} برنامج مثبّت.'
        busyClose     = 'هناك عملية تثبيت جارية. أوقفها أولًا ثم أغلق النافذة.'
        installingNow = 'جارٍ تثبيت: {0}  ({1}/{2})'
        reboot        = 'قد تحتاج إلى إعادة تشغيل الجهاز.'
        failedCode    = 'فشل (رمز الخروج {0})'
        logTitle      = 'السجل'
        shortcutLog   = 'تم إنشاء اختصار على سطح المكتب: {0}'
        logosLog      = 'الشعارات المحمّلة: {0} من {1}. بدون شعار:'
        undo          = 'تراجع'
        dismiss       = 'إخفاء'
        showLog       = 'عرض السجل'
        clearedN      = 'تم إلغاء التحديد ({0})'
        btnCancel2    = 'إلغاء'
        btnClose      = 'إغلاق'
        noWingetAct   = 'احصل على App Installer'
        dlgInstallTitle = 'تثبيت {0}؟'
        dlgInstallBody  = 'سيتم تثبيتها واحدًا تلو الآخر. يمكنك الإيقاف في أي وقت.'
        btnInstallN   = 'تثبيت {0}'
        dlgUninstTitle  = 'إزالة {0}؟'
        dlgUninstBody   = 'ستُزال من هذا الجهاز. يمكنك تثبيتها مجددًا لاحقًا.'
        btnUninstN    = 'إزالة {0}'
        btnDeepUninst = 'إزالة + تنظيف عميق'
        dlgUninstNote = 'التنظيف العميق يبحث بعد الإزالة عن المجلدات ومفاتيح السجل وعناصر بدء التشغيل والمهام المجدولة المتبقية. تراجع القائمة قبل حذف أي شيء.'
        dlgLeftTitle  = 'تم العثور على بقايا'
        dlgLeftBody   = 'تم العثور على {0} عنصر متبقٍ. ألغِ تحديد ما تريد إبقاءه. المجلدات تذهب إلى سلة المحذوفات ومفاتيح السجل تُحفظ في نسخة احتياطية أولًا.'
        dlgLeftPersonal = 'العناصر المعلّمة Personal (مستندات وحفظ ألعاب) غير محددة افتراضيًا.'
        btnLeftSkip   = 'إبقاؤها'
        btnLeftDelete = 'حذف المحدد'
        leftNone      = 'التنظيف العميق: لم يتم العثور على بقايا.'
        leftKept      = 'التنظيف العميق: تم إبقاء البقايا.'
        leftDone      = 'انتهى التنظيف العميق: تم حذف {0} وفشل {1}.'
        leftBackup    = 'نسخة السجل الاحتياطية في: {0}'
        dlgUpgTitle   = 'تحديث كل البرامج؟'
        dlgUpgBody    = 'سيتم تحديث كل برنامج على هذا الجهاز له تحديث، بما فيها البرامج غير الموجودة في MeshalBox.'
        btnUpgAll     = 'تحديث الكل'
        updNow        = 'تحديث وإعادة فتح'
        updLater      = 'ليس الآن'
        updOpen       = 'فتح صفحة التحميل'
        closeTitle    = 'التثبيت جارٍ'
        closeBody     = 'الإغلاق الآن سيوقفه، وقد يبقى البرنامج الجاري تثبيته غير مكتمل.'
        btnKeep       = 'متابعة العملية'
        btnStopClose  = 'إيقاف وإغلاق'
        closeUpdTitle = 'التحديث جارٍ'
        closeUpd      = 'جارٍ تحميل التحديث. انتظر قليلًا ثم أغلق النافذة.'
        aboutVersion  = 'الإصدار {0}'
        aboutDesc     = 'ثبّت عدة برامج دفعة واحدة باستخدام winget.'
        aboutOpen     = 'فتح صفحة GitHub'
        shortcutRows  = @('Ctrl+K / Ctrl+F|بحث عن برنامج', 'Esc|مسح البحث أو إغلاق قائمة', 'F5|إعادة فحص الجهاز', 'Ctrl+S|تصدير التحديد', 'Ctrl+O|استيراد التحديد', 'Tab|الانتقال بين القائمة الجانبية والبرامج والأزرار', 'مفاتيح الأسهم|التنقل بين البرامج', 'Space|تحديد البرنامج المُركَّز عليه أو إلغاء تحديده')
        emptyNoMatch  = 'لا توجد برامج تطابق "{0}"'
        wgMore        = 'المزيد من WinGet'
        vdDescDl      = 'التعريف الرسمي لـ {0} (ملف {1}، مباشرة من الشركة). يُنزَّل ويُفكّ ضغطه في مجلد خاص على سطح المكتب ويُفتح - شغّل المثبّت بداخله.'
        vdDescWeb     = 'الأداة الرسمية على الويب لـ {0}: تُفتح في المتصفح بلا تثبيت.'
        vdKeyboard    = 'لوحة مفاتيح'; vdMouse = 'ماوس'; vdHeadset = 'سماعة'; vdOther = 'جهاز'
        vdSaved       = [string][char]0x2193 + ' فُكّ الضغط على سطح المكتب'
        vdLog         = 'تم فك ضغط التعريف في: {0}'
        vdFailLog     = 'تعذّر تنزيل ملف التعريف - فُتحت صفحة الشركة بدلًا منه: {0}'
        wgCat         = 'WinGet'
        wgDesc        = 'من WinGet - {0}'
        wgDescVer     = 'من WinGet - {0} - الإصدار {1}'
        wgCount       = '{0} من {1} + {2} من WinGet'
        wgSearching   = 'جارٍ البحث في WinGet عن "{0}"...'
        wgBuilding    = 'جارٍ تجهيز قائمة بحث WinGet (في أول تشغيل فقط، حوالي دقيقة)...'
        wgNone        = 'غير موجود في الكتالوج، ولا يوجد في WinGet برنامج بهذا الاسم أيضًا.'
        wgFail        = 'تعذّر البحث في WinGet الآن. تأكد من اتصال الإنترنت وحاول مرة أخرى.'
        wgTrFail      = 'تعذّرت ترجمة بعض أوصاف WinGet الآن، وتبقى بالإنجليزية.'
        emptyInCat    = 'البحث داخل «{0}» فقط.'
        emptyTip      = 'تحقق من الإملاء أو جرّب اسمًا أقصر.'
        actSearchAll  = 'ابحث في كل البرامج'
        emptySel2     = 'لم تحدد شيئًا بعد'
        emptySelHint  = 'اضغط على بطاقة برنامج لتظهر هنا.'
        actBrowse     = 'تصفّح كل البرامج'
        emptyScan     = 'جارٍ فحص هذا الجهاز...'
        emptyScanHint = 'ستظهر البرامج المثبّتة هنا بعد لحظات.'
        emptyInst     = 'لم يُعثر على برامج MeshalBox على هذا الجهاز'
        emptyInstHint = 'ثبّت بعضها، أو أعد الفحص إن ثبّتّ شيئًا مؤخرًا.'
        actRescan     = 'إعادة فحص الجهاز'
        resInstalled  = 'تم تثبيت {0}'
        resAlready    = '{0} مثبّت مسبقًا'
        resFailed     = 'فشل {0}'
        resCancelled  = 'أُلغي {0}'
        resManual     = 'فُتحت صفحة تحميل {0}'
        resRemoved    = 'تمت إزالة {0}'
    }
}

# ----------------------------------------------------------------------------
# 3. Application catalog  (loaded from applications.json)
#    Add your own apps by adding an entry to applications.json:
#    { "id": "Publisher.App", "en": "Name", "ar": "الاسم", "category": "Utilities", "domain": "site.com" }
#    (add  "source": "msstore"  for Store apps).  Find ids with:  winget search <name>
# ----------------------------------------------------------------------------
$CategoryOrder = @('All', 'Selected', 'Installed', 'Browsers', 'Gaming', 'Emulators', 'Peripherals', 'MyPeripherals', 'Communication', 'Media', 'Development',
                   'Utilities', 'Security', 'Productivity', 'Design', 'Cloud', 'Runtimes',
                   'ProTools', 'Microsoft', 'Selfhosted', 'Store')
$CategoryGlyph = @{
    # Monochrome Segoe Fluent / MDL2 icon glyphs (same colour as the text, no coloured emoji)
    All = [string][char]0xE8A9; Selected = [string][char]0xE73E; Installed = [string][char]0xE7B8
    Browsers = [string][char]0xE774; Gaming = [string][char]0xE7FC; Emulators = [string][char]0xE7F4
    Peripherals = [string][char]0xE765; MyPeripherals = [string][char]0xE772
    Communication = [string][char]0xE8F2; Media = [string][char]0xE714
    Development = [string][char]0xE943; Utilities = [string][char]0xE90F
    Security = [string][char]0xEA18; Productivity = [string][char]0xE8A5
    Design = [string][char]0xE70F; Cloud = [string][char]0xE753
    Runtimes = [string][char]0xE950
    ProTools = [string][char]0xE90F; Microsoft = [string][char]0xE737
    Selfhosted = [string][char]0xEDA2; Store = [string][char]0xE719
}

# Bright colours so the (monochrome) emoji glyphs are clearly visible on the dark background
$CategoryColor = @{
    All = '#E5E7EB'; Selected = '#4ADE80'; Installed = '#A78BFA'; Browsers = '#60A5FA'; Gaming = '#C084FC'; Emulators = '#818CF8'; Peripherals = '#F9A8D4'; MyPeripherals = '#F0ABFC'
    Communication = '#34D399'; Media = '#F472B6'; Development = '#38BDF8'; Utilities = '#FBBF24'
    Security = '#F87171'; Productivity = '#A3E635'; Design = '#FB923C'; Cloud = '#7DD3FC'
    Runtimes = '#CBD5E1'
    ProTools = '#FCA5A5'; Microsoft = '#93C5FD'; Selfhosted = '#86EFAC'; Store = '#FDE68A'
}

# Darker versions of the same colours so the icons stay readable on the light background
$CategoryColorLight = @{
    All = '#6B7280'; Selected = '#16A34A'; Installed = '#7C3AED'; Browsers = '#2563EB'; Gaming = '#9333EA'; Emulators = '#4F46E5'; Peripherals = '#DB2777'; MyPeripherals = '#C026D3'
    Communication = '#059669'; Media = '#BE185D'; Development = '#0284C7'; Utilities = '#D97706'
    Security = '#DC2626'; Productivity = '#65A30D'; Design = '#EA580C'; Cloud = '#0891B2'
    Runtimes = '#64748B'
    ProTools = '#E11D48'; Microsoft = '#1D4ED8'; Selfhosted = '#15803D'; Store = '#CA8A04'
}

$script:Apps = New-Object System.Collections.Generic.List[MeshalApp]
$script:ById = @{}
$script:CatalogSkipped = 0
$palette = @('#3B82F6', '#8B5CF6', '#EC4899', '#F59E0B', '#10B981', '#06B6D4', '#EF4444', '#6366F1', '#14B8A6', '#F97316')

# Catalog source: embedded copy (portable EXE) or applications.json next to the script (or -AppsFile).
$catalog = $null
if ($EmbeddedCatalogB64.Length -gt 100) {
    try { $catalog = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($EmbeddedCatalogB64)) | ConvertFrom-Json } catch { $catalog = $null }
}
if (-not $catalog) {
    $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
    if (-not $AppsFile) { $AppsFile = Join-Path $scriptDir 'applications.json' }
    if ((-not (Test-Path -LiteralPath $AppsFile)) -and (Test-Path -LiteralPath (Join-Path $scriptDir 'Data\applications.json'))) { $AppsFile = Join-Path $scriptDir 'Data\applications.json' }
    if (-not (Test-Path -LiteralPath $AppsFile)) {
        [void][System.Windows.MessageBox]::Show("applications.json was not found next to the script:`n$AppsFile`n`nلم يتم العثور على ملف applications.json بجانب البرنامج.", 'MeshalBox', 'OK', 'Error')
        exit 1
    }
    try {
        $catalog = Get-Content -LiteralPath $AppsFile -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    catch {
        [void][System.Windows.MessageBox]::Show("Could not read applications.json:`n$($_.Exception.Message)", 'MeshalBox', 'OK', 'Error')
        exit 1
    }
}

$StoreGlyph = @{
    '9WZDNCRFHVN5' = 0x1F9EE; '9WZDNCRFJBBG' = 0x1F4F7; '9WZDNCRFJ3PR' = 0x23F0;  '9N8MHTPHNGVV' = 0x1F6E0; '9NBLGGH4R32N' = 0x1F4AC
    '9PKDZBMV1H3T' = 0x2753;  '9WZDNCRFJ3PT' = 0x1F3B5; '9NTXGKQ8P7N0' = 0x1F4F1; '9WZDNCRFJ3P2' = 0x1F3AC; '9MSMLRH6LZF3' = 0x1F4DD
    '9PCFS5B6T72H' = 0x1F3A8; '9NMPJ99VJBWV' = 0x1F4F2; '9WZDNCRFJBH4' = 0x1F5BC; '9P7BP5VNWKX5' = 0x1F91D; '9MZ95KL8MR0L' = 0x2702
    '9WZDNCRFHWD2' = 0x1F0CF; '9WZDNCRFHWKN' = 0x1F399; '9PC1H9VN18CM' = 0x1F680; '9NBLGGH4QGHW' = 0x1F5D2
}
$domCount = @{}
foreach ($e in $catalog.apps) { if ($e.domain) { $domCount[[string]$e.domain]++ } }
function Get-IconSlug([string]$Name) {
    return (($Name.ToLowerInvariant() -replace '\+', 'plus' -replace '[^a-z0-9]+', '-').Trim('-'))
}
foreach ($e in $catalog.apps) {
    if (-not $e.id -or -not $e.en) { continue }
    # Safety: ids are placed into a cmd.exe command line, so only allow winget-style ids (or https links for 'web' entries)
    if ([string]$e.source -eq 'web') { if ([string]$e.id -notmatch '^https://[^\s"&|<>^]+$') { $script:CatalogSkipped++; continue } }
    elseif ([string]$e.id -notmatch '^[A-Za-z0-9][A-Za-z0-9.\-_+]*$') { $script:CatalogSkipped++; continue }
    if ([string]$e.source -eq 'direct') { if ([string]$e.url -notmatch '^https://[^\s"&|<>^]+\.(exe|zip)$') { $script:CatalogSkipped++; continue } }
    if ([string]$e.source -eq 'portable') {
        # GitHub release archive that is unpacked into %LocalAppData%\<dir> (values end up in paths and a regex, so keep them strict)
        if (([string]$e.repo -notmatch '^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$') -or ([string]$e.asset -notmatch '^[A-Za-z0-9_.\-\\*+?|()\[\]^$]+$') -or ([string]$e.dir -notmatch '^[A-Za-z0-9._-]+$') -or ([string]$e.exe -notmatch '^[A-Za-z0-9._-]+\.exe$')) { $script:CatalogSkipped++; continue }
    }
    if ($script:ById.ContainsKey([string]$e.id)) { continue }   # never list the same program twice
    $a = New-Object MeshalApp
    $a.Id = [string]$e.id; $a.NameEn = [string]$e.en
    $a.NameAr = if ($e.ar) { [string]$e.ar } else { [string]$e.en }
    $a.Category = [string]$e.category; $a.Domain = [string]$e.domain
    $a.DescEn = if ($e.desc) { [string]$e.desc } else { '' }
    $a.DescAr = if ($e.descAr) { [string]$e.descAr } else { $a.DescEn }
    $a.Source = if ($e.source) { [string]$e.source } else { '' }
    if ($e.pkg) { $a.Pkg = [string]$e.pkg }
    if ($e.lingers -eq $true) { $a.Lingers = $true }
    if ($e.cli -eq $true) { $a.Cli = $true }
    if ($e.webtool -eq $true) { $a.WebTool = $true }
    if ($e.detect) {
        if ($e.detect.kw)  { $a.DetectKw  = [string[]]@($e.detect.kw  | ForEach-Object { [string]$_ }) }
        if ($e.detect.vid) { $a.DetectVid = [string[]]@($e.detect.vid | ForEach-Object { ([string]$_).ToUpper() }) }
        if ($e.detect.group) { $a.DetectGroup = [string]$e.detect.group }
        if ($e.detect.models) { $a.DetectModels = [string[]]@($e.detect.models | ForEach-Object { [string]$_ }) }
        if ($e.detect.priority) { $a.DetectPriority = [int]$e.detect.priority }
    }
    if ($e.installed) {
        if ($e.installed.names) { $a.InstNames = [string[]]@($e.installed.names | ForEach-Object { [string]$_ }) }
        if ($e.installed.paths) { $a.InstPaths = [string[]]@($e.installed.paths | ForEach-Object { [string]$_ }) }
    }
    if ($e.url) { $a.Url = [string]$e.url }
    if ($e.dir) { $a.Dir = [string]$e.dir }
    if ($e.repo) { $a.Repo = [string]$e.repo }
    if ($e.asset) { $a.Asset = [string]$e.asset }
    if ($e.exe) { $a.Exe = [string]$e.exe }
    if ($e.keep) { $a.Keep = [string[]]@($e.keep | ForEach-Object { [string]$_ }) }
    if ($e.extras -and $e.extras.folder) { $a.Extras = $e.extras }
    if ($TileOverride.ContainsKey($a.Id)) { $a.TileForce = $TileOverride[$a.Id] }
    if (([string]$e.tile -eq 'black') -or ([string]$e.tile -eq 'white')) { $a.TileForce = [string]$e.tile }   # catalog override for a logo that looks wrong
    $a.Initial = $a.NameEn.Substring(0, 1).ToUpper()
    if ((-not $a.Domain) -and $StoreGlyph.ContainsKey($a.Id)) { $a.Initial = [char]::ConvertFromUtf32([int]$StoreGlyph[$a.Id]) }
    $sum = 0; foreach ($ch in $a.Id.ToCharArray()) { $sum += [int]$ch }
    $a.Color = $palette[$sum % $palette.Count]
    # Logo source: icon name from the catalog, else the app's website, else (no website) a guess from the app name
    $a.IconHost = $a.Domain
    if ($e.icon) {
        $a.IconSlug = [string]$e.icon; $a.IconExplicit = $true
        if ($a.IconSlug -match '^https?://') {
            # direct link to a logo image: the cache key is made from the link itself (last 60 characters, letters and digits only)
            $lk = ($a.IconSlug -replace '^https?://', '') -replace '[^a-zA-Z0-9]', '_'
            if ($lk.Length -gt 60) { $lk = $lk.Substring($lk.Length - 60) }
            $a.IconKey = 'icon-url-' + $lk
        }
        else { $a.IconKey = 'icon-' + $a.IconSlug }
        # "iconOnly": the logo named in the catalog is the app's own logo - do not fall back to the company website's icon
        if ($e.iconOnly -eq $true) { $a.IconHost = '' }
    }
    else {
        if ($a.Source -ne 'msstore') { if ((-not $a.Domain) -or ($domCount[$a.Domain] -eq 1)) { $a.IconSlug = Get-IconSlug $a.NameEn } }
        if ($a.Domain) { $a.IconKey = $a.Domain }
        elseif ($a.IconSlug) { $a.IconKey = 'icon-' + $a.IconSlug }
    }
    $script:Apps.Add($a)
    $script:ById[$a.Id] = $a
}


# ----------------------------------------------------------------------------
# 4. Settings, paths, language
# ----------------------------------------------------------------------------
$SettingsDir  = Join-Path $env:APPDATA 'MeshalBox'
$SettingsFile = Join-Path $SettingsDir 'settings.json'
$IconCache    = Join-Path $env:LOCALAPPDATA 'MeshalBox\icons_v3'
# One-time migration from the old name (PSPackageManager) so logos/settings are kept
try {
    $oldLocal = Join-Path $env:LOCALAPPDATA 'PSPackageManager'
    $oldRoam  = Join-Path $env:APPDATA 'PSPackageManager'
    $newLocal = Join-Path $env:LOCALAPPDATA 'MeshalBox'
    $newRoam  = Join-Path $env:APPDATA 'MeshalBox'
    if ((Test-Path $oldLocal) -and -not (Test-Path $newLocal)) { Move-Item $oldLocal $newLocal -Force }
    if ((Test-Path $oldRoam)  -and -not (Test-Path $newRoam))  { Move-Item $oldRoam  $newRoam  -Force }
} catch { }
try { Remove-Item (Join-Path $env:LOCALAPPDATA 'MeshalBox\icons') -Recurse -Force -ErrorAction SilentlyContinue } catch { }
foreach ($d in @($SettingsDir, $IconCache)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
}
# Logo logic v5: sharpness-aware downloader -> drop every cached logo once so blurry ones are replaced by sharp ones
try {
    $iconMarker5 = Join-Path $IconCache '.logic_v5'
    if (-not (Test-Path $iconMarker5)) {
        Get-ChildItem -Path $IconCache -Include '*.png', '*.miss' -Recurse -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        Set-Content -Path $iconMarker5 -Value ''
    }
} catch { }
# Logo logic v4: forget the old "no logo found" marks once, so the improved downloader retries those apps
try {
    $iconMarker = Join-Path $IconCache '.logic_v4'
    if (-not (Test-Path $iconMarker)) {
        Get-ChildItem -Path $IconCache -Filter '*.miss' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        Set-Content -Path $iconMarker -Value ''
    }
} catch { }

$script:DebugLogFile = Join-Path $SettingsDir 'meshalbox.log'
function Write-DebugLog {
    param([string]$Text)
    try {
        if ((Test-Path $script:DebugLogFile) -and ((Get-Item $script:DebugLogFile).Length -gt 512KB)) { Move-Item $script:DebugLogFile ($script:DebugLogFile + '.old') -Force }
        Add-Content -Path $script:DebugLogFile -Value ('[{0:yyyy-MM-dd HH:mm:ss}] {1}' -f (Get-Date), $Text) -Encoding UTF8
    } catch { }
}

function Save-Settings {
    try { $v = $script:ViewMode; if (-not $v) { $v = $script:SavedView }; @{ lang = $script:Lang; theme = $script:Theme; palette = $script:Palette; view = $v } | ConvertTo-Json | Set-Content -Path $SettingsFile -Encoding UTF8 } catch { }
}

# Saving settings writes a file; for theme clicks it is postponed (and merged) so it never delays the animation.
$script:SaveTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:SaveTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$script:SaveTimer.Add_Tick({ $script:SaveTimer.Stop(); Save-Settings })
function Request-SaveSettings { $script:SaveTimer.Stop(); $script:SaveTimer.Start() }

$script:Lang = 'en'
if ($Language -ne 'auto') {
    $script:Lang = $Language
}
else {
    $saved = $null
    try { if (Test-Path $SettingsFile) { $saved = (Get-Content $SettingsFile -Raw | ConvertFrom-Json).lang } } catch { }
    if ($saved -in @('en', 'ar')) { $script:Lang = $saved }
    elseif ((Get-UICulture).TwoLetterISOLanguageName -eq 'ar') { $script:Lang = 'ar' }
}
$script:T = $Strings[$script:Lang]

# Theme: 'dark' (default) or 'light' - remembered between runs
$script:Theme = 'dark'
try {
    if (Test-Path $SettingsFile) {
        $savedTheme = (Get-Content $SettingsFile -Raw | ConvertFrom-Json).theme
        if ($savedTheme -in @('dark', 'light')) { $script:Theme = $savedTheme }
    }
} catch { }

$script:Palette = 'classic'     # default colour palette
try {
    if (Test-Path $SettingsFile) {
        $savedPal = (Get-Content $SettingsFile -Raw | ConvertFrom-Json).palette
        if ($savedPal) {
            $script:Palette = [string]$savedPal   # validated in Get-ThemeTable
            if ($script:Palette -eq 'mono') { $script:Palette = 'steel' }       # Mono was replaced by Steel
            elseif ($script:Palette -eq 'amber') { $script:Palette = 'gold' }   # Amber was replaced by Royal Gold
        }
    }
} catch { }

$script:SavedView = 'grid'
try {
    if (Test-Path $SettingsFile) {
        $sv = (Get-Content $SettingsFile -Raw | ConvertFrom-Json).view
        if ($sv -in @('grid', 'list')) { $script:SavedView = $sv }
    }
} catch { }

# ----------------------------------------------------------------------------
# 5. XAML user interface
# ----------------------------------------------------------------------------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="1240" Height="820" MinWidth="960" MinHeight="640"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource BgWindow}"
        FontFamily="Segoe UI Variable Text, Segoe UI" TextOptions.TextFormattingMode="Ideal" UseLayoutRounding="True">
  <Window.Resources>

    <LinearGradientBrush x:Key="AccentBrush" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#2563EB" Offset="0"/>
      <GradientStop Color="#6A48E0" Offset="1"/>
    </LinearGradientBrush>

    <!-- Keyboard-only focus rings (FocusVisualStyle is not shown after a mouse click). FocusRing is theme-aware. -->
    <Style x:Key="FocusRingBtn">
      <Setter Property="Control.Template">
        <Setter.Value>
          <ControlTemplate><Rectangle Margin="-3" RadiusX="13" RadiusY="13" Stroke="{DynamicResource FocusRing}" StrokeThickness="2" IsHitTestVisible="False"/></ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="FocusRingCard">
      <Setter Property="Control.Template">
        <Setter.Value>
          <ControlTemplate><Rectangle Margin="4" RadiusX="19" RadiusY="19" Stroke="{DynamicResource FocusRing}" StrokeThickness="2" IsHitTestVisible="False"/></ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Slim dark scrollbar -->
    <Style x:Key="ScrollPage" TargetType="RepeatButton">
      <Setter Property="Focusable" Value="False"/>
      <Setter Property="IsTabStop" Value="False"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RepeatButton"><Border Background="Transparent"/></ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="ScrollThumb" TargetType="Thumb">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Thumb">
            <Border x:Name="t" CornerRadius="2" Background="{DynamicResource ThumbBg}" Margin="2,0"/>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="t" Property="Background" Value="{DynamicResource ThumbHover}"/></Trigger>
              <Trigger Property="IsDragging" Value="True"><Setter TargetName="t" Property="Background" Value="{DynamicResource Accent}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" IsDirectionReversed="True">
                <Track.DecreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageUpCommand" Style="{StaticResource ScrollPage}"/>
                </Track.DecreaseRepeatButton>
                <Track.Thumb>
                  <Thumb Style="{StaticResource ScrollThumb}"/>
                </Track.Thumb>
                <Track.IncreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageDownCommand" Style="{StaticResource ScrollPage}"/>
                </Track.IncreaseRepeatButton>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Rounded button -->
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingBtn}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="Background" Value="{DynamicResource BtnBg}"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="Margin" Value="4,0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="10" Padding="{TemplateBinding Padding}"
                    BorderBrush="{DynamicResource BtnBorder}" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.88"/><Setter TargetName="b" Property="BorderBrush" Value="{DynamicResource HoverBorder}"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.35"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="LangBtn" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingBtn}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="Background" Value="{DynamicResource BtnBg}"/>
      <Setter Property="Margin" Value="4,0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="19" Padding="18,7"
                    BorderBrush="{DynamicResource BtnBorder}" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="{DynamicResource HoverBorder}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.75"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.35"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnPrimary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="{DynamicResource Accent}"/>
      <Setter Property="Foreground" Value="{DynamicResource OnAccent}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="26,11"/>
    </Style>
    <Style x:Key="BtnDanger" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#DC2626"/>
      <Setter Property="Foreground" Value="White"/>
    </Style>

    <!-- Search box -->
    <Style x:Key="SearchBox" TargetType="TextBox">
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="CaretBrush" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Padding" Value="40,10,38,10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="bd" Background="{DynamicResource InputBg}" BorderBrush="{DynamicResource SearchBorder}" BorderThickness="1" CornerRadius="10" Padding="0,10,0,10" SnapsToDevicePixels="True" UseLayoutRounding="True">
              <ScrollViewer x:Name="PART_ContentHost"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="{DynamicResource SearchBorderHover}"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="{DynamicResource Accent}"/><Setter TargetName="bd" Property="Background" Value="{DynamicResource InputBgFocus}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="IconBtn" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingBtn}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextSec}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Width="28" Height="28" CornerRadius="14" Background="Transparent">
              <TextBlock Text="&#x2715;" FontSize="11" HorizontalAlignment="Center" VerticalAlignment="Center" Foreground="{TemplateBinding Foreground}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="{DynamicResource Edge}"/><Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Category list item -->
    <Style x:Key="MeshalCat" TargetType="ListBoxItem">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Grid Margin="0,1">
              <Border x:Name="bd" CornerRadius="9" Padding="11,7,11,7" Margin="7,0,0,0" Background="Transparent" BorderBrush="Transparent" BorderThickness="1">
                <ContentPresenter/>
              </Border>
              <!-- selected marker: a small bar on the edge that grows in -->
              <Border x:Name="ind" Width="3" Height="20" CornerRadius="2" Background="{DynamicResource Accent}"
                      HorizontalAlignment="Left" VerticalAlignment="Center" Margin="0" Opacity="0" IsHitTestVisible="False"
                      RenderTransformOrigin="0.5,0.5">
                <Border.RenderTransform><ScaleTransform x:Name="indScale" ScaleY="0.3"/></Border.RenderTransform>
              </Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="{DynamicResource CatHover}"/></Trigger>
              <Trigger Property="IsSelected" Value="True">
                <Setter TargetName="bd" Property="Background" Value="{DynamicResource CatSelected}"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="{DynamicResource HoverBorder}"/>
                <Trigger.EnterActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="ind" Storyboard.TargetProperty="Opacity" To="1" Duration="0:0:0.15"/>
                      <DoubleAnimation Storyboard.TargetName="indScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.18"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.EnterActions>
                <Trigger.ExitActions>
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetName="ind" Storyboard.TargetProperty="Opacity" To="0" Duration="0:0:0.10"/>
                      <DoubleAnimation Storyboard.TargetName="indScale" Storyboard.TargetProperty="ScaleY" To="0.3" Duration="0:0:0.10"/>
                    </Storyboard>
                  </BeginStoryboard>
                </Trigger.ExitActions>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- App card (a CheckBox dressed as a card: click anywhere to select) -->
    <Style x:Key="Card" TargetType="CheckBox">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingCard}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="card" Background="{DynamicResource CardBg}" Width="{DynamicResource CardW}" MinHeight="170" Margin="6" CornerRadius="14"
                    BorderBrush="{DynamicResource Edge}" BorderThickness="1" Padding="16,14,14,12">
              <Grid>
                <Grid.RowDefinitions>
                  <RowDefinition Height="Auto"/>
                  <RowDefinition Height="Auto"/>
                  <RowDefinition Height="Auto"/>
                  <RowDefinition Height="*"/>
                  <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Grid Grid.Row="0">
                  <Grid Width="48" Height="48" HorizontalAlignment="Left" VerticalAlignment="Top">
                    <Border CornerRadius="12" Background="{Binding Color}">
                      <Border.Style>
                        <Style TargetType="Border">
                          <Style.Triggers>
                            <DataTrigger Binding="{Binding HasIcon}" Value="True"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger>
                          </Style.Triggers>
                        </Style>
                      </Border.Style>
                      <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="27" FontWeight="Bold"
                                 HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <Border CornerRadius="12" Background="{Binding TileBg}" BorderBrush="{DynamicResource Edge}" BorderThickness="1" Padding="7">
                      <Border.Style>
                        <Style TargetType="Border">
                          <Style.Triggers>
                            <DataTrigger Binding="{Binding HasIcon}" Value="False"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger>
                          </Style.Triggers>
                        </Style>
                      </Border.Style>
                      <Image Source="{Binding Icon}" Width="{Binding IconSize}" Height="{Binding IconSize}" Stretch="Uniform"
                             HorizontalAlignment="Center" VerticalAlignment="Center"
                             RenderOptions.BitmapScalingMode="HighQuality"/>
                    </Border>
                  </Grid>
                  <Border x:Name="tick" Width="24" Height="24" CornerRadius="12" Background="#00000000"
                          BorderBrush="{DynamicResource TickBorder}" BorderThickness="1.5" HorizontalAlignment="Right" VerticalAlignment="Top">
                    <Ellipse x:Name="mark" Width="12" Height="12" Fill="{DynamicResource Accent}" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
                  </Border>
                </Grid>
                <TextBlock Grid.Row="1" Text="{Binding DisplayName}" Foreground="{DynamicResource TextPrimary}" FontSize="14.5" FontWeight="SemiBold"
                           Margin="0,12,0,0" TextTrimming="CharacterEllipsis"/>
                <!-- Description lives inside the card (no hover tooltip) -->
                <TextBlock Grid.Row="2" Text="{Binding Tip}" Foreground="{DynamicResource TextSec2}" FontSize="12.5" LineHeight="17"
                           LineStackingStrategy="BlockLineHeight" TextWrapping="Wrap" Margin="0,4,0,0"/>
                <Grid Grid.Row="4" Margin="0,6,0,0">
                  <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                  </Grid.ColumnDefinitions>
                  <TextBlock Grid.Column="0" Text="{Binding CategoryName}" Foreground="{DynamicResource TextMuted}" FontSize="12.5"
                             VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                  <StackPanel Grid.Column="1">
                    <Border CornerRadius="9" Padding="0,2" Margin="8,0,0,0" HorizontalAlignment="Right" VerticalAlignment="Center" MaxWidth="110">
                    <Border.Style>
                      <Style TargetType="Border">
                        <Setter Property="Background" Value="Transparent"/>
                        <Style.Triggers>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_queued"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_installing"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_uninstalling"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_removed"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_manual"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_done"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_already"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_installed"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_failed"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                          <DataTrigger Binding="{Binding StatusKey}" Value="st_cancelled"><Setter Property="Background" Value="Transparent"/></DataTrigger>
                        </Style.Triggers>
                      </Style>
                    </Border.Style>
                    <TextBlock Text="{Binding Status}" FontSize="12.5" FontWeight="SemiBold" TextAlignment="Center" TextTrimming="CharacterEllipsis">
                      <TextBlock.Style>
                        <Style TargetType="TextBlock">
                          <Setter Property="Foreground" Value="{DynamicResource TextSec2}"/>
                          <Style.Triggers>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_installing"><Setter Property="Foreground" Value="{DynamicResource StInfoFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_uninstalling"><Setter Property="Foreground" Value="{DynamicResource StInfoFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_removed"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_manual"><Setter Property="Foreground" Value="{DynamicResource StInfoFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_done"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_already"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_installed"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_failed"><Setter Property="Foreground" Value="{DynamicResource StErrFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding StatusKey}" Value="st_cancelled"><Setter Property="Foreground" Value="{DynamicResource StWarnFg}"/></DataTrigger>
                          </Style.Triggers>
                        </Style>
                      </TextBlock.Style>
                    </TextBlock>
                  </Border>
                  </StackPanel>
                </Grid>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="card" Property="BorderBrush" Value="{DynamicResource HoverBorder}"/>
                <Setter TargetName="tick" Property="BorderBrush" Value="{DynamicResource TickHover}"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="card" Property="Background" Value="{DynamicResource CardChecked}"/>
                <Setter TargetName="card" Property="BorderBrush" Value="{DynamicResource Accent}"/>
                <Setter TargetName="tick" Property="BorderBrush" Value="{DynamicResource Accent}"/>
                <Setter TargetName="mark" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Rounded progress bar -->
    <Style x:Key="Prog" TargetType="ProgressBar">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border x:Name="PART_Track" Background="Transparent"/>
              <Border x:Name="PART_Indicator" HorizontalAlignment="Left" Background="{DynamicResource Accent}"/>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Item of the "more" menu -->
    <Style x:Key="MenuBtn" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingBtn}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="8" Padding="14,9" Background="Transparent">
              <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="{DynamicResource CatHover}"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Appearance panel button (mode + colour choices); Tag="sel" marks the active one -->
    <Style x:Key="PalBtn" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingBtn}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="9" Padding="12,9" Background="{DynamicResource BtnBg}"
                    BorderBrush="{DynamicResource BtnBorder}" BorderThickness="1">
              <ContentPresenter HorizontalAlignment="Left" VerticalAlignment="Center" RecognizesAccessKey="False"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="{DynamicResource HoverBorder}"/></Trigger>
              <Trigger Property="Tag" Value="sel">
                <Setter TargetName="b" Property="BorderBrush" Value="{DynamicResource Accent}"/>
                <Setter TargetName="b" Property="Background" Value="{DynamicResource CardChecked}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Small view-switch button (grid / list) -->
    <Style x:Key="ViewBtn" TargetType="Button">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingBtn}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="FontFamily" Value="Segoe Fluent Icons, Segoe MDL2 Assets"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Width="36" Height="34" CornerRadius="8" Background="{TemplateBinding Background}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.8"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Status text colours (shared by the list rows) -->
    <Style x:Key="StatusText" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{DynamicResource TextSec2}"/>
      <Setter Property="FontSize" Value="12.5"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
      <Style.Triggers>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_installing"><Setter Property="Foreground" Value="{DynamicResource StInfoFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_uninstalling"><Setter Property="Foreground" Value="{DynamicResource StInfoFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_removed"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_manual"><Setter Property="Foreground" Value="{DynamicResource StInfoFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_done"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_already"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_installed"><Setter Property="Foreground" Value="{DynamicResource StOkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_failed"><Setter Property="Foreground" Value="{DynamicResource StErrFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding StatusKey}" Value="st_cancelled"><Setter Property="Foreground" Value="{DynamicResource StWarnFg}"/></DataTrigger>
      </Style.Triggers>
    </Style>

    <!-- App row (list view): same CheckBox-as-card idea, one app per line -->
    <Style x:Key="CardRow" TargetType="CheckBox">
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRingBtn}"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="card" Background="{DynamicResource CardBg}" Width="{DynamicResource CardW}" MinHeight="68" Margin="6,3" CornerRadius="12"
                    BorderBrush="{DynamicResource Edge}" BorderThickness="1" Padding="14,8,16,8">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="Auto"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="150"/>
                  <ColumnDefinition Width="110"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Grid Grid.Column="0" Width="42" Height="42" VerticalAlignment="Center" Margin="0,0,14,0">
                  <Border CornerRadius="10" Background="{Binding Color}">
                    <Border.Style>
                      <Style TargetType="Border">
                        <Style.Triggers><DataTrigger Binding="{Binding HasIcon}" Value="True"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger></Style.Triggers>
                      </Style>
                    </Border.Style>
                    <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="21" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Border>
                  <Border CornerRadius="10" Background="{Binding TileBg}" BorderBrush="{DynamicResource Edge}" BorderThickness="1" Padding="4">
                    <Border.Style>
                      <Style TargetType="Border">
                        <Style.Triggers><DataTrigger Binding="{Binding HasIcon}" Value="False"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger></Style.Triggers>
                      </Style>
                    </Border.Style>
                    <Image Source="{Binding Icon}" Width="{Binding IconSize}" Height="{Binding IconSize}" Stretch="Uniform"
                           HorizontalAlignment="Center" VerticalAlignment="Center" RenderOptions.BitmapScalingMode="HighQuality"/>
                  </Border>
                </Grid>
                <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="0,0,16,0">
                  <TextBlock Text="{Binding DisplayName}" Foreground="{DynamicResource TextPrimary}" FontSize="14.5" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                  <TextBlock Text="{Binding Tip}" Foreground="{DynamicResource TextSec2}" FontSize="12.5" TextWrapping="Wrap" Margin="0,2,0,0"/>
                </StackPanel>
                <TextBlock Grid.Column="2" Text="{Binding CategoryName}" Foreground="{DynamicResource TextMuted}" FontSize="12.5" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                <TextBlock Grid.Column="3" Text="{Binding Status}" Style="{StaticResource StatusText}" VerticalAlignment="Center"/>
                <Border x:Name="tick" Grid.Column="4" Width="24" Height="24" CornerRadius="12" Background="#00000000"
                        BorderBrush="{DynamicResource TickBorder}" BorderThickness="1.5" VerticalAlignment="Center">
                  <Ellipse x:Name="mark" Width="12" Height="12" Fill="{DynamicResource Accent}" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
                </Border>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="card" Property="BorderBrush" Value="{DynamicResource HoverBorder}"/>
                <Setter TargetName="tick" Property="BorderBrush" Value="{DynamicResource TickHover}"/>
              </Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="card" Property="Background" Value="{DynamicResource CardChecked}"/>
                <Setter TargetName="card" Property="BorderBrush" Value="{DynamicResource Accent}"/>
                <Setter TargetName="tick" Property="BorderBrush" Value="{DynamicResource Accent}"/>
                <Setter TargetName="mark" Property="Visibility" Value="Visible"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <DataTemplate x:Key="tplGrid">
      <CheckBox Style="{StaticResource Card}" IsChecked="{Binding IsSelected, Mode=TwoWay}"
                AutomationProperties.Name="{Binding DisplayName}" AutomationProperties.HelpText="{Binding Tip}"/>
    </DataTemplate>
    <DataTemplate x:Key="tplList">
      <CheckBox Style="{StaticResource CardRow}" IsChecked="{Binding IsSelected, Mode=TwoWay}"
                AutomationProperties.Name="{Binding DisplayName}" AutomationProperties.HelpText="{Binding Tip}"/>
    </DataTemplate>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- Header -->
    <Grid Grid.Row="0">
      <Border Padding="24,16" Background="{DynamicResource HeaderBg}" BorderBrush="{DynamicResource Line}" BorderThickness="0,0,0,1">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
            <!-- Animated logo: apps drop into an open box, it closes and a check mark appears; grows slightly on hover -->
            <Border x:Name="imgLogo" Width="48" Height="48" Margin="0,0,14,0" CornerRadius="12" Background="#000000" BorderBrush="#2A2A2E" BorderThickness="1" Cursor="Hand" RenderTransformOrigin="0.5,0.5" SnapsToDevicePixels="False" UseLayoutRounding="False">
              <Border.RenderTransform>
                <TransformGroup>
                  <ScaleTransform ScaleX="1" ScaleY="1"/>
                  <TranslateTransform X="0" Y="0"/>
                </TransformGroup>
              </Border.RenderTransform>
              <!-- FlowDirection is fixed so the check mark is not mirrored in the Arabic (right-to-left) layout -->
              <Canvas Width="46" Height="46" ClipToBounds="True" FlowDirection="LeftToRight">
                <Rectangle x:Name="popA" Canvas.Left="14" Canvas.Top="0" Width="6" Height="6" RadiusX="2" RadiusY="2" Fill="{DynamicResource Accent}" Opacity="0">
                  <Rectangle.RenderTransform><TranslateTransform x:Name="popAT" Y="-4"/></Rectangle.RenderTransform>
                </Rectangle>
                <Rectangle x:Name="popB" Canvas.Left="21" Canvas.Top="0" Width="6" Height="6" RadiusX="2" RadiusY="2" Fill="#F4F4F5" Opacity="0">
                  <Rectangle.RenderTransform><TranslateTransform x:Name="popBT" Y="-4"/></Rectangle.RenderTransform>
                </Rectangle>
                <Rectangle x:Name="popC" Canvas.Left="28" Canvas.Top="0" Width="6" Height="6" RadiusX="2" RadiusY="2" Fill="{DynamicResource Accent}" Opacity="0">
                  <Rectangle.RenderTransform><TranslateTransform x:Name="popCT" Y="-4"/></Rectangle.RenderTransform>
                </Rectangle>
                <Canvas>
                  <Canvas.RenderTransform><TranslateTransform x:Name="boxT" Y="0"/></Canvas.RenderTransform>
                  <Rectangle Canvas.Left="9" Canvas.Top="27" Width="28" Height="14" RadiusX="3" RadiusY="3" Fill="#F4F4F5"/>
                  <!-- check mark = two bars that grow (transforms only, so it stays light while the theme changes) -->
                  <Canvas x:Name="boxTick" Opacity="0">
                    <Rectangle Canvas.Left="16.1" Canvas.Top="32.6" Width="8.12" Height="2.8" RadiusX="1.4" RadiusY="1.4" Fill="#000000">
                      <Rectangle.RenderTransform><TransformGroup><ScaleTransform x:Name="tickA" ScaleX="0" CenterX="1.4" CenterY="1.4"/><RotateTransform Angle="41.19" CenterX="1.4" CenterY="1.4"/></TransformGroup></Rectangle.RenderTransform>
                    </Rectangle>
                    <Rectangle Canvas.Left="20.1" Canvas.Top="36.1" Width="13.06" Height="2.8" RadiusX="1.4" RadiusY="1.4" Fill="#000000">
                      <Rectangle.RenderTransform><TransformGroup><ScaleTransform x:Name="tickB" ScaleX="0" CenterX="1.4" CenterY="1.4"/><RotateTransform Angle="-43.03" CenterX="1.4" CenterY="1.4"/></TransformGroup></Rectangle.RenderTransform>
                    </Rectangle>
                  </Canvas>
                  <Rectangle Canvas.Left="9" Canvas.Top="22" Width="14" Height="4" RadiusX="1.5" RadiusY="1.5" Fill="{DynamicResource Accent}" RenderTransformOrigin="0,1">
                    <Rectangle.RenderTransform><RotateTransform x:Name="flapLRot" Angle="0"/></Rectangle.RenderTransform>
                  </Rectangle>
                  <Rectangle Canvas.Left="23" Canvas.Top="22" Width="14" Height="4" RadiusX="1.5" RadiusY="1.5" Fill="{DynamicResource Accent}" RenderTransformOrigin="1,1">
                    <Rectangle.RenderTransform><RotateTransform x:Name="flapRRot" Angle="0"/></Rectangle.RenderTransform>
                  </Rectangle>
                </Canvas>
              </Canvas>
              <Border.Triggers>
                <EventTrigger RoutedEvent="FrameworkElement.Loaded">
                  <BeginStoryboard>
                    <Storyboard RepeatBehavior="Forever" Timeline.DesiredFrameRate="60">
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="flapLRot" Storyboard.TargetProperty="Angle">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:0.32" Value="-108" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:1.728" Value="-108" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.112" Value="0" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.208" Value="-9" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.304" Value="0" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="0" KeySpline="0.42,0 0.58,1"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="flapRRot" Storyboard.TargetProperty="Angle">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:0.32" Value="108" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:1.728" Value="108" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.112" Value="0" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.208" Value="9" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.304" Value="0" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="0" KeySpline="0.42,0 0.58,1"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="popA" Storyboard.TargetProperty="Opacity">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:0.320" Value="0" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:0.512" Value="1" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.280" Value="1" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.312" Value="0" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="0" KeySpline="0.45,0 0.9,0.6"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="popAT" Storyboard.TargetProperty="Y">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="-4"/><SplineDoubleKeyFrame KeyTime="0:0:0.320" Value="-4" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.280" Value="28" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="28" KeySpline="0.45,0 0.9,0.6"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="popB" Storyboard.TargetProperty="Opacity">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:0.600" Value="0" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:0.792" Value="1" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.560" Value="1" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.592" Value="0" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="0" KeySpline="0.45,0 0.9,0.6"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="popBT" Storyboard.TargetProperty="Y">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="-4"/><SplineDoubleKeyFrame KeyTime="0:0:0.600" Value="-4" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.560" Value="28" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="28" KeySpline="0.45,0 0.9,0.6"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="popC" Storyboard.TargetProperty="Opacity">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:0.880" Value="0" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.072" Value="1" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.840" Value="1" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.872" Value="0" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="0" KeySpline="0.45,0 0.9,0.6"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="popCT" Storyboard.TargetProperty="Y">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="-4"/><SplineDoubleKeyFrame KeyTime="0:0:0.880" Value="-4" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:1.840" Value="28" KeySpline="0.45,0 0.9,0.6"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="28" KeySpline="0.45,0 0.9,0.6"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="boxT" Storyboard.TargetProperty="Y">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:2.048" Value="0" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.176" Value="1.6" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.368" Value="0" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="0" KeySpline="0.42,0 0.58,1"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="tickA" Storyboard.TargetProperty="ScaleX">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><LinearDoubleKeyFrame KeyTime="0:0:2.176" Value="0"/><LinearDoubleKeyFrame KeyTime="0:0:2.33" Value="1"/><LinearDoubleKeyFrame KeyTime="0:0:3.2" Value="1"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="tickB" Storyboard.TargetProperty="ScaleX">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><LinearDoubleKeyFrame KeyTime="0:0:2.33" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:2.624" Value="1" KeySpline="0,0 0.58,1"/><LinearDoubleKeyFrame KeyTime="0:0:3.2" Value="1"/>
                      </DoubleAnimationUsingKeyFrames>
                      <DoubleAnimationUsingKeyFrames Storyboard.TargetName="boxTick" Storyboard.TargetProperty="Opacity">
                        <LinearDoubleKeyFrame KeyTime="0:0:0" Value="0"/><SplineDoubleKeyFrame KeyTime="0:0:2.176" Value="0" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:2.24" Value="1" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:3.008" Value="1" KeySpline="0.42,0 0.58,1"/><SplineDoubleKeyFrame KeyTime="0:0:3.2" Value="0" KeySpline="0.42,0 0.58,1"/>
                      </DoubleAnimationUsingKeyFrames>
                    </Storyboard>
                  </BeginStoryboard>
                </EventTrigger>
                <EventTrigger RoutedEvent="UIElement.MouseEnter">
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleX)" To="1.12" Duration="0:0:0.18"/>
                      <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleY)" To="1.12" Duration="0:0:0.18"/>
                    </Storyboard>
                  </BeginStoryboard>
                </EventTrigger>
                <EventTrigger RoutedEvent="UIElement.MouseLeave">
                  <BeginStoryboard>
                    <Storyboard>
                      <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleX)" To="1" Duration="0:0:0.18"/>
                      <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TransformGroup.Children)[0].(ScaleTransform.ScaleY)" To="1" Duration="0:0:0.18"/>
                    </Storyboard>
                  </BeginStoryboard>
                </EventTrigger>
              </Border.Triggers>
            </Border>
            <StackPanel VerticalAlignment="Center">
              <StackPanel Orientation="Horizontal">
                <Grid VerticalAlignment="Center">
                  <TextBlock x:Name="txtTitle" FontSize="19" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" Opacity="0.72" VerticalAlignment="Center"/>
                  <TextBlock x:Name="txtTitleShine" FontSize="19" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" VerticalAlignment="Center" IsHitTestVisible="False">
                    <TextBlock.OpacityMask>
                      <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                        <LinearGradientBrush.RelativeTransform><TranslateTransform x:Name="shineT" X="-1.3"/></LinearGradientBrush.RelativeTransform>
                        <GradientStop Color="#00000000" Offset="0"/>
                        <GradientStop Color="#00000000" Offset="0.36"/>
                        <GradientStop Color="#FF000000" Offset="0.5"/>
                        <GradientStop Color="#00000000" Offset="0.64"/>
                        <GradientStop Color="#00000000" Offset="1"/>
                      </LinearGradientBrush>
                    </TextBlock.OpacityMask>
                    <TextBlock.Triggers>
                      <EventTrigger RoutedEvent="FrameworkElement.Loaded">
                        <BeginStoryboard>
                          <Storyboard RepeatBehavior="Forever" Timeline.DesiredFrameRate="60">
                            <DoubleAnimationUsingKeyFrames Storyboard.TargetName="shineT" Storyboard.TargetProperty="X">
                              <LinearDoubleKeyFrame KeyTime="0:0:0" Value="-1.3"/>
                              <LinearDoubleKeyFrame KeyTime="0:0:2.4" Value="1.3"/>
                              <LinearDoubleKeyFrame KeyTime="0:0:4" Value="1.3"/>
                            </DoubleAnimationUsingKeyFrames>
                          </Storyboard>
                        </BeginStoryboard>
                      </EventTrigger>
                    </TextBlock.Triggers>
                  </TextBlock>
                </Grid>
                <Border x:Name="bdPreview" CornerRadius="11" BorderBrush="{DynamicResource Edge}" BorderThickness="1" Padding="9,1,9,2" Margin="10,1,0,0" VerticalAlignment="Center">
                  <TextBlock x:Name="txtPreview" FontSize="11.5" Foreground="{DynamicResource TextSoft}"/>
                </Border>
              </StackPanel>
              <TextBlock x:Name="txtSubtitle" FontSize="12" Foreground="{DynamicResource TextSec}"/>
            </StackPanel>
          </StackPanel>
          <Grid Grid.Column="1" Margin="34,0" VerticalAlignment="Center" MaxWidth="560">
            <TextBox x:Name="txtSearch" Style="{StaticResource SearchBox}" VerticalContentAlignment="Center" TextWrapping="NoWrap" AcceptsReturn="False"/>
            <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="16" Foreground="{DynamicResource TextPrimary}"
                       IsHitTestVisible="False" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="15,0,0,0"/>
            <TextBlock x:Name="txtPlaceholder" IsHitTestVisible="False" Foreground="{DynamicResource TextMuted}" FontSize="14"
                       VerticalAlignment="Center" Margin="44,0,16,0"/>
            <Border x:Name="bdKbd" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,12,0" CornerRadius="6" Padding="7,2"
                    Background="{DynamicResource BadgeBg}" IsHitTestVisible="False">
              <TextBlock Text="Ctrl K" FontSize="11.5" Foreground="{DynamicResource TextSoft}" FlowDirection="LeftToRight"/>
            </Border>
            <Button x:Name="btnClearSearch" Style="{StaticResource IconBtn}" HorizontalAlignment="Right"
                    VerticalAlignment="Center" Margin="0,0,9,0" Visibility="Collapsed"/>
          </Grid>
          <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
            <Button x:Name="btnUpdate" Style="{StaticResource BtnPrimary}" Padding="14,9" FontSize="13" Visibility="Collapsed"/>
            <Button x:Name="btnTheme" Style="{StaticResource Btn}" Background="Transparent" Padding="0" Width="44" Height="42"
                    Foreground="{DynamicResource TextPrimary}">
              <Viewbox Width="18" Height="18" Stretch="Uniform">
                <Canvas Width="24" Height="24">
                  <Canvas x:Name="icoSun">
                    <Ellipse Canvas.Left="3" Canvas.Top="3" Width="18" Height="18" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.8"/>
                    <Path Fill="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" Data="M12,3 A9,9 0 0 1 12,21 Z"/>
                  </Canvas>
                  <Path x:Name="icoMoon" Visibility="Collapsed" Data="M0,0"/>
                </Canvas>
              </Viewbox>
            </Button>
            <Button x:Name="btnLang" Style="{StaticResource LangBtn}"/>
            <Button x:Name="btnMore" Style="{StaticResource Btn}" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="16"
                    Padding="0,9" MinWidth="46" Content="&#xE712;"/>
          </StackPanel>
        </Grid>
      </Border>
      
    </Grid>

    <!-- Body -->
    <Grid Grid.Row="1">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="248"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <Border Grid.Column="0" Background="{DynamicResource BgPanel}" Padding="10,14" BorderBrush="{DynamicResource Line}" BorderThickness="0,0,1,0">
        <ListBox x:Name="lstCats" Background="Transparent" BorderThickness="0"
                 ItemContainerStyle="{StaticResource MeshalCat}" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
          <ListBox.ItemTemplate>
            <DataTemplate>
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="34"/>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Grid.Column="0" Text="{Binding Glyph}" Foreground="{DynamicResource TextSoft}" FontSize="16" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                <TextBlock Grid.Column="1" Text="{Binding Name}" Foreground="{DynamicResource TextPrimary}" FontSize="14" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                <TextBlock Grid.Column="2" Text="{Binding CountText}" Foreground="{DynamicResource TextMuted}" FontSize="12" VerticalAlignment="Center" Margin="8,0,2,0"/>
              </Grid>
            </DataTemplate>
          </ListBox.ItemTemplate>
        </ListBox>
      </Border>

      <Grid Grid.Column="1" Margin="18,16,6,0">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
        </Grid.RowDefinitions>
        <Grid Grid.Row="0" Margin="6,0,12,10">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock x:Name="txtCatTitle" FontSize="21" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" VerticalAlignment="Center"/>
            <Border x:Name="bdCatCount" CornerRadius="10" Background="{DynamicResource BadgeBg2}" Padding="10,2" Margin="12,2,0,0" VerticalAlignment="Center">
              <TextBlock x:Name="txtCatCount" Foreground="{DynamicResource TextSec2}" FontSize="12"/>
            </Border>
          </StackPanel>
          <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
            <Border CornerRadius="10" BorderBrush="{DynamicResource BtnBorder}" BorderThickness="1" Background="{DynamicResource BtnBg}" Padding="2" Margin="0,0,8,0">
              <StackPanel Orientation="Horizontal">
                <Button x:Name="btnViewGrid" Style="{StaticResource ViewBtn}" Content="&#xE80A;"/>
                <Button x:Name="btnViewList" Style="{StaticResource ViewBtn}" Content="&#xE8FD;"/>
              </StackPanel>
            </Border>
            <Button x:Name="btnSelectVisible" Style="{StaticResource Btn}" Margin="0,0,6,0"/>
            <Button x:Name="btnClear" Style="{StaticResource Btn}" Margin="0"/>
          </StackPanel>
        </Grid>
        <StackPanel x:Name="scanPanel" Grid.Row="2" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Center" Width="360" IsHitTestVisible="False">
          <Grid Width="156" Height="156" HorizontalAlignment="Center">
            <Ellipse Width="156" Height="156" Stroke="{DynamicResource Edge}" StrokeThickness="1"/>
            <Ellipse Width="104" Height="104" Stroke="{DynamicResource Edge}" StrokeThickness="1" StrokeDashArray="2,4"/>
            <Ellipse x:Name="scanRing1" Width="156" Height="156" Stroke="{DynamicResource Accent}" StrokeThickness="1.5" Opacity="0" RenderTransformOrigin="0.5,0.5">
              <Ellipse.RenderTransform><ScaleTransform x:Name="scanRing1S" ScaleX="0.4" ScaleY="0.4"/></Ellipse.RenderTransform>
            </Ellipse>
            <Ellipse x:Name="scanRing2" Width="156" Height="156" Stroke="{DynamicResource Accent}" StrokeThickness="1.5" Opacity="0" RenderTransformOrigin="0.5,0.5">
              <Ellipse.RenderTransform><ScaleTransform x:Name="scanRing2S" ScaleX="0.4" ScaleY="0.4"/></Ellipse.RenderTransform>
            </Ellipse>
            <Canvas Width="156" Height="156">
              <Canvas.RenderTransform><RotateTransform x:Name="scanSweepRot" CenterX="78" CenterY="78"/></Canvas.RenderTransform>
              <Path Data="M78,78 L78,0 A78,78 0 0 1 145.55,39 Z" Fill="{DynamicResource Accent}">
                <Path.OpacityMask>
                  <LinearGradientBrush StartPoint="0,0.5" EndPoint="1,0.5">
                    <GradientStop Color="#00000000" Offset="0"/>
                    <GradientStop Color="#A0000000" Offset="1"/>
                  </LinearGradientBrush>
                </Path.OpacityMask>
              </Path>
              <Line X1="78" Y1="78" X2="145.55" Y2="39" Stroke="{DynamicResource Accent}" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
            </Canvas>
            <Canvas Width="156" Height="156">
              <Ellipse x:Name="scanBlipA" Width="8" Height="8" Canvas.Left="121" Canvas.Top="91" Fill="{DynamicResource Accent}" Opacity="0"/>
              <Ellipse x:Name="scanBlipB" Width="8" Height="8" Canvas.Left="55.7" Canvas.Top="100.2" Fill="{DynamicResource Accent}" Opacity="0"/>
              <Ellipse x:Name="scanBlipC" Width="8" Height="8" Canvas.Left="23.8" Canvas.Top="45" Fill="{DynamicResource Accent}" Opacity="0"/>
            </Canvas>
            <Border Width="60" Height="60" CornerRadius="30" Background="{DynamicResource BadgeBg2}" BorderBrush="{DynamicResource Edge}" BorderThickness="1">
              <TextBlock x:Name="scanIcon" Text="&#xE772;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="26" Foreground="{DynamicResource Accent}" HorizontalAlignment="Center" VerticalAlignment="Center" RenderTransformOrigin="0.5,0.5"/>
            </Border>
          </Grid>
          <TextBlock x:Name="scanTitle" Margin="0,22,0,0" FontSize="17" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" HorizontalAlignment="Center"/>
          <TextBlock x:Name="scanSub" Margin="0,4,0,0" FontSize="12.5" Foreground="{DynamicResource TextSec2}" HorizontalAlignment="Center"/>
          <Border Margin="0,16,0,0" Width="220" Height="4" CornerRadius="2" Background="{DynamicResource BadgeBg2}" ClipToBounds="True" HorizontalAlignment="Center">
            <Border x:Name="scanBar" Width="80" Height="4" CornerRadius="2" Background="{DynamicResource Accent}" HorizontalAlignment="Left"/>
          </Border>
          <TextBlock x:Name="scanStatus" Margin="0,10,0,0" FontSize="11.5" Foreground="{DynamicResource TextMuted}" HorizontalAlignment="Center"/>
        </StackPanel>
        <ScrollViewer x:Name="svApps" Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
          <StackPanel>
            <ItemsControl x:Name="icApps" KeyboardNavigation.TabNavigation="Once" KeyboardNavigation.DirectionalNavigation="Contained">
              <ItemsControl.ItemsPanel>
                <ItemsPanelTemplate><WrapPanel/></ItemsPanelTemplate>
              </ItemsControl.ItemsPanel>
            </ItemsControl>
            <Button x:Name="btnMoreWg" Style="{StaticResource Btn}" Margin="0,6,0,24" HorizontalAlignment="Center" Visibility="Collapsed"/>
          </StackPanel>
        </ScrollViewer>
        <StackPanel x:Name="emptyPanel" Grid.Row="2" HorizontalAlignment="Center" VerticalAlignment="Center" MaxWidth="420" Visibility="Collapsed">
          <TextBlock x:Name="txtEmptyIcon" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="34" Foreground="{DynamicResource TextMuted}" HorizontalAlignment="Center"/>
          <TextBlock x:Name="txtEmpty" Margin="0,14,0,0" Foreground="{DynamicResource TextPrimary}" FontSize="16" FontWeight="SemiBold" TextAlignment="Center" TextWrapping="Wrap"/>
          <TextBlock x:Name="txtEmptyHint" Margin="0,6,0,0" Foreground="{DynamicResource TextSec2}" FontSize="13" TextAlignment="Center" TextWrapping="Wrap"/>
          <Button x:Name="btnEmpty" Style="{StaticResource Btn}" Margin="0,16,0,0" HorizontalAlignment="Center" Visibility="Collapsed"/>
        </StackPanel>
      </Grid>
    </Grid>

    <!-- Footer -->
    <Border Grid.Row="2" Background="{DynamicResource BgPanel}" Padding="0" BorderBrush="{DynamicResource Line}" BorderThickness="0,1,0,0">
     <Grid>
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <ProgressBar x:Name="pbar" Grid.Row="0" Style="{StaticResource Prog}" Height="3" Margin="0,-1,0,0" Minimum="0" Maximum="100" Value="0" VerticalAlignment="Top"/>
      <Border x:Name="bdNotice" Grid.Row="1" Visibility="Collapsed" Margin="22,12,22,0" CornerRadius="10" Padding="14,8,8,8"
              Background="{DynamicResource BadgeBg}" BorderBrush="{DynamicResource Edge}" BorderThickness="1">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <TextBlock x:Name="icoNotice" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="16" VerticalAlignment="Center" Margin="0,0,12,0" Foreground="{DynamicResource TextSoft}"/>
          <TextBlock x:Name="txtNotice" Grid.Column="1" Foreground="{DynamicResource TextPrimary}" FontSize="13" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="56" VerticalAlignment="Center"/>
          <Button x:Name="btnNoticeAction" Grid.Column="2" Style="{StaticResource Btn}" Padding="12,5" Margin="12,0,4,0" Visibility="Collapsed"/>
          <Button x:Name="btnNoticeClose" Grid.Column="3" Style="{StaticResource IconBtn}" VerticalAlignment="Center"/>
        </Grid>
      </Border>
      <Grid Grid.Row="2" Margin="22,13,22,14">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <Grid Grid.Row="0">
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,24,0">
            <StackPanel Orientation="Horizontal">
              <TextBlock x:Name="txtSelected" Foreground="{DynamicResource TextPrimary}" FontSize="14" FontWeight="SemiBold" VerticalAlignment="Center"/>
              <ItemsControl x:Name="icSel" Margin="17,0,0,0" VerticalAlignment="Center" Focusable="False">
                <ItemsControl.ItemsPanel><ItemsPanelTemplate><StackPanel Orientation="Horizontal"/></ItemsPanelTemplate></ItemsControl.ItemsPanel>
                <ItemsControl.ItemTemplate>
                  <DataTemplate>
                    <Grid Width="30" Height="30" Margin="-9,0,0,0">
                      <Border CornerRadius="9" Background="{Binding Color}" BorderBrush="{DynamicResource BgPanel}" BorderThickness="2">
                        <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="13" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                      </Border>
                      <Border CornerRadius="9" Background="{Binding TileBg}" BorderBrush="{DynamicResource BgPanel}" BorderThickness="2" Padding="4">
                        <Border.Style>
                          <Style TargetType="Border">
                            <Style.Triggers><DataTrigger Binding="{Binding HasIcon}" Value="False"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger></Style.Triggers>
                          </Style>
                        </Border.Style>
                        <Image Source="{Binding Icon}" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
                      </Border>
                    </Grid>
                  </DataTemplate>
                </ItemsControl.ItemTemplate>
              </ItemsControl>
              <TextBlock x:Name="txtSelMore" Foreground="{DynamicResource TextSec2}" FontSize="12.5" FontWeight="SemiBold" VerticalAlignment="Center" Margin="8,0,0,0" FlowDirection="LeftToRight"/>
            </StackPanel>
            <StackPanel Orientation="Horizontal" Margin="0,3,0,0">
              <TextBlock x:Name="txtProgress" Foreground="{DynamicResource TextSec2}" FontSize="12" TextTrimming="CharacterEllipsis"/>
              <TextBlock x:Name="txtPercent" Margin="8,0,0,0" Foreground="{DynamicResource TextSoft}" FontSize="12" FontWeight="SemiBold" FlowDirection="LeftToRight"/>
            </StackPanel>
          </StackPanel>
          <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
            <Button x:Name="btnLog" Style="{StaticResource Btn}"/>
            <Button x:Name="btnCancel" Style="{StaticResource BtnDanger}" Visibility="Collapsed"/>
            <Button x:Name="btnUpgrade" Style="{StaticResource Btn}"/>
            <Border Width="1" Height="24" Margin="10,0,10,0" Background="{DynamicResource Line}" VerticalAlignment="Center"/>
            <Button x:Name="btnUninstall" Style="{StaticResource Btn}" Visibility="Collapsed"/>
            <Button x:Name="btnInstall" Style="{StaticResource BtnPrimary}" FontSize="15"/>
          </StackPanel>
        </Grid>
        <TextBox x:Name="txtLog" Grid.Row="1" Height="110" Margin="0,12,0,0" IsReadOnly="True" Visibility="Collapsed" TextWrapping="Wrap"
                 VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12" FlowDirection="LeftToRight"
                 Background="{DynamicResource LogBg}" Foreground="{DynamicResource LogFg}" BorderBrush="{DynamicResource Line}" Padding="10"/>
      </Grid>
     </Grid>
    </Border>

    <!-- Appearance panel (overlay: click outside closes it) -->
    <Grid x:Name="themeLayer" Grid.RowSpan="3" Background="#01000000" Visibility="Collapsed">
      <Border HorizontalAlignment="Right" VerticalAlignment="Top" Margin="24,74,24,0" Width="320" CornerRadius="14" Padding="14"
              Background="{DynamicResource BgPanel}" BorderBrush="{DynamicResource Edge}" BorderThickness="1">
        <Border.Effect><DropShadowEffect Color="#000000" Opacity="0.45" BlurRadius="24" ShadowDepth="6" Direction="270"/></Border.Effect>
        <StackPanel KeyboardNavigation.TabNavigation="Cycle">
          <TextBlock x:Name="txtAppearance" FontSize="12" FontWeight="Bold" Foreground="{DynamicResource TextSec}" Margin="2,0,0,10"/>
          <UniformGrid Columns="2">
            <Button x:Name="btnModeDark" Style="{StaticResource PalBtn}" Margin="0,0,4,0">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE708;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="14" Margin="0,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="txtModeDark" VerticalAlignment="Center"/>
              </StackPanel>
            </Button>
            <Button x:Name="btnModeLight" Style="{StaticResource PalBtn}" Margin="4,0,0,0">
              <StackPanel Orientation="Horizontal">
                <TextBlock Text="&#xE706;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="14" Margin="0,0,9,0" VerticalAlignment="Center"/>
                <TextBlock x:Name="txtModeLight" VerticalAlignment="Center"/>
              </StackPanel>
            </Button>
          </UniformGrid>
          <TextBlock x:Name="txtAtmosphere" FontSize="11.5" FontWeight="Bold" Foreground="{DynamicResource TextMuted}" Margin="2,18,0,8"/>
          <UniformGrid x:Name="palGrid" Columns="2"/>
        </StackPanel>
      </Border>
    </Grid>

    <!-- "More" menu (overlay: click outside closes it) -->
    <Grid x:Name="menuLayer" Grid.RowSpan="3" Background="#01000000" Visibility="Collapsed">
      <Border HorizontalAlignment="Right" VerticalAlignment="Top" Margin="24,74,24,0" Width="214" CornerRadius="12" Padding="6"
              Background="{DynamicResource BgPanel}" BorderBrush="{DynamicResource Edge}" BorderThickness="1">
        <Border.Effect><DropShadowEffect Color="#000000" Opacity="0.45" BlurRadius="24" ShadowDepth="6" Direction="270"/></Border.Effect>
        <StackPanel KeyboardNavigation.TabNavigation="Cycle">
          <Button x:Name="btnExport" Style="{StaticResource MenuBtn}"/>
          <Button x:Name="btnImport" Style="{StaticResource MenuBtn}"/>
          <Button x:Name="btnRefresh" Style="{StaticResource MenuBtn}"/>
          <Button x:Name="btnShortcuts" Style="{StaticResource MenuBtn}"/>
          <Button x:Name="btnAbout" Style="{StaticResource MenuBtn}"/>
        </StackPanel>
      </Border>
    </Grid>
    <!-- Theme switch: a picture of the old look sits here; a growing circle cuts a hole in it that shows the new look -->
    <Image x:Name="imgThemeFade" Grid.RowSpan="3" Stretch="Fill" IsHitTestVisible="False" Visibility="Collapsed" Panel.ZIndex="999"/>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)
foreach ($n in 'imgLogo', 'txtTitle', 'txtSubtitle', 'txtSearch', 'txtPlaceholder', 'btnLang', 'lstCats', 'btnSelectVisible',
                'btnClear', 'txtCatTitle', 'txtCatCount', 'icApps', 'svApps', 'txtEmpty', 'txtSelected', 'pbar', 'txtProgress', 'btnCancel', 'btnInstall', 'btnUpgrade', 'btnUninstall', 'txtLog', 'btnLog', 'txtPercent', 'btnClearSearch', 'btnTheme', 'btnUpdate', 'btnRefresh',
                'icSel', 'txtSelMore', 'txtPreview', 'bdKbd', 'btnMore', 'icoSun', 'icoMoon', 'menuLayer', 'themeLayer', 'txtAppearance', 'btnModeDark', 'btnModeLight', 'txtModeDark', 'txtModeLight', 'txtAtmosphere', 'palGrid', 'btnExport', 'btnImport', 'btnShortcuts', 'btnAbout', 'btnViewGrid', 'btnViewList') {
    Set-Variable -Name $n -Value $window.FindName($n) -Scope Script
}
foreach ($n in 'txtTitleShine', 'bdPreview', 'emptyPanel', 'scanPanel', 'scanIcon', 'scanTitle', 'scanSub', 'scanBar', 'scanStatus', 'scanRing1', 'scanRing1S', 'scanRing2', 'scanRing2S', 'scanSweepRot', 'scanBlipA', 'scanBlipB', 'scanBlipC', 'bdCatCount', 'txtEmptyIcon', 'txtEmptyHint', 'btnEmpty', 'btnMoreWg', 'bdNotice', 'icoNotice', 'txtNotice', 'btnNoticeAction', 'btnNoticeClose', 'imgThemeFade') {
    Set-Variable -Name $n -Value $window.FindName($n) -Scope Script
}

# ----------------------------------------------------------------------------
# 6. Helper functions
# ----------------------------------------------------------------------------
# App logo (embedded PNG) used in the header and as the window icon.
$LogoBase64 = 'iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAXZklEQVR42u1df4wb1Z3/vDfjsdf2eje7Tthk0wINy8IC6kWklUmBhgAVbCZRaIPSilJKgcsFUUqKei1Nr1xzcKj8WhJoSWhBpIcKKYrUlI0i0WRTlfxwIuUoXBC6RfwIWVOl2WS9u/Z6djzz3v0Rj8/r9Y8Ze2ZsJzvSyCuvZ+bN+3y/3/f9/YCZ45w+iMvPIlu3biXPP/88mZn66cfatWv5HXfcwQEYZ8MfNBKJiLIsCzPwWjtkWRYikYgIgDaaBCCyLNMtW7bwzs5OZnwZi8XI6tWrO0VR/LyiKJ8jhMxmjLWm02mREMLPRZA550QQBF0Uxbiu68NNTU3HA4HAp9u2bRtqbm5muYwkyzLp7+9ndksGYjfw/f39uvHFtdde+zlVVa9Lp9NLJycnF2madqGu637OOYwzMxFnbkBI9m8bJ9kJ4Ka/PCFFf2f8r9hYCCGglBqfiiRJn/h8viM+n28gFAoN7Nq165NcyWAnIRC7xJUB/IoVK7z/+Mc/lqdSqe/our4knU43q6oKXdehaRr4mVnIvkDupJQjAM55VURiFzE4QVQZLCghhAiCAFEU4fF44PF4Jpqamv4aCAT+68orr/zjpk2bJvLnvJYEQGKxGOns7GSyLPtOnTp1p6Io96VSqR5FUaBpGhhjegZsSs6wAqlkIqud9Fpfb+VRZx7HGeecEEIEj8cDn8+HQCDwQUtLy/Pz58//zauvvprI6AdVKYzEDq6/5pprVo6Njf3H5OTk5RMTE9A0TSeEgBBCAZDcybM6kWcD8PlLgdXLGWOMcw5RFAW/349gMDjY0tLy72+99dar1UqDikYUiUTEaDSqXXnllXMIIc8kk8lvJZNJaJqmEUJoBvhpk3eugV9qza/wesYYY6Iois3NzWhtbf2j1+v9/r59+4YMTKyOUagU/KuuumqJqqr98Xj8mmQyqXPOQSkVMmJ+BnwT15cihCLXE0IIZYyxVCrFVFXt4Zx/6wtf+ML70Wj0f2VZFgYHB7ljBJAD/t3j4+Pb4vF4m6qqGqVUJDlvU43IP1fAL0QIhpJr4veEEEJVVdUURWnhnN/W3d09umfPnoMZIrCfAHLE/kMTExMbR0ZGCOecU0qFYi8/A76zR4404Jzzm7u6ujwDAwN7IpGIODQ0xGwjgFzwU6nUf46MjGiU0uxab9dEzIBfEREQQggmJiZ0zvmSiy++2BONRnebJQLBLPhf+tKX7lIUZWMGfKGQApnr3JkB31VrgRBCSCqV0jnnS7q6usYPHTq03wwR0HKmXjQa1a699tprUqnUlpGREX0GfGfBr2QuM78nhBBhZGREGxsbeyoSifRGo1Ft69atQqVmIAWAr3zlK7OSyeTfTp8+PV/XdVZI7M+A75xnsZw0KGQqEkJIR0fHqVAotHDfvn2xDM7MkgSQZZkAYIqi/HpsbGy+YeMXMExnwHfwHqWYq8j3VNd1NjIyEk4kEr8BwDNYmtcBDM/SokWLliuK8kgikdAopWIh8M9V8NwAv1IHkmEiUkov7u7u/nBgYOCdYj4CUixxQ5Zl6dixY++Mjo526brO87m/EcB3SiuvBfiFfAZl7s8EQSCzZ8+O9fT09PzhD39IFoob0AJavwCAxWKxO9Lp9MWaprEZ8OsDfCv6FiGEapqmJ5PJ+cePH78XAMtgW1ICEABYsmSJdPr06aPxeHwBY4znEkotwTd7DzvBNxvTr1NfASOEkHA4/PfW1tbuAwcOJHMijtMlQIZCuKIoy1RVvUjTNFYv4Jej/PwkEzP3yj/tNM3qxFFEdV1niqLMo5TeCoDnS4EpBLB9+3YGAJOTk99TFIXnKh21Ar+cFmxBJJY8jYwcuzjdafCtvHcqleKjo6PfA4BoNMqKLQEEAP/qV78678SJE4OJRCKQERWkFuBbNH1QKoNI13WoqmopSufxeCAIQt2Cb9FXwFtbW7WOjo7L9u3b90GG8RkAiLniPxqNaoqi3KDreoAxplNKBbfBtwP4XPAnJycxd+5crFy5EgsWLEBTU1NBaZYJZ2NychIfffQR/vSnP+H48eOQJMl0lK4W4JuJInLO9XQ67dF1/WYAH0QiEWpIgiwBhMNhDgC6rl+vaZqRiVJz8Cu9jwH+ypUrsXHjRsvc/OMf/xgPPfQQXnnlFXi93oqIwM1lpMz4SDqdhqIoSwFsWr16NY9Go9OtAFmWhWPHjv1PPB6/VNd1VmlOuh3JH9UuHcbn4OAgPB6PZR3GWDq6u7uhaRoopdVm87iyjOSPL3MdI4TQtra242vWrLn4hz/8oWIs+TRXGYzH43NVVb1A1/WK08VqCX7uJGiahiuuuAKiKGa5w8rJOYcgCLj66quhaZol5bCWCmSRfAzKGEM6nZ63c+fOC4AzdRpZ4Pv6+khm4s7nnDdlUreJ2+DbYWoZh67rmDdvXtWAdHR0WJIe9WA9FJrHTJaxwDm/EAB27979/wSwbds2kjH/Ppd5Wd1pKq02Z9CM+K9WizfMw1p5H22+H2OMIZlMng8ARn0mzXvh2U5n8lgV+dVo3054BN14llNOI8YYGGOzc7+bEuHTNK3FeBknlJ1KwK9FmpWZMTg5LifjGJTSlqIEwDkXnarWsTKJTnnjnMjtbwTOz8e4KAFYqdI9F8A3MyY7x+vGO1NKuemcwBnwzdnZuWZmvVcxW0oKPdfBL1bjUAhsq7qTW+CXu7dYT7Vydk+E4b2zg+MNZTCfEKothnGD83OJIePmt04Adjh5GpHzSy0BdieL1EKJpGcj+NXmH5T7Pn8JqFT8ux0sqogAZsCfGmnLXQYKEUKjcL4pAmi0NT+fQ+3w4TPGpoBshhDsTvN2kuipG1pzLdZ8J9vP5EcNq+kAUi0RVDuP1Mmwbi3Ad3sdzn8nN4nAjnmkbnHf2cD55SRCNUEhNwi30DXULdHfSKYe6r/BpH2+Eje4yI2oXkHqLuIIqpXbFXVY8UTdEP0ut00pKVJnwC9BAHblwbsc3izqhMk3AysZSzl3cqPXOlK7+tjVYk0tp3nngjfD+Q7pALVUhIpF5erFxGwEJTQ/JayitGe3X8aM372eibiexkYbbfDFwC80Lr/fX/XzgsHgNGXW7di/nZKnKgJwOznSCufnav+UUui6jssuu6yqySOE4NJLL4Wu69OWm3pJ/LB6uJYP4DT4RrDH0PRzuVNVVfj9fqxatarq6GBvby9CoRDGx8chSdK0EjGztQO1mr9yirroZsWuHeBzzpEpc4LX60Vzc/MU87W1tRULFy7ET3/6U/j9/qoJQJIkHD58GI899hiOHDmCeDwOxhgopUin00gmk1AUBaIoOmJG21ViX0x6io3A+bl/M8bQ3NyMF154AQsXLoQoitMkg92Zum1tbXjiiSeyz8/VCVKpFN555x3cd999OH36dEEicCJHwa7raCOAb0w2pRSqquLJJ5/E4sWL4fV6IQgCKKXZs9qgTLnKH0EQss8UBAHBYBBXX301Nm3ahHQ6XRemopXrRKC+TaVCGTcjIyOOlGNVmvFEKUU8HnetFA1u5AS6qdSY9StwzuHxeLBhw4YpJds1taMpBWMMGzZsgMfjmUaYbnZNr8jVXW9OkXLhZEEQEI/H8cADD9SNtFq/fj2GhoayvQgagfNdqwyqxtFRLMDj9Xrx+uuvY/Pmzbbk/lcz7t/97nd48cUX4fP5pvRNriRDqBY9l6ld6cVu9co1lDy/34+HH34YAwMDNSECQggOHDiAH/3oR/D7/VOsg3p2D4uiaK8n0Mnc+3L3aGpqwm233YYPP/zQVSIghODTTz/Frbfemu0iVkp6ORm3cCwp1M1AiJWE0lw7nxACQRCwdOlSJBIJV5RCQgiSySSuu+66KSHn/HE1ioeVNmIULHeyBUGAqqq46aabpuXwO3EwxrBq1Sokk8ms1l8ph9dD61laj9q+VWXR6/VicHAQa9ascZz7161bhyNHjmSVvkKxgUbpWu4aAdi5MUL+UpCrFO7YsQNPPvmkI1KAEILNmzfj97//fTbGkA+6W6Lf8azgRkl+KEQEjz/+OPr7+21VCimlGBgYwM9//vMp4FfTFKJerAVaD+BbzRzOn7xcIJqamnDPPffg3Xffta0/wAcffIBvf/vb8Hq90wjPjaQNJ3UG6mYHUCfTv3M/RVHEsmXLcPLkyaoTQkZHR3HjjTdmLY5iBFiLjqquSYBaDbacT70YEYiiCF3XcfPNN2ezeSrV+L/+9a9DUZRpGn+1S0C97LRCGxX8ckqhJEkYGhrC7bffXrHFce+99+Lo0aPw+Xy2rPu1qF8sFzWljQx+OSLw+XzYvXs3NmzYYAk0Qgg2btyI7du3Z/cXyAffDCFUm0Pphp+A1ktnDjMAVSIJ/H4/nnvuObz22mumlEJKKXbu3IlHH30UgUCgIOebyThqlH0NaT2IKWNCqw2oFLuv3+/HD37wAxw+fLgkERBCcPToUdx9993TxL7d5fFldvhwjXhoPeQCKIqCdDoNj8cDTdOQSqWqdiDlSwRJknDLLbcgFosVnHxCCIaHh9Hb25tN+SrE9VbFfv47GgqqoiiOdE13pEuYE12yjevS6TTWrl2LgwcP4v3338fhw4fx4IMPWtrkycxmSoIggHOOG264ARMTE9OIxYgnGCAVikyWawhVDExVVXHnnXdiz549ePvtt/GXv/wFa9euzeboOx1ltUQAbuTaGaJVVVX88pe/xM9+9jPMmzcPgiDgvPPOw4MPPojNmzdDVdWiHTlLcU4xO12SJMTjcXzta1/D8PBwlsNHR0exfPlyDA0NTdkkykqEr9B4jH2LfvGLX+CRRx5Bd3c3mpubsWDBAqxfvx5PPfVU9h2rnXdXM4KqzV4xtnTp6enBN7/5zWwmjXEyxrBs2TJEIpGsJLDaDrWQ6Oacw+v14uOPP8aiRYvw6KOP4rHHHsPChQvx7rvvFjX3ygV4ioGfTqfR1dWFu+66a4qOYwSRVq9ejYULF1Yk7eqyS5iVI51Oo7e3t6hSRgjB8uXLyyZ/mrUMcolAkiQwxvDss8/imWeeyRaZ2AE+8sqwZFnOPjd/HIQQ9Pb2VpXgWq20FmupAIZCoZK/yd3zp9JizNzJzv2klKKpqWnKJNqxM1i+D6Ojo6Pk9UbxqZvZwzWXAMbA8wsVq+18bdVhVKjVe6kATyXp3qXMzkLv5XbTCLFWqctmu3jmTlK1oddi9zAT3KnEK2roM3bXWNQ0H6Aa8K1qunaXo5cKI5fbEKLSMZQjdKsbWtptoYn1XN/uxPOq3QyrlileDZUPYJdfwc5GVGYnuZjkqWR9tiszySnCE92w+e0KaRYSz1aDSE5q21aXCjcVPtfyAaw0VrZDqtR7RzMzSmAt8wFEp6N8TmwIYUYSuL2NWzFvZDVKoBtLnljLWoBy4ptSCk3Tslxkxi9vV3eQaqWT4QrOr8WrNwVarAX1mV23Fy9ejEsuuQSfffZZUS+dHTa7U36O+fPnY+nSpZYloZvjF0tVjtayBSrnHIFAAPv27YOu67aaagaH5orfcgqrGZ9E/v2CwWBJqVUPm06Lbm+5ZsUbaPzWCTFaiw5nZpdINwNDYi0mtd5qDJx6fzPpZLXeOGoKARQTtU4NwKm+eqiTfYUbwWNKa8H5xkQlEgmcywfnHIqi1M+uYZRS5sYAOOcQRRE7d+5s6L17qnVpG3Ng5Cu6Mfe6rrOiBMA5H7NislRjLkmShPfeew+vv/56NgP3bD4KJaHu2LEDR44cyZadOZ4AeqaZ5mhRHcDj8ZysNlpm1jPIGIMkSbj//vtx7NgxfPe730VbW9tZCb5h7RidTk+cOIFt27bh6aefhsfjsdxjoFJpkSGAk9MIYPXq1TwajcLj8RzPDIC6UQiSITo8/vjj6OvrQyAQyPb4LxRRy0+qzG3UWCoLp5i5WehaM0CWe/9Sz1MUBRMTE5icnITP53Nzo0tCKUUgEPgUAMLhMM8SwLp16zgABIPBY5TSSUKIFwAHQNzoEWjU3yUSCYyPj9etWWjXcwVBmNLJ3Empa1xKCBEopUySpI8BYMuWLbyzszO7BHAAuOeee2Lr16//RBCEbsbYNAJwIjKYJ55c3Xgyvxm10w6wcoUlDpaLcUEQiCiKf/d6vZ8AQGdnJ88V9VyWZeGWW27RJUk6kqmMYU51+CqnIOWfpf5n5jTTbczMPUrd08y15Z7vYGyAi6KIpqamv73xxhsTGdynEACGh4dJZk0eyNdKnd7mvdQEVgO8HdcbZ75eUSkBWm0vY8fcM8a41+uF3+8fAIBIJEKnmYHRaJQBQEdHx5uCIKQIIWKGeFzZWLoewbfC5WYllxVXsY1SV/B4PHpbW9suANi+fXtWuk95eiwWo52dneyKK65489SpUzek02kGQKiVElUPjRTtGH8hHcDFZhu6x+Oh55133uH33nsvkmF6VtAR9I1vfIMCQCgUesnn85Fab4BQT9xfidivh/axjDH4/X4SDAZfzhf/0wggGo3qAIgkSTt8Pt8xQRCmUEsjbJRoRxZyra+30wcliiL1er0nL7/88tdyMC4aDOKRSETYu3dvKhQK9fn9fpIxBxsG/HP5ehTw+wcCARIOh3/14osvxiORiGho/0WjgRkKoT09Pb8NBAKfiKJYsRSYAb+mc8VEUaTBYPBEc3PzJgAkn/uLuXy5LMvkpZdeSra3t/9rc3Mz4ZwzF12WM+DbxP0tLS20ra3t3958880RWZZpPvejmIY/ODjIZVkW/vznPx+94IILFqmqekk6ndYJIbRWL2Rlz+BzHXzGmO73+8U5c+b8df/+/fe//fbbQn9/P7OUEtbf388BkFmzZv2zpml/U1V1tq7rrBwROAV+ISKYAb/gPRmllLS3t4/Nnz//e5Ik8Vgsxg3Xr5WMILZ161a6Z8+ev4dCoe/MmjWLZHQBXgvwq6kyPlfAzzjuWHt7O509e/bdb7zxxoeyLAudnZ1FdbiyC3skEhGj0aj25S9/+YHR0dG+4eFhjVIqOBkoqvfNFuoUfOi6ng6Hw56Ojo6HDx48uMHArtQ1Zb18Q0NDLBKJiIcOHTrQ3d3tYYwtSaVSOjkji0mj7TNwtnK+rutae3u7Z86cOc8dOnToJ2bAh1k3r0EEBw8e3N3V1eUhhCxJpVI8E2cmtXa5nkvWQoEaSM45Z+FwWJw3b95z0Wj0+7IsCwMDA6ZMd9N+/qGhIZ6RBLsvuuiicUrpTZOTk4QxplEbt+eYAd/8XsqMMV0QBBoOh2lHR8fDBw4c+ElfX5/w7LPPltTVKiIAQxLIsizs3bv3QE9Pz38TQpYyxkKqqmoZvzeZAd958Dnn3DD1wuHwSEdHx5379+//dV9fn7Bu3TrT4KPSNdxYXyKRyPmqqj43Ojoqj4+PQ9M0jVIqVLIszIBf+vpMthTXdV0XRVFsaWlBe3v7Hp/Pd+/+/fsHza75thAAAMiyLPT39+sAcNVVV90xPj7+cCKRuDCZTELXdT2zKlAzz6hXC6IeFL5MQgZnjHFBEIRgMIhAIDA0Z86cR956660t+Vi4RgB5fgS2YsWKlpMnT64dGxv7l2Qyeb6iKEYLVI1kjszzGsZ8rBEBZAHnnHNCiChJEpqamhAIBD5ra2t7Ye7cub/avn37MAASi8VIKTvfaQKYJg1WrFjRcurUqVWJROL2RCKxWNM0z+TkZLbRQ8aZxGb8+wV/TzLZuxBFET6fDx6PRw+FQodCodArCxYs2Pbyyy+frpbrbScA416RSETIXYeuv/76SyYmJm6cmJhYqqrqPymK8nnOOTU6fhTLnz9bHTVlKnaMk4uiOBQIBN4JhUJ7g8Hgm7t27Tqax2yWFD23CCB7T1mWaf4gn376ad/OnTsvSKVSF6bT6c9zzucQQlo456KmabwUEJIkmW4rWw+H0c/AxA4oRNM0nXM+KknSyUAgcFySpI+++MUvfvLEE09MFGAu3S7gXTlisRiNRCJiX1/f2VUH7uLcxWIxR/s5u1mRSWKxGFmzZg0xUtBnjqlHOBzmmYod3lCcPnM07vF/i999XxoTF+oAAAAASUVORK5CYII='
try {
    $logoBytes = [Convert]::FromBase64String($LogoBase64)
    $logoStream = New-Object System.IO.MemoryStream(, $logoBytes)
    $logoBmp = New-Object System.Windows.Media.Imaging.BitmapImage
    $logoBmp.BeginInit(); $logoBmp.CacheOption = 'OnLoad'; $logoBmp.StreamSource = $logoStream; $logoBmp.EndInit(); $logoBmp.Freeze()
    $window.Icon = $logoBmp      # the title-bar icon keeps the download picture; the header logo is drawn in XAML (animated box)
}
catch { }

# Themed title bar (dark or light, follows the theme button instead of the default Windows title bar).
# Works on Windows 10 (dark mode) and Windows 11 (custom caption / text / border colours).
try {
    $helper = New-Object System.Windows.Interop.WindowInteropHelper($window)
    $script:Hwnd = $helper.EnsureHandle()    # the title bar colours are applied by Set-Theme
}
catch { }

$script:SelItems = New-Object 'System.Collections.ObjectModel.ObservableCollection[MeshalApp]'
$script:icSel.ItemsSource = $script:SelItems
$script:Cat     = 'All'
$script:Busy    = $false
$script:Sync    = $null
$script:CatMap  = @{}
$script:DetectedIds = @{}   # MyPeripherals: program id -> name of the device that matched
$script:DevBusy = $false
$script:DevScanned = $false   # true once a device scan has finished: only then is a number written beside Device Detection
$script:DevFound = 0          # devices that produced a program or a card in this scan
$script:DevIdx = 0
$script:DevShow = $false      # the scanning panel only appears when a scan takes longer than a moment
$script:DevT0 = [DateTime]::UtcNow
$script:DevLines = $null
$script:DevFirstOpen = $true   # the first time the section is opened, the scan runs in front of the user (with the animation)
$script:DevShownAt = [DateTime]::UtcNow
$script:DevResult = $null
$script:scanTT = $null
$script:scanST = $null

# ----------------------------------------------------------------------------
# Themes  (dark = the original look, light = new).  Every colour used by the XAML is a
# {DynamicResource Key}; Set-Theme just swaps the brushes, so the whole UI updates live.
# A value that is an array of two colours becomes a gradient.
# ----------------------------------------------------------------------------
$Themes = @{
    dark = @{
        BgWindow = '#09090B'; BgPanel = '#0E0E11'; Line = '#1C1C21'
        HeaderBg = @('#0E0E11', '#0E0E11'); CardBg = @('#131317', '#131317')
        TextPrimary = '#F4F4F5'; TextSec = '#8B8B94'; TextSec2 = '#9A9AA3'; TextMuted = '#8A8A94'; TextSoft = '#C4C4CC'; LogFg = '#B8B8C0'
        BtnBg = '#131317'; BtnBorder = '#2A2A31'; HoverBorder = '#4A4A55'
        InputBg = '#101013'; InputBgFocus = '#131317'; InputBorderHover = '#3A3A44'; Edge = '#222227'
        CatHover = '#151519'; CatSelected = '#25252C'; CardChecked = '#18181D'; LogoBg = '#000000'
        TickBorder = '#80808C'; TickHover = '#9A9AA6'; BadgeBg = '#1D1D22'; BadgeBg2 = '#1A1A1F'
        ThumbBg = '#2E2E36'; ThumbHover = '#4A4A55'; LogBg = '#060607'
        StInfoBg = '#1E3560'; StOkBg = '#17382A'; StErrBg = '#43201F'; StWarnBg = '#3A3220'
        StInfoFg = '#8DB8FF'; StOkFg = '#4ADE80'; StErrFg = '#F87171'; StWarnFg = '#FBBF24'
        ThemeIcon = '#F4F4F5'; FocusRing = '#F4F4F5'; Accent = '#F4F4F5'; OnAccent = '#09090B'
    }
    light = @{
        BgWindow = '#F6F6F7'; BgPanel = '#FFFFFF'; Line = '#E4E4E7'
        HeaderBg = @('#FFFFFF', '#FFFFFF'); CardBg = @('#FFFFFF', '#FFFFFF')
        TextPrimary = '#111114'; TextSec = '#5F5F69'; TextSec2 = '#5F5F69'; TextMuted = '#63636D'; TextSoft = '#46464F'; LogFg = '#2B2B33'
        BtnBg = '#FFFFFF'; BtnBorder = '#D8D8DE'; HoverBorder = '#8A8A94'
        InputBg = '#FFFFFF'; InputBgFocus = '#FFFFFF'; InputBorderHover = '#B8B8C2'; Edge = '#E1E1E6'
        CatHover = '#F0F0F3'; CatSelected = '#E8E8EC'; CardChecked = '#F2F2F5'; LogoBg = '#000000'
        TickBorder = '#7B7B86'; TickHover = '#46464F'; BadgeBg = '#ECECF0'; BadgeBg2 = '#ECECF0'
        ThumbBg = '#C8C8D0'; ThumbHover = '#A4A4AE'; LogBg = '#FFFFFF'
        StInfoBg = '#DCE8FF'; StOkBg = '#D9F5E4'; StErrBg = '#FDE0E0'; StWarnBg = '#FBEFCF'
        StInfoFg = '#1D5FD6'; StOkFg = '#166534'; StErrFg = '#C62828'; StWarnFg = '#854D0E'
        ThemeIcon = '#111114'; FocusRing = '#111114'; Accent = '#111114'; OnAccent = '#FFFFFF'
    }
}
$GradientDir = @{ HeaderBg = @(0, 0, 1, 0); CardBg = @(0, 0, 0, 1) }

# ---- Colour palettes ("atmospheres"): they sit on top of the dark / light mode --------------
# W = window background (dark mode), Hi = tint used to build every other surface from W,
# AccentDark / AccentLight = highlight colour in dark / light mode. 'classic' is the default.
$Palettes = [ordered]@{
    classic = @{ En = 'Classic Black'; Ar = 'أسود كلاسيكي';  W = '#000000'; Hi = '#FFFFFF'; AccentDark = '#F4F4F5'; AccentLight = '#111114' }
    steel   = @{ En = 'Steel';         Ar = 'فولاذي';        W = '#0A0D10'; Hi = '#CBD5E1'; AccentDark = '#94A3B8'; AccentLight = '#475569' }
    frost   = @{ En = 'Dark Frost';    Ar = 'جليد داكن';     W = '#080D12'; Hi = '#7DD3FC'; AccentDark = '#38BDF8'; AccentLight = '#0284C7' }
    navy    = @{ En = 'Midnight Navy'; Ar = 'أزرق ليلي';     W = '#070B16'; Hi = '#7C9CFF'; AccentDark = '#5B8CFF'; AccentLight = '#2563EB' }
    violet  = @{ En = 'Cyber Violet';  Ar = 'بنفسجي سايبر';  W = '#0C0813'; Hi = '#B79CFF'; AccentDark = '#A78BFA'; AccentLight = '#7C3AED' }
    red     = @{ En = 'Black & Red';   Ar = 'أسود وأحمر';    W = '#0B0708'; Hi = '#FF7A7A'; AccentDark = '#F43F5E'; AccentLight = '#DC2626' }
    emerald = @{ En = 'Emerald';       Ar = 'زمردي';         W = '#06100C'; Hi = '#6EE7B7'; AccentDark = '#34D399'; AccentLight = '#059669' }
    gold    = @{ En = 'Royal Gold';    Ar = 'ذهبي ملكي';     W = '#0C0A05'; Hi = '#E6C875'; AccentDark = '#D4AF37'; AccentLight = '#A16207' }
    mocha   = @{ En = 'Mocha';         Ar = 'موكا';          W = '#120C08'; Hi = '#D6A878'; AccentDark = '#D4A373'; AccentLight = '#92400E'; Tint = 1.7 }
    teal    = @{ En = 'Ocean Teal';    Ar = 'تركوازي';       W = '#05100F'; Hi = '#5EEAD4'; AccentDark = '#2DD4BF'; AccentLight = '#0D9488' }
}

function Get-Mix {
    param([string]$A, [string]$B, [double]$T)
    $a = $A.TrimStart('#'); $b = $B.TrimStart('#')
    $out = '#'
    foreach ($i in 0, 2, 4) {
        $x = [Convert]::ToInt32($a.Substring($i, 2), 16); $y = [Convert]::ToInt32($b.Substring($i, 2), 16)
        $out += ([int][Math]::Round($x + ($y - $x) * $T)).ToString('X2')
    }
    return $out
}

function Get-OnColor {
    param([string]$Hex)    # readable text colour on top of an accent colour
    $h = $Hex.TrimStart('#')
    $l = (0.299 * [Convert]::ToInt32($h.Substring(0, 2), 16) + 0.587 * [Convert]::ToInt32($h.Substring(2, 2), 16) + 0.114 * [Convert]::ToInt32($h.Substring(4, 2), 16)) / 255.0
    if ($l -gt 0.55) { return '#09090B' } else { return '#FFFFFF' }
}

function Get-ThemeTable {
    param([string]$Mode, [string]$Key)
    $t = @{}
    foreach ($k in $Themes[$Mode].Keys) { $t[$k] = $Themes[$Mode][$k] }
    if (-not $Palettes.Contains($Key)) { $Key = 'classic' }
    $p = $Palettes[$Key]
    if ($Mode -eq 'dark') {
        $acc = $p.AccentDark
        if (-not $p.Keep) {
            $W = $p.W; $H = $p.Hi
            $tn = 1.0; if ($p.Tint) { $tn = [double]$p.Tint }      # tint strength: quiet palettes (Mocha) use more so the colour is clearly visible
            $t.BgWindow = $W
            $t.BgPanel = Get-Mix $W $H (0.035 * $tn);   $t.Line = Get-Mix $W $H (0.10 * $tn)
            $c1 = Get-Mix $W $H (0.035 * $tn);         $t.HeaderBg = @($c1, $c1)
            $c2 = Get-Mix $W $H (0.06 * $tn);          $t.CardBg = @($c2, $c2)
            $t.BtnBg = $c2;                    $t.BtnBorder = Get-Mix $W $H (0.15 * $tn);   $t.HoverBorder = Get-Mix $W $H (0.28 * $tn)
            $t.InputBg = Get-Mix $W $H (0.045 * $tn);  $t.InputBgFocus = $c2;               $t.InputBorderHover = Get-Mix $W $H (0.20 * $tn)
            $t.Edge = Get-Mix $W $H (0.11 * $tn)
            $t.CatHover = Get-Mix $W $H (0.06 * $tn);  $t.CatSelected = Get-Mix $W $H (0.13 * $tn); $t.CardChecked = Get-Mix $W $H (0.075 * $tn)
            $t.BadgeBg = Get-Mix $W $H (0.11 * $tn);   $t.BadgeBg2 = Get-Mix $W $H (0.09 * $tn)
            $t.ThumbBg = Get-Mix $W $H (0.16 * $tn);   $t.ThumbHover = Get-Mix $W $H (0.28 * $tn)
            $t.LogBg = Get-Mix $W '#000000' 0.45
        }
    }
    else { $acc = $p.AccentLight }
    $t.Accent = $acc; $t.FocusRing = $acc; $t.OnAccent = Get-OnColor $acc
    return $t
}

# The table for a (mode, palette) pair never changes, so it is built once and reused (also filled in ahead of time while the app is idle).
$script:ThemeTableCache = @{}
function Get-ThemeTableCached {
    param([string]$Mode, [string]$Key)
    $ck = "$Mode|$Key"
    $t = $script:ThemeTableCache[$ck]
    if ($null -eq $t) { $t = Get-ThemeTable $Mode $Key; $script:ThemeTableCache[$ck] = $t }
    return $t
}

function New-ThemeBrush {
    param([string]$Key, $Value)
    if ($Value -is [array]) {
        $d = $GradientDir[$Key]
        $g = New-Object System.Windows.Media.LinearGradientBrush
        $g.StartPoint = New-Object System.Windows.Point($d[0], $d[1])
        $g.EndPoint   = New-Object System.Windows.Point($d[2], $d[3])
        $c1 = [System.Windows.Media.Color][System.Windows.Media.ColorConverter]::ConvertFromString($Value[0])
        $c2 = [System.Windows.Media.Color][System.Windows.Media.ColorConverter]::ConvertFromString($Value[1])
        [void]$g.GradientStops.Add((New-Object System.Windows.Media.GradientStop($c1, 0.0)))
        [void]$g.GradientStops.Add((New-Object System.Windows.Media.GradientStop($c2, 1.0)))
        return $g          # not frozen on purpose: Set-Theme edits these brushes in place
    }
    $c = [System.Windows.Media.Color][System.Windows.Media.ColorConverter]::ConvertFromString([string]$Value)
    $b = New-Object System.Windows.Media.SolidColorBrush($c)
    return $b          # not frozen on purpose: Set-Theme edits these brushes in place
}

function Update-ThemeButton {
    # one half-filled circle icon in both modes; the button opens the appearance panel
    $script:btnTheme.ToolTip = $script:T.appearance.Substring(0, 1) + $script:T.appearance.Substring(1).ToLower()
    [System.Windows.Automation.AutomationProperties]::SetName($script:btnTheme, [string]$script:btnTheme.ToolTip)
}

# Length of the theme change animation (milliseconds) - the brushes AND the title bar use it, so they move together.
$script:ThemeFadeMs = 280
$script:ThemeEase = New-Object System.Windows.Media.Animation.CubicEase
$script:ThemeEase.EasingMode = 'EaseInOut'
$script:ThemeEase.Freeze()
$script:ThemeDuration = New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds($script:ThemeFadeMs))
$script:ColorCache = @{}
function Get-ThemeColorObj {
    param([string]$Hex)
    $c = $script:ColorCache[$Hex]
    if ($null -eq $c) { $c = [System.Windows.Media.Color][System.Windows.Media.ColorConverter]::ConvertFromString($Hex); $script:ColorCache[$Hex] = $c }
    return [System.Windows.Media.Color]$c
}

# Changes the colour of an existing brush colour property. With -Animate the colour glides to the new value (runs on the render thread,
# no layout work, so it stays smooth); the base value is set first, so when the animation ends nothing is left holding it.
function Set-BrushColor {
    param($Target, $Prop, [System.Windows.Media.Color]$To, [bool]$Animate)
    $from = [System.Windows.Media.Color]$Target.GetValue($Prop)
    $Target.BeginAnimation($Prop, $null)
    $Target.SetValue($Prop, $To)
    if ($Animate -and (-not $from.Equals($To))) {
        $a = [System.Windows.Media.Animation.ColorAnimation]::new($from, $To, $script:ThemeDuration)
        $a.EasingFunction = $script:ThemeEase
        $a.FillBehavior = [System.Windows.Media.Animation.FillBehavior]::Stop
        $Target.BeginAnimation($Prop, $a)
    }
}

# ---- Title bar + window border fade (Windows draws them, so they are stepped by a timer in step with the animation) ----
$script:DwmCur = $null           # the colours the title bar shows right now
$script:DwmFade = $null
function Start-DwmFade {
    param([bool]$Dark, [string]$CaptionHex, [string]$BorderHex)
    $cur = $script:DwmCur
    if ($null -eq $cur) { $cur = @{ Cap = (Get-ThemeColorObj $CaptionHex); Bor = (Get-ThemeColorObj $BorderHex) } }
    $script:DwmFade = @{
        FromCap = $cur.Cap; FromBor = $cur.Bor
        ToCap = (Get-ThemeColorObj $CaptionHex); ToBor = (Get-ThemeColorObj $BorderHex)
        CapHex = $CaptionHex; BorHex = $BorderHex; Dark = $Dark; DarkDone = $false
        Sw = [System.Diagnostics.Stopwatch]::StartNew()
    }
    $script:DwmTimer.Start()
}
function Step-DwmFade {
    $f = $script:DwmFade
    if ($null -eq $f) { $script:DwmTimer.Stop(); return }
    $t = [Math]::Min(1.0, $f.Sw.Elapsed.TotalMilliseconds / [double]$script:ThemeFadeMs)
    if ($t -lt 0.5) { $e = 4.0 * $t * $t * $t } else { $e = 1.0 - [Math]::Pow(-2.0 * $t + 2.0, 3) / 2.0 }
    $mix = {
        param($a, $b2)
        [System.Windows.Media.Color]::FromRgb([byte][Math]::Round($a.R + ($b2.R - $a.R) * $e), [byte][Math]::Round($a.G + ($b2.G - $a.G) * $e), [byte][Math]::Round($a.B + ($b2.B - $a.B) * $e))
    }
    $cap = & $mix $f.FromCap $f.ToCap
    $bor = & $mix $f.FromBor $f.ToBor
    $script:DwmCur = @{ Cap = $cap; Bor = $bor }
    $capHex = '#{0:X2}{1:X2}{2:X2}' -f $cap.R, $cap.G, $cap.B
    $borHex = '#{0:X2}{1:X2}{2:X2}' -f $bor.R, $bor.G, $bor.B
    try {
        if ($t -ge 0.5 -and -not $f.DarkDone) { $f.DarkDone = $true; [MeshalDwm]::Apply($script:Hwnd, $f.Dark, $capHex, $borHex) }   # also switches the dark/light title text
        else { [MeshalDwm]::SetColors($script:Hwnd, $capHex, $borHex) }
    } catch { }
    if ($t -ge 1.0) {
        $script:DwmTimer.Stop()
        $script:DwmCur = @{ Cap = $f.ToCap; Bor = $f.ToBor }
        $script:DwmFade = $null
    }
}
$script:DwmTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:DwmTimer.Interval = [TimeSpan]::FromMilliseconds(16)
$script:DwmTimer.Add_Tick({ Step-DwmFade })

# Applies one theme colour. The brush object that the whole UI already points at is edited in place - swapping the brush in the
# resource dictionary would make WPF look up and re-apply it on every element of every card (that was the freeze).
function Set-ThemeColor {
    param([string]$Key, [string]$Hex, [bool]$Animate)
    $to = Get-ThemeColorObj $Hex
    $cur = $window.Resources[$Key]
    if ($cur -is [System.Windows.Media.SolidColorBrush] -and (-not $cur.IsFrozen)) {
        Set-BrushColor $cur ([System.Windows.Media.SolidColorBrush]::ColorProperty) $to $Animate
    }
    else {
        [System.Windows.Media.Brush]$nb = New-Object System.Windows.Media.SolidColorBrush($to)
        $window.Resources[$Key] = $nb
    }
}

function Set-Theme {
    param([ValidateSet('dark', 'light')][string]$Name, [switch]$Animate, [switch]$Reveal)
    $script:Theme = $Name
    $pal = Get-ThemeTableCached $Name $script:Palette
    $anim = [bool]$Animate          # brushes glide to the new colours
    $dwmAnim = ([bool]$Animate) -or ([bool]$Reveal)   # title bar glides in both modes
    foreach ($k in @($pal.Keys)) {
        $val = $pal[$k]
        $cur = $window.Resources[$k]
        if ($val -is [array]) {
            if (($cur -is [System.Windows.Media.LinearGradientBrush]) -and (-not $cur.IsFrozen) -and $cur.GradientStops.Count -eq 2) {
                for ($i = 0; $i -lt 2; $i++) {
                    $gc = Get-ThemeColorObj ([string]$val[$i])
                    Set-BrushColor $cur.GradientStops[$i] ([System.Windows.Media.GradientStop]::ColorProperty) $gc $anim
                }
            }
            else {
                # explicit [Brush] cast: unwraps the PowerShell PSObject wrapper (WPF rejects a wrapped value for Foreground/Background)
                [System.Windows.Media.Brush]$brush = New-ThemeBrush $k $val
                $window.Resources[$k] = $brush
            }
        }
        else { Set-ThemeColor $k ([string]$val) $anim }
    }

    # Search box border: a soft tone between the normal edge colour and the text colour (easy on the eyes).
    # Raise/lower the two numbers (0 = edge colour, 1 = full text colour) to make it dimmer or brighter.
    $cEdge = [System.Windows.Media.Color][System.Windows.Media.ColorConverter]::ConvertFromString([string]$pal.Edge)
    $cText = [System.Windows.Media.Color][System.Windows.Media.ColorConverter]::ConvertFromString([string]$pal.TextPrimary)
    foreach ($sb in @(@('SearchBorder', 0.38), @('SearchBorderHover', 0.62))) {
        $f = [double]$sb[1]
        $cc2 = [System.Windows.Media.Color]::FromRgb([byte][Math]::Round($cEdge.R + ($cText.R - $cEdge.R) * $f), [byte][Math]::Round($cEdge.G + ($cText.G - $cEdge.G) * $f), [byte][Math]::Round($cEdge.B + ($cText.B - $cEdge.B) * $f))
        Set-ThemeColor ([string]$sb[0]) ('#{0:X2}{1:X2}{2:X2}' -f $cc2.R, $cc2.G, $cc2.B) $anim
    }

    # category icon colours (plain strings bound in the list, so they are set per theme)
    if ($Name -eq 'dark') { $cc = $CategoryColor } else { $cc = $CategoryColorLight }
    foreach ($key in $CategoryOrder) { if ($script:CatMap.ContainsKey($key)) { $script:CatMap[$key].Color = $cc[$key] } }

    try {
        if ($script:Hwnd) {
            if ($dwmAnim -and $null -ne $script:DwmCur) { Start-DwmFade ($Name -eq 'dark') ([string]$pal.BgWindow) ([string]$pal.Line) }
            else {
                $script:DwmTimer.Stop(); $script:DwmFade = $null
                [MeshalDwm]::Apply($script:Hwnd, ($Name -eq 'dark'), [string]$pal.BgWindow, [string]$pal.Line)
                $script:DwmCur = @{ Cap = (Get-ThemeColorObj ([string]$pal.BgWindow)); Bor = (Get-ThemeColorObj ([string]$pal.Line)) }
            }
        }
    } catch { }
    Update-ThemeButton
}

# ---- Circular reveal (like the page theme switch in the video) -------------------------
# 'reveal' = a growing circle from the clicked button shows the new theme; 'fade' = every colour glides to the new one.
$script:ThemeAnimStyle = 'reveal'
$script:ThemeRevealMs = 420
$script:ThemeRevState = @{ Id = 0 }

function Invoke-ThemeChange {
    param([string]$Name, $Origin)
    $fade = $script:imgThemeFade
    $root = $window.Content
    $state = $script:ThemeRevState
    $ok = $false
    if ($script:ThemeAnimStyle -eq 'reveal' -and $null -ne $fade -and $null -ne $root -and $root.ActualWidth -gt 0 -and $root.ActualHeight -gt 0) {
        try {
            $w = [double]$root.ActualWidth; $h = [double]$root.ActualHeight
            # centre of the circle = centre of the clicked button (top-right corner if unknown)
            $cx = $w - 40.0; $cy = 40.0
            if ($Origin -is [System.Windows.UIElement] -and $Origin.IsVisible) {
                $pt = $Origin.TranslatePoint((New-Object System.Windows.Point(($Origin.ActualWidth / 2.0), ($Origin.ActualHeight / 2.0))), $root)
                $cx = $pt.X; $cy = $pt.Y
            }
            # radius that reaches the farthest corner
            $R = 0.0
            foreach ($corner in @(@(0.0, 0.0), @($w, 0.0), @(0.0, $h), @($w, $h))) {
                $d = [Math]::Sqrt([Math]::Pow($corner[0] - $cx, 2) + [Math]::Pow($corner[1] - $cy, 2))
                if ($d -gt $R) { $R = $d }
            }
            $R = $R + 2.0

            $fade.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
            $dpi = [System.Windows.Media.VisualTreeHelper]::GetDpi($root)
            $pw = [int][Math]::Ceiling($w * $dpi.DpiScaleX)
            $ph = [int][Math]::Ceiling($h * $dpi.DpiScaleY)
            $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($pw, $ph, $dpi.PixelsPerInchX, $dpi.PixelsPerInchY, [System.Windows.Media.PixelFormats]::Pbgra32)
            $rtb.Render($root)
            $rtb.Freeze()

            # picture of the old look, with a circular hole (radius 0 now) through which the new look shows
            $ell = New-Object System.Windows.Media.EllipseGeometry
            $ell.Center = New-Object System.Windows.Point($cx, $cy)
            $ell.RadiusX = 0.0; $ell.RadiusY = 0.0
            $rect = New-Object System.Windows.Media.RectangleGeometry((New-Object System.Windows.Rect(0.0, 0.0, $w, $h)))
            $cg = New-Object System.Windows.Media.CombinedGeometry([System.Windows.Media.GeometryCombineMode]::Exclude, $rect, $ell)
            $fade.Source = $rtb
            $fade.Clip = $cg
            $fade.Opacity = 1.0
            $fade.Visibility = 'Visible'
            $ok = $true
        }
        catch { $ok = $false; try { $fade.Visibility = 'Collapsed' } catch { } }
    }

    if ($ok) { Set-Theme $Name -Reveal } else { Set-Theme $Name -Animate }

    if ($ok) {
        try {
            # NOTE: a closure (GetNewClosure) cannot see $script: variables, so everything it needs is captured in local variables.
            $state.Id = [int]$state.Id + 1
            $id = $state.Id
            $dur = New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds($script:ThemeRevealMs))
            $ease = New-Object System.Windows.Media.Animation.CubicEase
            $ease.EasingMode = 'EaseOut'
            $ax = [System.Windows.Media.Animation.DoubleAnimation]::new(0.0, $R, $dur)
            $ax.EasingFunction = $ease
            $ay = [System.Windows.Media.Animation.DoubleAnimation]::new(0.0, $R, $dur)
            $ay.EasingFunction = $ease
            $ax.Add_Completed({
                    try { if ($state.Id -eq $id) { $fade.Visibility = 'Collapsed'; $fade.Source = $null; $fade.Clip = $null } } catch { }
                }.GetNewClosure())
            # start once the new look has been laid out and drawn, so the first frames are not eaten by that work
            $start = {
                try {
                    $ell.BeginAnimation([System.Windows.Media.EllipseGeometry]::RadiusXProperty, $ax)
                    $ell.BeginAnimation([System.Windows.Media.EllipseGeometry]::RadiusYProperty, $ay)
                } catch { try { $fade.Visibility = 'Collapsed' } catch { } }
            }.GetNewClosure()
            [void]$window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Loaded, [Action]$start)
        }
        catch { try { $fade.Visibility = 'Collapsed' } catch { } }
    }
}

# ---- Warm-up (idle, right after the window is shown): theme tables for every mode/palette + one tiny snapshot/animation,
# so the first theme clicks do not pay for building and loading them.
$script:WarmQueue = New-Object System.Collections.Queue
$script:WarmStep = 0
$script:WarmTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:WarmTimer.Interval = [TimeSpan]::FromMilliseconds(90)
$script:WarmTimer.Add_Tick({
        try {
            if ($script:WarmStep -eq 0) {
                $script:WarmStep = 1
                $bx = New-Object System.Windows.Controls.Border
                $bx.Width = 8; $bx.Height = 8
                $bx.Background = [System.Windows.Media.Brushes]::Black
                $bx.Measure((New-Object System.Windows.Size(8, 8))); $bx.Arrange((New-Object System.Windows.Rect(0, 0, 8, 8)))
                $wr = New-Object System.Windows.Media.Imaging.RenderTargetBitmap(8, 8, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
                $wr.Render($bx)
                $we = New-Object System.Windows.Media.EllipseGeometry
                $wg = New-Object System.Windows.Media.CombinedGeometry([System.Windows.Media.GeometryCombineMode]::Exclude, (New-Object System.Windows.Media.RectangleGeometry((New-Object System.Windows.Rect(0, 0, 8, 8)))), $we)
                [void][System.Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, (New-Object System.Windows.Duration([TimeSpan]::FromMilliseconds(10))))
                foreach ($m in 'dark', 'light') { foreach ($k in $Palettes.Keys) { $script:WarmQueue.Enqueue(@($m, [string]$k)) } }
                return
            }
            if ($script:WarmQueue.Count -gt 0) { $it = $script:WarmQueue.Dequeue(); [void](Get-ThemeTableCached $it[0] $it[1]) }
            else { $script:WarmTimer.Stop() }
        }
        catch { $script:WarmTimer.Stop() }
    })
$window.Add_ContentRendered({ $script:WarmTimer.Start() })
# a postponed settings save must not be lost when the window is closed right after a click
$window.Add_Closed({ if ($script:SaveTimer.IsEnabled) { $script:SaveTimer.Stop(); Save-Settings } })


# ---- Plurals ("1 app", "3 apps", Arabic dual / few / many) -----------------------------
function Format-Apps {
    param([int]$N)
    if ($script:Lang -eq 'ar') {
        if ($N -eq 1) { return 'برنامج واحد' }
        if ($N -eq 2) { return 'برنامجان' }
        if ($N -ge 11) { return ('{0} برنامجًا' -f $N) }
        return ('{0} برامج' -f $N)
    }
    if ($N -eq 1) { return '1 app' }
    return ('{0} apps' -f $N)
}

function Get-ResultSummary {
    param($Parts)
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($p in $Parts) {
        $c = [int]$p[1]
        if ($c -gt 0) {
            if ($script:Lang -eq 'ar') { $num = Format-Apps $c } else { $num = [string]$c }
            $out.Add(([string]$script:T[[string]$p[0]]) -f $num)
        }
    }
    if ($out.Count -eq 0) { return [string]$script:T.upFinished }
    if ($script:Lang -eq 'ar') { $sep = [string][char]0x060C + ' ' } else { $sep = ', ' }
    $s = $out -join $sep
    if ($script:Lang -ne 'ar') { $s = $s.Substring(0, 1).ToUpper() + $s.Substring(1) }
    return $s
}

# ---- Themed dialog (replaces the grey Windows MessageBox) -------------------------------
# Buttons: @{ Id; Text; Kind = normal|primary|danger; Cancel = <Esc picks this one>; Focus = <starts focused> }
# Rule: a dangerous action never has the initial focus - the safe button does.
$script:DlgXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" ResizeMode="NoResize" ShowInTaskbar="False"
        SizeToContent="Height" Width="500" WindowStartupLocation="CenterOwner" UseLayoutRounding="True"
        TextOptions.TextFormattingMode="Ideal" FontFamily="Segoe UI Variable Text, Segoe UI">
  <Border Margin="20" Background="{DynamicResource BgPanel}" BorderBrush="{DynamicResource Edge}" BorderThickness="1" CornerRadius="14" Padding="24,22,24,18">
    <Border.Effect><DropShadowEffect Color="#000000" Opacity="0.45" BlurRadius="24" ShadowDepth="6" Direction="270"/></Border.Effect>
    <StackPanel>
      <TextBlock x:Name="dTitle" FontSize="17" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" TextWrapping="Wrap"/>
      <TextBlock x:Name="dMsg" Margin="0,8,0,0" FontSize="13.5" LineHeight="20" LineStackingStrategy="BlockLineHeight"
                 Foreground="{DynamicResource TextSec2}" TextWrapping="Wrap" Visibility="Collapsed"/>
      <ScrollViewer x:Name="dScroll" Margin="0,14,0,0" MaxHeight="240" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Visibility="Collapsed">
        <StackPanel>
          <ItemsControl x:Name="dItems" Focusable="False" Visibility="Collapsed">
            <ItemsControl.ItemTemplate>
              <DataTemplate>
                <Grid Margin="0,3">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Grid Width="28" Height="28">
                    <Border CornerRadius="8" Background="{Binding Color}">
                      <TextBlock Text="{Binding Initial}" Foreground="White" FontSize="13" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                    </Border>
                    <Border CornerRadius="8" Background="{Binding TileBg}" Padding="4">
                      <Border.Style>
                        <Style TargetType="Border">
                          <Style.Triggers><DataTrigger Binding="{Binding HasIcon}" Value="False"><Setter Property="Visibility" Value="Collapsed"/></DataTrigger></Style.Triggers>
                        </Style>
                      </Border.Style>
                      <Image Source="{Binding Icon}" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
                    </Border>
                  </Grid>
                  <TextBlock Grid.Column="1" Text="{Binding DisplayName}" Margin="12,0,0,0" VerticalAlignment="Center"
                             Foreground="{DynamicResource TextPrimary}" FontSize="13.5" TextTrimming="CharacterEllipsis"/>
                </Grid>
              </DataTemplate>
            </ItemsControl.ItemTemplate>
          </ItemsControl>
          <ItemsControl x:Name="dRows" Focusable="False" Grid.IsSharedSizeScope="True" Visibility="Collapsed">
            <ItemsControl.ItemTemplate>
              <DataTemplate>
                <Grid Margin="0,4">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto" SharedSizeGroup="k"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <Border CornerRadius="6" Background="{DynamicResource BadgeBg}" Padding="8,3" Margin="0,0,16,0" HorizontalAlignment="Left" VerticalAlignment="Center">
                    <TextBlock Text="{Binding Key}" FontSize="12.5" Foreground="{DynamicResource TextSoft}" FlowDirection="LeftToRight"/>
                  </Border>
                  <TextBlock Grid.Column="1" Text="{Binding Desc}" VerticalAlignment="Center" TextWrapping="Wrap" Foreground="{DynamicResource TextPrimary}" FontSize="13.5"/>
                </Grid>
              </DataTemplate>
            </ItemsControl.ItemTemplate>
          </ItemsControl>
          <ItemsControl x:Name="dChecks" Focusable="False" Visibility="Collapsed">
            <ItemsControl.ItemTemplate>
              <DataTemplate>
                <Grid Margin="0,3">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                  <CheckBox IsChecked="{Binding Checked, Mode=TwoWay}" VerticalAlignment="Center"/>
                  <Border Grid.Column="1" CornerRadius="6" Background="{DynamicResource BadgeBg}" Padding="8,3" Margin="8,0,12,0" VerticalAlignment="Center">
                    <TextBlock Text="{Binding Badge}" FontSize="12" Foreground="{DynamicResource TextSoft}" FlowDirection="LeftToRight"/>
                  </Border>
                  <TextBlock Grid.Column="2" Text="{Binding Display}" ToolTip="{Binding Display}" VerticalAlignment="Center" TextWrapping="Wrap"
                             FlowDirection="LeftToRight" Foreground="{DynamicResource TextPrimary}" FontSize="12.5"/>
                </Grid>
              </DataTemplate>
            </ItemsControl.ItemTemplate>
          </ItemsControl>
          <TextBlock x:Name="dNotes" FontSize="13" LineHeight="19" LineStackingStrategy="BlockLineHeight" TextWrapping="Wrap"
                     Foreground="{DynamicResource TextSec2}" Visibility="Collapsed"/>
        </StackPanel>
      </ScrollViewer>
      <StackPanel x:Name="dButtons" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,20,-4,0"/>
    </StackPanel>
  </Border>
</Window>
'@

function Show-Dialog {
    param(
        [string]$Title,
        [string]$Message = '',
        $Items = $null,
        $Rows = $null,
        $Checks = $null,
        [switch]$Wide,
        [string]$Notes = '',
        $Buttons
    )
    $d = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$script:DlgXaml)))
    foreach ($k in @($window.Resources.Keys)) { $d.Resources[$k] = $window.Resources[$k] }   # same colours / button styles as the main window
    $d.Owner = $window
    $d.FlowDirection = $window.FlowDirection
    $d.Title = $Title
    [System.Windows.Automation.AutomationProperties]::SetName($d, $Title)
    $d.FindName('dTitle').Text = $Title
    if ($Message) { $m = $d.FindName('dMsg'); $m.Text = $Message; $m.Visibility = 'Visible' }
    $showScroll = $false
    if ($Items -and @($Items).Count -gt 0) { $c = $d.FindName('dItems'); $c.ItemsSource = @($Items); $c.Visibility = 'Visible'; $showScroll = $true }
    if ($Rows -and @($Rows).Count -gt 0)   { $c = $d.FindName('dRows');  $c.ItemsSource = @($Rows);  $c.Visibility = 'Visible'; $showScroll = $true }
    if ($Checks -and @($Checks).Count -gt 0) { $c = $d.FindName('dChecks'); $c.ItemsSource = @($Checks); $c.Visibility = 'Visible'; $showScroll = $true; $d.FindName('dScroll').MaxHeight = 330 }
    if ($Wide) { $d.Width = 720 }
    if ($Notes) { $n = $d.FindName('dNotes'); $n.Text = $Notes; $n.Visibility = 'Visible'; $showScroll = $true }
    if ($showScroll) { $d.FindName('dScroll').Visibility = 'Visible' }

    $panel = $d.FindName('dButtons')
    $script:DlgCancelId = ''
    $focusBtn = $null
    foreach ($b in @($Buttons)) {
        $btn = New-Object System.Windows.Controls.Button
        $key = 'Btn'; if ($b.Kind -eq 'primary') { $key = 'BtnPrimary' } elseif ($b.Kind -eq 'danger') { $key = 'BtnDanger' }
        $btn.Style = [System.Windows.Style]$d.Resources[$key]
        $btn.Content = [string]$b.Text
        $btn.Tag = [string]$b.Id
        $btn.Add_Click({ param($s, $e) $script:DlgResult = [string]$s.Tag; [System.Windows.Window]::GetWindow($s).Close() })
        [void]$panel.Children.Add($btn)
        if ($b.Cancel) { $script:DlgCancelId = [string]$b.Id }
        if ($b.Focus -or (-not $focusBtn)) { $focusBtn = $btn }
    }
    $script:DlgResult = $script:DlgCancelId        # Alt+F4 / Esc = the safe way out
    $fb = $focusBtn
    $d.Add_Loaded({ [void]$fb.Focus() }.GetNewClosure())
    $d.Add_PreviewKeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $script:DlgResult = $script:DlgCancelId; $e.Handled = $true; $s.Close() } })
    [void]$d.ShowDialog()
    return $script:DlgResult
}

# Simple "message + Close" dialog (used for rare cases; everything routine uses Show-Notice instead)
function Show-Msg {
    param([string]$Text, [string]$Caption = $script:T.title, [string]$Buttons = 'OK', [string]$Icon = 'Information')
    [void](Show-Dialog -Title $Caption -Message $Text -Buttons @(@{ Id = 'close'; Text = $script:T.btnClose; Kind = 'primary'; Cancel = $true; Focus = $true }))
    return 'OK'
}

# ---- Inline notice (replaces "OK" pop-ups): at the bottom, never steals focus ----------------
$script:NoticeAction = $null
$script:NoticeAuto   = $false
$script:NoticeTimer  = New-Object System.Windows.Threading.DispatcherTimer
$script:NoticeTimer.Interval = [TimeSpan]::FromSeconds(12)
$script:NoticeTimer.Add_Tick({ $script:NoticeTimer.Stop(); Hide-Notice })

function Hide-Notice {
    $script:NoticeTimer.Stop()
    $script:NoticeAction = $null
    $script:bdNotice.Visibility = 'Collapsed'
}

function Show-Notice {
    param(
        [ValidateSet('ok', 'info', 'warn', 'err')][string]$Kind = 'info',
        [string]$Text,
        [string]$ActionText = '',
        [scriptblock]$Action = $null
    )
    $style = @{
        ok   = @('StOkBg', 'StOkFg', [string][char]0xE73E)
        info = @('StInfoBg', 'StInfoFg', [string][char]0xE946)
        warn = @('StWarnBg', 'StWarnFg', [string][char]0xE7BA)
        err  = @('StErrBg', 'StErrFg', [string][char]0xEA39)
    }[$Kind]
    $script:bdNotice.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $style[0])
    $script:icoNotice.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $style[1])
    $script:icoNotice.Text = $style[2]
    $script:txtNotice.Text = $Text
    $script:NoticeAction = $Action
    if ($ActionText) { $script:btnNoticeAction.Content = $ActionText; $script:btnNoticeAction.Visibility = 'Visible' }
    else { $script:btnNoticeAction.Visibility = 'Collapsed' }
    $script:bdNotice.Visibility = 'Visible'
    # success and info fade away after 12 s (paused while the mouse is over them); warnings and errors stay until dismissed
    $script:NoticeTimer.Stop()
    $script:NoticeAuto = ($Kind -eq 'ok' -or $Kind -eq 'info')
    if ($script:NoticeAuto) { $script:NoticeTimer.Start() }
    try {
        if ($Kind -eq 'err') { $live = [System.Windows.Automation.AutomationLiveSetting]::Assertive } else { $live = [System.Windows.Automation.AutomationLiveSetting]::Polite }
        [System.Windows.Automation.AutomationProperties]::SetLiveSetting($script:txtNotice, $live)
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::FromElement($script:txtNotice)
        if ($peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) }
    } catch { }
}

function Show-WingetMissing {
    Show-Notice -Kind err -Text $script:T.noWinget -ActionText $script:T.noWingetAct -Action { try { Start-Process 'ms-windows-store://pdp/?productid=9NBLGGH4NNS1' } catch { } }
}

function Write-Log {
    param([string]$Text, [switch]$Plain)
    if ($Plain) { $line = $Text } else { $line = ('[{0:HH:mm:ss}] {1}' -f (Get-Date), $Text) }
    Write-DebugLog $line
    $script:txtLog.AppendText($line + "`r`n")
    $script:txtLog.ScrollToEnd()
}

function Set-Status {
    param([MeshalApp]$Item, [string]$Key)
    $Item.StatusKey = $Key
    if ($Key) { $Item.Status = $script:T[$Key] } else { $Item.Status = '' }
}

function Test-Match {
    param([MeshalApp]$A, [string]$Q)
    if ([string]::IsNullOrWhiteSpace($Q)) { return $true }
    $ic = [StringComparison]::OrdinalIgnoreCase
    return ($A.NameEn.IndexOf($Q, $ic) -ge 0) -or ($A.NameAr.IndexOf($Q, $ic) -ge 0) -or ($A.Id.IndexOf($Q, $ic) -ge 0)
}

function Add-GridBatch {
    param([int]$Count)
    $end = [math]::Min($script:GridPos + $Count, $script:CurrentList.Count)
    while ($script:GridPos -lt $end) { $script:GridItems.Add($script:CurrentList[$script:GridPos]); $script:GridPos++ }
}

function Update-EmptyText {
    $t = $script:T
    $q = $script:txtSearch.Text.Trim()
    $icon = [string][char]0xE721; $msg = $t.noResults; $hint = ''; $act = ''; $tag = ''
    if ($q.Length -gt 0) {
        $msg = $t.emptyNoMatch -f $q
        $wgCat = ($script:Cat -eq 'All')
        if ($wgCat -and (Test-WgBusy)) {
            # WinGet is still being asked: say so instead of "nothing found"
            $icon = [string][char]0xE895
            if ($script:WgLive -and (-not $script:WgLive.Done)) { $msg = $t.wgSearching -f $q } else { $msg = $t.wgBuilding }
        }
        else {
            if ($wgCat -and ($q.Length -ge 2)) { $hint = $t.wgNone } else { $hint = $t.emptyTip }
            if ($script:Cat -ne 'All') { $hint = $t.emptyInCat -f [string]$t["cat_$($script:Cat)"]; $act = $t.actSearchAll; $tag = 'allapps' }
            else { $act = $t.clearSearch; $tag = 'clearsearch' }
        }
    }
    elseif ($script:Cat -eq 'Selected') {
        $icon = [string][char]0xE73E; $msg = $t.emptySel2; $hint = $t.emptySelHint; $act = $t.actBrowse; $tag = 'allapps'
    }
    elseif ($script:Cat -eq 'Installed') {
        if ($script:ScanBusy) { $icon = [string][char]0xE895; $msg = $t.emptyScan; $hint = $t.emptyScanHint }
        else { $icon = [string][char]0xE7B8; $msg = $t.emptyInst; $hint = $t.emptyInstHint; $act = $t.actRescan; $tag = 'rescan' }
    }
    elseif ($script:Cat -eq 'MyPeripherals') {
        if ($script:DevBusy) { $icon = [string][char]0xE895; $msg = $t.emptyDevScan }
        else { $icon = [string][char]0xE772; $msg = $t.emptyDev; $hint = $t.emptyDevHint; $act = $t.actRescan; $tag = 'rescan' }
    }
    $script:txtEmptyIcon.Text = $icon
    $script:txtEmpty.Text = $msg
    $script:txtEmptyHint.Text = $hint
    $script:txtEmptyHint.Visibility = $(if ($hint) { 'Visible' } else { 'Collapsed' })
    $script:btnEmpty.Content = $act
    $script:btnEmpty.Tag = $tag
    $script:btnEmpty.Visibility = $(if ($act) { 'Visible' } else { 'Collapsed' })
}

# Device Detection: nothing is written about how many devices / programs there are until the scan has finished
function Update-CatCountBadge {
    if (($script:Cat -eq 'MyPeripherals') -and ($script:DevBusy -or (-not $script:DevScanned))) {
        $script:txtCatCount.Text = ''
        $script:bdCatCount.Visibility = 'Collapsed'
    }
    else { $script:bdCatCount.Visibility = 'Visible' }
}

# ----------------------------------------------------------------------------
# Universal search: the curated catalog plus every package WinGet knows about.
# A local index (winget_index.tsv, rebuilt in the background when older than 24 h) makes the search instant;
# when the index is not ready yet a live "winget search" runs instead. WinGet results are temporary cards
# (IsWinget) that install through the normal install engine. Nothing here touches applications.json.
# ----------------------------------------------------------------------------
$script:WgIndexFile  = Join-Path $script:SettingsDir 'winget_index.tsv'
$script:WgIds        = $null          # parallel arrays: package id / display name / version
$script:WgNames      = $null
$script:WgVers       = $null
$script:WgState      = 'none'         # none | building | ready | failed
$script:WgSync       = $null
$script:WgCards      = @{}            # lower-case id -> MeshalApp (kept, so a selected card never changes under the user)
$script:WgDedupe     = $null          # ids / names of the curated catalog (WinGet results that match are hidden)
$script:WgLive       = $null          # live search state
$script:WgLiveQ      = $null
$script:WgLiveRows   = $null
$script:WgLivePending = $null
$script:WgLiveErr    = ''
$script:WgIconDirty  = $false
$script:WgExpandedQ  = $null          # the search text for which the user pressed "More from WinGet"
$script:WgIdRx       = '^[A-Za-z0-9][A-Za-z0-9.\-_+]*$'

# Shared by the background runspaces: runs winget with a time limit and parses the table it prints.
$script:WgCommonText = @'
function Invoke-Wg([string]$WingetPath, [string]$WgArgs, [int]$TimeoutSec) {
    $res = [pscustomobject]@{ Lines = @(); Exit = -1; Err = ''; TimedOut = $false }
    $p = $null
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $WingetPath
        $psi.Arguments = $WgArgs
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true
        $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $p = [System.Diagnostics.Process]::Start($psi)
        $tOut = $p.StandardOutput.ReadToEndAsync()
        $tErr = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit($TimeoutSec * 1000)) {
            try { & taskkill /PID $p.Id /T /F 2>&1 | Out-Null } catch { }
            $res.TimedOut = $true
            return $res
        }
        [void]$tOut.Wait(5000)
        [void]$tErr.Wait(2000)
        $res.Exit = $p.ExitCode
        $res.Lines = @(([string]$tOut.Result) -split '[\r\n]+')
        try { $res.Err = [string]$tErr.Result } catch { }
    }
    catch { $res.Err = $_.Exception.Message }
    finally { if ($p) { try { $p.Dispose() } catch { } } }
    return $res
}

# winget prints: [spinner junk] / header line / ------ / one row per package (Name  Id  Version  [Match]  [Source]).
# The columns are cut by the header positions; a row whose columns do not line up (wide characters shift them)
# is read from its words instead, so a few odd rows never break the whole list.
function Parse-WgTable([string[]]$Lines) {
    $out = New-Object 'System.Collections.Generic.List[object]'
    $idRx = '^[A-Za-z0-9][A-Za-z0-9.\-_+]*$'
    $sep = -1
    for ($i = 1; $i -lt $Lines.Count; $i++) { if ($Lines[$i] -match '^-{8,}\s*$') { $sep = $i; break } }
    if ($sep -lt 1) { return ,$out }
    $cols = @([regex]::Matches($Lines[$sep - 1], '\S+(?: \S+)*') | ForEach-Object { $_.Index })
    $idPos = -1; $vPos = -1
    if ($cols.Count -ge 3) { $idPos = [int]$cols[1]; $vPos = [int]$cols[2] }
    for ($i = $sep + 1; $i -lt $Lines.Count; $i++) {
        $ln = $Lines[$i]
        if ([string]::IsNullOrWhiteSpace($ln)) { continue }
        $id = $null; $name = ''; $ver = ''
        if (($idPos -gt 0) -and ($ln.Length -gt $vPos)) {
            $cid = $ln.Substring($idPos, $vPos - $idPos).Trim()
            if (($cid -match $idRx) -and ($ln[$idPos - 1] -eq ' ')) {
                $id = $cid
                $name = $ln.Substring(0, $idPos).Trim()
                $ver = (($ln.Substring($vPos).Trim()) -split '\s+')[0]
            }
        }
        if (-not $id) {
            $t = @($ln.Trim() -split '\s+')
            for ($j = $t.Count - 2; $j -ge 1; $j--) {
                if (($t[$j] -match $idRx) -and $t[$j].Contains('.') -and ($t[$j] -notmatch '^[vV]?\d+(\.\d+)+')) {
                    $id = $t[$j]; $name = ($t[0..($j - 1)] -join ' '); $ver = $t[$j + 1]
                    break
                }
            }
        }
        if ($id -and $name) { $out.Add([pscustomobject]@{ Id = $id; Name = $name; Ver = [string]$ver }) }
    }
    return ,$out
}

# "winget show" output -> description + website. Works with any display language: labels are only used when they are English,
# otherwise the description is the longest indented text block and the website is the first normal link.
function Parse-WgShow([string[]]$Lines) {
    $desc = ''; $site = ''
    $bad = 'licen|privacy|support|terms|eula|release|download|issue|\.exe|\.msi|\.zip'
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $ln = $Lines[$i]
        if (-not $site) {
            if ($ln -match '^\S[^:]{0,40}:\s*(https?://\S+)\s*$') {
                $u = $Matches[1]
                if ($u -notmatch $bad) { $site = $u }
            }
        }
    }
    # a Homepage line (English) beats the first link
    foreach ($ln in $Lines) { if ($ln -match '^Homepage\s*:\s*(https?://\S+)\s*$') { $site = $Matches[1]; break } }
    $best = ''
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $ln = $Lines[$i]
        if ($ln -notmatch '^(\S[^:]{0,40}):\s*(.*)$') { continue }
        $key = $Matches[1]; $first = $Matches[2].Trim()
        $parts = New-Object 'System.Collections.Generic.List[string]'
        if ($first -and ($first -notmatch '^https?://\S+$')) { $parts.Add($first) }
        $j = $i + 1; $isKv = $false
        while ($j -lt $Lines.Count -and $Lines[$j] -match '^\s{2,}\S') {
            if (($parts.Count -eq 0) -and ($Lines[$j] -match '^\s+\S[^:]{0,30}:\s')) { $isKv = $true; break }
            $parts.Add($Lines[$j].Trim()); $j++
        }
        if ($isKv -or $parts.Count -eq 0) { continue }
        $txt = ($parts -join ' ')
        if ($key -match '^(Description|Short Description)$') { $best = $txt; break }
        if (($key -notmatch '^(Tags|Installer|Agreements|Documentation|Dependencies)') -and ($txt.Length -gt $best.Length) -and ($txt.Length -gt 40)) { $best = $txt }
    }
    $desc = $best
    return [pscustomobject]@{ Desc = $desc; Site = $site }
}
'@

# Background job 1: build the full index (one query for everything; if winget returns too little, a-z / 0-9 queries are merged)
$script:WgBuildScript = {
    param($sync, $wingetPath, $common, $file)
    . ([scriptblock]::Create($common))
    try {
        $rows = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase)
        $r = Invoke-Wg $wingetPath 'search --source winget --accept-source-agreements' 300
        if (($r.Exit -ne 0) -and ($r.Exit -ne -1978335212) -and (-not $r.TimedOut)) {
            # sources may need a refresh (first run / expired): update once and try again
            [void](Invoke-Wg $wingetPath 'source update --name winget' 120)
            $r = Invoke-Wg $wingetPath 'search --source winget --accept-source-agreements' 300
        }
        foreach ($x in (Parse-WgTable $r.Lines)) { if (-not $rows.ContainsKey($x.Id)) { $rows[$x.Id] = $x } }
        $sync.Log = ('index query 1: exit={0} timedOut={1} lines={2} rows={3}' -f $r.Exit, $r.TimedOut, $r.Lines.Count, $rows.Count)
        if ($rows.Count -lt 1000) {
            foreach ($c in @(97..122 + 48..57)) {
                $q = [string][char]$c
                $r2 = Invoke-Wg $wingetPath ('search "' + $q + '" --source winget --accept-source-agreements') 120
                foreach ($x in (Parse-WgTable $r2.Lines)) { if (-not $rows.ContainsKey($x.Id)) { $rows[$x.Id] = $x } }
            }
            $sync.Log += (' | after a-z/0-9 queries: rows=' + $rows.Count)
        }
        if ($rows.Count -eq 0) { $sync.Err = 'no rows parsed (exit ' + $r.Exit + ')' }
        else {
            $sb = New-Object System.Text.StringBuilder
            [void]$sb.Append('#mbwg1' + "`t" + [DateTime]::UtcNow.Ticks + "`n")
            foreach ($x in $rows.Values) {
                [void]$sb.Append(($x.Id -replace "[\t\r\n]", ' ') + "`t" + ($x.Name -replace "[\t\r\n]", ' ') + "`t" + ($x.Ver -replace "[\t\r\n]", ' ') + "`n")
            }
            $tmp = $file + '.tmp'
            [System.IO.File]::WriteAllText($tmp, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
            if (Test-Path $file) { Remove-Item $file -Force }
            Move-Item $tmp $file -Force
            $sync.Count = $rows.Count
        }
    }
    catch { $sync.Err = $_.Exception.Message }
    $sync.Done = $true
}

# Background job 2: one live search (used while the index is not ready)
$script:WgLiveScript = {
    param($sync, $wingetPath, $common, $query)
    . ([scriptblock]::Create($common))
    try {
        $q = ($query -replace '["\r\n]', ' ').Trim()
        $r = Invoke-Wg $wingetPath ('search "' + $q + '" --source winget --accept-source-agreements') 45
        if (($r.Exit -ne 0) -and ($r.Exit -ne -1978335212) -and (-not $r.TimedOut)) {
            [void](Invoke-Wg $wingetPath 'source update --name winget' 90)
            $r = Invoke-Wg $wingetPath ('search "' + $q + '" --source winget --accept-source-agreements') 45
        }
        $parsed = Parse-WgTable $r.Lines
        $sync.Rows = $parsed.ToArray()
        if ($r.TimedOut) { $sync.Err = 'timeout' }
        elseif (($r.Exit -ne 0) -and ($r.Exit -ne -1978335212) -and ($sync.Rows.Count -eq 0)) { $sync.Err = ('exit ' + $r.Exit + ' ' + $r.Err) }
    }
    catch { $sync.Err = $_.Exception.Message }
    $sync.Done = $true
}


# Background job 3: description + website of WinGet results (4 workers share one queue; ids the user no longer sees are skipped)
$script:WgMetaScript = {
    param($sync, $wingetPath, $common)
    . ([scriptblock]::Create($common))
    $id = $null
    while ($sync.Queue.TryDequeue([ref]$id)) {
        if (-not $sync.Wanted.ContainsKey($id)) { continue }
        try {
            $r = Invoke-Wg $wingetPath ('show --id ' + $id + ' --exact --source winget --accept-source-agreements') 40
            if ($r.TimedOut -or ($r.Lines.Count -lt 2)) { continue }
            $m = Parse-WgShow $r.Lines
            $site = ''
            if ($m.Site) {
                try {
                    $u = [uri]$m.Site
                    $h = $u.Host.ToLowerInvariant() -replace '^www\.', ''
                    if ($h -eq 'github.com') {
                        # open-source tool on GitHub: the owner's avatar is its logo
                        $own = ($u.AbsolutePath.Trim('/') -split '/')[0]
                        if ($own -match '^[A-Za-z0-9][A-Za-z0-9-]*$') { $site = 'gh:' + $own }
                    }
                    elseif ($h -and $h -notmatch '(^|\.)(gitlab\.com|sourceforge\.net|microsoft\.com|apps\.microsoft\.com)$') { $site = $h }
                } catch { }
            }
            $sync.Out.Enqueue([pscustomobject]@{ Id = $id; Desc = [string]$m.Desc; Site = $site; Url = [string]$m.Site })
        }
        catch { }
    }
}
$script:WgMeta       = @{}            # lower-case id -> @{ Desc; Site } (also saved in winget_meta.tsv)
$script:WgMetaFile   = Join-Path $script:SettingsDir 'winget_meta2.tsv'
$script:WgMetaSync   = [hashtable]::Synchronized(@{ Wanted = @{}; Queue = (New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'); Out = (New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]') })
$script:WgMetaJobs   = New-Object System.Collections.ArrayList
$script:WgMetaAsked  = @{}

function Load-WgMeta {
    try {
        if (-not (Test-Path $script:WgMetaFile)) { return }
        foreach ($ln in [System.IO.File]::ReadAllLines($script:WgMetaFile, [System.Text.Encoding]::UTF8)) {
            $p = $ln.Split("`t")
            if ($p.Count -ge 3) { $ar = ''; if ($p.Count -ge 4) { $ar = $p[3] }; $script:WgMeta[$p[0].ToLowerInvariant()] = @{ Site = $p[1]; Desc = $p[2]; Ar = $ar } }
        }
    } catch { Write-DebugLog ('Load-WgMeta: ' + $_.Exception.Message) }
}

# fills a card with what is known about it (text + website for the logo)
function Apply-WgMeta {
    param($a)
    $m = $script:WgMeta[$a.Id.ToLowerInvariant()]
    if (-not $m) { return }
    Set-WgCardText $a
    if ($m.Site -and (-not $a.HasIcon) -and ($a.IconKey -notlike 'icon-url-*') -and ($a.IconHost -ne $m.Site)) {
        if ($m.Site.StartsWith('gh:')) {
            $url = 'https://github.com/' + $m.Site.Substring(3) + '.png?size=128'
            $lk = ($url -replace '^https?://', '') -replace '[^a-zA-Z0-9]', '_'
            if ($lk.Length -gt 60) { $lk = $lk.Substring($lk.Length - 60) }
            $a.IconHost = ''; $a.IconSlug = $url; $a.IconExplicit = $true; $a.IconKey = 'icon-url-' + $lk
        }
        else { $a.IconHost = $m.Site; $a.IconKey = $m.Site }
        if ($null -ne $script:IconTodo) { $script:IconTodo.Add($a) }
        $script:WgIconDirty = $true
    }
    if ($script:Lang -eq 'ar') { Request-WgTranslate @($a) }
}

function Request-WgMeta {
    param($Cards)
    $wanted = @{}
    foreach ($a in $Cards) { $wanted[$a.Id] = $true }
    $script:WgMetaSync.Wanted = $wanted
    $path = Get-WingetPath
    foreach ($a in $Cards) {
        $k = $a.Id.ToLowerInvariant()
        if ($script:WgMeta.ContainsKey($k)) { continue }
        if ($script:WgMetaAsked.ContainsKey($k)) { continue }
        $script:WgMetaAsked[$k] = $true
        $script:WgMetaSync.Queue.Enqueue($a.Id)
    }
    if (-not $path) { return }
    # up to 4 workers; finished ones are cleaned up first
    for ($i = $script:WgMetaJobs.Count - 1; $i -ge 0; $i--) {
        $j = $script:WgMetaJobs[$i]
        if ($j.Handle.IsCompleted) { try { $j.Ps.EndInvoke($j.Handle) } catch { }; try { $j.Ps.Dispose(); $j.Rs.Close(); $j.Rs.Dispose() } catch { }; $script:WgMetaJobs.RemoveAt($i) }
    }
    while (($script:WgMetaJobs.Count -lt 4) -and (-not $script:WgMetaSync.Queue.IsEmpty)) {
        $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'MTA'; $rs.Open()
        $ps = [powershell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript($script:WgMetaScript).AddArgument($script:WgMetaSync).AddArgument($path).AddArgument($script:WgCommonText)
        [void]$script:WgMetaJobs.Add(@{ Ps = $ps; Rs = $rs; Handle = $ps.BeginInvoke() })
    }
    $script:WgMetaTimer.Start()
}

$script:WgMetaTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:WgMetaTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$script:WgMetaTimer.Add_Tick({
        $item = $null; $n = 0; $lines = New-Object 'System.Collections.Generic.List[string]'
        while ($script:WgMetaSync.Out.TryDequeue([ref]$item)) {
            $n++
            $d = ($item.Desc -replace '[\t\r\n]+', ' ').Trim()
            if ($d.Length -gt 230) { $d = $d.Substring(0, 227).TrimEnd() + '...' }
            $k = $item.Id.ToLowerInvariant()
            $script:WgMeta[$k] = @{ Site = $item.Site; Desc = $d; Ar = '' }
            $lines.Add($item.Id + "`t" + $item.Site + "`t" + $d + "`t")
            if ($script:WgCards.ContainsKey($k)) { Apply-WgMeta $script:WgCards[$k] }
        }
        if ($lines.Count -gt 0) { try { [System.IO.File]::AppendAllText($script:WgMetaFile, (($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false))) } catch { } }
        $busy = (-not $script:WgMetaSync.Queue.IsEmpty) -or (@($script:WgMetaJobs | Where-Object { -not $_.Handle.IsCompleted }).Count -gt 0)
        if ((-not $busy) -and ($script:WgMetaSync.Out.IsEmpty)) { $script:WgMetaTimer.Stop() }
    })


# Arabic UI: the English descriptions from WinGet are translated in the background (public text only) and cached.
$script:WgTrScript = {
    param($sync)
    $id = $null
    $first = $true
    while ($sync.Queue.TryDequeue([ref]$id)) {
        $txt = [string]$sync.Text[$id]
        if (-not $txt) { continue }
        if (-not $first) { Start-Sleep -Milliseconds 450 }      # a steady pace: the free services answer 429 (too many requests) to bursts
        $first = $false
        $ar = ''; $errs = @()
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]'Tls12,Tls13' } catch { try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { } }
        # 1) Google translate web endpoint: [[["translated part","source part",...],...],...]
        try {
            $wc = New-Object System.Net.WebClient
            $wc.Encoding = [System.Text.Encoding]::UTF8
            $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36')
            $gurl = 'https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=ar&dt=t&q=' + [uri]::EscapeDataString($txt)
            try { $json = $wc.DownloadString($gurl) }
            catch { Start-Sleep -Seconds 3; $json = $wc.DownloadString($gurl) }     # one retry after a pause (429)
            $sb = New-Object System.Text.StringBuilder
            foreach ($m in [regex]::Matches($json, '\["((?:[^"\\]|\\.)*)","((?:[^"\\]|\\.)*)"')) {
                try { [void]$sb.Append([string](('"' + $m.Groups[1].Value + '"') | ConvertFrom-Json)) } catch { [void]$sb.Append($m.Groups[1].Value) }
            }
            $ar = $sb.ToString().Trim()
            if (-not $ar) { $errs += ('google: empty reply ' + $json.Substring(0, [math]::Min(100, $json.Length))) }
        }
        catch { $errs += ('google: ' + $_.Exception.Message) }
        # 2) fallback: MyMemory (free, short texts)
        if (-not $ar) {
            try {
                $wc2 = New-Object System.Net.WebClient
                $wc2.Encoding = [System.Text.Encoding]::UTF8
                $wc2.Headers.Add('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)')
                $q2 = $txt; if ($q2.Length -gt 450) { $q2 = $q2.Substring(0, 450) }
                $j2 = $wc2.DownloadString('https://api.mymemory.translated.net/get?langpair=en|ar&q=' + [uri]::EscapeDataString($q2))
                $o2 = $j2 | ConvertFrom-Json
                $ar = ([string]$o2.responseData.translatedText).Trim()
                if (-not $ar) { $errs += 'mymemory: empty reply' }
            }
            catch { $errs += ('mymemory: ' + $_.Exception.Message) }
        }
        if ($ar) { $sync.Out.Enqueue([pscustomobject]@{ Id = $id; Ar = $ar }) }
        else { $sync.Err = ($errs -join ' | ') }
    }
}
$script:WgTrSync  = [hashtable]::Synchronized(@{ Err = ''; Text = [hashtable]::Synchronized(@{}); Queue = (New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'); Out = (New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]') })
$script:WgTrJobs  = New-Object System.Collections.ArrayList
$script:WgTrAsked = @{}

function Request-WgTranslate {
    param($Cards)
    foreach ($a in $Cards) {
        $k = $a.Id.ToLowerInvariant()
        $m = $script:WgMeta[$k]
        if ((-not $m) -or (-not $m.Desc) -or $m.Ar) { continue }
        if ($m.Desc -match '[؀-ۿ]') { continue }
        if ($script:WgTrAsked.ContainsKey($k)) { continue }
        $script:WgTrAsked[$k] = $true
        $script:WgTrSync.Text[$a.Id] = $m.Desc
        $script:WgTrSync.Queue.Enqueue($a.Id)
    }
    for ($i = $script:WgTrJobs.Count - 1; $i -ge 0; $i--) {
        $j = $script:WgTrJobs[$i]
        if ($j.Handle.IsCompleted) { try { $j.Ps.EndInvoke($j.Handle) } catch { }; try { $j.Ps.Dispose(); $j.Rs.Close(); $j.Rs.Dispose() } catch { }; $script:WgTrJobs.RemoveAt($i) }
    }
    while (($script:WgTrJobs.Count -lt 1) -and (-not $script:WgTrSync.Queue.IsEmpty)) {
        $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'MTA'; $rs.Open()
        $ps = [powershell]::Create(); $ps.Runspace = $rs
        [void]$ps.AddScript($script:WgTrScript).AddArgument($script:WgTrSync)
        [void]$script:WgTrJobs.Add(@{ Ps = $ps; Rs = $rs; Handle = $ps.BeginInvoke() })
    }
    $script:WgTrTimer.Start()
}

$script:WgTrTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:WgTrTimer.Interval = [TimeSpan]::FromMilliseconds(600)
$script:WgTrTimer.Add_Tick({
        $item = $null; $lines = New-Object 'System.Collections.Generic.List[string]'
        while ($script:WgTrSync.Out.TryDequeue([ref]$item)) {
            $k = $item.Id.ToLowerInvariant()
            $m = $script:WgMeta[$k]
            if (-not $m) { continue }
            $m.Ar = ($item.Ar -replace '[\t\r\n]+', ' ').Trim()
            $lines.Add($item.Id + "`t" + $m.Site + "`t" + $m.Desc + "`t" + $m.Ar)
            if ($script:WgCards.ContainsKey($k)) { Set-WgCardText $script:WgCards[$k] }
        }
        if ($lines.Count -gt 0) { try { [System.IO.File]::AppendAllText($script:WgMetaFile, (($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false))) } catch { } }
        $busy = (-not $script:WgTrSync.Queue.IsEmpty) -or (@($script:WgTrJobs | Where-Object { -not $_.Handle.IsCompleted }).Count -gt 0)
        if ((-not $busy) -and $script:WgTrSync.Out.IsEmpty) {
            $script:WgTrTimer.Stop()
            if ($script:WgTrSync.Err) {
                Write-DebugLog ('WinGet translation: ' + $script:WgTrSync.Err); $script:WgTrSync.Err = ''
                if (-not $script:WgTrWarned) { $script:WgTrWarned = $true; Show-Notice -Kind info -Text $script:T.wgTrFail }
            }
        }
    })

function Get-WingetPath {
    $wg = Get-Command winget -ErrorAction SilentlyContinue
    if ($wg -and $wg.Source) { return [string]$wg.Source }
    return ''
}

function Load-WgIndex {
    try {
        if (-not (Test-Path $script:WgIndexFile)) { return $false }
        $lines = [System.IO.File]::ReadAllLines($script:WgIndexFile, [System.Text.Encoding]::UTF8)
        if (($lines.Count -lt 2) -or (-not $lines[0].StartsWith('#mbwg1'))) { return $false }
        $ids = New-Object 'System.Collections.Generic.List[string]'
        $names = New-Object 'System.Collections.Generic.List[string]'
        $vers = New-Object 'System.Collections.Generic.List[string]'
        for ($i = 1; $i -lt $lines.Count; $i++) {
            $p = $lines[$i].Split("`t")
            if ($p.Count -lt 2) { continue }
            if ($p[0] -notmatch $script:WgIdRx) { continue }
            $ids.Add($p[0]); $names.Add($p[1])
            if ($p.Count -gt 2) { $vers.Add($p[2]) } else { $vers.Add('') }
        }
        if ($ids.Count -eq 0) { return $false }
        $script:WgIds = $ids.ToArray(); $script:WgNames = $names.ToArray(); $script:WgVers = $vers.ToArray()
        $script:WgState = 'ready'
        Write-DebugLog ('WinGet index loaded: {0} packages' -f $ids.Count)
        return $true
    }
    catch { Write-DebugLog ('Load-WgIndex: ' + $_.Exception.Message); return $false }
}

function Start-WgIndexBuild {
    if ($script:WgState -eq 'building') { return }
    $path = Get-WingetPath
    if (-not $path) { if (-not $script:WgIds) { $script:WgState = 'failed' }; return }
    $script:WgState = 'building'
    $script:WgSync = [hashtable]::Synchronized(@{ Done = $false; Err = ''; Log = ''; Count = 0 })
    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'MTA'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($script:WgBuildScript).AddArgument($script:WgSync).AddArgument($path).AddArgument($script:WgCommonText).AddArgument($script:WgIndexFile)
    $script:WgBuildPs = $ps; $script:WgBuildRs = $rs
    $script:WgBuildHandle = $ps.BeginInvoke()
    $script:WgBuildTimer.Start()
    Write-DebugLog 'WinGet index: build started'
}

function Finish-WgIndexBuild {
    $s = $script:WgSync
    try { $script:WgBuildPs.EndInvoke($script:WgBuildHandle) } catch { }
    try { $script:WgBuildPs.Dispose(); $script:WgBuildRs.Close(); $script:WgBuildRs.Dispose() } catch { }
    Write-DebugLog ('WinGet index: ' + $s.Log + $(if ($s.Err) { ' | error: ' + $s.Err } else { '' }))
    if ((-not $s.Err) -and (Load-WgIndex)) { }
    elseif (-not $script:WgIds) { $script:WgState = 'failed' }
    else { $script:WgState = 'ready' }       # an older index is still usable
    if ($script:txtSearch.Text.Trim().Length -gt 0) { Refresh-Grid }
}

$script:WgBuildTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:WgBuildTimer.Interval = [TimeSpan]::FromMilliseconds(700)
$script:WgBuildTimer.Add_Tick({
        if ($script:WgSync -and $script:WgSync.Done) { $script:WgBuildTimer.Stop(); Finish-WgIndexBuild }
    })

# the index is loaded at start (instant); it is rebuilt in the background when missing or older than a day
function Initialize-WgIndex {
    Load-WgMeta
    Load-Vendors
    $have = Load-WgIndex
    $stale = $true
    try { if ($have -and ((Get-Item $script:WgIndexFile).LastWriteTime -gt (Get-Date).AddHours(-24))) { $stale = $false } } catch { }
    if ($stale) { Start-WgIndexBuild }
}

function Normalize-WgKey([string]$s) { return ([regex]::Replace($s.ToLowerInvariant(), '[^a-z0-9]', '')) }
function Normalize-WgId([string]$s) { return ([regex]::Replace($s.ToLowerInvariant(), '\.(x86|x64|arm64)$', '')) }

# ids and names already in the curated catalog: a WinGet result that matches one of them is not shown twice
function Get-WgDedupe {
    if ($null -eq $script:WgDedupe) {
        $d = @{}
        foreach ($a in $script:Apps) {
            if ($a.IsWinget -or $a.IsDevice -or $a.IsVendor) { continue }
            $d['i:' + (Normalize-WgId $a.Id)] = $true
            $k = Normalize-WgKey $a.NameEn; if ($k) { $d['n:' + $k] = $true }
        }
        $script:WgDedupe = $d
    }
    return $script:WgDedupe
}

function Set-WgCardText {
    param($a)
    $a.CategoryName = [string]$script:T.wgCat
    $ver = [string]$a.WgVersion
    if ($ver -and ($ver -ne 'Unknown')) { $tip = ($script:T.wgDescVer -f $a.Id, $ver) } else { $tip = ($script:T.wgDesc -f $a.Id) }
    $m = $script:WgMeta[$a.Id.ToLowerInvariant()]
    if ($m -and $m.Desc) { $tip = $m.Desc; if (($script:Lang -eq 'ar') -and $m.Ar) { $tip = $m.Ar } }
    $a.DescEn = $tip; $a.DescAr = $tip
    $a.DisplayName = $a.NameEn
    $a.Tip = $tip
}

function Update-WgCardTexts {
    foreach ($a in $script:Apps) { if ($a.IsWinget) { Set-WgCardText $a } elseif ($a.IsVendor) { Set-VendorCardText $a } }
    if ($script:Lang -eq 'ar') {
        $vis = @($script:CurrentList | Where-Object { $_.IsWinget })
        if ($vis.Count -gt 0) { Request-WgTranslate $vis }
    }
}

function Get-WgCard {
    param([string]$Id, [string]$Name, [string]$Ver)
    $k = $Id.ToLowerInvariant()
    if ($script:WgCards.ContainsKey($k)) { return $script:WgCards[$k] }
    if ($Id -notmatch $script:WgIdRx) { return $null }                 # ids go into a command line: only winget-style ids
    if ($script:ById.ContainsKey($Id)) { return $null }
    $a = New-Object MeshalApp
    $a.Id = $Id
    $a.NameEn = $Name; $a.NameAr = $Name
    $a.Category = 'WinGet'; $a.Source = ''; $a.IsWinget = $true
    $a.WgVersion = $Ver
    $ch = $Name.Substring(0, 1).ToUpper(); if ($ch -notmatch '[A-Z0-9]') { $ch = '?' }
    $a.Initial = $ch
    $sum = 0; foreach ($c in $Id.ToCharArray()) { $sum += [int]$c }
    $a.Color = $palette[$sum % $palette.Count]
    # logo: a guess from the app name in the open icon sets; the coloured letter stays when nothing is found
    $slug = Get-IconSlug $Name
    if ($slug) { $a.IconSlug = $slug; $a.IconKey = 'icon-' + $slug }
    Set-WgCardText $a
    $script:Apps.Add($a)
    $script:ById[$Id] = $a
    $script:WgCards[$k] = $a
    if ($null -ne $script:IconTodo -and $a.IconKey) { $script:IconTodo.Add($a) }
    $script:WgIconDirty = $true
    Apply-WgMeta $a
    return $a
}

function Start-WgLive {
    param([string]$Q)
    if ($script:WgLive -and (-not $script:WgLive.Done)) { $script:WgLivePending = $Q; return }
    if ($script:WgLiveQ -eq $Q) { return }
    $path = Get-WingetPath
    if (-not $path) { return }
    $script:WgLiveQ = $Q; $script:WgLiveRows = $null; $script:WgLiveErr = ''; $script:WgLivePending = $null
    $script:WgLive = [hashtable]::Synchronized(@{ Done = $false; Err = ''; Rows = @() })
    $rs = [runspacefactory]::CreateRunspace(); $rs.ApartmentState = 'MTA'; $rs.Open()
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($script:WgLiveScript).AddArgument($script:WgLive).AddArgument($path).AddArgument($script:WgCommonText).AddArgument($Q)
    $script:WgLivePs = $ps; $script:WgLiveRs = $rs
    $script:WgLiveHandle = $ps.BeginInvoke()
    $script:WgLiveTimer.Start()
}

$script:WgLiveTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:WgLiveTimer.Interval = [TimeSpan]::FromMilliseconds(300)
$script:WgLiveTimer.Add_Tick({
        if (-not ($script:WgLive -and $script:WgLive.Done)) { return }
        $script:WgLiveTimer.Stop()
        try { $script:WgLivePs.EndInvoke($script:WgLiveHandle) } catch { }
        try { $script:WgLivePs.Dispose(); $script:WgLiveRs.Close(); $script:WgLiveRs.Dispose() } catch { }
        $script:WgLiveRows = @($script:WgLive.Rows)
        $script:WgLiveErr = [string]$script:WgLive.Err
        if ($script:WgLiveErr) {
            Write-DebugLog ('WinGet live search "' + $script:WgLiveQ + '": ' + $script:WgLiveErr)
            Show-Notice -Kind warn -Text $script:T.wgFail
        }
        $cur = $script:txtSearch.Text.Trim()
        if ($script:WgLivePending -and ($script:WgLivePending -eq $cur)) { Refresh-Grid; Start-WgLive $cur }
        elseif ($cur -eq $script:WgLiveQ) { Refresh-Grid }
    })

# Cards of new results get their logos in the background (cached ones appear immediately)
$script:WgIconTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:WgIconTimer.Interval = [TimeSpan]::FromMilliseconds(1200)
$script:WgIconTimer.Add_Tick({
        if (-not $script:WgIconDirty) { return }
        if ($script:IconTimer -and $script:IconTimer.IsEnabled) { return }    # the downloader is busy: try again next tick
        $script:WgIconDirty = $false
        try { [void](Load-CachedIcons); Start-IconDownloads } catch { Write-DebugLog ('WinGet logos: ' + $_.Exception.Message) }
    })
$script:WgIconTimer.Start()

# WinGet results for the typed text, without the programs the catalog already has
function Get-WgResults {
    param([string]$Q)
    $res = New-Object 'System.Collections.Generic.List[MeshalApp]'
    if ($Q.Length -lt 2) { return ,$res }
    $dd = Get-WgDedupe
    $seen = @{}
    $rows = New-Object 'System.Collections.Generic.List[object]'
    if ($script:WgIds) {
        $hits = [MeshalWgSearch]::Find($script:WgNames, $script:WgIds, $Q, 80)
        foreach ($i in $hits) { $rows.Add([pscustomobject]@{ Id = $script:WgIds[$i]; Name = $script:WgNames[$i]; Ver = $script:WgVers[$i] }) }
    }
    if ($script:WgLiveRows -and ($script:WgLiveQ -eq $Q)) { foreach ($x in $script:WgLiveRows) { $rows.Add($x) } }
    foreach ($x in $rows) {
        if ($res.Count -ge 24) { break }
        $ki = 'i:' + (Normalize-WgId $x.Id)
        $kn = 'n:' + (Normalize-WgKey $x.Name)
        if ($dd.ContainsKey($ki) -or $dd.ContainsKey($kn) -or $seen.ContainsKey($ki) -or $seen.ContainsKey($kn)) { continue }
        $seen[$ki] = $true; $seen[$kn] = $true
        $c = Get-WgCard $x.Id $x.Name $x.Ver
        if ($c) { $res.Add($c) }
    }
    if ($res.Count -gt 0) { try { Request-WgMeta $res } catch { Write-DebugLog ('Request-WgMeta: ' + $_.Exception.Message) } }
    # no usable index yet (or it knows too little): ask winget directly, the answer arrives a moment later
    if (($Q.Length -ge 3) -and ($res.Count -lt 3) -and ((-not $script:WgIds) -or ($script:WgIds.Count -lt 3000))) { Start-WgLive $Q }
    if ($res.Count -gt 0) { [void](Load-CachedIcons) }
    return ,$res
}

function Test-WgBusy { return [bool](($script:WgState -eq 'building' -and -not $script:WgIds) -or ($script:WgLive -and (-not $script:WgLive.Done))) }

# ----------------------------------------------------------------------------
# Official vendor drivers (vendors.json): makers with many models (ATTACK SHARK, AJAZZ ...) are listed there
# instead of in the catalog. Every link in the file was copied from the maker's own site - a link is never built
# from a model name. A model matches by its name (spaces / dashes / case ignored); nothing matches by guessing.
# ----------------------------------------------------------------------------
$script:VendorModels = New-Object 'System.Collections.Generic.List[object]'
$script:VendorCards  = @{}

function Load-Vendors {
    try {
        $dir = $PSScriptRoot
        if ($AppsFile) { $dir = Split-Path -Parent $AppsFile }
        if (-not $dir) { $dir = (Get-Location).Path }
        $p = Join-Path $dir 'vendors.json'
        # the project keeps its data files in a Data\ folder: also look there (and beside the script's own folder)
        if (-not (Test-Path -LiteralPath $p)) {
            foreach ($c in @((Join-Path $dir 'Data\vendors.json'), (Join-Path (Split-Path -Parent $dir) 'Data\vendors.json'), (Join-Path $PSScriptRoot 'Data\vendors.json'))) {
                if ($c -and (Test-Path -LiteralPath $c)) { $p = $c; break }
            }
        }
        if (-not (Test-Path -LiteralPath $p)) { Write-DebugLog 'vendors.json: not found (vendor drivers disabled)'; return }
        $j = Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json
        $ok = 0; $bad = 0
        foreach ($v in @($j.vendors)) {
            $hosts = @(@($v.hosts) + @($v.webHosts) | ForEach-Object { ([string]$_).ToLowerInvariant() })
            $vkeys = @((Normalize-WgKey ([string]$v.name)))
            foreach ($m in @($v.models)) {
                $url = [string]$m.url; $web = [string]$m.web; $good = $false; $h = ''
                try {
                    if ($url -and ($url -match '^https://[A-Za-z0-9.\-]+/[A-Za-z0-9_./%+()&=,~!@\-]+\.(zip|rar|7z|exe)(\?[A-Za-z0-9_=&.%+:,~!@()\-]*)?$')) { $h = ([uri]$url).Host.ToLowerInvariant(); $good = ($hosts -contains $h) }
                    elseif ($web -and ($web -match '^https://[A-Za-z0-9.\-]+(/[^\s"&|<>^]*)?$')) { $h = ([uri]$web).Host.ToLowerInvariant(); $good = ($hosts -contains $h) }
                } catch { $good = $false }
                if ((-not $good) -or (-not [string]$m.name)) { $bad++; continue }
                $maker = [string]$m.maker; if (-not $maker) { $maker = [string]$v.name }
                $keys = New-Object 'System.Collections.Generic.List[string]'
                $keys.Add((Normalize-WgKey ([string]$m.name)))
                foreach ($a in @($m.alt)) { if ($a) { $keys.Add((Normalize-WgKey ([string]$a))) } }
                $vk = @($vkeys + (Normalize-WgKey $maker) | Select-Object -Unique)
                $script:VendorModels.Add([pscustomobject]@{ Vendor = [string]$v.name; Maker = $maker; Name = [string]$m.name; Kind = [string]$m.kind; Url = $url; Web = $web; Domain = [string]$v.domain; Page = [string]$v.page; Keys = $keys.ToArray(); VKeys = $vk })
                $ok++
            }
        }
        Write-DebugLog ('vendors.json: {0} models loaded, {1} skipped' -f $ok, $bad)
    }
    catch { Write-DebugLog ('Load-Vendors: ' + $_.Exception.Message) }
}

function Set-VendorCardText {
    param($a)
    $a.CategoryName = [string]$script:T.cat_Peripherals
    $m = $a.VendorRef
    $kind = [string]$script:T.vdOther
    switch ($m.Kind) { 'keyboard' { $kind = [string]$script:T.vdKeyboard } 'mouse' { $kind = [string]$script:T.vdMouse } 'headset' { $kind = [string]$script:T.vdHeadset } }
    $what = ('{0} {1}' -f $m.Maker, $m.Name)
    if ($m.Web) { $tip = ($script:T.vdDescWeb -f ($what + ' ' + $kind)) }
    else { $tip = ($script:T.vdDescDl -f ($what + ' ' + $kind), ([System.IO.Path]::GetExtension($m.Url).TrimStart('.').ToUpper())) }
    $a.DescEn = $tip; $a.DescAr = $tip; $a.Tip = $tip
    $a.DisplayName = $what
}

function Get-VendorCard {
    param($m)
    $id = $m.Url; if ($m.Web) { $id = $m.Web }
    if ($script:VendorCards.ContainsKey($id)) { return $script:VendorCards[$id] }
    $a = New-Object MeshalApp
    $a.Id = $id
    $a.NameEn = ('{0} {1}' -f $m.Maker, $m.Name); $a.NameAr = $a.NameEn
    $a.Category = 'Peripherals'; $a.IsVendor = $true; $a.VendorRef = $m
    if ($m.Web) { $a.Source = 'web'; $a.WebTool = $true } else { $a.Source = 'vendor'; $a.Url = $m.Url }
    $a.Domain = $m.Domain
    if ($m.Domain) { $a.IconHost = $m.Domain; $a.IconKey = $m.Domain }
    $ch = $m.Maker.Substring(0, 1).ToUpper(); if ($ch -notmatch '[A-Z0-9]') { $ch = '?' }
    $a.Initial = $ch
    $sum = 0; foreach ($c in $id.ToCharArray()) { $sum += [int]$c }
    $a.Color = $palette[$sum % $palette.Count]
    Set-VendorCardText $a
    $script:Apps.Add($a)
    $script:ById[$id] = $a
    $script:VendorCards[$id] = $a
    if ($null -ne $script:IconTodo -and $a.IconKey) { $script:IconTodo.Add($a) }
    $script:WgIconDirty = $true
    return $a
}

# models that match the typed text: the model itself ("r86" -> R86 HE) or "<maker> <model>" ("attack shark r86")
function Get-VendorResults {
    param([string]$Q)
    $res = New-Object 'System.Collections.Generic.List[MeshalApp]'
    if ($script:VendorModels.Count -eq 0) { return ,$res }
    $qn = Normalize-WgKey $Q
    if ($qn.Length -lt 2) { return ,$res }
    foreach ($m in $script:VendorModels) {
        if ($res.Count -ge 12) { break }
        $cands = @($qn)
        foreach ($vk in $m.VKeys) { if ($vk -and $qn.StartsWith($vk) -and ($qn.Length -gt $vk.Length)) { $cands += $qn.Substring($vk.Length) } }
        $hit = $false
        foreach ($c in $cands) {
            if ($c.Length -lt 2) { continue }
            foreach ($k in $m.Keys) { if (($k -eq $c) -or $k.StartsWith($c)) { $hit = $true; break } }
            if ($hit) { break }
        }
        if ($hit) { $res.Add((Get-VendorCard $m)) }
    }
    if ($res.Count -gt 0) { [void](Load-CachedIcons) }
    return ,$res
}

function Refresh-Grid {
    $q = $script:txtSearch.Text.Trim()
    $cat = $script:Cat
    $hasQ = -not [string]::IsNullOrWhiteSpace($q)
    $ic = [StringComparison]::OrdinalIgnoreCase
    $list = New-Object 'System.Collections.Generic.List[MeshalApp]'
    $catTotal = 0                                      # apps in this category before the search filter is applied
    foreach ($a in $script:Apps) {
        if ($a.IsDevice -and ($cat -ne 'MyPeripherals') -and ($cat -ne 'Selected')) { continue }
        if (($a.IsWinget -or $a.IsVendor) -and (-not (($cat -eq 'Selected') -and $a.IsSelected)) -and (-not ($a.IsVendor -and ($cat -eq 'MyPeripherals') -and $script:DetectedIds.ContainsKey($a.Id)))) { continue }   # these cards only come from the searches below
        if ($cat -eq 'Selected') { if (-not $a.IsSelected) { continue } }
        elseif ($cat -eq 'Installed') { if (-not $script:InstalledIds.ContainsKey($a.Id)) { continue } }
        elseif ($cat -eq 'MyPeripherals') { if ((-not $a.IsDevice) -and (-not $script:DetectedIds.ContainsKey($a.Id))) { continue } }
        elseif ($cat -ne 'All' -and $a.Category -ne $cat) { continue }
        $catTotal++
        if ($hasQ -and -not (($a.NameEn.IndexOf($q, $ic) -ge 0) -or ($a.NameAr.IndexOf($q, $ic) -ge 0) -or ($a.Id.IndexOf($q, $ic) -ge 0))) { continue }
        $list.Add($a)
    }
    # Universal search: whatever WinGet knows is listed after the catalog results, in every normal category
    # The catalog comes first: when it already has the app, WinGet results wait behind the "More from WinGet" button;
    # when the catalog has nothing for this text, WinGet results are shown at once.
    $vdN = 0
    if ($hasQ -and (($cat -eq 'All') -or ($cat -eq 'Peripherals'))) {
        try { $vdRes = Get-VendorResults $q; foreach ($c in $vdRes) { $list.Add($c) }; $vdN = $vdRes.Count; $catTotal += $vdN }
        catch { Write-DebugLog ('Get-VendorResults: ' + $_.Exception.Message) }
    }
    $wgN = 0
    $wantWg = $hasQ -and ($q.Length -ge 2) -and ($cat -eq 'All')       # WinGet results exist only in "All apps"
    $offerMore = $wantWg -and ($list.Count -gt 0) -and ($script:WgExpandedQ -ne $q)
    if ($wantWg -and (-not $offerMore)) {
        try { $wgRes = Get-WgResults $q; foreach ($c in $wgRes) { $list.Add($c) }; $wgN = $wgRes.Count }
        catch { Write-DebugLog ('Get-WgResults: ' + $_.Exception.Message) }
    }
    $script:CurrentList = $list
    $script:PendingScroll = $null
    $script:GridTimer.Stop()
    $script:GridItems.Clear()
    $script:GridPos = 0
    Add-GridBatch 36                                   # first screen appears immediately
    if ($script:GridPos -lt $list.Count) { $script:GridTimer.Start() }   # the rest streams in without freezing the UI
    $script:txtCatTitle.Text = [string]$script:T["cat_$($script:Cat)"]
    if ($hasQ) {
        # a search is active: show "1 of 14" so a filtered list is never mistaken for the whole category
        if ($wgN -gt 0) { $script:txtCatCount.Text = ($script:T.wgCount -f ($list.Count - $wgN), $catTotal, $wgN) }
        elseif ($script:Lang -eq 'ar') { $script:txtCatCount.Text = ('{0} من {1}' -f $list.Count, $catTotal) }
        else { $script:txtCatCount.Text = ('{0} of {1} apps' -f $list.Count, $catTotal) }
    }
    elseif ($cat -eq 'MyPeripherals') { $script:txtCatCount.Text = ($script:T.devSummary -f $script:DevFound, $list.Count) }
    else { $script:txtCatCount.Text = (Format-Apps $list.Count) }
    Update-CatCountBadge
    Update-EmptyText
    # while the scan is running the scanning panel is the feedback, so the "nothing found" message waits for the end
    if (($list.Count -eq 0) -and (-not (($cat -eq 'MyPeripherals') -and $script:DevBusy))) { $script:emptyPanel.Visibility = 'Visible' } else { $script:emptyPanel.Visibility = 'Collapsed' }
    Update-DevScanUi
    $script:btnMoreWg.Content = $script:T.wgMore
    if ($offerMore) { $script:btnMoreWg.Visibility = 'Visible' } else { $script:btnMoreWg.Visibility = 'Collapsed' }
}

function Update-InstalledCount {
    if ($script:CatMap.ContainsKey('Installed')) { $script:CatMap['Installed'].Count = $script:InstalledIds.Count }
}

function Set-InstalledFlag {
    param([string]$Id, [bool]$Value)
    if ($Value) { $script:InstalledIds[$Id] = $true } else { [void]$script:InstalledIds.Remove($Id) }
    Update-InstalledCount
    if ($script:Cat -eq 'Installed') { Refresh-Grid }
}

function Update-Selection {
    $t = $script:T
    $n = @($script:Apps | Where-Object { $_.IsSelected }).Count
    $ni = @($script:Apps | Where-Object { $_.IsSelected -and $script:InstalledIds.ContainsKey($_.Id) }).Count
    $script:btnUpgrade.IsEnabled = (-not $script:Busy)
    $script:btnRefresh.IsEnabled = (-not $script:Busy) -and (-not $script:ScanBusy)
    # Uninstall only appears once the selection contains something that can be uninstalled
    if ($ni -gt 0) { $script:btnUninstall.Visibility = 'Visible' } else { $script:btnUninstall.Visibility = 'Collapsed' }
    $script:btnUninstall.IsEnabled = ($ni -gt 0) -and (-not $script:Busy)
    if ($ni -gt 0) { $script:btnUninstall.Content = ($t.uninstallBtn + ' ' + (Format-Apps $ni)) } else { $script:btnUninstall.Content = $t.uninstallBtn }
    # the reason a button is off is written on screen (not only in a tooltip)
    $nNew = $n - $ni          # selected apps that are not on this PC yet (the only ones Install can add)
    $mixed = ($nNew -gt 0) -and ($ni -gt 0)      # new apps AND installed apps selected together: Install is switched off
    if ($n -gt 0) {
        $script:txtSelected.Text = ($t.selected -f $n)
        if ($nNew -eq 0) { $script:txtSelected.Text += ' - ' + $t.allInstalled }
        elseif ($mixed) { $script:txtSelected.Text += ' - ' + $t.mixedShort }
    } else { $script:txtSelected.Text = $t.selectedNone }
    $script:SelItems.Clear(); $shown = 0
    foreach ($sa in $script:Apps) { if ($sa.IsSelected) { if ($shown -lt 8) { $script:SelItems.Add($sa) }; $shown++ } }
    if ($n -gt 8) { $script:txtSelMore.Text = ('+{0}' -f ($n - 8)) } else { $script:txtSelMore.Text = '' }
    $script:CatMap['Selected'].Count = $n
    $script:btnInstall.IsEnabled = ($nNew -gt 0) -and (-not $mixed) -and (-not $script:Busy)
    if ($nNew -gt 0) { $script:btnInstall.Content = ($t.install + ' ' + (Format-Apps $nNew)) } else { $script:btnInstall.Content = $t.installNone }
    $script:btnClear.IsEnabled = ($n -gt 0) -and (-not $script:Busy)
    $script:btnInstall.ToolTip = $null
    $script:btnUninstall.ToolTip = $null
    if ($mixed) { $script:btnInstall.ToolTip = $t.mixedSel }
    # tell the user once when the selection becomes mixed, and clear the message when it stops being mixed
    if ($mixed -and (-not $script:MixedShown)) { $script:MixedShown = $true; Show-Notice -Kind warn -Text $t.mixedSel }
    elseif ((-not $mixed) -and $script:MixedShown) { $script:MixedShown = $false; Hide-Notice }
}

function Initialize-Categories {
    $items = New-Object System.Collections.ObjectModel.ObservableCollection[MeshalCat]
    foreach ($key in $CategoryOrder) {
        $c = New-Object MeshalCat
        $c.Key = $key
        $c.Glyph = [string]$CategoryGlyph[$key]
        $c.Color = $CategoryColor[$key]
        if ($key -eq 'All') { $c.Count = @($script:Apps | Where-Object { (-not $_.IsDevice) -and (-not $_.IsWinget) -and (-not $_.IsVendor) }).Count }
        elseif ($key -eq 'Selected') { $c.Count = 0 }
        else { $c.Count = @($script:Apps | Where-Object { $_.Category -eq $key }).Count }
        if ($key -eq 'MyPeripherals') { $c.Count = 0 }
        $script:CatMap[$key] = $c
        $items.Add($c)
    }
    $script:lstCats.ItemsSource = $items
}

function Set-LogVisible {
    param([bool]$Show)
    if ($Show) { $script:txtLog.Visibility = 'Visible'; $arrow = [string][char]0x25B2 }
    else       { $script:txtLog.Visibility = 'Collapsed'; $arrow = [string][char]0x25BC }
    $script:btnLog.Content = ($script:T.logTitle + ' ' + $arrow)
}

function Apply-Language {
    $script:T = $Strings[$script:Lang]
    $t = $script:T
    if ($script:Lang -eq 'ar') { $window.FlowDirection = 'RightToLeft' } else { $window.FlowDirection = 'LeftToRight' }
    $window.Title             = $t.title
    $script:txtTitle.Text     = $t.title
    $script:txtTitleShine.Text = $t.title
    $script:txtSubtitle.Text  = $t.subtitle
    $script:txtPlaceholder.Text = $t.search
    $script:btnLang.Content   = $t.langBtn
    $script:btnUpdate.Content = ([string][char]0x2191 + ' ' + $t.updBtn)
    $script:btnUpdate.ToolTip = $t.updTip
    $script:btnRefresh.ToolTip = $t.refreshTip
    $script:txtPreview.Text = $t.preview
    if ($ShowPreviewBadge) { $script:bdPreview.Visibility = 'Visible' } else { $script:bdPreview.Visibility = 'Collapsed' }
    $script:btnMore.ToolTip = $t.moreTip
    $script:txtAppearance.Text = $t.appearance
    $script:txtAtmosphere.Text = $t.atmosphere
    $script:txtModeDark.Text = $t.modeDark
    $script:txtModeLight.Text = $t.modeLight
    Build-PaletteButtons
    $script:btnExport.Content = $t.menuExport
    $script:btnImport.Content = $t.menuImport
    $script:btnRefresh.Content = $t.menuRescan
    $script:btnShortcuts.Content = $t.menuShortcuts
    $script:btnAbout.Content = $t.menuAbout
    $script:btnViewGrid.ToolTip = $t.viewGrid
    $script:btnViewList.ToolTip = $t.viewList
    Update-ThemeButton
    $script:btnSelectVisible.Content = $t.selectVisible
    $script:btnClear.Content  = $t.clearSel
    $script:btnInstall.Content = $t.install
    $script:btnCancel.Content = $t.cancel
    $script:btnUpgrade.Content = $t.upgradeAll
    Update-EmptyText
    $script:btnClearSearch.ToolTip = $t.clearSearch
    $script:btnNoticeClose.ToolTip = $t.dismiss
    Set-LogVisible ($script:txtLog.Visibility -eq 'Visible')
    if (-not $script:Busy) { $script:txtProgress.Text = $t.ready }
    # Screen-reader names (icon-only buttons would otherwise be announced as just a glyph)
    $ap = [System.Windows.Automation.AutomationProperties]
    $ap::SetName($script:txtSearch, $t.search)
    $ap::SetName($script:btnClearSearch, $t.clearSearch)
    $ap::SetName($script:btnNoticeClose, $t.dismiss)
    $ap::SetName($script:btnRefresh, $t.refreshTip)
    $ap::SetName($script:btnMore, $t.moreTip)
    $ap::SetName($script:btnLang, $t.langBtn)
    $ap::SetName($script:pbar, $t.title)
    $ap::SetName($script:txtLog, $t.logTitle)

    foreach ($a in $script:Apps) {
        if ($script:Lang -eq 'ar') { $a.DisplayName = $a.NameAr; $a.Tip = $a.DescAr } else { $a.DisplayName = $a.NameEn; $a.Tip = $a.DescEn }
        $a.CategoryName = [string]$t["cat_$($a.Category)"]
        if (-not $a.Tip) { $a.Tip = $a.DisplayName + '  (' + $a.Id + ')' }
        if ($script:DetectedIds.ContainsKey($a.Id)) { Set-AppTip $a }
        if ($a.StatusKey) { $a.Status = $t[$a.StatusKey] }
    }
    foreach ($key in $CategoryOrder) { $script:CatMap[$key].Name = $t["cat_$key"] }

    Update-Selection
    Save-Settings
}

# ----------------------------------------------------------------------------
# Bundled logo pack: every app ships with a reviewed, high-resolution logo (logos\<app id>.png).
# The pack is embedded in the EXE; loose files in a "logos" folder next to the program override it.
# ----------------------------------------------------------------------------
function Get-SafeLogoName { param([string]$Id) return [regex]::Replace($Id, '[^A-Za-z0-9._\-]', '_') }
$script:LogoBytes = @{}
function Import-LogoPack {
    $map = @{}
    if ($EmbeddedLogosB64.Length -gt 100) {
        try {
            Add-Type -AssemblyName System.IO.Compression
            $zms = New-Object System.IO.MemoryStream (, [Convert]::FromBase64String($EmbeddedLogosB64))
            $zip = New-Object System.IO.Compression.ZipArchive($zms, [System.IO.Compression.ZipArchiveMode]::Read)
            foreach ($en in $zip.Entries) {
                if ($en.Name -notlike '*.png') { continue }
                $st = $en.Open(); $buf = New-Object System.IO.MemoryStream
                try { $st.CopyTo($buf) } finally { $st.Dispose() }
                $map[[System.IO.Path]::GetFileNameWithoutExtension($en.Name)] = $buf.ToArray()
            }
            $zip.Dispose()
        }
        catch { Write-DebugLog ('logo pack: ' + $_.Exception.Message) }
    }
    foreach ($k in @($InlineLogosB64.Keys)) { try { $map[[string]$k] = [Convert]::FromBase64String([string]$InlineLogosB64[$k]) } catch { } }
    $dirs = @()
    if ($PSScriptRoot) { $dirs += (Join-Path $PSScriptRoot 'logos') }
    try { $dirs += (Join-Path ([System.IO.Path]::GetDirectoryName([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName)) 'logos') } catch { }
    foreach ($dir in ($dirs | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        foreach ($f in [System.IO.Directory]::GetFiles($dir, '*.png')) {
            try { $map[[System.IO.Path]::GetFileNameWithoutExtension($f)] = [System.IO.File]::ReadAllBytes($f) } catch { }
        }
    }
    $script:LogoBytes = $map
}

function Apply-BundledLogos {
    $n = 0
    foreach ($a in $script:Apps) {
        if ($a.HasIcon) { continue }
        $bytes = $script:LogoBytes[(Get-SafeLogoName $a.Id)]
        if (-not $bytes) { continue }
        try {
            $ms = New-Object System.IO.MemoryStream (, $bytes)
            $bi = New-Object System.Windows.Media.Imaging.BitmapImage
            $bi.BeginInit(); $bi.CacheOption = 'OnLoad'; $bi.CreateOptions = 'IgnoreColorProfile'; $bi.StreamSource = $ms; $bi.EndInit(); $bi.Freeze()
            $a.IconSize = 32
            $a.Icon = $bi
            # black/white/grey logo -> a coloured original is fetched in the background (see Start-IconDownloads)
            try { if ((-not $InlineLogosB64.ContainsKey($a.Id)) -and ([MeshalImg]::Colorfulness($bytes) -lt 0.10)) { $a.IconMono = $true } } catch { }
            $n++
        }
        catch { Write-DebugLog ('bundled logo failed for ' + $a.Id + ': ' + $_.Exception.Message) }
    }
    return $n
}

# Microsoft Store apps that ship with Windows: take the real logo from the installed package (cached afterwards).
function Get-StoreLogoPng {
    param([string]$PkgName, [string]$OutFile)
    $pk = Get-AppxPackage -Name $PkgName -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pk -or -not $pk.InstallLocation) { return $false }
    [xml]$mx = Get-Content -LiteralPath (Join-Path $pk.InstallLocation 'AppxManifest.xml') -Raw -ErrorAction Stop
    $ve = $mx.SelectNodes("//*[local-name()='VisualElements']") | Select-Object -First 1
    $rel = $null
    if ($ve) { foreach ($at in 'Square150x150Logo', 'Square44x44Logo') { if ($ve.GetAttribute($at)) { $rel = $ve.GetAttribute($at); break } } }
    if (-not $rel) { return $false }
    $full = Join-Path $pk.InstallLocation $rel
    $dir = Split-Path $full -Parent
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($full)
    $best = $null; $bestW = 0
    foreach ($f in [System.IO.Directory]::GetFiles($dir, $stem + '*.png')) {
        if ($f -match 'contrast-|altform-colorful|lightunplated') { continue }
        try {
            $bmp = Load-Icon $f
            if ($bmp.PixelWidth -gt $bestW -and $bmp.PixelWidth -le 1024) { $best = $f; $bestW = $bmp.PixelWidth }
        } catch { }
    }
    if (-not $best -or $bestW -lt 64) { return $false }
    Copy-Item -LiteralPath $best -Destination $OutFile -Force
    return $true
}

function Start-StoreLogos {
    foreach ($a in @($script:Apps | Where-Object { $_.Pkg -and -not $_.HasIcon })) {
        $file = Join-Path $IconCache ('store-' + (Get-SafeLogoName $a.Pkg) + '.png')
        $miss = $file + '.miss'
        if (-not (Test-Path $file)) {
            if ((Test-Path $miss) -and ((Get-Item $miss).LastWriteTime -gt (Get-Date).AddDays(-7))) { continue }
            try { if (-not (Get-StoreLogoPng $a.Pkg $file)) { Set-Content -Path $miss -Value '' } }
            catch { Write-DebugLog ('store logo ' + $a.Pkg + ': ' + $_.Exception.Message) }
        }
        if (Test-Path $file) {
            try { $a.IconSize = 32; $a.Icon = (Load-Icon $file) } catch { Remove-Item $file -Force -ErrorAction SilentlyContinue }
        }
    }
}

function Load-Icon {
    param([string]$Path)
    $bi = New-Object System.Windows.Media.Imaging.BitmapImage
    $bi.BeginInit()
    $bi.CacheOption = 'OnLoad'
    $bi.CreateOptions = 'IgnoreColorProfile'
    $bi.UriSource = New-Object System.Uri($Path)
    $bi.EndInit()
    $bi.Freeze()
    return $bi
}

function Get-IconName { param([string]$Domain) ($Domain -replace '[^a-zA-Z0-9\.\-]', '_') + '.png' }
function Get-IconPath { param([string]$Domain) Join-Path $IconCache (Get-IconName $Domain) }

$script:IconTodo = $null
function Load-CachedIcons {
    # Only apps that still have no logo are checked on every call (not all 300+).
    if ($null -eq $script:IconTodo) {
        $script:IconTodo = New-Object 'System.Collections.Generic.List[MeshalApp]'
        foreach ($a in $script:Apps) { if ($a.IconKey -and -not $a.HasIcon) { $script:IconTodo.Add($a) } }
    }
    if ($null -eq $script:MonoTodo) {
        $script:MonoTodo = New-Object 'System.Collections.Generic.List[MeshalApp]'
        foreach ($a in $script:Apps) { if ($a.IconKey -and $a.HasIcon -and $a.IconMono) { $script:MonoTodo.Add($a) } }
    }
    if ($script:IconTodo.Count -eq 0 -and $script:MonoTodo.Count -eq 0) { return 0 }
    $files = @{}
    try { foreach ($f in [System.IO.Directory]::GetFiles($IconCache, '*.png')) { $files[[System.IO.Path]::GetFileName($f)] = $f } } catch { }
    for ($i = $script:IconTodo.Count - 1; $i -ge 0; $i--) {
        $a = $script:IconTodo[$i]
        $p = $files[(Get-IconName $a.IconKey)]
        if ($p) {
            try {
                $bmp = Load-Icon $p
                $a.IconSize = [math]::Min(32, [math]::Max(20, $bmp.PixelWidth * 1.5))
                $a.Icon = $bmp
                $script:IconTodo.RemoveAt($i)
            }
            catch { Remove-Item $p -Force -ErrorAction SilentlyContinue }
        }
    }
    # apps that showed a black/white logo: use the coloured original as soon as it has been downloaded
    for ($i = $script:MonoTodo.Count - 1; $i -ge 0; $i--) {
        $a = $script:MonoTodo[$i]
        $p = $files[(Get-IconName ('color-' + $a.IconKey))]
        if ($p) {
            try {
                $bmp = Load-Icon $p
                $a.IconSize = [math]::Min(32, [math]::Max(20, $bmp.PixelWidth * 1.5))
                $a.Icon = $bmp
                $a.IconMono = $false
            }
            catch { Remove-Item $p -Force -ErrorAction SilentlyContinue }
            $script:MonoTodo.RemoveAt($i)
        }
    }
    return $script:IconTodo.Count
}

# ----------------------------------------------------------------------------
# 7. Logo downloader (background runspace + UI timer that picks up finished files)
# ----------------------------------------------------------------------------
$script:IconTicks = 0
$script:IconKnown = @{}      # domains already loaded or confirmed missing (skip re-checking every tick)
function Start-IconDownloads {
    # One job per logo key (website domain or icon name). Keys that failed recently are skipped (negative cache, 7 days).
    $todo = @{}
    foreach ($a in $script:Apps) {
        if (-not $a.IconKey) { continue }
        # a black/white logo is replaced by a coloured one (stored as color-<key>.png); a missing logo is just downloaded
        $needColor = [bool]($a.HasIcon -and $a.IconMono)
        if ($a.HasIcon -and -not $needColor) { continue }
        $jobKey = $a.IconKey; if ($needColor) { $jobKey = 'color-' + $a.IconKey }
        if ($todo.ContainsKey($jobKey)) { continue }
        $miss = (Get-IconPath $jobKey) + '.miss'
        if ((Test-Path $miss) -and ((Get-Item $miss).LastWriteTime -gt (Get-Date).AddDays(-7))) { continue }
        $todo[$jobKey] = @{ Host = $a.IconHost; Slug = $a.IconSlug; Explicit = [bool]$a.IconExplicit; Color = $needColor }
    }
    if ($todo.Count -eq 0) { return }

    $dlScript = {
        param($key, $hostName, $slug, $explicit, $dir, $needColor)
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]'Tls12,Tls13' }
        catch { try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { } }
        try { [Net.ServicePointManager]::DefaultConnectionLimit = 64 } catch { }
        Add-Type -AssemblyName System.Drawing

        # MeshalWebClient (6 s timeout) is defined once in section 1 and shared by all workers.
        $wc = New-Object MeshalWebClient
        $wc.Headers.Add('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36')
        $wc.Headers.Add('Accept', 'image/png,image/*;q=0.9,*/*;q=0.8')
        $wc.Headers.Add('Accept-Language', 'en-US,en;q=0.9')

        # real (not enlarged) resolution of the picture - an upscaled 32px favicon counts as ~32, not 256
        function Get-ImgWidth([string]$path) {
            try { return [int][MeshalImg]::EffectiveWidth($path) }
            catch {
                try {
                    $fs = [System.IO.File]::OpenRead($path)
                    try {
                        $img = [System.Drawing.Image]::FromStream($fs, $false, $false)
                        try { return [int]$img.Width } finally { $img.Dispose() }
                    }
                    finally { $fs.Dispose() }
                }
                catch { return 0 }
            }
        }

        $name = ($key -replace '[^a-zA-Z0-9\.\-]', '_') + '.png'
        $file = Join-Path $dir $name
        if (Test-Path $file) { return }

        $st = @{ best = 0; responded = $false; n = 0; color = $false }

        # Download one candidate; keep it if it is the sharpest image so far.
        # $direct = the file comes from the app's own website: even a 16px icon is genuine there.
        # Favicon services return a generic 16px globe for unknown sites, so they must be >= 48px; a 16-24px icon would look blurry anyway.
        function Try-Url([string]$u, [bool]$direct = $false) {
            if ($st.best -ge 96 -and $st.color) { return }   # sharp AND coloured = done
            $minW = 48; if ($direct) { $minW = 32 }
            $st.n++
            $tmp = "$file.$($st.n).tmp"
            try {
                $wc.DownloadFile($u, $tmp)
                $st.responded = $true
                $w = 0
                if ((Get-Item $tmp).Length -gt 150) { $w = Get-ImgWidth $tmp }
                if ($w -ge $minW) {
                    # a coloured logo always beats a black/white one; among equals the sharper one wins
                    $isCol = $false
                    try { $isCol = ([MeshalImg]::Colorfulness($tmp) -ge 0.15) } catch { }
                    if ($needColor -and -not $isCol) { }
                    elseif (($isCol -and -not $st.color) -or (($isCol -eq $st.color) -and $w -gt $st.best)) {
                        Copy-Item $tmp "$file.best" -Force; $st.best = $w; $st.color = $isCol
                    }
                }
            }
            catch {
                # a server answer (404...) means the network works; no answer at all means offline
                $ex = $_.Exception; if ($ex.InnerException) { $ex = $ex.InnerException }
                if (($ex -is [System.Net.WebException]) -and $ex.Response) { $st.responded = $true }
            }
            Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        }

        # sub.example.com -> example.com (not for shared hosting domains such as github.io)
        function Get-RootDomain([string]$h) {
            $p = $h.Split('.')
            if ($p.Count -le 2) { return $h }
            $tail = ($p[-2..-1] -join '.')
            if (@('github.io', 'gitlab.io', 'vercel.app', 'netlify.app', 'pages.dev', 'web.app', 'readthedocs.io', 'herokuapp.com') -contains $tail) { return $h }
            if ($p[-1].Length -eq 2 -and (@('co', 'com', 'org', 'net', 'gov', 'ac', 'ne', 'or') -contains $p[-2])) {
                if ($p.Count -le 3) { return $h }
                return ($p[-3..-1] -join '.')
            }
            return $tail
        }

        # Read the icon links declared in the site's own home page (apple-touch-icon / icon), biggest first.
        function Get-PageIcons([string]$h) {
            $found = @()
            try {
                $base = New-Object System.Uri("https://$h/")
                $html = $wc.DownloadString($base)
                $st.responded = $true
                $items = @()
                foreach ($m in [regex]::Matches($html, '<link\b[^>]*>', 'IgnoreCase')) {
                    $t = $m.Value
                    if ($t -notmatch 'rel\s*=\s*["'']?[^"''>]*icon') { continue }
                    if ($t -match 'href\s*=\s*["'']([^"'']+)["'']') { $href = $Matches[1] } else { continue }
                    if ($href -match '^data:' -or $href -match '\.svg(\?|$)') { continue }
                    $sz = 0
                    if ($t -match 'sizes\s*=\s*["'']?(\d+)x\d+') { $sz = [int]$Matches[1] }
                    if ($t -match 'apple-touch') { $sz += 1000 }
                    try { $abs = (New-Object System.Uri($base, $href)).AbsoluteUri } catch { continue }
                    $items += [pscustomobject]@{ U = $abs; S = $sz }
                }
                $found = @($items | Sort-Object S -Descending | Select-Object -First 3 | ForEach-Object { $_.U })
            }
            catch {
                $ex = $_.Exception; if ($ex.InnerException) { $ex = $ex.InnerException }
                if (($ex -is [System.Net.WebException]) -and $ex.Response) { $st.responded = $true }
            }
            return $found
        }

        $hosts = New-Object System.Collections.Generic.List[string]
        if ($hostName) {
            $hosts.Add($hostName)
            $root = Get-RootDomain $hostName
            if ($root -and $root -ne $hostName) { $hosts.Add($root) }
            if ($hostName.Split('.').Count -eq 2) { $hosts.Add('www.' + $hostName) }
        }
        $slugUrls = @()
        if ($slug -and ($slug -match '^https?://')) { $slugUrls = @($slug) }
        elseif ($slug) {
            $slugUrls = @(
                "https://cdn.jsdelivr.net/gh/homarr-labs/dashboard-icons/png/$slug.png",
                "https://cdn.jsdelivr.net/gh/selfhst/icons/png/$slug.png",
                "https://cdn.jsdelivr.net/gh/walkxcode/dashboard-icons/png/$slug.png"
            )
        }

        # 1) icon name given in the catalog -> real app logo from the open icon sets
        if ($explicit) { foreach ($u in $slugUrls) { Try-Url $u } }
        # 2) fast favicon service
        if ($hosts.Count -gt 0) { Try-Url ("https://t3.gstatic.com/faviconV2?client=SOCIAL&type=FAVICON&fallback_opts=TYPE,SIZE,URL&url=https://" + $hosts[0] + "&size=256") }
        # 3) icon sets by app name (apps without an explicit icon name)
        if (-not $explicit) { foreach ($u in $slugUrls) { Try-Url $u } }
        # 4) slower fallbacks, for the site and then its main domain
        foreach ($h in $hosts) {
            Try-Url "https://www.google.com/s2/favicons?domain=$h&sz=256"
            if ($st.best -lt 96) { foreach ($u in (Get-PageIcons $h)) { Try-Url $u $true } }
            Try-Url "https://$h/apple-touch-icon.png" $true
            Try-Url "https://icons.duckduckgo.com/ip3/$h.ico"
            Try-Url "https://$h/favicon.ico" $true
        }

        # Tiny images are generic globes / blurry favicons (rejected above); the letter tile is only the last resort.
        if ($st.best -ge 32) { Move-Item "$file.best" $file -Force }
        elseif ($st.responded) { Set-Content -Path "$file.miss" -Value '' -ErrorAction SilentlyContinue }   # never cache a "miss" caused by being offline
        Remove-Item "$file.best" -Force -ErrorAction SilentlyContinue
    }

    $pool = [runspacefactory]::CreateRunspacePool(1, 16)
    $pool.ApartmentState = 'MTA'
    $pool.Open()
    $script:IconPool = $pool
    $script:IconJobs = New-Object System.Collections.Generic.List[object]
    foreach ($k in $todo.Keys) {
        $ps = [powershell]::Create()
        $ps.RunspacePool = $pool
        [void]$ps.AddScript($dlScript).AddArgument($k).AddArgument($todo[$k].Host).AddArgument($todo[$k].Slug).AddArgument($todo[$k].Explicit).AddArgument($IconCache).AddArgument($todo[$k].Color)
        $script:IconJobs.Add(@{ Ps = $ps; Handle = $ps.BeginInvoke() })
    }

    $script:IconTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:IconTimer.Interval = [TimeSpan]::FromMilliseconds(700)
    $script:IconTimer.Add_Tick({
            $script:IconTicks++
            [void](Load-CachedIcons)
            $pending = @($script:IconJobs | Where-Object { -not $_.Handle.IsCompleted }).Count
            if ($pending -eq 0 -or $script:IconTicks -gt 1200) {
                $script:IconTimer.Stop()
                $left = Load-CachedIcons
                $withLogo = @($script:Apps | Where-Object { $_.IconKey }).Count
                $names = ''
                if ($left -gt 0) { $names = ' ' + (($script:IconTodo | Select-Object -First 12 | ForEach-Object { $_.NameEn }) -join ', ') }
                Write-Log (($script:T.logosLog -f ($withLogo - $left), $withLogo) + $names)
                # full list of apps that still have no logo (so they can be fixed one by one)
                try {
                    $rep = @($script:IconTodo | ForEach-Object { '{0}   [{1}]' -f $_.NameEn, $_.IconKey })
                    Set-Content -Path (Join-Path $script:SettingsDir 'logo_report.txt') -Value $rep -Encoding UTF8
                } catch { }
                foreach ($j in $script:IconJobs) { try { $j.Ps.EndInvoke($j.Handle) } catch { }; $j.Ps.Dispose() }
                try { $script:IconPool.Close(); $script:IconPool.Dispose() } catch { }
            }
        })
    $script:IconTimer.Start()
}

# ----------------------------------------------------------------------------
# 8. Installation engine (runs winget in a background runspace, UI polls a queue)
# ----------------------------------------------------------------------------
$worker = {
    param($sync, $apps, $desktop, $mode)
    try {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

        # ---- helpers: put a desktop shortcut for every installed app --------------------
        $startDirs = @(
            (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'),
            (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs')
        )
        $publicDesktop = ''
        try { $publicDesktop = [Environment]::GetFolderPath('CommonDesktopDirectory') } catch { }
        $skipRx = '(?i)uninstall|readme|read me|help|documentation|manual|release notes|website|web site|license|changelog|faq|tutorial'

        function Get-StartLnks {
            $h = @{}
            foreach ($d in $startDirs) {
                if (Test-Path -LiteralPath $d) {
                    try {
                        foreach ($f in [System.IO.Directory]::EnumerateFiles($d, '*.lnk', [System.IO.SearchOption]::AllDirectories)) { $h[$f] = $true }
                    } catch { }
                }
            }
            return $h
        }

        function Get-StoreApps {
            try { return @(Get-StartApps | Where-Object { $_.AppID -match '!' }) } catch { return @() }
        }
        function Get-StoreAppIds {
            $h = @{}
            foreach ($x in (Get-StoreApps)) { $h[[string]$x.AppID] = $true }
            return $h
        }

        # Store apps have no icon file: take the logo from the app package and convert it to a .ico
        function New-StoreAppIcon([string]$appId) {
            try {
                Add-Type -AssemblyName System.Drawing -ErrorAction Stop
                $pfn = ($appId -split '!')[0]
                $global:IconWhy = 'package not found: ' + $pfn
                $pkg = Get-AppxPackage -PackageFamilyName $pfn -ErrorAction Stop | Select-Object -First 1
                if (-not $pkg -or -not $pkg.InstallLocation) { return $null }
                $global:InstallDir = [string]$pkg.InstallLocation
                $global:IconWhy = 'cannot read manifest in ' + $pkg.InstallLocation
                $manifest = Get-Content -LiteralPath (Join-Path $pkg.InstallLocation 'AppxManifest.xml') -Raw -ErrorAction Stop
                $global:AppExe = $null
                if ($manifest -match 'Executable="([^"]+)"') { $global:AppExe = Join-Path $pkg.InstallLocation ($Matches[1] -replace '/', '\') }
                $logo = $null
                foreach ($attr in @('Square44x44Logo', 'Square150x150Logo', 'Logo')) {
                    if ($manifest -match ($attr + '="([^"]+)"')) { $logo = $Matches[1]; break }
                }
                if (-not $logo) { $global:IconWhy = 'no logo entry in manifest'; return $null }
                $rel  = $logo -replace '/', '\'
                $dir  = Split-Path -Parent (Join-Path $pkg.InstallLocation $rel)
                $base = [System.IO.Path]::GetFileNameWithoutExtension($rel)
                $global:IconWhy = 'cannot list logo folder ' + $dir
                $files = @(Get-ChildItem -LiteralPath $dir -Filter ($base + '*.png') -ErrorAction Stop)
                if ($files.Count -eq 0) { $global:IconWhy = 'no png for ' + $base; return $null }
                $global:IconWhy = 'cannot convert logo to ico'
                $best = $null; $bestW = 0
                foreach ($f in $files) {
                    if ($f.Name -match 'lightunplated|contrast|devicefamily-colorfulunplated') { continue }
                    try {
                        $im = [System.Drawing.Image]::FromFile($f.FullName)
                        $w = $im.Width; $im.Dispose()
                        $pref = 0; if ($f.Name -match 'targetsize|unplated') { $pref = 1 }
                        $score = $w + ($pref * 1000)
                        if ($score -gt $bestW) { $bestW = $score; $best = $f.FullName }
                    } catch { }
                }
                if (-not $best) { return $null }
                $src = [System.Drawing.Image]::FromFile($best)
                $bmp = New-Object System.Drawing.Bitmap 256, 256, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
                $g = [System.Drawing.Graphics]::FromImage($bmp)
                $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                $g.Clear([System.Drawing.Color]::Transparent)
                $scale = [math]::Min(256.0 / $src.Width, 256.0 / $src.Height)
                $w2 = [int]($src.Width * $scale); $h2 = [int]($src.Height * $scale)
                $g.DrawImage($src, [int]((256 - $w2) / 2), [int]((256 - $h2) / 2), $w2, $h2)
                $g.Dispose(); $src.Dispose()
                $ms = New-Object System.IO.MemoryStream
                $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
                $png = $ms.ToArray(); $ms.Dispose()

                $icoDir = Join-Path $env:LOCALAPPDATA 'MeshalBox\icons'
                [void][System.IO.Directory]::CreateDirectory($icoDir)
                $icoPath = Join-Path $icoDir (($pfn -replace '[^\w\.\-]', '_') + '.ico')
                $fs = [System.IO.File]::Create($icoPath)
                $bw = New-Object System.IO.BinaryWriter($fs)
                $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]1)          # ICONDIR
                $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0); $bw.Write([byte]0)   # 256x256, no palette
                $bw.Write([uint16]1); $bw.Write([uint16]32)
                $bw.Write([uint32]$png.Length); $bw.Write([uint32]22)
                $bw.Write($png)
                $bw.Flush(); $bw.Close(); $fs.Close()
                $global:IconWhy = 'ok'
                return $icoPath
            } catch { $global:IconWhy += ' (' + $_.Exception.Message + ')'; return $null }
        }

        function Update-ShellIcons {
            try {
                if (-not ('MB.ShellNotify' -as [type])) {
                    Add-Type -Namespace MB -Name ShellNotify -MemberDefinition '[System.Runtime.InteropServices.DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, uint f, System.IntPtr a, System.IntPtr b);'
                }
                [MB.ShellNotify]::SHChangeNotify(0x08000000, 0, [System.IntPtr]::Zero, [System.IntPtr]::Zero)
            } catch { }
        }

        function Get-Norm([string]$s) { return (([string]$s).ToLowerInvariant() -replace '[^\p{L}\p{Nd}]', '') }

        function Test-NameHit([string]$lnkPath, $names, [bool]$strict) {
            $n = Get-Norm ([System.IO.Path]::GetFileNameWithoutExtension($lnkPath))
            if ($n.Length -lt 2) { return $false }
            foreach ($c in $names) {
                if ($strict) { if ($n -eq $c -or ($c.Length -ge 5 -and $n.StartsWith($c))) { return $true } }
                else { if ($n.Contains($c) -or ($n.Length -ge 4 -and $c.Contains($n))) { return $true } }
            }
            return $false
        }

        function New-DesktopShortcuts($app, $before) {
            $made = New-Object System.Collections.Generic.List[string]
            try {
                if (-not $desktop -or -not (Test-Path -LiteralPath $desktop)) { return }
                $nl = New-Object System.Collections.Generic.List[string]
                $nl.Add((Get-Norm $app.Name))
                if ($app.Source -ne 'msstore') {
                    $parts = @($app.Id -split '\.')
                    if ($parts.Count -gt 1) {
                        $nl.Add((Get-Norm $parts[$parts.Count - 1]))
                        $nl.Add((Get-Norm (($parts[1..($parts.Count - 1)]) -join '')))
                    }
                }
                $names = @($nl | Where-Object { $_.Length -ge 3 } | Select-Object -Unique)
                if ($names.Count -eq 0) { return }

                $after = Get-StartLnks
                $new = @($after.Keys | Where-Object { (-not $before.ContainsKey($_)) -and ([System.IO.Path]::GetFileNameWithoutExtension($_) -notmatch $skipRx) })
                $pick = @()
                if ($new.Count -gt 0) {
                    $pick = @($new | Where-Object { Test-NameHit $_ $names $false })
                    if ($pick.Count -eq 0 -and $new.Count -le 2) { $pick = $new }
                }
                if ($pick.Count -eq 0) {
                    # nothing new (e.g. app was already installed): look for an exact-name Start Menu shortcut
                    $pick = @($after.Keys | Where-Object { ([System.IO.Path]::GetFileNameWithoutExtension($_) -notmatch $skipRx) -and (Test-NameHit $_ $names $true) })
                }

                $existed = $false
                foreach ($f in $pick) {
                    $leaf = [System.IO.Path]::GetFileName($f)
                    $dest = Join-Path $desktop $leaf
                    if ((Test-Path -LiteralPath $dest) -or ($publicDesktop -and (Test-Path -LiteralPath (Join-Path $publicDesktop $leaf)))) { $existed = $true; continue }
                    try { Copy-Item -LiteralPath $f -Destination $dest -Force; $made.Add([System.IO.Path]::GetFileNameWithoutExtension($leaf)) } catch { }
                }

                # Microsoft Store (UWP) apps have no .lnk file: create one that launches them
                if ($made.Count -eq 0 -and -not $existed) {
                    try {
                        $sa = $null
                        $tries = 1; if ($app.Source -eq 'msstore') { $tries = 10 }   # the Store needs a few seconds to register a new app
                        for ($t = 0; $t -lt $tries -and -not $sa; $t++) {
                            if ($t -gt 0) { Start-Sleep -Seconds 2 }
                            $all = @(Get-StoreApps)
                            # 1) by name: exact, or "ChatGPT" vs "ChatGPT Desktop"
                            foreach ($x in $all) {
                                $n = Get-Norm $x.Name
                                foreach ($c in $names) {
                                    if ($n -eq $c -or ($n.Length -ge 4 -and $c.Length -ge 5 -and ($c.StartsWith($n) -or $n.StartsWith($c)))) { $sa = $x; break }
                                }
                                if ($sa) { break }
                            }
                            # 2) a Store app that did not exist before this install
                            if (-not $sa -and $app.Source -eq 'msstore') {
                                $fresh = @($all | Where-Object { -not $beforeSA.ContainsKey([string]$_.AppID) })
                                if ($fresh.Count -eq 1) { $sa = $fresh[0] }
                            }
                        }
                        if ($sa) {
                            $fn = ($sa.Name -replace '[\\/:*?"<>|]', '_') + '.lnk'
                            $dest = Join-Path $desktop $fn
                            $destPub = ''; if ($publicDesktop) { $destPub = Join-Path $publicDesktop $fn }
                            $appUri = 'shell:AppsFolder\' + [string]$sa.AppID
                            $ws = New-Object -ComObject WScript.Shell
                            $changed = $false
                            # Native Store-app shortcut: TargetPath = shell:AppsFolder\<AppID> (same thing Explorer creates).
                            # Windows then takes the app's own icon automatically. The old "explorer.exe + arguments" form always shows a folder icon.
                            foreach ($d2 in @($dest, $destPub)) {
                                if ($d2 -and (Test-Path -LiteralPath $d2)) {
                                    try {
                                        $old = $ws.CreateShortcut($d2)
                                        if ($old.TargetPath -like '*explorer.exe' -and $old.Arguments -like 'shell:AppsFolder*') { Remove-Item -LiteralPath $d2 -Force -ErrorAction Stop }
                                    } catch { }
                                }
                            }
                            if (-not (Test-Path -LiteralPath $dest) -and -not ($destPub -and (Test-Path -LiteralPath $destPub))) {
                                $ok = $false
                                try {
                                    $lnk = $ws.CreateShortcut($dest)
                                    $lnk.TargetPath = $appUri
                                    $lnk.Save()
                                    if ((Test-Path -LiteralPath $dest) -and ((Get-Item -LiteralPath $dest).Length -gt 0)) { $ok = $true }
                                } catch { $sync.Queue.Enqueue("log|$($app.Id)|Native shortcut failed: $($_.Exception.Message)") }
                                if (-not $ok) {
                                    # fallback: explorer.exe + the app's own logo as icon
                                    $global:IconWhy = ''; $global:AppExe = $null
                                    $ico = New-StoreAppIcon ([string]$sa.AppID)
                                    $iconLoc = ''
                                    if ($ico) { $iconLoc = $ico + ',0' }
                                    elseif ($global:AppExe -and (Test-Path -LiteralPath $global:AppExe)) { $iconLoc = $global:AppExe + ',0' }
                                    if (-not $iconLoc) { $sync.Queue.Enqueue("log|$($app.Id)|Icon not found: $($global:IconWhy)") }
                                    $lnk = $ws.CreateShortcut($dest)
                                    $lnk.TargetPath = 'explorer.exe'
                                    $lnk.Arguments = $appUri
                                    if ($iconLoc) { $lnk.IconLocation = $iconLoc }
                                    $lnk.Save()
                                }
                                $made.Add($sa.Name); $changed = $true
                            }
                            if ($changed) { Update-ShellIcons }
                        }
                    } catch { }
                }
            }
            catch { }
            return $made.ToArray()
        }
        # ---------------------------------------------------------------------------------

        # ---- helpers: stop a process together with everything it started ----------------
        function Stop-Tree([int]$ProcId) {
            try {
                $psi = New-Object System.Diagnostics.ProcessStartInfo
                $psi.FileName = 'taskkill.exe'; $psi.Arguments = "/PID $ProcId /T /F"
                $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
                $k = [System.Diagnostics.Process]::Start($psi); [void]$k.WaitForExit(5000)
            } catch { }
        }

        # ---- helpers: real download progress (0..1) from a winget output line -----------
        function Get-Frac([string]$line) {
            $inv = [Globalization.CultureInfo]::InvariantCulture
            if ($line -match '(\d+(?:[\.,]\d+)?)\s*(KB|MB|GB)\s*/\s*(\d+(?:[\.,]\d+)?)\s*(KB|MB|GB)') {
                $mul = @{ KB = 1.0; MB = 1024.0; GB = 1048576.0 }
                $c = [double]::Parse(($Matches[1] -replace ',', '.'), $inv) * $mul[$Matches[2].ToUpper()]
                $t = [double]::Parse(($Matches[3] -replace ',', '.'), $inv) * $mul[$Matches[4].ToUpper()]
                if ($t -gt 0) { return [math]::Min(1.0, $c / $t) }
            }
            elseif ($line -match '(?<![\d\.])(\d{1,3})\s*%') { return [math]::Min(1.0, [int]$Matches[1] / 100.0) }
            return -1.0
        }

        function Send-WingetLine([string]$id, [string]$raw) {
            $line = $raw.Trim()
            if ($line.Length -eq 0) { return }
            $f = Get-Frac $line
            if ($line -match '(?i)verified installer hash|starting package install') { $f = 1.0 }
            if ($f -ge 0) { $sync.Queue.Enqueue("prog|$id|" + ([double]$f).ToString([Globalization.CultureInfo]::InvariantCulture)) }
            if ($line.Length -gt 3 -and $line -notmatch '[\u2588\u2592\u2591]' -and $line -notmatch '^\d[\d\.]*\s*(KB|MB|GB)\s*/' -and $line -notmatch '^[-\\|/\s]+$') {
                $sync.Queue.Enqueue("log|$id|$line")
            }
        }

        # ---- NVIDIA App is not in winget: fetch the latest official installer and run it silently ----
        function Install-NvidiaApp($app) {
            $q  = $sync.Queue
            $id = $app.Id
            $ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
            $ProgressPreference = 'SilentlyContinue'

            # already installed?
            foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
                try { if (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'NVIDIA app*' }) { return -1978335135 } } catch { }
            }

            # newest installer link published on NVIDIA's own download pages
            $url = $null
            foreach ($page in @('https://www.nvidia.com/en-us/software/nvidia-app/', 'https://www.nvidia.com/en-us/software/nvidia-app-enterprise/')) {
                try {
                    $html  = (Invoke-WebRequest -Uri $page -UseBasicParsing -UserAgent $ua -TimeoutSec 30).Content
                    $links = @([regex]::Matches($html, 'https://us\.download\.nvidia\.com/nvapp/client/[\d\.]+/NVIDIA_app_v[\d\.]+\.exe') | ForEach-Object { $_.Value } | Select-Object -Unique)
                    if ($links.Count -gt 0) {
                        $url = $links | Sort-Object { [version]($_ -replace '^.*/NVIDIA_app_v([\d\.]+)\.exe$', '$1') } -Descending | Select-Object -First 1
                        break
                    }
                } catch { }
            }
            if (-not $url) {
                $url = 'https://us.download.nvidia.com/nvapp/client/11.0.2.341/NVIDIA_app_v11.0.2.341.exe'   # last known version
                $q.Enqueue("log|$id|Could not read the latest version from nvidia.com - using the last known installer.")
            }

            $q.Enqueue("log|$id|Downloading: $url")
            $exe = Join-Path $env:TEMP ([System.IO.Path]::GetFileName($url))
            try {
                $req = [Net.HttpWebRequest]::Create($url); $req.UserAgent = $ua; $req.Timeout = 30000; $req.ReadWriteTimeout = 30000
                $resp = $req.GetResponse(); $total = $resp.ContentLength
                $inS = $resp.GetResponseStream(); $outS = [System.IO.File]::Create($exe)
                try {
                    $buf = New-Object byte[] 81920; $got = 0; $last = 0.0
                    while (($n = $inS.Read($buf, 0, $buf.Length)) -gt 0) {
                        if ($sync.Cancel) { throw 'cancelled' }
                        $outS.Write($buf, 0, $n); $got += $n
                        if ($total -gt 0) {
                            $fr = $got / $total
                            if (($fr - $last) -ge 0.01) { $last = $fr; $q.Enqueue("prog|$id|" + ([double]$fr).ToString([Globalization.CultureInfo]::InvariantCulture)) }
                        }
                    }
                } finally { $outS.Close(); $inS.Close(); $resp.Close() }
                $q.Enqueue("prog|$id|1")
            }
            catch {
                Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
                if (-not $sync.Cancel) { $q.Enqueue("log|$id|Download failed: $($_.Exception.Message)") }
                return $null
            }

            $q.Enqueue("log|$id|Installing silently...")
            $proc = Start-Process -FilePath $exe -ArgumentList '-s -noreboot -noeula -nofinish -nosplash' -PassThru
            $null = $proc.Handle
            while (-not $proc.HasExited) {
                if ($sync.Cancel) { Stop-Tree $proc.Id; break }
                Start-Sleep -Milliseconds 200
            }
            $proc.WaitForExit()
            Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
            return [int]$proc.ExitCode
        }
        # ---------------------------------------------------------------------------------

        # ---- desktop shortcut safety net for EVERY install ----------------------------------------------
        # 1) copy the app's new Start Menu shortcut (New-DesktopShortcuts), 2) look again a few seconds later (some installers are late),
        # 3) take the program file from Programs and Features (DisplayIcon / install folder) and make a shortcut to it.
        function Find-AppExe($app) {
            $keys = @()
            $k1 = Get-Norm ([string]$app.Name); if ($k1.Length -ge 3) { $keys += $k1 }
            $parts = @(([string]$app.Id) -split '\.')
            if ($parts.Count -gt 1) { $k2 = Get-Norm (($parts[1..($parts.Count - 1)]) -join ''); if ($k2.Length -ge 3) { $keys += $k2 } }
            if ($keys.Count -eq 0) { return $null }
            $badRx = '(?i)unins|uninstall|setup|install|update|upgrade|crash|helper|repair|redist|vc_|dxsetup|elevat|report'
            foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
                foreach ($it in @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue)) {
                    if (-not $it.DisplayName) { continue }
                    $n = Get-Norm ([string]$it.DisplayName)
                    $hit = $false
                    foreach ($k in $keys) { if ($n -eq $k -or $n.StartsWith($k) -or ($n.Length -ge 4 -and $k.StartsWith($n))) { $hit = $true; break } }
                    if (-not $hit) { continue }
                    # the icon entry normally points at the main program
                    $ic = ([string]$it.DisplayIcon).Trim()
                    if ($ic -and ($ic -match '^"?(.+?\.exe)"?(,\s*-?\d+)?$')) {
                        $cand = [Environment]::ExpandEnvironmentVariables($Matches[1])
                        if ((Test-Path -LiteralPath $cand) -and ([System.IO.Path]::GetFileName($cand) -notmatch $badRx)) { return $cand }
                    }
                    # otherwise the program file in the install folder that looks most like the app name
                    $dirs = @()
                    if ($it.InstallLocation) { $dirs += ([string]$it.InstallLocation).Trim().Trim('"') }
                    $us = [string]$it.UninstallString
                    if ($us -match '^"?([^"]+?\.exe)') { $ud = Split-Path -Parent ([Environment]::ExpandEnvironmentVariables($Matches[1])); if ($ud) { $dirs += $ud } }
                    foreach ($d in @($dirs | Select-Object -Unique)) {
                        if ((-not $d) -or (-not (Test-Path -LiteralPath $d))) { continue }
                        $exes = @(Get-ChildItem -LiteralPath $d -Filter '*.exe' -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch $badRx })
                        $best = $null
                        foreach ($e in $exes) {
                            $bn = Get-Norm ([System.IO.Path]::GetFileNameWithoutExtension($e.Name))
                            foreach ($k in $keys) { if ($bn.Length -ge 3 -and ($bn -eq $k -or $k.Contains($bn) -or $bn.Contains($k))) { $best = $e; break } }
                            if ($best) { break }
                        }
                        if ((-not $best) -and $exes.Count -eq 1) { $best = $exes[0] }
                        if ($best) { return $best.FullName }
                    }
                }
            }
            return $null
        }
        function Test-DesktopHas($app) {
            $names = @()
            $k1 = Get-Norm ([string]$app.Name); if ($k1.Length -ge 3) { $names += $k1 }
            if ($app.Source -ne 'msstore') {
                $parts = @(([string]$app.Id) -split '\.')
                if ($parts.Count -gt 1) { $k2 = Get-Norm (($parts[1..($parts.Count - 1)]) -join ''); if ($k2.Length -ge 3) { $names += $k2 } }
            }
            if ($names.Count -eq 0) { return $false }
            foreach ($folder in @($desktop, $publicDesktop)) {
                if ((-not $folder) -or (-not (Test-Path -LiteralPath $folder))) { continue }
                foreach ($f in @(Get-ChildItem -LiteralPath $folder -Filter '*.lnk' -ErrorAction SilentlyContinue)) { if (Test-NameHit $f.FullName $names $true) { return $true } }
            }
            return $false
        }
        # ---- after an uninstall: remove the app's desktop shortcuts --------------------------------------------
        # Three ways a shortcut is recognised as belonging to the removed app:
        #  a) its name matches the app and its target no longer exists (or it has no file target, like a Store-app shortcut);
        #  b) BEFORE the uninstall it pointed inside the app's install folder (Get-DesktopLnkSnapshot) and now points to nothing;
        #  c) Riot games: the shortcut launches that game through the Riot Client (--launch-product=...), and the generic
        #     "Riot Client" shortcut goes too once no Riot game is left. (The Riot Client program itself stays on disk,
        #     so a plain "target missing" test never catches these.)
        # A shortcut whose program still exists is never touched, except the Riot cases of (c).
        function Get-RiotProduct($app) {
            $i = [string]$app.Id
            if ($i -match '^RiotGames\.Valorant') { return 'valorant' }
            if ($i -match '^RiotGames\.LeagueOfLegends') { return 'league_of_legends' }
            if ($i -match '^RiotGames\.LegendsOfRuneterra') { return 'bacon' }
            return ''
        }
        function Test-RiotGamesRemain($app) {
            try {
                $prod = Get-RiotProduct $app
                $selfRx = ''
                if ($prod -eq 'valorant') { $selfRx = '(?i)^valorant' } elseif ($prod -eq 'league_of_legends') { $selfRx = '(?i)^league of legends' }
                $meta = Join-Path $env:ProgramData 'Riot Games\Metadata'
                if (Test-Path -LiteralPath $meta) {
                    foreach ($d in @(Get-ChildItem -LiteralPath $meta -Directory -ErrorAction SilentlyContinue)) {
                        if ($d.Name -like 'Riot Client*') { continue }
                        if ($prod -and ($d.Name -like ($prod + '.*'))) { continue }          # the game that was just removed
                        if (@(Get-ChildItem -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue).Count -gt 0) { return $true }
                    }
                }
                foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
                    foreach ($it in @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue)) {
                        $dn = [string]$it.DisplayName
                        if (-not $dn) { continue }
                        if ($selfRx -and ($dn -match $selfRx)) { continue }
                        if ($dn -match '(?i)^(valorant|league of legends|legends of runeterra|2xko)\b') { return $true }
                    }
                }
            } catch { }
            return $false
        }
        # run BEFORE the uninstall: remember the desktop shortcuts that point into the app's folders (or launch the Riot game)
        function Get-DesktopLnkSnapshot($app, $dirs) {
            $snap = @{}
            try {
                $prod = Get-RiotProduct $app
                $dl = @($dirs | Where-Object { $_ -and ([string]$_).Length -gt 3 })
                if (($dl.Count -eq 0) -and (-not $prod)) { return $snap }
                $ws = New-Object -ComObject WScript.Shell
                foreach ($folder in @($desktop, $publicDesktop)) {
                    if ((-not $folder) -or (-not (Test-Path -LiteralPath $folder))) { continue }
                    foreach ($f in @(Get-ChildItem -LiteralPath $folder -Filter '*.lnk' -ErrorAction SilentlyContinue)) {
                        $t = ''; $a = ''
                        try { $sc = $ws.CreateShortcut($f.FullName); $t = [string]$sc.TargetPath; $a = [string]$sc.Arguments } catch { continue }
                        if ($prod -and ($t -like '*RiotClientServices.exe') -and ($a -match ('--launch-product=' + [regex]::Escape($prod) + '(\s|$)'))) { $snap[$f.FullName] = 'always'; continue }
                        foreach ($d in $dl) {
                            if ($t -and $t.StartsWith(([string]$d).TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $snap[$f.FullName] = 'missing'; break }
                        }
                    }
                }
            } catch { }
            return $snap
        }
        function Remove-DesktopShortcuts($app, $snap = $null) {
            $removed = @()
            try {
                $names = @()
                $k1 = Get-Norm ([string]$app.Name); if ($k1.Length -ge 3) { $names += $k1 }
                if ($app.Source -ne 'msstore') {
                    $parts = @(([string]$app.Id) -split '\.')
                    if ($parts.Count -gt 1) { $k2 = Get-Norm (($parts[1..($parts.Count - 1)]) -join ''); if ($k2.Length -ge 3) { $names += $k2 } }
                }
                $ws = New-Object -ComObject WScript.Shell
                # a) by name, target gone
                if ($names.Count -gt 0) {
                    foreach ($folder in @($desktop, $publicDesktop)) {
                        if ((-not $folder) -or (-not (Test-Path -LiteralPath $folder))) { continue }
                        foreach ($f in @(Get-ChildItem -LiteralPath $folder -Filter '*.lnk' -ErrorAction SilentlyContinue)) {
                            if (-not (Test-NameHit $f.FullName $names $true)) { continue }
                            $target = ''
                            try { $target = [string]$ws.CreateShortcut($f.FullName).TargetPath } catch { }
                            $targetExists = $false
                            if ($target) { try { $targetExists = Test-Path -LiteralPath $target } catch { } }
                            if ($targetExists) { continue }                                   # the program is still there: leave it alone
                            $exact = ($names -contains (Get-Norm ([System.IO.Path]::GetFileNameWithoutExtension($f.Name))))
                            if (($target -and (-not $targetExists)) -or ((-not $target) -and $exact)) {
                                try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $removed += $f.BaseName } catch { }
                            }
                        }
                    }
                }
                # b) shortcuts that pointed into the app's folders before the uninstall
                if ($snap) {
                    foreach ($pth in @($snap.Keys)) {
                        if (-not (Test-Path -LiteralPath $pth)) { continue }
                        $mode = [string]$snap[$pth]
                        $isGone = $false
                        if ($mode -eq 'always') { $isGone = $true }
                        else {
                            $t = ''; try { $t = [string]$ws.CreateShortcut($pth).TargetPath } catch { }
                            if ($t) { try { if (-not (Test-Path -LiteralPath $t)) { $isGone = $true } } catch { } }
                        }
                        if ($isGone) { try { Remove-Item -LiteralPath $pth -Force -ErrorAction Stop; $removed += [System.IO.Path]::GetFileNameWithoutExtension($pth) } catch { } }
                    }
                }
                # c) Riot Client: no Riot game left -> its shortcuts (they start the launcher for nothing) go too
                if (([string]$app.Id) -match '^RiotGames\.' -and (-not (Test-RiotGamesRemain $app))) {
                    foreach ($folder in @($desktop, $publicDesktop)) {
                        if ((-not $folder) -or (-not (Test-Path -LiteralPath $folder))) { continue }
                        foreach ($f in @(Get-ChildItem -LiteralPath $folder -Filter '*.lnk' -ErrorAction SilentlyContinue)) {
                            $t = ''; try { $t = [string]$ws.CreateShortcut($f.FullName).TargetPath } catch { }
                            if (($t -like '*RiotClientServices.exe') -or ($f.BaseName -eq 'Riot Client')) {
                                try { Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop; $removed += $f.BaseName } catch { }
                            }
                        }
                    }
                }
            } catch { }
            return $removed
        }
        # ---- after an emulator is uninstalled: take the desktop folder with its BIOS / firmware / README with it ---------
        # Goes to the Recycle Bin (a dumped BIOS is hard to get again); only the folder this program created, directly on the desktop.
        function Remove-EmulatorExtras($app) {
            try {
                $ex = $app.Extras
                if (-not $ex) { return $null }
                $folderName = (([string]$ex.folder) -replace '[\\/:*?"<>|]', '').Trim()
                if ((-not $folderName) -or (-not $desktop)) { return $null }
                $dir = Join-Path $desktop $folderName
                if (-not (Test-Path -LiteralPath $dir -PathType Container)) { return $null }
                $item = Get-Item -LiteralPath $dir -Force
                if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { return $null }      # a link: never touch what it points to
                if ((Split-Path -Parent $item.FullName).TrimEnd('\') -ne ([string]$desktop).TrimEnd('\')) { return $null }
                $how = 'Recycle Bin'
                try {
                    Add-Type -AssemblyName Microsoft.VisualBasic
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($dir, 'OnlyErrorDialogs', 'SendToRecycleBin')
                } catch {
                    $how = 'deleted'
                    Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction Stop
                }
                if (Test-Path -LiteralPath $dir) { return $null }
                return @($folderName, $how)
            } catch { return $null }
        }

        # ---- deep clean (Revo-style): remember what the program owns BEFORE the uninstall, look for what it left AFTER ---------
        # Nothing is deleted here. Everything found goes into $sync.Left and the user reviews it. Only exact name matches are used
        # (the app's name or the Id without its publisher), folders of programs that are still installed are never offered.
        function Get-ArpEntries($app) {
            $keys = @()
            $k1 = Get-Norm ([string]$app.Name); if ($k1.Length -ge 3) { $keys += $k1 }
            $parts = @(([string]$app.Id) -split '\.')
            if (($app.Source -ne 'msstore') -and ($parts.Count -gt 1)) { $k2 = Get-Norm (($parts[1..($parts.Count - 1)]) -join ''); if ($k2.Length -ge 3) { $keys += $k2 } }
            $exact = @(); $fuzzy = @()
            if ($keys.Count -eq 0) { return @() }
            foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
                foreach ($it in @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue)) {
                    if (-not $it.DisplayName) { continue }
                    $n = Get-Norm ([string]$it.DisplayName)
                    foreach ($k in $keys) {
                        if ($n -eq $k) { $exact += $it; break }
                        if ($n.StartsWith($k) -or ($n.Length -ge 4 -and $k.StartsWith($n))) { $fuzzy += $it; break }
                    }
                }
            }
            if ($exact.Count -gt 0) { return $exact }
            return $fuzzy
        }
        function Get-EntryDirs($it) {
            $c = @()
            if ($it.InstallLocation) { $c += ([string]$it.InstallLocation).Trim().Trim('"') }
            $ic = ([string]$it.DisplayIcon).Trim()
            if ($ic -and ($ic -match '^"?(.+?\.(exe|ico))"?(,\s*-?\d+)?$')) { $c += (Split-Path -Parent ([Environment]::ExpandEnvironmentVariables($Matches[1]))) }
            $us = [string]$it.UninstallString
            if ($us -match '^"?([^"]+?\.exe)') { $c += (Split-Path -Parent ([Environment]::ExpandEnvironmentVariables($Matches[1]))) }
            $out = @()
            foreach ($x in $c) { try { if ($x) { $out += ([System.IO.Path]::GetFullPath($x)).TrimEnd('\') } } catch { } }
            return @($out | Select-Object -Unique)
        }
        function Get-AppFootprint($app) {
            $fp = @{ Dirs = @(); Publishers = @() }
            try {
                $dirs = @()
                foreach ($it in @(Get-ArpEntries $app)) {
                    if ($it.Publisher) { $fp.Publishers += [string]$it.Publisher }
                    foreach ($d in @(Get-EntryDirs $it)) { try { if (Test-Path -LiteralPath $d -PathType Container) { $dirs += $d } } catch { } }
                }
                $fp.Dirs = @($dirs | Select-Object -Unique)
            } catch { }
            return $fp
        }
        function Get-InUseDirs {
            $dirs = @()
            foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
                foreach ($it in @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue)) { $dirs += @(Get-EntryDirs $it) }
            }
            return @($dirs | Where-Object { $_ -and $_.Length -gt 3 } | Select-Object -Unique)
        }
        function Test-SafeLeftDir([string]$path, $inUse) {
            try {
                if ([string]::IsNullOrWhiteSpace($path)) { return $false }
                $full = ([System.IO.Path]::GetFullPath($path)).TrimEnd('\')
                if (-not (Test-Path -LiteralPath $full -PathType Container)) { return $false }
                $segs = @($full.Split('\') | Where-Object { $_ })
                if ($segs.Count -lt 2) { return $false }                                   # never a drive root
                $blockLeaf = @('windows','system32','syswow64','users','program files','program files (x86)','programdata','appdata','local','locallow','roaming','documents','desktop','downloads','temp','microsoft','windowsapps','common files','intel','nvidia','nvidia corporation','amd','google','mozilla','adobe','packages','programs')
                if ($blockLeaf -contains $segs[$segs.Count - 1].ToLowerInvariant()) { return $false }
                $sysRoot = [string]$env:SystemRoot
                if ($sysRoot -and $full.StartsWith($sysRoot, [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
                foreach ($r in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:APPDATA, $env:LOCALAPPDATA, $env:USERPROFILE, ($env:SystemDrive + '\'))) {
                    if ($r -and ($full -eq $r.TrimEnd('\'))) { return $false }
                }
                foreach ($u in @($inUse)) {
                    if (($full -eq $u) -or $full.StartsWith($u + '\', [System.StringComparison]::OrdinalIgnoreCase) -or $u.StartsWith($full + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
                }
                return $true
            } catch { return $false }
        }
        function Find-Leftovers($app, $fp) {
            if ($app.Source -eq 'msstore') { return 0 }
            $keys = @(); $pubKeys = @()
            $k1 = Get-Norm ([string]$app.Name); if ($k1.Length -ge 4) { $keys += $k1 }
            $parts = @(([string]$app.Id) -split '\.')
            if ($parts.Count -gt 1) {
                $k2 = Get-Norm (($parts[1..($parts.Count - 1)]) -join ''); if ($k2.Length -ge 4) { $keys += $k2 }
                $p1 = Get-Norm $parts[0]; if ($p1.Length -ge 4) { $pubKeys += $p1 }
            }
            foreach ($pn in @($fp.Publishers)) { $p2 = Get-Norm ([string]$pn); if ($p2.Length -ge 4) { $pubKeys += $p2 } }
            $keys = @($keys | Select-Object -Unique); $pubKeys = @($pubKeys | Select-Object -Unique)
            if ($keys.Count -eq 0) { return 0 }
            $inUse = @(Get-InUseDirs)
            $left = $sync.Left
            $seen = @{}
            $addItem = {
                param($kind, $target, $extra, $personal)
                $dk = ($kind + '|' + $target + '|' + $extra).ToLowerInvariant()
                if ($seen.ContainsKey($dk)) { return }
                $seen[$dk] = $true
                $o = New-Object MeshalLeft
                $o.Kind = $kind; $o.Target = $target; $o.Extra = $extra; $o.Personal = [bool]$personal; $o.AppName = [string]$app.Name; $o.Checked = (-not [bool]$personal)
                [void]$left.Add($o)
            }
            $isPub = { param($n) foreach ($pk in $pubKeys) { if ($n -eq $pk -or $n.StartsWith($pk)) { return $true } }; return $false }

            # 1) the folders the program itself registered
            foreach ($d in @($fp.Dirs)) { if (Test-SafeLeftDir $d $inUse) { & $addItem 'Folder' $d '' $false } }

            # 2) folders named like the program (or Publisher\Program) in the usual places
            $roots = @($env:APPDATA, $env:LOCALAPPDATA, (Join-Path $env:LOCALAPPDATA 'Programs'), $env:ProgramData, $env:ProgramFiles, ${env:ProgramFiles(x86)},
                       (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'))
            foreach ($root in @($roots | Where-Object { $_ } | Select-Object -Unique)) {
                if (-not (Test-Path -LiteralPath $root)) { continue }
                foreach ($c in @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue)) {
                    $n = Get-Norm $c.Name
                    if ($keys -contains $n) { if (Test-SafeLeftDir $c.FullName $inUse) { & $addItem 'Folder' $c.FullName '' $false } }
                    elseif (& $isPub $n) {
                        foreach ($c2 in @(Get-ChildItem -LiteralPath $c.FullName -Directory -Force -ErrorAction SilentlyContinue)) {
                            if ($keys -contains (Get-Norm $c2.Name)) { if (Test-SafeLeftDir $c2.FullName $inUse) { & $addItem 'Folder' $c2.FullName '' $false } }
                        }
                    }
                }
            }
            # personal data (documents, saved games): offered but not ticked
            $docs = ''; try { $docs = [Environment]::GetFolderPath('MyDocuments') } catch { }
            foreach ($root in @($docs, (Join-Path $docs 'My Games'), (Join-Path $env:USERPROFILE 'Saved Games'))) {
                if ((-not $root) -or (-not (Test-Path -LiteralPath $root))) { continue }
                foreach ($c in @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue)) {
                    if (($keys -contains (Get-Norm $c.Name)) -and (Test-SafeLeftDir $c.FullName $inUse)) { & $addItem 'Folder' $c.FullName '' $true }
                }
            }

            # 3) registry keys named like the program
            $blockKey = @('microsoft','classes','policies','wow6432node','clients','registeredapplications','windows','software','system')
            foreach ($rp in @('HKCU:\Software', 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node')) {
                foreach ($k in @(Get-ChildItem -LiteralPath $rp -ErrorAction SilentlyContinue)) {
                    $n = Get-Norm $k.PSChildName
                    if ($blockKey -contains $n) { if (& $isPub $n) { } else { continue } }
                    if ($keys -contains $n) { & $addItem 'Registry' $k.Name '' $false }
                    elseif (& $isPub $n) {
                        foreach ($k2 in @(Get-ChildItem -LiteralPath $k.PSPath -ErrorAction SilentlyContinue)) {
                            if ($keys -contains (Get-Norm $k2.PSChildName)) { & $addItem 'Registry' $k2.Name '' $false }
                        }
                    }
                }
            }
            # an uninstall entry that is still registered although its uninstaller is gone
            foreach ($it in @(Get-ArpEntries $app)) {
                $us = [string]$it.UninstallString
                if ($us -match '^"?([^"]+?\.exe)') {
                    $ue = [Environment]::ExpandEnvironmentVariables($Matches[1])
                    $locGone = $true; if ($it.InstallLocation) { $locGone = (-not (Test-Path -LiteralPath ([string]$it.InstallLocation).Trim('"'))) }
                    if ((-not (Test-Path -LiteralPath $ue)) -and $locGone) { & $addItem 'Registry' (([string]$it.PSPath) -replace '^.*Registry::', '') '' $false }
                }
            }

            # 4) start-with-Windows entries whose program is gone
            foreach ($rk in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
                $props = $null; try { $props = Get-ItemProperty -LiteralPath $rk -ErrorAction SilentlyContinue } catch { }
                if (-not $props) { continue }
                foreach ($pr in @($props.PSObject.Properties)) {
                    if ($pr.Name -like 'PS*') { continue }
                    $exe = ''; $val = [string]$pr.Value
                    if ($val -match '^"?([^"]+?\.exe)') { $exe = [Environment]::ExpandEnvironmentVariables($Matches[1]) }
                    if ((-not $exe) -or (Test-Path -LiteralPath $exe)) { continue }
                    $inFp = $false
                    foreach ($d in @($fp.Dirs)) { if ($exe.StartsWith($d + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $inFp = $true } }
                    if (($keys -contains (Get-Norm $pr.Name)) -or $inFp) { & $addItem 'Startup' (($props.PSPath) -replace '^.*Registry::', '') $pr.Name $false }
                }
            }

            # 5) scheduled tasks whose program is gone
            try {
                foreach ($tk in @(Get-ScheduledTask -ErrorAction SilentlyContinue)) {
                    if ([string]$tk.TaskPath -like '\Microsoft*') { continue }
                    $n = Get-Norm ([string]$tk.TaskName)
                    $hit = $false
                    foreach ($k in $keys) { if ($n -eq $k -or ($k.Length -ge 5 -and $n.StartsWith($k))) { $hit = $true; break } }
                    if (-not $hit) { continue }
                    $has = $false; $dead = $false
                    foreach ($ac in @($tk.Actions)) {
                        $ex = ([Environment]::ExpandEnvironmentVariables([string]$ac.Execute)).Trim('"')
                        if ($ex) { $has = $true; if (-not (Test-Path -LiteralPath $ex)) { $dead = $true } }
                    }
                    if ($has -and $dead) { & $addItem 'Task' ([string]$tk.TaskPath) ([string]$tk.TaskName) $false }
                }
            } catch { }
            return $seen.Count
        }

        function Ensure-DesktopShortcut($app, $before, [string]$exeHint = '') {
            $made = @()
            try {
                if ($app.Cli) { return @() }                              # command-line tools get no desktop shortcut
                if ($exeHint) { $made = @(New-DirectShortcut $app $exeHint) }
                if ($made.Count -eq 0) { $made = @(New-DesktopShortcuts $app $before) }
                if (($made.Count -eq 0) -and ($app.Source -ne 'msstore')) {
                    if (Test-DesktopHas $app) { return @() }            # there already is one (made earlier, by the installer, or by the user)
                    Start-Sleep -Seconds 4                               # some installers write their Start Menu entry a little late
                    $made = @(New-DesktopShortcuts $app $before)
                    if (($made.Count -eq 0) -and (-not (Test-DesktopHas $app))) { $made = @(New-DirectShortcut $app) }
                    if (($made.Count -eq 0) -and (-not (Test-DesktopHas $app))) { $sync.Queue.Enqueue("log|$($app.Id)|No desktop shortcut could be made: the program file was not found.") }
                }
            }
            catch { try { $sync.Queue.Enqueue("log|$($app.Id)|Desktop shortcut: $($_.Exception.Message)") } catch { } }
            return $made
        }

        # ---- emulators: put what the program needs next to it in a desktop folder (e.g. "PCSX2 BIOS") ----------
        # Always writes a README that says what to put there. Files that Sony publishes officially (PS3/Vita firmware) are
        # downloaded from Sony's own pages (only playstation.net / playstation.com / sony.com links are accepted).
        # BIOS files are copyrighted and are never downloaded: the README explains how to dump your own.
        function Add-EmulatorExtras($app) {
            $ex = $app.Extras
            if (-not $ex) { return }
            $q = $sync.Queue; $id = $app.Id
            $ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
            $folderName = (([string]$ex.folder) -replace '[\\/:*?"<>|]', '').Trim()
            if ((-not $folderName) -or (-not $desktop) -or (-not (Test-Path -LiteralPath $desktop))) { return }
            $dir = Join-Path $desktop $folderName
            try { [void](New-Item -ItemType Directory -Path $dir -Force) } catch { $q.Enqueue("log|$id|Could not create the folder '$folderName': $($_.Exception.Message)"); return }

            $readme = Join-Path $dir 'README.txt'
            try {
                if ((-not (Test-Path -LiteralPath $readme)) -and $ex.readme) {
                    $txt = (@($ex.readme) | ForEach-Object { [string]$_ }) -join "`r`n"
                    [System.IO.File]::WriteAllText($readme, $txt, (New-Object System.Text.UTF8Encoding($true)))
                }
            } catch { }

            foreach ($f in @($ex.fetch)) {
                if ((-not $f) -or $sync.Cancel) { continue }
                $name = (([string]$f.name) -replace '[^A-Za-z0-9._ -]', '')
                if (-not $name) { continue }
                $dest = Join-Path $dir $name
                $minB = [int64]([double]$f.minMB * 1MB); if ($minB -lt 1MB) { $minB = 1MB }
                if ((Test-Path -LiteralPath $dest) -and ((Get-Item -LiteralPath $dest).Length -ge $minB)) { continue }

                $url = $null
                foreach ($pg in @($f.pages)) {
                    if ($url) { break }
                    try {
                        $html = [string](Invoke-WebRequest -Uri ([string]$pg) -UseBasicParsing -TimeoutSec 30 -UserAgent $ua).Content
                        $m = [regex]::Match($html, [string]$f.rx, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                        if ($m.Success) { $url = $m.Value }
                    } catch { }
                }
                if ((-not $url) -or ($url -notmatch '^https?://([A-Za-z0-9-]+\.)*(playstation\.net|playstation\.com|sony\.com)(/|$)')) {
                    $q.Enqueue("log|$id|Could not find the official $name link automatically - the README in '$folderName' explains where to get it.")
                    continue
                }
                $part = $dest + '.part'
                try {
                    $q.Enqueue("log|$id|Downloading $name from Sony: $url")
                    $req = [Net.HttpWebRequest]::Create($url); $req.UserAgent = $ua; $req.Timeout = 30000; $req.ReadWriteTimeout = 60000
                    $resp = $req.GetResponse(); $total = $resp.ContentLength
                    $inS = $resp.GetResponseStream(); $outS = [System.IO.File]::Create($part)
                    try {
                        $buf = New-Object byte[] 262144; $got = 0; $last = 0.0
                        while (($n = $inS.Read($buf, 0, $buf.Length)) -gt 0) {
                            if ($sync.Cancel) { throw 'cancelled' }
                            $outS.Write($buf, 0, $n); $got += $n
                            if ($total -gt 0) {
                                $fr = $got / $total
                                if (($fr - $last) -ge 0.01) { $last = $fr; $q.Enqueue("prog|$id|" + ([double]$fr).ToString([Globalization.CultureInfo]::InvariantCulture)) }
                            }
                        }
                    } finally { $outS.Close(); $inS.Close(); $resp.Close() }
                    if ((Get-Item -LiteralPath $part).Length -lt $minB) { throw 'the downloaded file is too small' }
                    Move-Item -LiteralPath $part -Destination $dest -Force
                    $q.Enqueue("log|$id|Saved $name in the desktop folder '$folderName'.")
                }
                catch {
                    Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
                    if (-not $sync.Cancel) { $q.Enqueue("log|$id|Download of $name failed ($($_.Exception.Message)) - see the README in '$folderName'.") }
                }
            }
            $q.Enqueue("log|$id|Folder on the desktop: $folderName")
        }

        # ---- 'direct' apps (FiveM, RedM): desktop shortcut straight to the installed launcher ----
        # (these launchers do not reliably leave a Start Menu shortcut for the generic detection to copy)
        function Get-DirectExe($app) {
            $dirName = ([string]$app.Dir -replace '[^A-Za-z0-9._-]', '')
            if (-not $dirName) { $dirName = (([string]$app.Name) -replace '[^A-Za-z0-9._-]', '') }
            return (Join-Path (Join-Path $env:LOCALAPPDATA $dirName) ([System.IO.Path]::GetFileName(([uri]$app.Url).AbsolutePath)))
        }
        function New-DirectShortcut($app, [string]$exeOverride = '') {
            $made = @()
            try {
                $exe = $exeOverride
                if ((-not $exe) -and $app.Url) { $exe = Get-DirectExe $app }
                if ((-not $exe) -or (-not (Test-Path -LiteralPath $exe))) { $exe = Find-AppExe $app }     # wherever the program really was installed
                if ((-not $exe) -or (-not $desktop) -or (-not (Test-Path -LiteralPath $desktop)) -or (-not (Test-Path -LiteralPath $exe))) { return @() }
                $leaf = (([string]$app.Name) -replace '[\\/:*?"<>|]', '_') + '.lnk'
                $dest = Join-Path $desktop $leaf
                if ((Test-Path -LiteralPath $dest) -or ($publicDesktop -and (Test-Path -LiteralPath (Join-Path $publicDesktop $leaf)))) { return @() }
                $ws  = New-Object -ComObject WScript.Shell
                $lnk = $ws.CreateShortcut($dest)
                $lnk.TargetPath       = $exe
                $lnk.WorkingDirectory = (Split-Path -Parent $exe)
                $lnk.IconLocation     = $exe + ',0'
                $lnk.Save()
                if (Test-Path -LiteralPath $dest) { $made = @([string]$app.Name); try { Update-ShellIcons } catch { } }
            } catch { }
            return $made
        }

        # ---- 'direct' apps (FiveM, RedM): the official small installer is downloaded and started as the normal (non-admin) user ----
        # The finished install is detected through its Programs-and-Features entry. Returns 0 = installed, -1978335135 = already
        # installed, $null = could not do it automatically (the caller opens the official page instead).
        function Install-DirectApp($app) {
            $q    = $sync.Queue
            $id   = $app.Id
            $name = [string]$app.Name
            $ua   = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
            $nn = Get-Norm $name
            $testArp = {
                foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
                    try { if (Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and ((Get-Norm ([string]$_.DisplayName)).StartsWith($nn)) }) { return $true } } catch { }
                }
                return $false
            }
            if (& $testArp) { return -1978335135 }

            $dirName = ([string]$app.Dir -replace '[^A-Za-z0-9._-]', '')
            if (-not $dirName) { $dirName = ($name -replace '[^A-Za-z0-9._-]', '') }
            $dir  = Join-Path $env:LOCALAPPDATA $dirName
            $file = [System.IO.Path]::GetFileName(([uri]$app.Url).AbsolutePath)
            $exe  = Join-Path $dir $file
            $isZip = ($file -match '\.zip$')
            $work = $null
            if ($isZip) {
                # a ZIP holds the real installer: it is unpacked in a temp folder, not in %LocalAppData%
                $work = Join-Path $env:TEMP ('meshalbox_' + [guid]::NewGuid().ToString('N'))
                $dir  = $work
                $exe  = Join-Path $work $file
            }
            $part = $exe + '.part'
            try { [void](New-Item -ItemType Directory -Path $dir -Force) } catch { $q.Enqueue("log|$id|$($_.Exception.Message)"); return $null }

            $q.Enqueue("log|$id|Downloading: $($app.Url)")
            try {
                $req = [Net.HttpWebRequest]::Create($app.Url); $req.UserAgent = $ua; $req.Timeout = 30000; $req.ReadWriteTimeout = 30000
                $resp = $req.GetResponse(); $total = $resp.ContentLength
                $inS = $resp.GetResponseStream(); $outS = [System.IO.File]::Create($part)
                try {
                    $buf = New-Object byte[] 81920; $got = 0; $last = 0.0
                    while (($n = $inS.Read($buf, 0, $buf.Length)) -gt 0) {
                        if ($sync.Cancel) { throw 'cancelled' }
                        $outS.Write($buf, 0, $n); $got += $n
                        if ($total -gt 0) {
                            $fr = $got / $total
                            if (($fr - $last) -ge 0.01) { $last = $fr; $q.Enqueue("prog|$id|" + ([double]$fr).ToString([Globalization.CultureInfo]::InvariantCulture)) }
                        }
                    }
                } finally { $outS.Close(); $inS.Close(); $resp.Close() }
                $q.Enqueue("prog|$id|1")
            }
            catch {
                Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
                if (-not $sync.Cancel) { $q.Enqueue("log|$id|Download failed: $($_.Exception.Message)") }
                return $null
            }

            # must really be a Windows program (MZ header) and not an error page
            $valid = $false
            try {
                if ((Get-Item -LiteralPath $part).Length -gt 200KB) {
                    $fs = [System.IO.File]::OpenRead($part)
                    try {
                        $b0 = $fs.ReadByte(); $b1 = $fs.ReadByte()
                        if ($isZip) { $valid = (($b0 -eq 0x50) -and ($b1 -eq 0x4B)) } else { $valid = (($b0 -eq 0x4D) -and ($b1 -eq 0x5A)) }
                    } finally { $fs.Close() }
                }
            } catch { }
            if (-not $valid) {
                Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
                $q.Enqueue("log|$id|The downloaded file is not a valid installer.")
                return $null
            }
            try { Move-Item -LiteralPath $part -Destination $exe -Force } catch { $q.Enqueue("log|$id|$($_.Exception.Message)"); return $null }
            if ($isZip) {
                try {
                    $q.Enqueue("log|$id|Unpacking the download...")
                    $unz = Join-Path $work 'unpacked'
                    Expand-Archive -LiteralPath $exe -DestinationPath $unz -Force
                    $cands = @(Get-ChildItem -LiteralPath $unz -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.exe', '.msi') })
                    $pick = $cands | Where-Object { $_.Name -match '(?i)setup|install' } | Select-Object -First 1
                    if (-not $pick) { $pick = $cands | Sort-Object Length -Descending | Select-Object -First 1 }
                    if (-not $pick) { $q.Enqueue("log|$id|No installer was found inside the downloaded ZIP."); return $null }
                    $exe = $pick.FullName; $file = $pick.Name
                }
                catch { $q.Enqueue("log|$id|Could not unpack the download: $($_.Exception.Message)"); return $null }
            }

            # explorer.exe starts the installer WITHOUT administrator rights (these launchers expect a normal user session)
            $q.Enqueue("log|$id|Starting the official installer ($file). It installs for your user - keep its window open until it finishes.")
            try { Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList ('"' + $exe + '"') } catch { $q.Enqueue("log|$id|$($_.Exception.Message)"); return $null }
            $sw = [System.Diagnostics.Stopwatch]::StartNew(); $hits = 0
            while ($sw.Elapsed.TotalMinutes -lt 10) {
                if ($sync.Cancel) { return -1 }
                Start-Sleep -Milliseconds 1500
                if (& $testArp) { $hits++ } else { $hits = 0 }
                if ($hits -ge 2) {
                    if ($work) { try { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue } catch { } }
                    return 0
                }
            }
            $q.Enqueue("log|$id|The installer did not finish within 10 minutes.")
            return $null
        }

        # ---- 'portable' apps (RPCS3): the latest GitHub release archive is downloaded and unpacked into %LocalAppData%\<dir> ----
        function Find-SevenZip {
            foreach ($c in @((Join-Path $env:ProgramFiles '7-Zip\7z.exe'), (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe'))) { if ($c -and (Test-Path -LiteralPath $c)) { return $c } }
            $cmd = Get-Command '7z.exe' -ErrorAction SilentlyContinue
            if ($cmd) { return $cmd.Source }
            return $null
        }
        function Get-PortableDir($app) {
            $d = ([string]$app.Dir -replace '[^A-Za-z0-9._-]', '')
            return (Join-Path $env:LOCALAPPDATA $d)
        }
        # returns 0 = installed, -1978335135 = already installed, $null = could not do it automatically
        function Install-PortableApp($app) {
            $q    = $sync.Queue
            $id   = $app.Id
            $ua   = 'MeshalBox'
            try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
            $dir  = Get-PortableDir $app
            $exe  = Join-Path $dir ([string]$app.Exe)
            if (Test-Path -LiteralPath $exe) { return -1978335135 }

            $q.Enqueue("log|$id|Looking for the latest release on GitHub...")
            $url = $null
            try {
                $rel = Invoke-RestMethod -Uri ('https://api.github.com/repos/' + $app.Repo + '/releases/latest') -Headers @{ 'User-Agent' = $ua; 'Accept' = 'application/vnd.github+json' } -TimeoutSec 30
                foreach ($as in @($rel.assets)) { if ([string]$as.name -match [string]$app.Asset) { $url = [string]$as.browser_download_url; break } }
            }
            catch { $q.Enqueue("log|$id|GitHub request failed: $($_.Exception.Message)"); return $null }
            if (-not $url -or $url -notmatch '^https://') { $q.Enqueue("log|$id|No matching download was found in the latest release."); return $null }

            $work    = Join-Path $env:TEMP ('meshalbox_' + [guid]::NewGuid().ToString('N'))
            $archive = Join-Path $work 'download.7z'
            $unpack  = Join-Path $work 'unpacked'
            try {
                [void](New-Item -ItemType Directory -Path $unpack -Force)
                $q.Enqueue("log|$id|Downloading: $url")
                $req = [Net.HttpWebRequest]::Create($url); $req.UserAgent = $ua; $req.Timeout = 30000; $req.ReadWriteTimeout = 30000
                $resp = $req.GetResponse(); $total = $resp.ContentLength
                $inS = $resp.GetResponseStream(); $outS = [System.IO.File]::Create($archive)
                try {
                    $buf = New-Object byte[] 81920; $got = 0; $last = 0.0
                    while (($n = $inS.Read($buf, 0, $buf.Length)) -gt 0) {
                        if ($sync.Cancel) { throw 'cancelled' }
                        $outS.Write($buf, 0, $n); $got += $n
                        if ($total -gt 0) {
                            $fr = $got / $total
                            if (($fr - $last) -ge 0.01) { $last = $fr; $q.Enqueue("prog|$id|" + ([double]$fr * 0.9).ToString([Globalization.CultureInfo]::InvariantCulture)) }
                        }
                    }
                } finally { $outS.Close(); $inS.Close(); $resp.Close() }

                $sz = Find-SevenZip
                if (-not $sz) {
                    $q.Enqueue("log|$id|7-Zip is needed to unpack this download - installing it first...")
                    try { $null = & winget install --id 7zip.7zip --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 } catch { }
                    $sz = Find-SevenZip
                }
                if (-not $sz) { $q.Enqueue("log|$id|7-Zip could not be installed."); return $null }

                $q.Enqueue("log|$id|Unpacking...")
                $null = & $sz x $archive ('-o' + $unpack) -y 2>&1
                if ($LASTEXITCODE -ne 0) { $q.Enqueue("log|$id|Unpacking failed (7-Zip code $LASTEXITCODE)."); return $null }

                $exeName = [string]$app.Exe
                $hit = Get-ChildItem -LiteralPath $unpack -Recurse -Filter $exeName -File -ErrorAction SilentlyContinue | Select-Object -First 1
                if (-not $hit) { $q.Enqueue("log|$id|$exeName was not found in the download."); return $null }
                [void](New-Item -ItemType Directory -Path $dir -Force)
                Copy-Item -Path (Join-Path $hit.DirectoryName '*') -Destination $dir -Recurse -Force
                $q.Enqueue("prog|$id|1")
            }
            catch {
                if (-not $sync.Cancel) { $q.Enqueue("log|$id|$($_.Exception.Message)") }
                if ($sync.Cancel) { return -1 }
                return $null
            }
            finally { try { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue } catch { } }

            if (-not (Test-Path -LiteralPath $exe)) { return $null }
            # Start Menu entry (the desktop shortcut is made by the caller)
            try {
                $programs = [Environment]::GetFolderPath('Programs')
                if ($programs -and (Test-Path -LiteralPath $programs)) {
                    $leaf = (([string]$app.Name) -replace '[\\/:*?"<>|]', '_') + '.lnk'
                    $dest = Join-Path $programs $leaf
                    if (-not (Test-Path -LiteralPath $dest)) {
                        $ws = New-Object -ComObject WScript.Shell
                        $lnk = $ws.CreateShortcut($dest); $lnk.TargetPath = $exe; $lnk.WorkingDirectory = $dir; $lnk.IconLocation = $exe + ',0'; $lnk.Save()
                    }
                }
            } catch { }
            return 0
        }
        # removes the program but keeps the folders listed in "keep" (saves, games, firmware...). Returns 0 when the program is gone.
        # Microsoft Edge cannot be removed by winget (its own setup refuses, exit code 93). Windows unlocks the official
        # Edge uninstaller when a dummy MicrosoftEdge.exe exists in the legacy Edge folder, so we create it, run setup, remove it.
        function Remove-EdgeForce([bool]$deleteProfile) {
            $q = $sync.Queue
            $id = 'Microsoft.Edge'
            $appDir = Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application'
            $setup = $null
            try {
                $setup = Get-ChildItem -Path (Join-Path $appDir '*\Installer\setup.exe') -ErrorAction SilentlyContinue | Sort-Object FullName | Select-Object -Last 1
            } catch { }
            if (-not $setup) { $q.Enqueue("log|$id|Edge uninstaller (setup.exe) was not found - Edge may already be removed. Press F5 to re-scan."); return 0 }

            try { Get-Process -Name 'msedge', 'msedgewebview2' -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '*\Microsoft\Edge\*' -and $_.ProcessName -eq 'msedge' } | Stop-Process -Force -ErrorAction SilentlyContinue } catch { }

            $dummyDir = Join-Path $env:SystemRoot 'SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe'
            $dummy = Join-Path $dummyDir 'MicrosoftEdge.exe'
            $dirCreated = -not (Test-Path -LiteralPath $dummyDir)
            $fileCreated = -not (Test-Path -LiteralPath $dummy)
            $code = -1
            try {
                if ($fileCreated) { New-Item -Path $dummy -ItemType File -Force | Out-Null }
                $argLine = '--uninstall --system-level --force-uninstall'
                if ($deleteProfile) { $argLine += ' --delete-profile' }
                $q.Enqueue("log|$id|Running the Edge uninstaller (winget cannot remove Edge)...")
                $p = Start-Process -FilePath $setup.FullName -ArgumentList $argLine -Wait -PassThru -WindowStyle Hidden
                $code = [int]$p.ExitCode
            }
            catch { $q.Enqueue("log|$id|$($_.Exception.Message)") }
            finally {
                if ($fileCreated) { Remove-Item -LiteralPath $dummy -Force -ErrorAction SilentlyContinue }
                if ($dirCreated) { Remove-Item -LiteralPath $dummyDir -Force -ErrorAction SilentlyContinue }
            }

            # stop Windows / Edge Update from putting Edge back (only Edge Stable is blocked: WebView2 keeps working)
            try {
                $k = 'HKLM:\SOFTWARE\Microsoft\EdgeUpdate'
                if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null }
                New-ItemProperty -Path $k -Name 'DoNotUpdateToEdgeWithChromium' -Value 1 -PropertyType DWord -Force | Out-Null
                $pk = 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate'
                if (-not (Test-Path -LiteralPath $pk)) { New-Item -Path $pk -Force | Out-Null }
                New-ItemProperty -Path $pk -Name '{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}' -Value 0 -PropertyType DWord -Force | Out-Null
                $q.Enqueue("log|$id|Windows was blocked from reinstalling Edge.")
            } catch { $q.Enqueue("log|$id|Could not block the Edge reinstall: $($_.Exception.Message)") }

            Start-Sleep -Milliseconds 800
            if (Test-Path -LiteralPath (Join-Path $appDir 'msedge.exe')) {
                $q.Enqueue("log|$id|Edge is still installed (uninstaller exit code $code).")
                return -1
            }
            return 0
        }

        function Remove-PortableApp($app) {
            $q   = $sync.Queue
            $id  = $app.Id
            $dir = Get-PortableDir $app
            $exe = Join-Path $dir ([string]$app.Exe)
            try { Get-Process -Name ([System.IO.Path]::GetFileNameWithoutExtension($exe)) -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue } catch { }
            $leaf = (([string]$app.Name) -replace '[\\/:*?"<>|]', '_') + '.lnk'
            foreach ($folder in @($desktop, $publicDesktop, [Environment]::GetFolderPath('Programs'))) {
                try { if ($folder) { $f = Join-Path $folder $leaf; if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue } } } catch { }
            }
            $keep = @($app.Keep)
            $kept = $false
            if (Test-Path -LiteralPath $dir) {
                foreach ($it in @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)) {
                    if ($keep -contains $it.Name) { $kept = $true; continue }
                    try { Remove-Item -LiteralPath $it.FullName -Recurse -Force -ErrorAction Stop } catch { $q.Enqueue("log|$id|Could not remove $($it.Name): $($_.Exception.Message)") }
                }
                if (-not @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)) { try { Remove-Item -LiteralPath $dir -Force -ErrorAction SilentlyContinue } catch { } }
            }
            if ($kept) { $q.Enqueue("log|$id|Your data folders were kept in: $dir") }
            if (Test-Path -LiteralPath $exe) { return -1 }
            return 0
        }

        function Send-UpgradeLine([string]$raw) {
            $line = $raw.Trim()
            if ($line.Length -eq 0) { return }
            if ($line -match '^\((\d+)/(\d+)\)\s') {
                $n1 = [int]$Matches[1]; $m1 = [int]$Matches[2]
                if ($m1 -gt 0) { $sync.Queue.Enqueue('upprog|all|' + (([double]($n1 - 1) / $m1)).ToString([Globalization.CultureInfo]::InvariantCulture)) }
            }
            if ($line -match '(?i)successfully installed') { $global:UpCount++ }
            if ($line.Length -gt 3 -and $line -notmatch '[\u2588\u2592\u2591]' -and $line -notmatch '^\d[\d\.]*\s*(KB|MB|GB)\s*/' -and $line -notmatch '^[-\\|/\s]+$') {
                $sync.Queue.Enqueue("log|all|$line")
            }
        }

        # ---- Fallback removal --------------------------------------------------------------------------------------------------
        # Detection of "installed" is by name (Programs and Features / winget list), but winget removes by package id. When the program was
        # installed from the Microsoft Store, by hand, or by another tool, winget answers "No installed package found" (0x8A150014).
        # Then: 1) winget by exact name  2) Store (MSIX) package  3) the program's own uninstaller from Programs and Features.
        function Remove-ByFallback($app, [bool]$tryName) {
            $id = [string]$app.Id

            # 1) winget, by exact name
            if ($tryName) {
                $safeName = ([string]$app.Name -replace '[^A-Za-z0-9 ._-]', '')
                if ($safeName.Length -ge 3) {
                    $sync.Queue.Enqueue("log|$id|winget does not know this package id - trying again by name...")
                    $ucmd = 'winget uninstall --name "' + $safeName + '" --exact --silent --accept-source-agreements --disable-interactivity'
                    $c = Run-Winget $ucmd $id 'install' $false
                    if (@(0, 3010, -1978334967) -contains $c) { return 0 }
                    if ($sync.Cancel) { return $c }
                }
            }

            # 2) Microsoft Store (MSIX) package
            try {
                $tail = ''
                $parts = @($id -split '\.')
                if ($parts.Count -ge 2) { $tail = (($parts | Select-Object -Skip 1) -join '') }
                if ($tail.Length -ge 6) {
                    $pk = @(Get-AppxPackage -Name ('*' + $tail + '*') -ErrorAction SilentlyContinue)
                    if ($pk.Count -gt 0) {
                        $sync.Queue.Enqueue("log|$id|Found it as a Store package - removing it...")
                        foreach ($pkg in $pk) { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop }
                        return 0
                    }
                }
            } catch { $sync.Queue.Enqueue("log|$id|Store package removal failed: $($_.Exception.Message)") }

            # 3) the program's own uninstaller (Programs and Features)
            try {
                $entries = @(Get-ArpEntries $app)
                $it = $null
                foreach ($e in $entries) { if (([string]$e.QuietUninstallString) -or ([string]$e.UninstallString)) { $it = $e; break } }
                if ($null -eq $it) { return $null }
                $q = [string]$it.QuietUninstallString; $u = [string]$it.UninstallString
                $cmd = $null
                if ($q) { $cmd = $q }
                elseif ($u -match '(?i)msiexec(\.exe)?\s+.*?(\{[0-9A-F-]{36}\})') { $cmd = 'msiexec.exe /x ' + $Matches[2] + ' /qn /norestart' }
                elseif ($u -match '(?i)unins\d*\.exe') { $cmd = $u + ' /VERYSILENT /SUPPRESSMSGBOXES /NORESTART' }   # Inno Setup
                else { $cmd = $u }                                                                                      # unknown type: it may show its own window
                $sync.Queue.Enqueue("log|$id|Using the program's own uninstaller ($([string]$it.DisplayName))...")
                $psi = New-Object System.Diagnostics.ProcessStartInfo
                $psi.FileName = $env:ComSpec
                $psi.Arguments = '/d /s /c "' + $cmd + '"'
                $psi.UseShellExecute = $false
                $psi.CreateNoWindow = $true
                $p = [System.Diagnostics.Process]::Start($psi)
                $sync.Proc = $p
                $sw = [System.Diagnostics.Stopwatch]::StartNew()
                while (-not $p.WaitForExit(500)) {
                    if ($sync.Cancel) { Stop-Tree $p.Id; return -1 }
                    if ($sw.Elapsed.TotalMinutes -gt 20) { Stop-Tree $p.Id; return -1 }
                }
                $rc = [int]$p.ExitCode
                # some uninstallers hand over to a second process and exit at once: wait until the entry is really gone
                for ($i = 0; $i -lt 30; $i++) {
                    if ($sync.Cancel) { break }
                    if (@(Get-ArpEntries $app).Count -eq 0) { return 0 }
                    Start-Sleep -Seconds 1
                }
                if (@(0, 3010) -contains $rc) { return 0 }
                return $rc
            } catch { $sync.Queue.Enqueue("log|$id|Uninstaller failed: $($_.Exception.Message)"); return -1 }
        }

        function Send-Line([string]$lineMode, [string]$lineId, [string]$raw) {
            if ($lineMode -eq 'upgrade') { Send-UpgradeLine $raw } else { Send-WingetLine $lineId $raw }
        }

        # is this winget id installed right now?  (used for installers that never exit by themselves)
        function Test-WingetPresent([string]$id, [string]$name = '') {
            try {
                $null = & winget list --id $id --exact --accept-source-agreements --disable-interactivity 2>&1
                if ($LASTEXITCODE -eq 0) { return $true }
            } catch { }
            try {
                # winget cannot always map an installed program to its package id: also look at Programs and Features
                $keys = @()
                $nm = ((([string]$name).ToLowerInvariant() -replace '\+', 'plus') -replace '[^\p{L}\p{Nd}]', '')
                if ($nm.Length -ge 4) { $keys += $nm }
                $parts = $id -split '\.'
                if ($parts.Count -ge 2) {
                    $tail = ((($parts | Select-Object -Skip 1) -join '').ToLowerInvariant() -replace '[^\p{L}\p{Nd}]', '')
                    if ($tail.Length -ge 4) { $keys += $tail }
                }
                foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
                    foreach ($it in @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue)) {
                        if (-not $it.DisplayName) { continue }
                        $n = ((([string]$it.DisplayName).ToLowerInvariant() -replace '\+', 'plus') -replace '[^\p{L}\p{Nd}]', '')
                        foreach ($k in $keys) { if ($n -eq $k -or $n.StartsWith($k)) { return $true } }
                    }
                }
            } catch { }
            return $false
        }

        # runs one winget command (output captured through a temp file so Stop can kill it at any moment)
        # $watchId/$watchWant ('present' after an install, 'absent' after an uninstall): for apps whose installer keeps
        # running after the work is done (Riot Client...) the real state is checked and the job is finished once it matches.
        function Run-Winget([string]$wcmd, [string]$lineId, [string]$lineMode, [bool]$limited = $false, [string]$watchId = '', [string]$watchWant = '', [string]$watchName = '') {
            $code = -1
            $lastOutAt = Get-Date; $lastProbeAt = Get-Date; $hits = 0; $assumed = $false
            $logFile = Join-Path $env:TEMP ('meshalbox_' + [guid]::NewGuid().ToString('N') + '.log')
            $codeFile = $logFile + '.code'
            $batFile = $logFile + '.cmd'
            $taskName = 'MeshalBox_' + [guid]::NewGuid().ToString('N')
            $p = $null
            try {
                if ($limited) {
                    # Run winget WITHOUT administrator rights (needed to remove apps installed for the current user only).
                    # A scheduled task with RunLevel Limited starts a normal, non-elevated process in the user's session.
                    $bat = "@echo off`r`n" + $wcmd + ' > "' + $logFile + '" 2>&1' + "`r`n" + 'echo %errorlevel% > "' + $codeFile + '"' + "`r`n"
                    [System.IO.File]::WriteAllText($batFile, $bat, (New-Object System.Text.UTF8Encoding($false)))
                    $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
                    $act = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument ('--headless cmd.exe /d /c "' + $batFile + '"')
                    $prn = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Limited
                    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 2)
                    [void](Register-ScheduledTask -TaskName $taskName -Action $act -Principal $prn -Settings $set -Force)
                    Start-ScheduledTask -TaskName $taskName
                }
                else {
                    $psi = New-Object System.Diagnostics.ProcessStartInfo
                    $psi.FileName = $env:ComSpec
                    $psi.Arguments = '/d /c "' + $wcmd + ' > "' + $logFile + '" 2>&1"'
                    $psi.UseShellExecute = $false
                    $psi.CreateNoWindow = $true
                    $p = [System.Diagnostics.Process]::Start($psi)
                    $sync.Proc = $p
                }
                $dec = [System.Text.Encoding]::UTF8.GetDecoder()
                $swRun = [System.Diagnostics.Stopwatch]::StartNew()
                $timedOut = $false
                $pos = 0L
                $sb = New-Object System.Text.StringBuilder
                while ($true) {
                    if ($limited) {
                        $exited = Test-Path -LiteralPath $codeFile
                        if (-not $exited) {
                            $ti = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
                            if ($sync.Cancel) { Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue; $exited = $true }
                            elseif ($ti -and $ti.State -ne 'Running' -and $ti.State -ne 'Queued') { Start-Sleep -Milliseconds 400; $exited = $true }
                        }
                    }
                    else {
                        if ($sync.Cancel -and -not $p.HasExited) { Stop-Tree $p.Id }
                        # a hung installer must not block the whole queue forever (45 min per app, 3 h for "upgrade all")
                        $maxMin = 45; if ($lineMode -eq 'upgrade') { $maxMin = 180 }
                        if ((-not $timedOut) -and (-not $p.HasExited) -and ($swRun.Elapsed.TotalMinutes -gt $maxMin)) {
                            $timedOut = $true
                            $sync.Queue.Enqueue("log|$lineId|Timed out after $maxMin minutes - stopping this installer.")
                            Stop-Tree $p.Id
                        }
                        $exited = $p.HasExited
                    }
                    try {
                        if (Test-Path -LiteralPath $logFile) {
                            $fs = New-Object System.IO.FileStream($logFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]'ReadWrite,Delete')
                            try {
                                if ($fs.Length -gt $pos) {
                                    [void]$fs.Seek($pos, [System.IO.SeekOrigin]::Begin)
                                    $bytes = New-Object byte[] ([int]($fs.Length - $pos))
                                    $n = $fs.Read($bytes, 0, $bytes.Length)
                                    $pos += $n
                                    $chars = New-Object char[] ($n + 4)
                                    $cn = $dec.GetChars($bytes, 0, $n, $chars, 0)
                                    for ($i = 0; $i -lt $cn; $i++) {
                                        $ch = $chars[$i]
                                        if ($ch -eq [char]13 -or $ch -eq [char]10) {
                                            if ($sb.Length -gt 0) {
                                                $ln = $sb.ToString()
                                                # only real messages reset the silence timer, not spinner frames or "12 MB / 40 MB" progress redraws
                                                if (($ln -match '[A-Za-z]{4,}') -and ($ln -notmatch '\d\s*[KMG]?B\s*/')) { $lastOutAt = Get-Date }
                                                Send-Line $lineMode $lineId $ln; [void]$sb.Clear()
                                            }
                                        }
                                        else { [void]$sb.Append($ch) }
                                    }
                                }
                            } finally { $fs.Close() }
                        }
                    } catch { }
                    # winget has been silent for a while: if the app is already in its final state, the installer is only lingering
                    if ((-not $exited) -and $watchId -and (-not $limited) -and (-not $sync.Cancel)) {
                        $now = Get-Date
                        if ((($now - $lastOutAt).TotalSeconds -ge 20) -and (($now - $lastProbeAt).TotalSeconds -ge 6)) {
                            if ((Test-WingetPresent $watchId $watchName) -eq ($watchWant -eq 'present')) { $hits++ } else { $hits = 0 }
                            $lastProbeAt = Get-Date
                            if ($hits -ge 2) {
                                $sync.Queue.Enqueue("log|$lineId|Finished - the installer is still open in the background, closing it.")
                                $assumed = $true
                                Stop-Tree $p.Id
                                $exited = $true
                            }
                        }
                    }
                    if ($exited) { break }
                    Start-Sleep -Milliseconds 150
                }
                if ($sb.Length -gt 0) { Send-Line $lineMode $lineId $sb.ToString() }
                if ($limited) {
                    $code = -1
                    try { if (Test-Path -LiteralPath $codeFile) { $code = [int](([System.IO.File]::ReadAllText($codeFile)).Trim()) } } catch { }
                }
                else {
                    $p.WaitForExit()
                    $code = $p.ExitCode
                    if ($assumed) { $code = 0 }
                }
            }
            catch {
                $sync.Queue.Enqueue("log|$lineId|$($_.Exception.Message)")
                $code = -1
            }
            finally {
                $sync.Proc = $null
                if ($limited) { try { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue } catch { } }
                Remove-Item -LiteralPath $logFile, $codeFile, $batFile -Force -ErrorAction SilentlyContinue
            }

            return [int]$code
        }

        # ---- Upgrade everything that has an update ----------------------------------------
        if ($mode -eq 'upgradeall') {
            $global:UpCount = 0
            $sync.Queue.Enqueue('ustart|all|')
            $code = Run-Winget 'winget upgrade --all --silent --accept-package-agreements --accept-source-agreements --disable-interactivity' 'all' 'upgrade'
            if ($sync.Cancel -and (@(0, -1978335189) -notcontains $code)) { $code = -999 }
            $sync.Queue.Enqueue("upcount|all|$($global:UpCount)")
            $sync.Queue.Enqueue("done|all|$code")
            return
        }

        foreach ($app in $apps) {
            if ($sync.Cancel) { $sync.Queue.Enqueue("skip|$($app.Id)|"); continue }

            # ---- Uninstall mode ----
            if ($mode -eq 'uninstall') {
                if ($app.Id -eq 'Microsoft.Edge') {
                    $sync.Queue.Enqueue("start|$($app.Id)|")
                    $code = -1
                    try { $code = [int](Remove-EdgeForce $true) } catch { $sync.Queue.Enqueue("log|$($app.Id)|$($_.Exception.Message)"); $code = -1 }
                    $sync.Queue.Enqueue("done|$($app.Id)|$code")
                    continue
                }
                if ($app.Source -eq 'portable') {
                    $sync.Queue.Enqueue("start|$($app.Id)|")
                    $snapP = @{}
                    try { $snapP = Get-DesktopLnkSnapshot $app @((Get-PortableDir $app)) } catch { }
                    $code = -1
                    try { $code = [int](Remove-PortableApp $app) } catch { $sync.Queue.Enqueue("log|$($app.Id)|$($_.Exception.Message)"); $code = -1 }
                    if ($code -eq 0) {
                        try {
                            $goneP = @(Remove-DesktopShortcuts $app $snapP)
                            if ($goneP.Count -gt 0) { $sync.Queue.Enqueue("log|$($app.Id)|Removed the desktop shortcut: $($goneP -join ', ')") }
                        } catch { }
                        try {
                            $rx = Remove-EmulatorExtras $app
                            if ($rx) { $sync.Queue.Enqueue("log|$($app.Id)|Removed the desktop folder '$($rx[0])' ($($rx[1])).") }
                        } catch { }
                    }
                    $sync.Queue.Enqueue("done|$($app.Id)|$code")
                    continue
                }
                if (($app.Source -eq 'web') -or ($app.Source -eq 'vendor')) { $sync.Queue.Enqueue("log|$($app.Id)|Cannot remove automatically - uninstall it from Windows Settings."); $sync.Queue.Enqueue("skip|$($app.Id)|"); continue }
                $sync.Queue.Enqueue("start|$($app.Id)|")
                if ($app.Source -eq 'nvapp') { $ucmd = 'winget uninstall --name "NVIDIA app" --silent --accept-source-agreements --disable-interactivity' }
                elseif ($app.Source -eq 'direct') {
                    $safeName = ([string]$app.Name -replace '[^A-Za-z0-9 ._-]', '')
                    $ucmd = 'winget uninstall --name "' + $safeName + '" --exact --silent --accept-source-agreements --disable-interactivity'
                }
                else {
                    $ucmd = 'winget uninstall --id ' + $app.Id + ' --exact --silent --accept-source-agreements --disable-interactivity'
                    if ($app.Source -eq 'msstore') { $ucmd += ' --source msstore' }
                }
                $fp = $null
                $snap = @{}
                $fpLite = $null
                try { $fpLite = Get-AppFootprint $app; $snap = Get-DesktopLnkSnapshot $app @($fpLite.Dirs) } catch { }   # which desktop shortcuts belong to it
                if ($sync.Deep) { $fp = $fpLite }                                               # deep clean: note what the program owns before it is gone
                $wId = ''; if ($app.Lingers) { $wId = $app.Id }
                $code = Run-Winget $ucmd $app.Id 'install' $false $wId 'absent' ([string]$app.Name)
                # user-scope package + elevated session -> winget refuses (0x8A15007D-style error); retry without admin rights
                if (($code -eq -1978335107) -and -not $sync.Cancel) {
                    $sync.Queue.Enqueue("log|$($app.Id)|User-scope app - retrying the removal without administrator rights...")
                    $code = Run-Winget $ucmd $app.Id 'install' $true
                }
                # winget could not match the installed program to this package id (0x8A150014): try the other ways of removing it
                if (($code -eq -1978335212) -and -not $sync.Cancel) {
                    $fb = Remove-ByFallback $app (($app.Source -ne 'direct') -and ($app.Source -ne 'nvapp'))
                    if ($null -ne $fb) { $code = [int]$fb }
                    else { $sync.Queue.Enqueue("log|$($app.Id)|Nothing to remove was found (winget, Store packages and Programs and Features) - it may already be gone. Press F5 to re-scan.") }
                }
                if ($sync.Cancel -and (@(0, 3010, -1978334967) -notcontains $code)) { $sync.Queue.Enqueue("skip|$($app.Id)|"); continue }
                if (@(0, 3010, -1978334967) -contains $code) {
                    # the program is gone: take its leftover desktop shortcut with it
                    try {
                        Start-Sleep -Milliseconds 800
                        $gone = @(Remove-DesktopShortcuts $app $snap)
                        if ($gone.Count -gt 0) { $sync.Queue.Enqueue("log|$($app.Id)|Removed the desktop shortcut: $($gone -join ', ')") }
                    } catch { }
                    # emulators: the BIOS / firmware folder on the desktop is of no use without the emulator
                    try {
                        $rx = Remove-EmulatorExtras $app
                        if ($rx) { $sync.Queue.Enqueue("log|$($app.Id)|Removed the desktop folder '$($rx[0])' ($($rx[1])).") }
                    } catch { }
                    if ($sync.Deep -and $fp) {
                        try {
                            $sync.Queue.Enqueue("log|$($app.Id)|Deep clean: looking for leftovers...")
                            $cnt = [int](Find-Leftovers $app $fp)
                            if ($cnt -gt 0) { $sync.Queue.Enqueue("log|$($app.Id)|Deep clean: $cnt leftover item(s) found.") }
                        } catch { $sync.Queue.Enqueue("log|$($app.Id)|Deep clean: $($_.Exception.Message)") }
                    }
                }
                $sync.Queue.Enqueue("done|$($app.Id)|$code")
                continue
            }
            if ($app.Source -eq 'nvapp') {
                $sync.Queue.Enqueue("start|$($app.Id)|")
                $before = Get-StartLnks
                $beforeSA = Get-StoreAppIds
                $code = -1
                try { $res = Install-NvidiaApp $app; if ($null -eq $res) { $code = $null } else { $code = [int]$res } }
                catch { $sync.Queue.Enqueue("log|$($app.Id)|$($_.Exception.Message)"); $code = -1 }
                if ($sync.Cancel -and (@(0, 3010, -1978335135) -notcontains $code)) { $sync.Queue.Enqueue("skip|$($app.Id)|"); continue }
                if ($null -eq $code) {
                    # could not download automatically: fall back to opening the official page
                    try { Start-Process 'https://www.nvidia.com/en-us/software/nvidia-app/' } catch { }
                    $sync.Queue.Enqueue("manual|$($app.Id)|")
                    continue
                }
                if (@(0, 3010, -1978335135) -contains $code) {
                    try {
                        if ($code -ne -1978335135) { Start-Sleep -Milliseconds 1500 }
                        $made = @(Ensure-DesktopShortcut $app $before)
                        if ($made.Count -gt 0) { $sync.Queue.Enqueue("shortcut|$($app.Id)|$($made -join ', ')") }
                    } catch { }
                }
                $sync.Queue.Enqueue("done|$($app.Id)|$code")
                continue
            }
            if ($app.Source -eq 'direct') {
                $sync.Queue.Enqueue("start|$($app.Id)|")
                $before = Get-StartLnks
                $code = -1
                try { $res = Install-DirectApp $app; if ($null -eq $res) { $code = $null } else { $code = [int]$res } }
                catch { $sync.Queue.Enqueue("log|$($app.Id)|$($_.Exception.Message)"); $code = -1 }
                if ($sync.Cancel -and (@(0, 3010, -1978335135) -notcontains $code)) { $sync.Queue.Enqueue("skip|$($app.Id)|"); continue }
                if ($null -eq $code) {
                    # could not install automatically: fall back to opening the official page
                    try { if ($app.Domain) { Start-Process ('https://' + $app.Domain + '/') } } catch { }
                    $sync.Queue.Enqueue("manual|$($app.Id)|")
                    continue
                }
                if (@(0, 3010, -1978335135) -contains $code) {
                    try {
                        if ($code -ne -1978335135) { Start-Sleep -Milliseconds 1500 }
                        $made = @(Ensure-DesktopShortcut $app $before (Get-DirectExe $app))
                        if ($made.Count -gt 0) { $sync.Queue.Enqueue("shortcut|$($app.Id)|$($made -join ', ')") }
                    } catch { }
                }
                $sync.Queue.Enqueue("done|$($app.Id)|$code")
                continue
            }
            if ($app.Source -eq 'portable') {
                $sync.Queue.Enqueue("start|$($app.Id)|")
                $before = Get-StartLnks
                $code = -1
                try { $res = Install-PortableApp $app; if ($null -eq $res) { $code = $null } else { $code = [int]$res } }
                catch { $sync.Queue.Enqueue("log|$($app.Id)|$($_.Exception.Message)"); $code = -1 }
                if ($sync.Cancel -and (@(0, 3010, -1978335135) -notcontains $code)) { $sync.Queue.Enqueue("skip|$($app.Id)|"); continue }
                if ($null -eq $code) {
                    # could not install automatically: fall back to opening the official page
                    try { if ($app.Domain) { Start-Process ('https://' + $app.Domain + '/') } } catch { }
                    $sync.Queue.Enqueue("manual|$($app.Id)|")
                    continue
                }
                if (@(0, 3010, -1978335135) -contains $code) {
                    try {
                        $made = @(Ensure-DesktopShortcut $app $before (Join-Path (Get-PortableDir $app) ([string]$app.Exe)))
                        if ($made.Count -gt 0) { $sync.Queue.Enqueue("shortcut|$($app.Id)|$($made -join ', ')") }
                    } catch { }
                    try { Add-EmulatorExtras $app } catch { }
                }
                $sync.Queue.Enqueue("done|$($app.Id)|$code")
                continue
            }
            if ($app.Source -eq 'vendor') {
                # official maker driver: the archive is saved in a folder on the desktop (temp download is deleted) (nothing is run automatically)
                $sync.Queue.Enqueue("start|$($app.Id)|")
                $saved = $null
                try {
                    try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
                    # the archive is downloaded to a temp folder, unpacked into its own folder on the desktop, and the temp archive is deleted
                    $vdir = Join-Path ([IO.Path]::GetTempPath()) 'MeshalBox_driver'
                    if (-not (Test-Path -LiteralPath $vdir)) { [void](New-Item -ItemType Directory -Path $vdir -Force) }
                    $deskRoot = $desktop
                    if ((-not $deskRoot) -or (-not (Test-Path -LiteralPath $deskRoot))) { $deskRoot = Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Desktop' }
                    $outName = ([string]$app.NameEn -replace '[\\/:*?"<>|]', ' ').Trim()
                    if (-not $outName) { $outName = 'Driver' }
                    $outDir = Join-Path $deskRoot $outName
                    $vfile = ([System.IO.Path]::GetFileName(([uri]$app.Url).AbsolutePath) -replace '[^A-Za-z0-9._ -]', '_')
                    $vdest = Join-Path $vdir $vfile
                    $vpart = $vdest + '.part'
                    $sync.Queue.Enqueue("log|$($app.Id)|Downloading: $($app.Url)")
                    $req = [Net.HttpWebRequest]::Create($app.Url)
                    $req.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
                    $req.Timeout = 30000; $req.ReadWriteTimeout = 30000
                    $resp = $req.GetResponse(); $total = $resp.ContentLength
                    $inS = $resp.GetResponseStream(); $outS = [System.IO.File]::Create($vpart)
                    try {
                        $buf = New-Object byte[] 81920; $got = 0; $last = 0.0
                        while (($n = $inS.Read($buf, 0, $buf.Length)) -gt 0) {
                            if ($sync.Cancel) { throw 'cancelled' }
                            $outS.Write($buf, 0, $n); $got += $n
                            if ($total -gt 0) {
                                $fr = $got / $total
                                if (($fr - $last) -ge 0.01) { $last = $fr; $sync.Queue.Enqueue("prog|$($app.Id)|" + ([double]$fr).ToString([Globalization.CultureInfo]::InvariantCulture)) }
                            }
                        }
                    } finally { $outS.Close(); $inS.Close(); $resp.Close() }
                    # it must really be an archive / program and not an error page
                    $okFile = $false
                    $fs = [System.IO.File]::OpenRead($vpart)
                    try {
                        $hd = New-Object byte[] 4; $nr = $fs.Read($hd, 0, 4)
                        if (($nr -ge 4) -and ($fs.Length -gt 1KB)) {
                            if ($vfile -match '\.zip$') { $okFile = (($hd[0] -eq 0x50) -and ($hd[1] -eq 0x4B)) }
                            elseif ($vfile -match '\.rar$') { $okFile = (($hd[0] -eq 0x52) -and ($hd[1] -eq 0x61) -and ($hd[2] -eq 0x72) -and ($hd[3] -eq 0x21)) }
                            elseif ($vfile -match '\.7z$') { $okFile = (($hd[0] -eq 0x37) -and ($hd[1] -eq 0x7A)) }
                            else { $okFile = (($hd[0] -eq 0x4D) -and ($hd[1] -eq 0x5A)) }
                        }
                    } finally { $fs.Close() }
                    if (-not $okFile) { throw 'the downloaded file is not a valid archive/program' }
                    Move-Item -LiteralPath $vpart -Destination $vdest -Force
                    [void](New-Item -ItemType Directory -Path $outDir -Force)
                    $unpacked = $false
                    if ($vfile -match '\.zip$') {
                        # unpack by hand: every entry is kept inside the target folder
                        try {
                            Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue
                            $root = [IO.Path]::GetFullPath($outDir).TrimEnd('\') + '\'
                            $zip = [IO.Compression.ZipFile]::OpenRead($vdest)
                            try {
                                foreach ($en in $zip.Entries) {
                                    $target = [IO.Path]::GetFullPath((Join-Path $outDir $en.FullName))
                                    if (-not $target.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { continue }
                                    if ($en.FullName.EndsWith('/') -or $en.FullName.EndsWith('\')) { [void](New-Item -ItemType Directory -Path $target -Force); continue }
                                    [void](New-Item -ItemType Directory -Path ([IO.Path]::GetDirectoryName($target)) -Force)
                                    [IO.Compression.ZipFileExtensions]::ExtractToFile($en, $target, $true)
                                }
                            } finally { $zip.Dispose() }
                            $unpacked = $true
                        } catch { $sync.Queue.Enqueue("log|$($app.Id)|Unpack failed: $($_.Exception.Message)") }
                    }
                    elseif ($vfile -match '\.(rar|7z)$') {
                        # Windows' own tar.exe (bsdtar) can read RAR and 7z; if it cannot, the archive itself is kept in the folder
                        try {
                            $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
                            if (Test-Path -LiteralPath $tar) {
                                $tp = Start-Process -FilePath $tar -ArgumentList ('-xf "' + $vdest + '" -C "' + $outDir + '"') -Wait -PassThru -WindowStyle Hidden
                                if (($tp.ExitCode -eq 0) -and (@(Get-ChildItem -LiteralPath $outDir -Recurse -File -ErrorAction SilentlyContinue).Count -gt 0)) { $unpacked = $true }
                            }
                        } catch { }
                    }
                    if ($unpacked) { Remove-Item -LiteralPath $vdest -Force -ErrorAction SilentlyContinue }
                    else {
                        # a program file, or an archive Windows cannot open by itself: it is placed in the folder as it is
                        Move-Item -LiteralPath $vdest -Destination (Join-Path $outDir $vfile) -Force
                        $sync.Queue.Enqueue("log|$($app.Id)|Could not unpack automatically - the downloaded file was placed in the folder.")
                    }
                    $saved = $outDir
                }
                catch {
                    if ($vpart) { Remove-Item -LiteralPath $vpart -Force -ErrorAction SilentlyContinue }
                    if (-not $sync.Cancel) { $sync.Queue.Enqueue("log|$($app.Id)|Driver download failed: $($_.Exception.Message)") }
                }
                if ($sync.Cancel -and (-not $saved)) { $sync.Queue.Enqueue("skip|$($app.Id)|"); continue }
                if ($saved) {
                    $sync.Queue.Enqueue("prog|$($app.Id)|1")
                    try { Start-Process explorer.exe -ArgumentList ('"' + $saved + '"') } catch { }
                    $sync.Queue.Enqueue("manual|$($app.Id)|$saved")
                }
                else {
                    # no direct file: the maker's official page is the fallback
                    try { if ($app.Domain) { Start-Process ('https://' + $app.Domain + '/') } } catch { }
                    $sync.Queue.Enqueue("manual|$($app.Id)|")
                }
                continue
            }
            if ($app.Source -eq 'web') {
                try { Start-Process $app.Id; $sync.Queue.Enqueue("manual|$($app.Id)|") }
                catch { $sync.Queue.Enqueue("log|$($app.Id)|$($_.Exception.Message)"); $sync.Queue.Enqueue("done|$($app.Id)|-1") }
                continue
            }
            $sync.Queue.Enqueue("start|$($app.Id)|")
            $code = -1
            $before = Get-StartLnks
            $beforeSA = Get-StoreAppIds
            if ($app.Id -eq 'Microsoft.Edge') {
                # the reinstall block added when Edge was removed would make the Edge installer refuse: lift it
                try {
                    Remove-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate' -Name '{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}' -ErrorAction SilentlyContinue
                    Remove-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\EdgeUpdate' -Name 'DoNotUpdateToEdgeWithChromium' -ErrorAction SilentlyContinue
                } catch { }
            }
            $wcmd = 'winget install --id ' + $app.Id + ' --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity'
            if ($app.Source) { $wcmd += ' --source ' + $app.Source }
            $wId = ''; if ($app.Lingers) { $wId = $app.Id }
            $code = Run-Winget $wcmd $app.Id 'install' $false $wId 'present' ([string]$app.Name)

            # Some packages (e.g. Battle.net) refuse to install unless an install location is given
            # (winget error 0x8A15005F = -1978335137): retry once with --location.
            if ($code -eq -1978335137 -and -not $sync.Cancel) {
                $pf = ${env:ProgramFiles(x86)}; if (-not $pf) { $pf = $env:ProgramFiles }
                $folder = switch ($app.Id) { 'Blizzard.BattleNet' { 'Battle.net' } default { ([string]$app.Name -replace '[\\/:*?"<>|]', '').Trim() } }
                if (-not $folder) { $folder = ($app.Id -replace '[^A-Za-z0-9._-]', '_') }
                $loc = Join-Path $pf $folder
                $sync.Queue.Enqueue("log|$($app.Id)|Retrying with install location: $loc")
                $code = Run-Winget ($wcmd + ' --location "' + $loc + '"') $app.Id 'install'
            }

            # Stop was pressed while this app was running -> report it as cancelled (unless it had already succeeded)
            if ($sync.Cancel -and (@(0, 3010, -1978334967, -1978335135, -1978335189) -notcontains $code)) {
                $sync.Queue.Enqueue("skip|$($app.Id)|"); continue
            }

            # Installed (or already installed) -> make sure the app has a shortcut on the desktop
            if (@(0, 3010, -1978334967, -1978335135, -1978335189) -contains $code) {
                try {
                    if ($code -ne -1978335135 -and $code -ne -1978335189) { Start-Sleep -Milliseconds 1500 }
                    $made = @(Ensure-DesktopShortcut $app $before)
                    if ($made.Count -gt 0) { $sync.Queue.Enqueue("shortcut|$($app.Id)|$($made -join ', ')") }
                } catch { }
                try { Add-EmulatorExtras $app } catch { }
            }
            $sync.Queue.Enqueue("done|$($app.Id)|$code")
        }
    }
    finally {
        $sync.Queue.Enqueue('finished||')
    }
}

function Stop-Tree {
    param([int]$ProcId)
    try {
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = 'taskkill.exe'; $psi.Arguments = "/PID $ProcId /T /F"
        $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
        $k = [System.Diagnostics.Process]::Start($psi); [void]$k.WaitForExit(5000)
    } catch { }
}

# Overall bar = finished apps + how far the running app is (real download % when winget reports it, otherwise a smooth estimate)
$script:AppFrac   = 0.0
$script:AppActive = $false
$script:Mode      = 'install'
function Update-Bar {
    $r = $script:Res
    if (-not $r -or $r.total -lt 1) { return }
    $v = 100.0 * ($r.done + $script:AppFrac) / $r.total
    if ($v -gt 100) { $v = 100 }
    if ($v -gt $script:pbar.Value) { $script:pbar.Value = $v }
}

# ---- Detect programs that are already installed on this PC ---------------------------
$script:InstalledIds = @{}
$script:ScanBusy = $false
$scanWorker = {
    param($apps, $result)
    $found = New-Object 'System.Collections.Generic.List[string]'
    function Norm([string]$s) { return (($s.ToLowerInvariant() -replace '\+', 'plus') -replace '[^\p{L}\p{Nd}]', '') }
    try {
        try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
        $text = ''
        try { $text = (& winget list --accept-source-agreements --disable-interactivity 2>&1 | Out-String) } catch { }

        # names of everything registered in "Programs and Features" (machine + current user)
        $names = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($rk in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'Registry::HKEY_USERS\S-1-5-21-*\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
            try {
                foreach ($it in @(Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue)) {
                    if ($it.DisplayName) { [void]$names.Add((Norm ([string]$it.DisplayName))) }
                    $kn = [string]$it.PSChildName
                    if ($kn -and (-not $kn.StartsWith('{'))) { $k1 = Norm $kn; if ($k1.Length -ge 4) { [void]$names.Add($k1) } }
                }
            } catch { }
        }

        # names reported by winget itself (also covers Store apps and entries without a registry name)
        if ($text) {
            foreach ($ln in ($text -split "`r?`n")) {
                if ([string]::IsNullOrWhiteSpace($ln) -or $ln -match '^\s*(Name\s|-{3,})') { continue }
                $c0 = ($ln -split '\s{2,}')[0]
                if ($c0) {
                    $k0 = Norm $c0
                    if ($k0.Length -ge 3) { [void]$names.Add($k0) }
                }
            }
        }
        # shortcuts on the Start Menu / Desktop: also cover programs that have no uninstall entry (portable copies)
        try {
            $lnkDirs = @((Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'), (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'), [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('CommonDesktopDirectory'))
            foreach ($ld in $lnkDirs) {
                if ($ld -and (Test-Path -LiteralPath $ld)) {
                    foreach ($f in @(Get-ChildItem -LiteralPath $ld -Filter *.lnk -Recurse -ErrorAction SilentlyContinue)) {
                        $k2 = Norm ([IO.Path]::GetFileNameWithoutExtension($f.Name))
                        if ($k2.Length -ge 3) { [void]$names.Add($k2) }
                    }
                }
            }
        } catch { }
        $result.Names = @($names | Sort-Object)

        foreach ($a in $apps) {
            $hit = $false
            if ($text) {
                $rx = '(?i)(?<![\w\.\-])' + [regex]::Escape($a.Id) + '(?:\.(?:x86|x64|arm64))?(?![\w\.\-])'
                if ($text -match $rx) { $hit = $true }
            }
            if ($a.Source -eq 'portable') {
                # no Programs-and-Features entry: it is installed when its program file exists
                try { if (Test-Path -LiteralPath (Join-Path (Join-Path $env:LOCALAPPDATA ([string]$a.Dir)) ([string]$a.Exe))) { $hit = $true } } catch { }
            }
            elseif (-not $hit) {
                # candidate names: the catalog name and the winget Id without its publisher (Discord.Discord.PTB -> discordptb)
                $keys = New-Object 'System.Collections.Generic.List[string]'
                $nm = Norm ([string]$a.Name)
                if ($nm.Length -ge 3) { $keys.Add($nm) }
                $parts = ([string]$a.Id) -split '\.'
                if ($parts.Count -ge 2) {
                    $tail = Norm (($parts | Select-Object -Skip 1) -join '')
                    if ($tail.Length -ge 4 -and (-not $keys.Contains($tail))) { $keys.Add($tail) }
                }
                if ($a.Source -eq 'nvapp') {
                    # NVIDIA App is not in winget; its Programs-and-Features entry may carry a version/suffix
                    foreach ($n in $names) { if ($n.StartsWith('nvidiaapp')) { $hit = $true; break } }
                }
                else {
                    foreach ($k in $keys) {
                        if ($names.Contains($k)) { $hit = $true; break }
                        foreach ($n in $names) {
                            if ($n.StartsWith($k)) {
                                # "AppName 1.2.3", "AppName Launcher", "AppName Desktop" ...
                                $rest = $n.Substring($k.Length)
                                if ($rest -match '^(\d+|(launcher|desktop|client|setup|app)\d*|(\d+bit)?(x64|x86|arm64)?)$') { $hit = $true; break }
                            }
                        }
                        if ($hit) { break }
                    }
                }
            }
            if ((-not $hit) -and $a.InstNames) {
                foreach ($nn in $a.InstNames) { $k3 = Norm ([string]$nn); if ($k3.Length -ge 3 -and $names.Contains($k3)) { $hit = $true; break } }
            }
            if ((-not $hit) -and $a.InstPaths) {
                foreach ($pp in $a.InstPaths) {
                    try {
                        $pp2 = [Environment]::ExpandEnvironmentVariables(([string]$pp).Replace('%MYDOCUMENTS%', [Environment]::GetFolderPath('MyDocuments')))
                        if (Test-Path -Path $pp2) { $hit = $true; break }
                    } catch { }
                }
            }
            if ($hit) { $found.Add($a.Id) }
        }
    }
    catch { }
    finally {
        $result.Ids  = $found.ToArray()
        $result.Done = $true
    }
}

function Mark-Installed {
    foreach ($a in $script:Apps) {
        if ($script:InstalledIds.ContainsKey($a.Id) -and (-not $a.StatusKey)) { Set-Status $a 'st_installed' }
    }
}

function Start-InstalledScan {
    if ($script:ScanBusy) { return }
    $script:ScanBusy = $true
    $script:btnRefresh.IsEnabled = $false
    Write-Log $script:T.scanStart
    if (-not $script:Busy) { $script:txtProgress.Text = $script:T.scanStart }
    if ($script:Cat -eq 'Installed') { Refresh-Grid }
    $script:ScanResult = [hashtable]::Synchronized(@{ Done = $false; Ids = @() })
    $list = @($script:Apps | ForEach-Object { [pscustomobject]@{ Id = $_.Id; Name = $_.NameEn; Source = $_.Source; Dir = $_.Dir; Exe = $_.Exe; InstNames = $_.InstNames; InstPaths = $_.InstPaths } })
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'MTA'
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($scanWorker).AddArgument($list).AddArgument($script:ScanResult)
    $script:ScanHandle = $ps.BeginInvoke()
    $script:ScanPs = $ps
    $script:ScanRs = $rs
    $script:ScanTimer.Start()
    try { Start-DeviceScan } catch { Write-DebugLog ('Start-DeviceScan: ' + $_.Exception.Message) }
}

function Finish-InstalledScan {
    $script:ScanTimer.Stop()
    $set = @{}
    foreach ($i in @($script:ScanResult.Ids)) { $set[[string]$i] = $true }
    $script:InstalledIds = $set
    foreach ($a in $script:Apps) { if ($a.StatusKey -eq 'st_installed' -and (-not $set.ContainsKey($a.Id))) { Set-Status $a '' } }
    try { if ($script:ScanResult.Names) { Set-Content -Path (Join-Path $script:SettingsDir 'installed_names.txt') -Value @($script:ScanResult.Names) -Encoding UTF8 } } catch { }
    Mark-Installed
    Update-InstalledCount
    Update-Selection
    if ($script:Cat -eq 'Installed') { Refresh-Grid }
    Write-Log ($script:T.scanDone -f $set.Count)
    try { $script:ScanPs.EndInvoke($script:ScanHandle) } catch { }
    try { $script:ScanPs.Dispose(); $script:ScanRs.Dispose() } catch { }
    $script:ScanBusy = $false
    $script:btnRefresh.IsEnabled = (-not $script:Busy)
    if ((-not $script:Busy) -and ($script:txtProgress.Text -eq $script:T.scanStart)) { $script:txtProgress.Text = $script:T.ready }
    if ($script:Cat -eq 'Installed') { Refresh-Grid }
}

# ----------------------------------------------------------------------------
# MyPeripherals: match the devices plugged into this PC to catalog programs.
# Read-only (Get-PnpDevice), no admin needed, nothing leaves the PC.
# Devices are grouped by USB VID:PID (one physical device = many Windows entries);
# generic names such as "HID-compliant mouse" are ignored, the rest is matched
# against each app's "detect" rule from applications.json (kw = name words, vid = vendor id).
# ----------------------------------------------------------------------------
$devWorker = {
    param($result)
    $groups = @{}
    try {
        $generic = '^(HID-compliant|HID Keyboard|USB Input Device|USB Composite Device|USB Audio Device|USB Mass Storage|\(Standard|\(Generic|Standard |Generic |Microsoft$|Unknown)'
        foreach ($d in @(Get-PnpDevice -PresentOnly -ErrorAction Stop)) {
            $iid = [string]$d.InstanceId
            # USB:  VID_1532&PID_00BF     Bluetooth:  VID&0002046d_PID&b023  (the leading 0002 is the id source)
            if ($iid -match 'VID[_&](?:[0-9A-Fa-f]{4})?([0-9A-Fa-f]{4})(?=[&\\_]|$)') { $v = $Matches[1].ToUpper() } else { continue }
            if ($iid -match 'PID[_&](?:[0-9A-Fa-f]{4})?([0-9A-Fa-f]{4})(?=[&\\_]|$)') { $p = $Matches[1].ToUpper() } else { continue }
            $key = $v + ':' + $p
            if (-not $groups.ContainsKey($key)) {
                $groups[$key] = @{
                    Vid = $v; ProdId = $p
                    Friendly = (New-Object System.Collections.Generic.List[string])
                    Maker    = (New-Object System.Collections.Generic.List[string])
                    Classes  = (New-Object System.Collections.Generic.List[string])
                    Product  = ''
                    UsbId    = ''
                }
            }
            $g = $groups[$key]
            $fn = [string]$d.FriendlyName; $mf = [string]$d.Manufacturer; $cl = [string]$d.Class
            if ($fn -and ($fn -notmatch $generic) -and (-not $g.Friendly.Contains($fn))) { $g.Friendly.Add($fn) }
            if ($mf -and ($mf -notmatch $generic) -and (-not $g.Maker.Contains($mf))) { $g.Maker.Add($mf) }
            if ($cl -and (-not $g.Classes.Contains($cl))) { $g.Classes.Add($cl) }
            # the USB parent (not one of its interfaces) is the one that carries the device's own product string
            if (($iid -match '^USB\\VID_') -and ($iid -notmatch '&MI_') -and (-not $g.UsbId)) { $g.UsbId = $iid }
        }
        $result.Total = $groups.Count
        # publish one device at a time, so the window can show results while the scan is still running
        foreach ($g in @($groups.Values)) {
            if ($g.UsbId) {
                # the product string inside the USB descriptor (often the real model name even when Windows shows "HID Keyboard Device")
                try {
                    $bp = Get-PnpDeviceProperty -InstanceId $g.UsbId -KeyName 'DEVPKEY_Device_BusReportedDeviceDesc' -ErrorAction Stop
                    $s = ([string]$bp.Data).Trim()
                    if ($s -and ($s -notmatch $generic)) { $g.Product = $s }
                } catch { }
            }
            $label = ''
            if ($g.Friendly.Count -gt 0) { $label = $g.Friendly[0] } elseif ($g.Product) { $label = $g.Product } elseif ($g.Maker.Count -gt 0) { $label = $g.Maker[0] }
            $all = New-Object System.Collections.Generic.List[string]
            foreach ($x in @($g.Friendly) + @($g.Product) + @($g.Maker)) { if ($x -and (-not $all.Contains([string]$x))) { $all.Add([string]$x) } }
            [void]$result.Items.Add([pscustomobject]@{
                Vid = $g.Vid; ProdId = $g.ProdId; Name = $label
                Text = ($all -join ' | ')
                Product = $g.Product
                Classes = ($g.Classes -join ',')
            })
        }
    }
    catch { }
    finally { $result.Done = $true }
}

function Update-DetectedCount {
    if ($script:CatMap.ContainsKey('MyPeripherals')) {
        # 0 until the person has opened Device Detection and its scan has finished; the real number appears only then
        if ($script:DevFirstOpen -or $script:DevBusy) { $script:CatMap['MyPeripherals'].Count = 0 }
        else { $script:CatMap['MyPeripherals'].Count = $script:DetectedIds.Count + @($script:Apps | Where-Object { $_.IsDevice }).Count }
    }
}

function Set-DeviceCardText {
    param($a)
    if ($script:Lang -eq 'ar') { $a.DisplayName = $a.NameAr; $a.Tip = $a.DescAr } else { $a.DisplayName = $a.NameEn; $a.Tip = $a.DescEn }
    $a.CategoryName = [string]$script:T['cat_MyPeripherals']
}

# Temporary catalog entry for a connected device that matched no program: a "web" card whose link is a ready-made search
# for the device's official software (opened like any other web entry). Nothing is installed or sent anywhere.
function New-DeviceCard {
    param($d, [string]$Kind)
    $kinds = @{ kbd = @('Keyboard', 'كيبورد'); mouse = @('Mouse', 'ماوس'); pad = @('Game controller', 'ذراع ألعاب'); audio = @('Audio device', 'جهاز صوت'); cam = @('Camera', 'كاميرا') }
    $kn = $kinds[$Kind]
    $ids = 'VID_' + $d.Vid + ' PID_' + $d.ProdId
    if ($d.Name) { $en = [string]$d.Name; $ar = [string]$d.Name; $q = $d.Name + ' driver software' }
    else {
        $en = 'Unknown ' + $kn[0].ToLower() + ' (' + $d.Vid + ':' + $d.ProdId + ')'
        $ar = $kn[1] + ' غير معروف (' + $d.Vid + ':' + $d.ProdId + ')'
        $q = $ids + ' ' + $kn[0].ToLower() + ' driver software'
    }
    $a = New-Object MeshalApp
    $a.Id = 'https://www.google.com/search?q=' + [uri]::EscapeDataString($q)
    if ($script:ById.ContainsKey($a.Id)) { return }
    $a.NameEn = $en; $a.NameAr = $ar
    $a.Category = 'MyPeripherals'; $a.Source = 'web'; $a.IsDevice = $true
    $a.DescEn = 'Not in the catalog yet. Opening this searches the web for its official software.'
    $a.DescAr = 'غير موجود في الكتالوج بعد. فتح هذه البطاقة يبحث في الويب عن برنامجه الرسمي.'
    $a.Initial = '?'
    $sum = 0; foreach ($ch in $a.Id.ToCharArray()) { $sum += [int]$ch }
    $a.Color = $palette[$sum % $palette.Count]
    Set-DeviceCardText $a
    $script:Apps.Add($a)
    $script:ById[$a.Id] = $a
}

function Set-AppTip {
    param($a)
    if ($script:Lang -eq 'ar') { $base = $a.DescAr } else { $base = $a.DescEn }
    if (-not $base) { $base = $a.DisplayName + '  (' + $a.Id + ')' }
    $a.Tip = $base
}

# A connected device whose name holds a model from vendors.json ("ATTACK SHARK R85HE"): that model's own driver card.
# The maker must also be recognised (its name is in the device text, or the catalog already matched the maker), so "X3" alone never matches.
function Get-DeviceVendorModel {
    param($d, $keep)
    if ($script:VendorModels.Count -eq 0) { return $null }
    $text = (@([string]$d.Text, [string]$d.Name, [string]$d.Product) -join ' ').ToLowerInvariant()
    $tok = @([regex]::Matches($text, '[a-z0-9]+') | ForEach-Object { $_.Value })
    if ($tok.Count -eq 0) { return $null }
    $compact = ($tok -join '')
    $best = $null; $bestLen = 0
    foreach ($m in $script:VendorModels) {
        $maker = $false
        foreach ($vk in $m.VKeys) { if ($vk -and $compact.Contains($vk)) { $maker = $true; break } }
        if (-not $maker) { foreach ($c in $keep) { if ($m.Domain -and ([string]$c.App.Domain -eq $m.Domain)) { $maker = $true; break } } }
        foreach ($k in $m.Keys) {
            if ((-not $k) -or ($k.Length -lt 2) -or ($k.Length -le $bestLen)) { continue }
            # without the maker's name only a distinctive model code counts: 4+ characters, letters AND digits, listed once ("R85HE" yes, "X3" no)
            if (-not $maker) {
                if (($k.Length -lt 4) -or ($k -notmatch '[a-z]') -or ($k -notmatch '[0-9]')) { continue }
                $dup = 0; foreach ($o in $script:VendorModels) { if ($o.Keys -contains $k) { $dup++ } }
                if ($dup -ne 1) { continue }
            }
            $hit = $false
            for ($i = 0; ($i -lt $tok.Count) -and (-not $hit); $i++) {
                $j = ''
                for ($n = 0; ($n -lt 3) -and (($i + $n) -lt $tok.Count); $n++) {
                    $j += $tok[$i + $n]
                    if ($j -eq $k) { $hit = $true; break }
                    if ($j.Length -gt $k.Length + 12) { break }
                }
                if ((-not $hit) -and $tok[$i].Length -gt $k.Length) {            # "attacksharkr85he" written as one word
                    foreach ($vk in $m.VKeys) { if ($vk -and ($tok[$i] -eq ($vk + $k))) { $hit = $true; break } }
                }
            }
            if ($hit) { $best = $m; $bestLen = $k.Length }
        }
    }
    return $best
}

# One device at a time: find the programs that support it.
# Programs of the same family (e.g. Logitech G HUB / Options+) compete for the device: a program that lists the device's model
# beats one that only matches the maker; among maker-only matches the highest priority wins. Programs without a family are independent.
function Add-DeviceResult {
    param($d)
    $text = [string]$d.Text
    $cands = New-Object System.Collections.Generic.List[object]
    foreach ($a in $script:Apps) {
        if ((-not $a.DetectKw) -and (-not $a.DetectVid)) { continue }
        $ok = $false
        if ($a.DetectVid -and ($a.DetectVid -contains [string]$d.Vid)) { $ok = $true }
        if ((-not $ok) -and $a.DetectKw) {
            foreach ($k in $a.DetectKw) { if ($text.IndexOf($k, [StringComparison]::OrdinalIgnoreCase) -ge 0) { $ok = $true; break } }
        }
        if (-not $ok) { continue }
        $isSpec = $false
        if ($a.DetectModels) {
            foreach ($rx in $a.DetectModels) {
                try { if ([regex]::IsMatch($text, $rx, 'IgnoreCase')) { $isSpec = $true; break } } catch { }
            }
        }
        $cands.Add([pscustomobject]@{ App = $a; Spec = $isSpec })
    }
    $keep = New-Object System.Collections.Generic.List[object]
    foreach ($c in $cands) { if (-not $c.App.DetectGroup) { $keep.Add($c) } }
    $families = @($cands | Where-Object { $_.App.DetectGroup } | ForEach-Object { [string]$_.App.DetectGroup } | Select-Object -Unique)
    foreach ($fam in $families) {
        $members = @($cands | Where-Object { [string]$_.App.DetectGroup -eq $fam })
        $specific = @($members | Where-Object { $_.Spec })
        if ($specific.Count -gt 0) { foreach ($m in $specific) { $keep.Add($m) } }
        else {
            $top = ($members | ForEach-Object { [int]$_.App.DetectPriority } | Measure-Object -Maximum).Maximum
            foreach ($m in $members) { if ([int]$m.App.DetectPriority -eq $top) { $keep.Add($m) } }
        }
    }
    # a model listed in vendors.json beats the maker's general web page: the person gets that model's driver download itself
    $vm = $null
    try { $vm = Get-DeviceVendorModel $d $keep } catch { Write-DebugLog ('Get-DeviceVendorModel: ' + $_.Exception.Message) }
    if ($vm) {
        $rest = New-Object System.Collections.Generic.List[object]
        foreach ($c in $keep) { if (-not (($c.App.Source -eq 'web') -and ($c.App.Category -eq 'Peripherals') -and (-not $c.App.IsVendor))) { $rest.Add($c) } }
        try { $vc = Get-VendorCard $vm; $rest.Add([pscustomobject]@{ App = $vc; Spec = $true }) } catch { Write-DebugLog ('Get-VendorCard: ' + $_.Exception.Message) }
        $keep = $rest
    }
    $label = [string]$d.Name
    if (-not $label) { $label = 'VID_' + $d.Vid }
    $matched = ($keep.Count -gt 0)
    foreach ($c in $keep) {
        $id = $c.App.Id
        if (-not $script:DetectedIds.ContainsKey($id)) { $script:DetectedIds[$id] = $label }
        elseif (($script:DetectedIds[$id] -split ', ') -notcontains $label) { $script:DetectedIds[$id] = $script:DetectedIds[$id] + ', ' + $label }
        Set-AppTip $c.App
    }
    if ($matched) { $script:DevFound++ }
    elseif ($d.Vid -ne '045E') {                                  # no program: a card that searches for it (Microsoft's own devices are skipped)
        $cls = @(([string]$d.Classes) -split ',')
        $kind = ''
        if ($cls -contains 'Keyboard') { $kind = 'kbd' }
        elseif ($cls -contains 'Mouse') { $kind = 'mouse' }
        elseif ($cls -contains 'XboxComposite') { $kind = 'pad' }
        elseif ($cls -contains 'MEDIA') { $kind = 'audio' }
        elseif (($cls -contains 'Camera') -or ($cls -contains 'Image')) { $kind = 'cam' }
        if ($kind) {                                              # lighting controllers, hubs, dongles... are not shown
            try { New-DeviceCard $d $kind; $script:DevFound++ } catch { Write-DebugLog ('New-DeviceCard: ' + $_.Exception.Message) }
        }
    }
    if ($matched) { $mk = 'matched' } else { $mk = 'no match' }
    if ($vm) { $mk += (' (vendor model: ' + $vm.Maker + ' ' + $vm.Name + ')') } elseif ($script:VendorModels.Count -eq 0) { $mk += ' (vendors.json not loaded)' }
    $script:DevLines.Add(('VID_{0} PID_{1} | {2} | {3} | product: {4} | {5}' -f $d.Vid, $d.ProdId, $mk, $d.Text, $d.Product, $d.Classes))
}

# The scanning panel above the results: appears only if the scan lasts longer than a moment (a fast scan shows no loading screen at all).
function Update-DevScanUi {
    try { Update-DevScanUiCore } catch { Write-DebugLog ('Update-DevScanUi: ' + $_.Exception.Message) }
}

# Radar animation of the Device Detection scan: a sweeping beam, two pulse rings and three blips that light up as the beam passes.
function New-ScanKeyAnim {
    param([object[]]$Points, [double]$Seconds)
    $a = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $a.Duration = New-Object System.Windows.Duration ([TimeSpan]::FromSeconds($Seconds))
    $a.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    foreach ($pt in $Points) {
        $kt = [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds([double]$pt[0]))
        [void]$a.KeyFrames.Add((New-Object System.Windows.Media.Animation.LinearDoubleKeyFrame -ArgumentList ([double]$pt[1]), $kt))
    }
    return $a
}

function Start-ScanRadar {
    $T = [TimeSpan]::FromMilliseconds(2400)
    $rot = New-Object System.Windows.Media.Animation.DoubleAnimation
    $rot.From = 0.0; $rot.To = 360.0
    $rot.Duration = New-Object System.Windows.Duration $T
    $rot.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $script:scanSweepRot.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $rot)
    $i = 0
    foreach ($pair in @(@($script:scanRing1, $script:scanRing1S), @($script:scanRing2, $script:scanRing2S))) {
        $sc = New-Object System.Windows.Media.Animation.DoubleAnimation
        $sc.From = 0.4; $sc.To = 1.0
        $sc.Duration = New-Object System.Windows.Duration $T
        $sc.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $sc.BeginTime = [TimeSpan]::FromMilliseconds(1200 * $i)
        $ease = New-Object System.Windows.Media.Animation.CubicEase
        $ease.EasingMode = 'EaseOut'
        $sc.EasingFunction = $ease
        $op = New-Object System.Windows.Media.Animation.DoubleAnimation
        $op.From = 0.55; $op.To = 0.0
        $op.Duration = New-Object System.Windows.Duration $T
        $op.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $op.BeginTime = [TimeSpan]::FromMilliseconds(1200 * $i)
        $pair[1].BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $sc)
        $pair[1].BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $sc)
        $pair[0].BeginAnimation([System.Windows.UIElement]::OpacityProperty, $op)
        $i++
    }
    # a blip lights up when the beam reaches it (the beam turns 150 degrees per second)
    $script:scanBlipA.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-ScanKeyAnim @(@(0,0), @(0.33,0), @(0.43,1), @(1.25,0), @(2.4,0)) 2.4))
    $script:scanBlipB.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-ScanKeyAnim @(@(0,0), @(1.03,0), @(1.13,1), @(1.95,0), @(2.4,0)) 2.4))
    $script:scanBlipC.BeginAnimation([System.Windows.UIElement]::OpacityProperty, (New-ScanKeyAnim @(@(0,0), @(1.6,0), @(1.7,1), @(2.4,0)) 2.4))
}

function Stop-ScanRadar {
    $script:scanSweepRot.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $null)
    foreach ($tr in @($script:scanRing1S, $script:scanRing2S)) {
        $tr.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $null)
        $tr.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $null)
    }
    foreach ($el in @($script:scanRing1, $script:scanRing2, $script:scanBlipA, $script:scanBlipB, $script:scanBlipC)) {
        $el.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    }
}

function Update-DevScanUiCore {
    $t = $script:T
    $script:scanTitle.Text = [string]$t.scanTitle
    $script:scanSub.Text = [string]$t.scanSub
    $script:scanStatus.Text = [string]$t.scanStatus
    $want = ($script:DevBusy -and $script:DevShow -and ($script:Cat -eq 'MyPeripherals'))
    $isOn = ($script:scanPanel.Visibility -eq 'Visible')
    if ($want -and (-not $isOn)) {
        if (-not $script:scanTT) {
            $script:scanTT = New-Object System.Windows.Media.TranslateTransform
            $script:scanBar.RenderTransform = $script:scanTT
            $script:scanST = New-Object System.Windows.Media.ScaleTransform
            $script:scanIcon.RenderTransform = $script:scanST
        }
        $script:scanPanel.Visibility = 'Visible'
        $script:DevShownAt = [DateTime]::UtcNow
        $fade = New-Object System.Windows.Media.Animation.DoubleAnimation
        $fade.From = 0.0; $fade.To = 1.0
        $fade.Duration = New-Object System.Windows.Duration ([TimeSpan]::FromMilliseconds(220))
        $script:scanPanel.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
        $sweep = New-Object System.Windows.Media.Animation.DoubleAnimation
        $sweep.From = -80.0; $sweep.To = 220.0
        $sweep.Duration = New-Object System.Windows.Duration ([TimeSpan]::FromMilliseconds(1300))
        $sweep.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $ease = New-Object System.Windows.Media.Animation.QuadraticEase
        $ease.EasingMode = 'EaseInOut'
        $sweep.EasingFunction = $ease
        $script:scanTT.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $sweep)
        $pulse = New-Object System.Windows.Media.Animation.DoubleAnimation
        $pulse.From = 1.0; $pulse.To = 1.14
        $pulse.Duration = New-Object System.Windows.Duration ([TimeSpan]::FromMilliseconds(700))
        $pulse.AutoReverse = $true
        $pulse.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $script:scanST.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $pulse)
        $script:scanST.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $pulse)
        Start-ScanRadar
        # the results wait behind the radar and appear together when the scan is over
        $script:svApps.Opacity = 0.0
        $script:svApps.IsHitTestVisible = $false
    }
    elseif ((-not $want) -and $isOn) {
        if ($script:scanTT) {
            $script:scanTT.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $null)
            $script:scanST.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $null)
            $script:scanST.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $null)
        }
        Stop-ScanRadar
        $script:scanPanel.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
        $script:scanPanel.Visibility = 'Collapsed'
        $script:svApps.Opacity = 1.0
        $script:svApps.IsHitTestVisible = $true
    }
}

function Start-DeviceScan {
    param([switch]$Show)
    if ($script:DevBusy) {
        # a scan is already running (e.g. the quiet one at start-up): just let the person see it
        if ($Show) { $script:DevShow = $true; Update-DevScanUi }
        return
    }
    $script:DevBusy = $true
    $script:DevShow = ($Show.IsPresent -or ($script:Cat -eq 'MyPeripherals'))
    $script:DevT0 = [DateTime]::UtcNow
    $script:DevIdx = 0
    $script:DevFound = 0
    $script:DevLines = New-Object System.Collections.Generic.List[string]
    # start from an empty result list: the devices appear again one by one as they are found
    $script:DetectedIds = @{}
    for ($i = $script:Apps.Count - 1; $i -ge 0; $i--) {
        if ($script:Apps[$i].IsDevice) { [void]$script:ById.Remove($script:Apps[$i].Id); $script:Apps.RemoveAt($i) }
    }
    foreach ($a in $script:Apps) { if (($a.DetectKw) -or ($a.DetectVid)) { Set-AppTip $a } }
    Update-DetectedCount
    Update-Selection
    $script:DevResult = [hashtable]::Synchronized(@{ Done = $false; Total = 0; Items = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList)) })
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'MTA'
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($devWorker).AddArgument($script:DevResult)
    $script:DevHandle = $ps.BeginInvoke()
    $script:DevPs = $ps
    $script:DevRs = $rs
    $script:DevTimer.Start()
    if ($script:Cat -eq 'MyPeripherals') { Refresh-Grid }
}

function Step-DeviceScan {
    try {
        $r = $script:DevResult
        $n = $r.Items.Count
        $fresh = $false
        while ($script:DevIdx -lt $n) {
            Add-DeviceResult $r.Items[$script:DevIdx]
            $script:DevIdx++
            $fresh = $true
        }
        if ($fresh) {
            Update-DetectedCount
            if ($script:Cat -eq 'MyPeripherals') { Refresh-Grid }       # results appear as soon as they are found
        }
        if ((-not $script:DevShow) -and (-not $r.Done) -and (([DateTime]::UtcNow - $script:DevT0).TotalMilliseconds -ge 400)) {
            $script:DevShow = $true
            Update-DevScanUi
        }
        if ($r.Done -and ($script:DevIdx -ge $r.Items.Count)) {
            $panelOn = ($script:scanPanel.Visibility -eq 'Visible')
            if ((-not $panelOn) -or ((([DateTime]::UtcNow - $script:DevShownAt).TotalMilliseconds) -ge 900)) { Finish-DeviceScan }
        }
    }
    catch {
        Write-DebugLog ('Step-DeviceScan: ' + $_.Exception.Message)
        $script:DevResult.Done = $true
        $script:DevIdx = $script:DevResult.Items.Count
        Finish-DeviceScan
    }
}

function Finish-DeviceScan {
    $script:DevTimer.Stop()
    Update-Selection
    # everything Windows reported is saved next to the settings, so an unrecognised device can be added to the catalog later
    try { Set-Content -Path (Join-Path $script:SettingsDir 'devices.txt') -Value @($script:DevLines | Sort-Object) -Encoding UTF8 } catch { }
    Update-DetectedCount
    Write-Log ($script:T.devScanDone -f $script:DetectedIds.Count)
    try { $script:DevPs.EndInvoke($script:DevHandle) } catch { }
    try { $script:DevPs.Dispose(); $script:DevRs.Dispose() } catch { }
    $script:DevBusy = $false
    $script:DevScanned = $true
    Update-DetectedCount
    Update-DevScanUi
    if ($script:Cat -eq 'MyPeripherals') { Refresh-Grid }
}

function Finish-Install {
    $script:InstallTimer.Stop()
    $script:Busy = $false
    $script:btnCancel.Visibility = 'Collapsed'
    $script:btnCancel.IsEnabled = $true
    $r = $script:Res
    if ($script:Mode -eq 'upgradeall') {
        if ($r.cancel -gt 0) { $summary = $script:T.upCancelled }
        elseif ($r.fail -gt 0) { $summary = $script:T.upFailed }
        elseif ($r.ok -gt 0) { $summary = $script:T.upDone -f $r.ok }
        elseif ($r.already -gt 0) { $summary = $script:T.upNone }
        else { $summary = $script:T.upFinished }
    }
    elseif ($script:Mode -eq 'uninstall') { $summary = Get-ResultSummary @(@('resRemoved', $r.ok), @('resFailed', $r.fail), @('resCancelled', $r.cancel)) }
    else { $summary = Get-ResultSummary @(@('resInstalled', $r.ok), @('resAlready', $r.already), @('resFailed', $r.fail), @('resCancelled', $r.cancel), @('resManual', $r.manual)) }
    $script:AppActive = $false
    $script:AppFrac = 0.0
    $script:txtProgress.Text = $summary
    Write-Log $summary
    if ($r.fail -gt 0) { Set-LogVisible $true }
    try { $script:WorkerPs.EndInvoke($script:WorkerHandle) } catch { }
    try { $script:WorkerPs.Dispose(); $script:WorkerRs.Dispose() } catch { }
    Update-Selection
    if ($script:CloseAfter) { $script:CloseAfter = $false; $window.Close(); return }
    if ($r.fail -gt 0) { $kind = 'err' } else { $kind = 'ok' }
    $script:FinishMsg = @{ Text = $summary; Kind = $kind }
    if ($script:Sync -and $script:Sync.Cancel) {
        # stopped by the user: clear the bar right away
        $script:pbar.Value = 0
        $script:FinishMsg = $null
        Show-Notice -Kind info -Text $summary
    }
    else {
        # show a full bar for a moment, then reset it to 0% and show the summary
        $script:pbar.Value = 100
        $script:ResetTimer.Start()
    }
    # deep clean: let the user review what the removed programs left behind
    if (($script:Mode -eq 'uninstall') -and $script:DeepClean -and $script:Sync -and (-not $script:Sync.Cancel)) {
        try { Show-Leftovers } catch { Write-Log $_.Exception.Message }
    }
}

# True when a leftover item is already gone (an earlier item of the same clean-up can take it with it, e.g. a parent registry key).
function Test-LeftoverGone {
    param($it)
    try {
        switch ([string]$it.Kind) {
            'Folder'   { return (-not (Test-Path -LiteralPath $it.Target)) }
            'Registry' { return (-not (Test-Path -LiteralPath ('Registry::' + [string]$it.Target))) }
            'Startup'  {
                if (-not (Test-Path -LiteralPath ('Registry::' + [string]$it.Target))) { return $true }
                return ($null -eq (Get-ItemProperty -LiteralPath ('Registry::' + [string]$it.Target) -Name ([string]$it.Extra) -ErrorAction SilentlyContinue))
            }
            'Task'     { return ($null -eq (Get-ScheduledTask -TaskName ([string]$it.Extra) -TaskPath ([string]$it.Target) -ErrorAction SilentlyContinue)) }
        }
    } catch { }
    return $false
}

# reg.exe writes its errors to stderr; with $ErrorActionPreference = 'Stop' PowerShell turns that into an exception, so it is handled here.
function Export-RegBackup {
    param([string]$Key, [string]$File)
    $ErrorActionPreference = 'Continue'
    try { $null = & reg.exe export $Key $File /y 2>&1 } catch { }
    return (Test-Path -LiteralPath $File)
}

function Remove-Leftovers {
    param($Items)
    $t = $script:T
    $window.Cursor = [System.Windows.Input.Cursors]::Wait
    $ok = 0; $fail = 0; $regN = 0; $usedBackup = $false
    $backup = Join-Path ([Environment]::GetFolderPath('Desktop')) 'MeshalBox Backup'
    $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
    try { Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue } catch { }
    foreach ($it in @($Items)) {
        try {
            $safeApp = ([string]$it.AppName -replace '[^A-Za-z0-9._-]', '_')
            switch ([string]$it.Kind) {
                'Folder' {
                    if (Test-Path -LiteralPath $it.Target) {
                        try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory([string]$it.Target, 'OnlyErrorDialogs', 'SendToRecycleBin') }
                        catch { Remove-Item -LiteralPath $it.Target -Recurse -Force -ErrorAction Stop }
                    }
                    $ok++
                }
                'Registry' {
                    if (Test-LeftoverGone $it) { $ok++ }      # already gone - nothing left to remove
                    else {
                        $regN++; [void](New-Item -ItemType Directory -Path $backup -Force); $usedBackup = $true
                        $file = Join-Path $backup ('{0}-{1}-{2}.reg' -f $safeApp, $stamp, $regN)
                        if (-not (Export-RegBackup ([string]$it.Target) $file)) {
                            if (Test-LeftoverGone $it) { $ok++; continue }
                            throw 'the registry backup could not be written, so the key was not deleted'
                        }
                        Remove-Item -LiteralPath ('Registry::' + [string]$it.Target) -Recurse -Force -ErrorAction Stop
                        $ok++
                    }
                }
                'Startup' {
                    if (Test-LeftoverGone $it) { $ok++ }
                    else {
                        $regN++; [void](New-Item -ItemType Directory -Path $backup -Force); $usedBackup = $true
                        $file = Join-Path $backup ('{0}-startup-{1}-{2}.reg' -f $safeApp, $stamp, $regN)
                        if (-not (Export-RegBackup ([string]$it.Target) $file)) {
                            if (Test-LeftoverGone $it) { $ok++; continue }
                            throw 'the registry backup could not be written, so the entry was not deleted'
                        }
                        Remove-ItemProperty -LiteralPath ('Registry::' + [string]$it.Target) -Name ([string]$it.Extra) -ErrorAction Stop
                        $ok++
                    }
                }
                'Task' {
                  if (Test-LeftoverGone $it) { $ok++ }
                  else {
                    [void](New-Item -ItemType Directory -Path $backup -Force); $usedBackup = $true
                    $xml = Join-Path $backup ('{0}-task-{1}-{2}.xml' -f $safeApp, $stamp, ([string]$it.Extra -replace '[^A-Za-z0-9._-]', '_'))
                    try { Export-ScheduledTask -TaskName ([string]$it.Extra) -TaskPath ([string]$it.Target) | Out-File -LiteralPath $xml -Encoding utf8 } catch { }
                    Unregister-ScheduledTask -TaskName ([string]$it.Extra) -TaskPath ([string]$it.Target) -Confirm:$false -ErrorAction Stop
                    $ok++
                  }
                }
            }
        }
        catch {
            if (Test-LeftoverGone $it) { $ok++ }      # it disappeared while we were working on it: that is what we wanted
            else { $fail++; Write-Log ('{0}: {1}' -f $it.Display, $_.Exception.Message) }
        }
    }
    $window.Cursor = $null
    $msg = ($t.leftDone -f $ok, $fail)
    Write-Log $msg
    if ($usedBackup) { Write-Log ($t.leftBackup -f $backup) }
    if ($fail -gt 0) { Show-Notice -Kind warn -Text $msg } else { Show-Notice -Kind ok -Text $msg }
}

function Show-Leftovers {
    $t = $script:T
    $items = @()
    try { $items = @($script:Sync.Left) } catch { }
    if ($items.Count -eq 0) { Write-Log $t.leftNone; return }
    $msg = ($t.dlgLeftBody -f $items.Count)
    if (@($items | Where-Object { $_.Personal }).Count -gt 0) { $msg += "`n" + $t.dlgLeftPersonal }
    $r = Show-Dialog -Title $t.dlgLeftTitle -Message $msg -Checks $items -Wide -Buttons @(
        @{ Id = 'skip'; Text = $t.btnLeftSkip; Cancel = $true; Focus = $true },
        @{ Id = 'go'; Text = $t.btnLeftDelete; Kind = 'danger' })
    if ($r -ne 'go') { Write-Log $t.leftKept; return }
    $sel = @($items | Where-Object { $_.Checked })
    if ($sel.Count -eq 0) { Write-Log $t.leftKept; return }
    Remove-Leftovers $sel
}

function Clear-Finished {
    param([MeshalApp]$Item)
    if (-not $Item) { return }
    $Item.IsSelected = $false
    Update-Selection
    if ($script:Cat -eq 'Selected') { Refresh-Grid }
}

function Process-Queue {
    $msg = $null
    while ($script:Sync.Queue.TryDequeue([ref]$msg)) {
        $p    = ([string]$msg) -split '\|', 3
        $type = $p[0]
        $id   = $p[1]
        $txt  = ''
        if ($p.Count -gt 2) { $txt = $p[2] }
        $item = $null
        if ($id -and $script:ById.ContainsKey($id)) { $item = $script:ById[$id] }
        $r = $script:Res

        switch ($type) {
            'start' {
                $script:AppFrac = 0.0; $script:AppActive = $true
                if ($script:Mode -eq 'uninstall') {
                    Set-Status $item 'st_uninstalling'
                    $script:txtProgress.Text = ($script:T.uninstNow -f $item.DisplayName, ($r.done + 1), $r.total)
                }
                else {
                    Set-Status $item 'st_installing'
                    $script:txtProgress.Text = ($script:T.installingNow -f $item.DisplayName, ($r.done + 1), $r.total)
                }
                Write-Log ('>> ' + $item.NameEn + '  (' + $id + ')')
            }
            'manual' {
                if ($item -and $item.WebTool) { Set-Status $item 'st_webtool' } else { Set-Status $item 'st_manual' }
                $r.manual++; $r.done++
                $script:AppActive = $false; $script:AppFrac = 0.0; Update-Bar
                if ($item -and $item.IsVendor -and (-not $item.WebTool)) {
                    if ($txt) { $item.Status = [string]$script:T.vdSaved; Write-Log ($script:T.vdLog -f $txt) }
                    else { Write-Log ($script:T.vdFailLog -f $item.NameEn) }
                }
                elseif ($item -and $item.WebTool) { Write-Log ($script:T.webToolLog -f $id) } else { Write-Log ($script:T.manualLog -f $id) }
                Clear-Finished $item
            }
            'prog' {
                try {
                    $f = [double]::Parse($txt, [Globalization.CultureInfo]::InvariantCulture)
                    if ((0.8 * $f) -gt $script:AppFrac) { $script:AppFrac = 0.8 * $f }
                } catch { }
            }
            'ustart' {
                $script:AppFrac = 0.0; $script:AppActive = $true
                $script:txtProgress.Text = $script:T.upgradingNow
            }
            'upprog' {
                try {
                    $f = [double]::Parse($txt, [Globalization.CultureInfo]::InvariantCulture)
                    if ((0.95 * $f) -gt $script:AppFrac) { $script:AppFrac = 0.95 * $f }
                } catch { }
            }
            'upcount' { try { $r.ok = [int]$txt } catch { } }
            'shortcut' { Write-Log ($script:T.shortcutLog -f $txt) }
            'log' { Write-Log ('     ' + $txt) -Plain }
            'skip' {
                # cancelled: no badge on the card (back to its normal state, or "Installed" if it was already on the PC)
                if ($item) { if ($script:InstalledIds.ContainsKey($item.Id)) { Set-Status $item 'st_installed' } else { Set-Status $item '' } }
                $r.cancel++; $r.done++
                $script:AppActive = $false; $script:AppFrac = 0.0; Update-Bar
            }
            'done' {
                $code = [int]$txt
                if ($script:Mode -eq 'upgradeall') {
                    if ($code -eq 0) { }
                    elseif ($code -eq -1978335189) { $r.already++ }
                    elseif ($code -eq -999) { $r.cancel++ }
                    else { $r.fail++ }
                    $r.done++
                    $script:AppActive = $false; $script:AppFrac = 1.0; Update-Bar
                }
                elseif ($script:Mode -eq 'uninstall') {
                    if (@(0, 3010, -1978334967) -contains $code) {
                        Set-Status $item 'st_removed'; $r.ok++
                        Write-Log ([string][char]0x2714 + ' ' + $item.NameEn + ' - removed')
                        Set-InstalledFlag $item.Id $false
                    }
                    else {
                        Set-Status $item 'st_failed'; $r.fail++
                        Write-Log ([string][char]0x2716 + ' ' + $item.NameEn + ' - ' + ($script:T.failedCode -f $code))
                    }
                    $r.done++
                    $script:AppActive = $false; $script:AppFrac = 0.0; Update-Bar
                    if ($item -and $item.StatusKey -eq 'st_removed') { Clear-Finished $item }
                }
                else {
                switch ($code) {
                    0            { Set-Status $item 'st_done';    $r.ok++;      Write-Log ([string][char]0x2714 + ' ' + $item.NameEn) }
                    -1978335135  { Set-Status $item 'st_already'; $r.already++; Write-Log ([string][char]0x2714 + ' ' + $item.NameEn + ' (already installed)') }
                    -1978335189  { Set-Status $item 'st_already'; $r.already++; Write-Log ([string][char]0x2714 + ' ' + $item.NameEn + ' (already up to date)') }
                    -1978334967  { Set-Status $item 'st_done';    $r.ok++;      Write-Log ([string][char]0x2714 + ' ' + $item.NameEn + ' - ' + $script:T.reboot) }
                    3010         { Set-Status $item 'st_done';    $r.ok++;      Write-Log ([string][char]0x2714 + ' ' + $item.NameEn + ' - ' + $script:T.reboot) }
                    default      { Set-Status $item 'st_failed';  $r.fail++;    Write-Log ([string][char]0x2716 + ' ' + $item.NameEn + ' - ' + ($script:T.failedCode -f $code)) }
                }
                $r.done++
                $script:AppActive = $false; $script:AppFrac = 0.0; Update-Bar
                # installed / already installed -> remove it from the selected list (failed ones stay so you can retry)
                if ($item -and ($item.StatusKey -eq 'st_done' -or $item.StatusKey -eq 'st_already')) { Set-InstalledFlag $item.Id $true; Clear-Finished $item }
                }
            }
            'finished' { Finish-Install }
        }
    }
    # smooth movement while an app is installing (never goes backwards, never reaches the next app's share)
    if ($script:Busy -and $script:AppActive) {
        $k = 0.012; if ($script:Mode -eq 'upgradeall') { $k = 0.003 }
        $script:AppFrac += (0.95 - $script:AppFrac) * $k
        Update-Bar
    }
}

function Start-Work {
    param([string]$Mode, $Sel)
    $script:Mode = $Mode
    $script:Busy = $true
    $total = 1
    if ($Mode -ne 'upgradeall') { $total = @($Sel).Count }
    $script:Res = @{ ok = 0; already = 0; fail = 0; cancel = 0; manual = 0; done = 0; total = $total }
    $script:ResetTimer.Stop()
    $script:AppFrac = 0.0; $script:AppActive = $false
    $script:pbar.Value = 0
    $script:btnInstall.IsEnabled = $false
    $script:btnUninstall.IsEnabled = $false
    $script:btnUpgrade.IsEnabled = $false
    $script:btnCancel.Visibility = 'Visible'
    if ($Mode -ne 'upgradeall') { foreach ($a in $Sel) { Set-Status $a 'st_queued' } }
    if ($Mode -eq 'install') { Write-Log ($script:T.startLog -f $total) }
    elseif ($Mode -eq 'uninstall') { Write-Log ($script:T.startUninst -f $total) }
    else { Write-Log $script:T.startUpgrade; $script:txtProgress.Text = $script:T.upgradingNow }

    $script:Sync = [hashtable]::Synchronized(@{ Cancel = $false; Proc = $null })
    $script:Sync.Queue = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
    $script:Sync.Deep = (($Mode -eq 'uninstall') -and [bool]$script:DeepClean)
    $script:Sync.Left = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))

    $list = @()
    if ($Mode -ne 'upgradeall') { $list = @($Sel | ForEach-Object { [pscustomobject]@{ Id = $_.Id; Name = $_.NameEn; Source = $_.Source; Lingers = $_.Lingers; Url = $_.Url; Dir = $_.Dir; Domain = $_.Domain; Repo = $_.Repo; Asset = $_.Asset; Exe = $_.Exe; Keep = $_.Keep; Extras = $_.Extras; Cli = $_.Cli } }) }

    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'MTA'
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript($worker).AddArgument($script:Sync).AddArgument($list).AddArgument([Environment]::GetFolderPath('Desktop')).AddArgument($Mode)
    $script:WorkerHandle = $ps.BeginInvoke()
    $script:WorkerPs = $ps
    $script:WorkerRs = $rs
    $script:InstallTimer.Start()
}

function Start-Install {
    # only apps that are not installed yet (installed ones are skipped)
    $sel = @($script:Apps | Where-Object { $_.IsSelected -and (-not $script:InstalledIds.ContainsKey($_.Id)) })
    $t = $script:T
    if ($sel.Count -eq 0) { Show-Notice -Kind warn -Text $t.selectedNone; return }
    if (@($script:Apps | Where-Object { $_.IsSelected -and $script:InstalledIds.ContainsKey($_.Id) }).Count -gt 0) { Show-Notice -Kind warn -Text $t.mixedSel; return }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Show-WingetMissing; return }
    $n = Format-Apps $sel.Count
    $r = Show-Dialog -Title ($t.dlgInstallTitle -f $n) -Message $t.dlgInstallBody -Items $sel -Buttons @(
        @{ Id = 'cancel'; Text = $t.btnCancel2; Cancel = $true },
        @{ Id = 'go'; Text = ($t.btnInstallN -f $n); Kind = 'primary'; Focus = $true })
    if ($r -ne 'go') { return }
    Hide-Notice
    Start-Work 'install' $sel
}

function Start-Uninstall {
    $sel = @($script:Apps | Where-Object { $_.IsSelected -and $script:InstalledIds.ContainsKey($_.Id) })
    $t = $script:T
    if ($sel.Count -eq 0) { Show-Notice -Kind warn -Text $t.noInstalledSel; return }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Show-WingetMissing; return }
    $n = Format-Apps $sel.Count
    # dangerous action: the safe button (Cancel) has the initial focus
    $r = Show-Dialog -Title ($t.dlgUninstTitle -f $n) -Message $t.dlgUninstBody -Items $sel -Notes $t.dlgUninstNote -Buttons @(
        @{ Id = 'cancel'; Text = $t.btnCancel2; Cancel = $true; Focus = $true },
        @{ Id = 'go'; Text = ($t.btnUninstN -f $n); Kind = 'danger' },
        @{ Id = 'deep'; Text = $t.btnDeepUninst; Kind = 'danger' })
    if (($r -ne 'go') -and ($r -ne 'deep')) { return }
    $script:DeepClean = ($r -eq 'deep')
    Hide-Notice
    Start-Work 'uninstall' $sel
}

function Start-UpgradeAll {
    $t = $script:T
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Show-WingetMissing; return }
    $r = Show-Dialog -Title $t.dlgUpgTitle -Message $t.dlgUpgBody -Buttons @(
        @{ Id = 'cancel'; Text = $t.btnCancel2; Cancel = $true },
        @{ Id = 'go'; Text = $t.btnUpgAll; Kind = 'primary'; Focus = $true })
    if ($r -ne 'go') { return }
    Hide-Notice
    Start-Work 'upgradeall' @()
}

# ----------------------------------------------------------------------------
# 9. Events
# ----------------------------------------------------------------------------
$script:InstallTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:InstallTimer.Interval = [TimeSpan]::FromMilliseconds(120)
$script:InstallTimer.Add_Tick({ Process-Queue })

$script:ResetTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:ResetTimer.Interval = [TimeSpan]::FromMilliseconds(700)
$script:ResetTimer.Add_Tick({
        $script:ResetTimer.Stop()
        if ($script:Busy) { return }          # a new installation already started
        $script:pbar.Value = 0                # bar goes back to 0%
        if ($script:FinishMsg) {
            $m = $script:FinishMsg; $script:FinishMsg = $null
            if ($m.Kind -eq 'err') { Show-Notice -Kind err -Text $m.Text -ActionText $script:T.showLog -Action { Set-LogVisible $true } }
            else { Show-Notice -Kind ok -Text $m.Text }
        }
    })

$script:ScanTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:ScanTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$script:ScanTimer.Add_Tick({ if ($script:ScanResult.Done) { Finish-InstalledScan } })
$script:DevTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:DevTimer.Interval = [TimeSpan]::FromMilliseconds(200)
$script:DevTimer.Add_Tick({ Step-DeviceScan })

# Grid state: cards are added in small batches; search waits 180 ms after the last key press.
$script:GridItems   = New-Object 'System.Collections.ObjectModel.ObservableCollection[MeshalApp]'
$script:CurrentList = New-Object 'System.Collections.Generic.List[MeshalApp]'
$script:GridPos     = 0
$icApps.ItemsSource = $script:GridItems

# Cards stretch so the row always fills the whole width (no empty strip on the right).
$window.Resources['CardW'] = [double]290
$script:LastCardW = 0.0
$script:ViewMode = 'grid'
# ---- Light-weight swap -----------------------------------------------------------------
# Changing the language, theme or view with ~500 cards alive makes WPF update all of them at once (the window freezes).
# So the cards are taken out first, the change is made on an empty list (instant), and the cards stream back
# in small batches (first screen immediately) - the same way the list is filled when a category opens.
function Restore-PendingScroll {
    if ($null -eq $script:PendingScroll) { return }
    $off = [double]$script:PendingScroll
    $script:PendingScroll = $null
    try {
        if ($off -gt 0 -and $script:svApps.VerticalOffset -lt 1) { $script:svApps.UpdateLayout(); $script:svApps.ScrollToVerticalOffset($off) }
    } catch { }
}

function Invoke-ListSwap {
    # -DeferStream: build only what is on screen now and leave the rest to the caller ($script:SwapMore says whether more is waiting),
    # so nothing heavy runs while an animation is playing.
    param([scriptblock]$Change, [switch]$ToTop, [switch]$DeferStream)
    $off = 0.0; $vh = 0.0; $ext = 0.0
    try { $off = [double]$script:svApps.VerticalOffset; $vh = [double]$script:svApps.ViewportHeight; $ext = [double]$script:svApps.ExtentHeight } catch { }
    $script:GridTimer.Stop()
    $script:GridItems.Clear()
    try {
        & $Change
    }
    finally {
        $script:GridPos = 0
        $first = 36
        if ($DeferStream -and (-not $ToTop) -and $off -gt 0 -and $ext -gt 0 -and $script:CurrentList.Count -gt 0) {
            # scrolled down: build enough cards to cover the part the person is looking at
            $first = [Math]::Max(36, [int][Math]::Ceiling((($off + $vh) / $ext) * $script:CurrentList.Count) + 12)
        }
        if ($ToTop) { $script:PendingScroll = $null; try { $script:svApps.ScrollToTop() } catch { } } else { $script:PendingScroll = $off }
        Add-GridBatch $first
        $script:SwapMore = ($script:GridPos -lt $script:CurrentList.Count)
        if ($DeferStream) {
            Restore-PendingScroll
        }
        else {
            if ($script:SwapMore) { $script:GridTimer.Start() } else { Restore-PendingScroll }
        }
    }
}

function Update-ViewButtons {
    $on = $window.Resources['CatSelected']
    if ($script:ViewMode -eq 'grid') { $script:btnViewGrid.Background = $on; $script:btnViewList.Background = [System.Windows.Media.Brushes]::Transparent }
    else { $script:btnViewList.Background = $on; $script:btnViewGrid.Background = [System.Windows.Media.Brushes]::Transparent }
}

function Set-ViewMode {
    param([ValidateSet('grid', 'list')][string]$Mode)
    $script:ViewMode = $Mode
    Invoke-ListSwap -ToTop {
        if ($script:ViewMode -eq 'grid') { $script:icApps.ItemTemplate = [System.Windows.DataTemplate]$window.Resources['tplGrid'] }
        else { $script:icApps.ItemTemplate = [System.Windows.DataTemplate]$window.Resources['tplList'] }
        Update-ViewButtons
        $script:LastCardW = 0.0
        Update-CardWidth
    }
}
function Update-CardWidth {
    $avail = $svApps.ViewportWidth
    if ($avail -lt 100) { return }
    $minW = 290.0; $gap = 14.0
    if ($script:ViewMode -eq 'list') { $minW = 100000.0 }
    $cols = [Math]::Max(1, [int][Math]::Floor($avail / ($minW + $gap)))
    $w = [Math]::Floor($avail / $cols - $gap - 0.5)
    if ([Math]::Abs($w - $script:LastCardW) -ge 1) {
        $script:LastCardW = $w
        $window.Resources['CardW'] = [double]$w
    }
}
$svApps.Add_SizeChanged({ Update-CardWidth })
$svApps.Add_ScrollChanged({ param($sender, $e) if ($e.ViewportWidthChange -ne 0) { Update-CardWidth } })
$script:GridTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:GridTimer.Interval = [TimeSpan]::FromMilliseconds(16)
$script:GridTimer.Add_Tick({
        Add-GridBatch 30
        if ($script:GridPos -ge $script:CurrentList.Count) { $script:GridTimer.Stop(); Restore-PendingScroll }
    })
$script:SearchTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:SearchTimer.Interval = [TimeSpan]::FromMilliseconds(180)
$script:SearchTimer.Add_Tick({ $script:SearchTimer.Stop(); Refresh-Grid })

$btnLang.Add_Click({
        if ($script:Lang -eq 'en') { $script:Lang = 'ar' } else { $script:Lang = 'en' }
        Invoke-ListSwap { Apply-Language; Update-WgCardTexts }
        $script:txtCatTitle.Text = [string]$script:T["cat_$($script:Cat)"]
        if ($script:Cat -eq 'MyPeripherals') { $script:txtCatCount.Text = ($script:T.devSummary -f $script:DevFound, $script:CurrentList.Count) }
        else { $script:txtCatCount.Text = (Format-Apps $script:CurrentList.Count) }
        Update-CatCountBadge
        Update-DevScanUi
    })

# ---- Appearance panel: dark / light mode + colour palettes -------------------------------
function Update-ThemePanel {
    if ($script:Theme -eq 'dark') { $script:btnModeDark.Tag = 'sel'; $script:btnModeLight.Tag = '' }
    else                          { $script:btnModeDark.Tag = '';    $script:btnModeLight.Tag = 'sel' }
    foreach ($c in $script:palGrid.Children) { if ([string]$c.DataContext -eq $script:Palette) { $c.Tag = 'sel' } else { $c.Tag = '' } }
}

$script:PalClick = {
    param($s, $e)
    $newPal = [string]$s.DataContext
    if ($newPal -ne $script:Palette) {
        $script:Palette = $newPal
        Invoke-ThemeChange $script:Theme $s
        Request-SaveSettings
    }
    Update-ThemePanel
}

function Build-PaletteButtons {
    $script:palGrid.Children.Clear()
    $i = 0
    foreach ($key in $Palettes.Keys) {
        $p = $Palettes[$key]
        $btn = New-Object System.Windows.Controls.Button
        $btn.Style = $window.FindResource('PalBtn')
        $btn.DataContext = $key
        if ($i % 2 -eq 0) { $btn.Margin = New-Object System.Windows.Thickness(0, 0, 4, 8) } else { $btn.Margin = New-Object System.Windows.Thickness(4, 0, 0, 8) }
        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Orientation = 'Horizontal'
        # colour preview: a circle, left half = highlight colour, right half = background colour
        $sw = New-Object System.Windows.Controls.Grid
        $sw.Width = 18; $sw.Height = 18; $sw.FlowDirection = 'LeftToRight'
        $sw.Margin = New-Object System.Windows.Thickness(0, 0, 10, 0)
        $el = New-Object System.Windows.Shapes.Ellipse
        [System.Windows.Media.Brush]$bg = New-ThemeBrush 'x' $p.W
        [System.Windows.Media.Brush]$ln = New-ThemeBrush 'x' (Get-Mix $p.W $p.Hi 0.45)
        $el.Fill = $bg; $el.Stroke = $ln; $el.StrokeThickness = 1
        $half = New-Object System.Windows.Shapes.Path
        $half.Data = [System.Windows.Media.Geometry]::Parse('M9,0.5 A8.5,8.5 0 0 0 9,17.5 Z')
        [System.Windows.Media.Brush]$ac = New-ThemeBrush 'x' $p.AccentDark
        $half.Fill = $ac
        [void]$sw.Children.Add($el); [void]$sw.Children.Add($half)
        $tb = New-Object System.Windows.Controls.TextBlock
        if ($script:Lang -eq 'ar') { $tb.Text = $p.Ar } else { $tb.Text = $p.En }
        $tb.VerticalAlignment = 'Center'; $tb.TextTrimming = 'CharacterEllipsis'
        [void]$sp.Children.Add($sw); [void]$sp.Children.Add($tb)
        $btn.Content = $sp
        $btn.Add_Click($script:PalClick)
        [void]$script:palGrid.Children.Add($btn)
        $i++
    }
    Update-ThemePanel
}

function Close-ThemePanel { $script:themeLayer.Visibility = 'Collapsed'; [void]$script:btnTheme.Focus() }
$btnTheme.Add_Click({
        if ($script:themeLayer.Visibility -eq 'Visible') { Close-ThemePanel }
        else { $script:menuLayer.Visibility = 'Collapsed'; Update-ThemePanel; $script:themeLayer.Visibility = 'Visible'; [void]$script:btnModeDark.Focus() }
    })
$themeLayer.Add_MouseDown({
        param($s, $e)
        if ($e.OriginalSource -eq $script:themeLayer) { Close-ThemePanel }
    })
$btnModeDark.Add_Click({ param($s, $e) if ($script:Theme -ne 'dark') { Invoke-ThemeChange 'dark' $s; Request-SaveSettings }; Update-ThemePanel })
$btnModeLight.Add_Click({ param($s, $e) if ($script:Theme -ne 'light') { Invoke-ThemeChange 'light' $s; Request-SaveSettings }; Update-ThemePanel })

$lstCats.Add_SelectionChanged({
        $sel = $script:lstCats.SelectedItem
        if ($sel) {
            $script:Cat = $sel.Key
            $script:WgExpandedQ = $null        # leaving a category folds WinGet results back behind the button
            if (($script:Cat -eq 'MyPeripherals') -and $script:DevFirstOpen) { $script:DevFirstOpen = $false; Start-DeviceScan -Show }
            Refresh-Grid
            # every category opens at its beginning, not where the previous one was scrolled to
            try { $script:svApps.ScrollToTop() } catch { }
            try { [void]$script:svApps.Dispatcher.BeginInvoke([Action]{ try { $script:svApps.ScrollToTop() } catch { } }, [System.Windows.Threading.DispatcherPriority]::Loaded) } catch { }
        }
    })

$txtSearch.Add_TextChanged({
        if ($script:txtSearch.Text.Length -gt 0) { $script:txtPlaceholder.Visibility = 'Collapsed' } else { $script:txtPlaceholder.Visibility = 'Visible' }
        if ($script:txtSearch.Text.Length -gt 0) { $script:btnClearSearch.Visibility = 'Visible'; $script:bdKbd.Visibility = 'Collapsed' } else { $script:btnClearSearch.Visibility = 'Collapsed'; $script:bdKbd.Visibility = 'Visible' }
        $script:WgExpandedQ = $null            # any change of the search text (also clearing it) folds WinGet results back behind the button
        $script:SearchTimer.Stop(); $script:SearchTimer.Start()
    })

# keep the caret at the start of the box while it is empty
$txtSearch.Add_GotKeyboardFocus({
        if ($script:txtSearch.Text.Length -eq 0) {
            $script:txtSearch.Dispatcher.BeginInvoke([Action]{ $script:txtSearch.CaretIndex = 0; $script:txtSearch.ScrollToHome() }, [System.Windows.Threading.DispatcherPriority]::Input) | Out-Null
        }
    })
$txtSearch.Add_PreviewMouseLeftButtonUp({
        if ($script:txtSearch.Text.Length -eq 0) { $script:txtSearch.CaretIndex = 0 }
    })

$btnClearSearch.Add_Click({ $script:txtSearch.Clear(); $script:txtSearch.Focus() | Out-Null })
$btnLog.Add_Click({ Set-LogVisible ($script:txtLog.Visibility -ne 'Visible') })
$pbar.Add_ValueChanged({
        if ($script:pbar.Value -le 0) { $script:txtPercent.Text = '' } else { $script:txtPercent.Text = ('{0}%' -f [int][math]::Round($script:pbar.Value)) }
    })

$icApps.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
    [System.Windows.RoutedEventHandler]{ Update-Selection })

$btnSelectVisible.Add_Click({
        foreach ($i in $script:CurrentList) { $i.IsSelected = $true }
        Update-Selection
    })

$btnClear.Add_Click({
        $ids = @($script:Apps | Where-Object { $_.IsSelected } | ForEach-Object { $_.Id })
        if ($ids.Count -eq 0) { return }
        foreach ($a in $script:Apps) { $a.IsSelected = $false }
        Update-Selection
        if ($script:Cat -eq 'Selected') { Refresh-Grid }
        # reversible, so no "are you sure": do it, then offer Undo
        $script:UndoIds = $ids
        $undo = {
            foreach ($id in $script:UndoIds) { if ($script:ById.ContainsKey($id)) { $script:ById[$id].IsSelected = $true } }
            Update-Selection
            if ($script:Cat -eq 'Selected') { Refresh-Grid }
        }
        Show-Notice -Kind info -Text ($script:T.clearedN -f (Format-Apps $ids.Count)) -ActionText $script:T.undo -Action $undo
    })

$btnRefresh.Add_Click({ Close-Menu; if ((-not $script:Busy) -and (-not $script:ScanBusy)) { Start-InstalledScan } })
$btnViewGrid.Add_Click({ Set-ViewMode 'grid'; Save-Settings })
$btnViewList.Add_Click({ Set-ViewMode 'list'; Save-Settings })
function Close-Menu { $script:menuLayer.Visibility = 'Collapsed'; [void]$script:btnMore.Focus() }
$btnMore.Add_Click({
        $script:themeLayer.Visibility = 'Collapsed'
        if ($script:menuLayer.Visibility -eq 'Visible') { Close-Menu } else { $script:menuLayer.Visibility = 'Visible'; [void]$script:btnExport.Focus() }
    })
$menuLayer.Add_MouseDown({
        param($s, $e)
        if ($e.OriginalSource -eq $script:menuLayer) { Close-Menu }
    })
$btnExport.Add_Click({ Close-Menu; Export-Selection })
$btnImport.Add_Click({ Close-Menu; Import-Selection })
$btnShortcuts.Add_Click({
        Close-Menu
        $rows = @(foreach ($line in $script:T.shortcutRows) { $p = ([string]$line).Split('|', 2); $o = New-Object MeshalRow; $o.Key = $p[0]; $o.Desc = $p[1]; $o })
        [void](Show-Dialog -Title $script:T.menuShortcuts -Rows $rows -Buttons @(@{ Id = 'close'; Text = $script:T.btnClose; Kind = 'primary'; Cancel = $true; Focus = $true }))
    })
$btnAbout.Add_Click({
        Close-Menu
        $r = Show-Dialog -Title $script:T.title -Message ($script:T.aboutVersion -f $script:AppVersion) -Notes $script:T.aboutDesc -Buttons @(
            @{ Id = 'close'; Text = $script:T.btnClose; Cancel = $true; Focus = $true },
            @{ Id = 'web'; Text = $script:T.aboutOpen; Kind = 'primary' })
        if ($r -eq 'web') { try { Start-Process ('https://github.com/{0}' -f $script:UpdateRepo) } catch { } }
    })
$btnInstall.Add_Click({ Start-Install })
$btnUninstall.Add_Click({ Start-Uninstall })
$btnUpgrade.Add_Click({ Start-UpgradeAll })
$btnNoticeClose.Add_Click({ Hide-Notice })
$btnNoticeAction.Add_Click({ $a = $script:NoticeAction; Hide-Notice; if ($a) { & $a } })
$bdNotice.Add_MouseEnter({ $script:NoticeTimer.Stop() })
$bdNotice.Add_MouseLeave({ if (($script:bdNotice.Visibility -eq 'Visible') -and $script:NoticeAuto) { $script:NoticeTimer.Stop(); $script:NoticeTimer.Start() } })
$btnMoreWg.Add_Click({
        $q = $script:txtSearch.Text.Trim()
        if (-not $q) { return }
        $script:WgExpandedQ = $q
        $off = $script:svApps.VerticalOffset
        Refresh-Grid
        # stay where the user was: the new cards appear below the catalog results
        try { [void]$script:svApps.Dispatcher.BeginInvoke([Action]{ try { $script:svApps.ScrollToVerticalOffset($off) } catch { } }, [System.Windows.Threading.DispatcherPriority]::Loaded) } catch { }
    })
$btnEmpty.Add_Click({
        switch ([string]$script:btnEmpty.Tag) {
            'clearsearch' { $script:txtSearch.Clear(); [void]$script:txtSearch.Focus() }
            'allapps'     { $script:lstCats.SelectedIndex = 0 }
            'rescan'      { if ((-not $script:Busy) -and (-not $script:ScanBusy)) { Start-InstalledScan } }
        }
    })
try { [System.Windows.Automation.AutomationProperties]::SetLiveSetting($script:txtCatCount, [System.Windows.Automation.AutomationLiveSetting]::Polite) } catch { }

# Ctrl+F jumps to the search box
$window.Add_KeyDown({
        param($s, $e)
        if ($e.Key -eq 'F' -and ([System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) {
            $script:txtSearch.Focus() | Out-Null; $script:txtSearch.SelectAll(); $e.Handled = $true
        }
    })

function Export-Selection {
    $sel = @($script:Apps | Where-Object { $_.IsSelected })
    if ($sel.Count -eq 0) { Show-Notice -Kind info -Text $script:T.exportNone; return }
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Title = $script:T.exportTitle; $dlg.Filter = 'MeshalBox selection (*.json)|*.json'; $dlg.FileName = 'meshalbox-selection.json'
    if ($dlg.ShowDialog($window) -ne $true) { return }
    try {
        $obj = [ordered]@{ app = 'MeshalBox'; version = $script:AppVersion; ids = @($sel | ForEach-Object { $_.Id }) }
        [IO.File]::WriteAllText($dlg.FileName, ($obj | ConvertTo-Json), (New-Object Text.UTF8Encoding($false)))
        $m = $script:T.exportDone -f (Format-Apps $sel.Count), $dlg.FileName
        Write-Log $m
        Show-Notice -Kind ok -Text $m
    } catch { Show-Notice -Kind err -Text $_.Exception.Message }
}

function Import-Selection {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = $script:T.importTitle; $dlg.Filter = 'MeshalBox selection (*.json)|*.json'
    if ($dlg.ShowDialog($window) -ne $true) { return }
    try {
        $j = Get-Content -LiteralPath $dlg.FileName -Raw -Encoding UTF8 | ConvertFrom-Json
        if (-not $j.ids) { throw 'no ids' }
        $ok = 0; $miss = 0
        foreach ($id in @($j.ids)) {
            if ($script:ById.ContainsKey([string]$id)) { $script:ById[[string]$id].IsSelected = $true; $ok++ } else { $miss++ }
        }
        Update-Selection
        if ($script:Cat -eq 'Selected') { Refresh-Grid }
        if ($miss -gt 0) { $m = $script:T.importMiss -f (Format-Apps $ok), $miss } else { $m = $script:T.importDone -f (Format-Apps $ok) }
        Write-Log $m
        Show-Notice -Kind ok -Text $m
    } catch { Show-Notice -Kind warn -Text $script:T.importFail }
}

$window.Add_PreviewKeyDown({
        param($s, $e)
        $ctrl = [System.Windows.Input.Keyboard]::Modifiers -band [System.Windows.Input.ModifierKeys]::Control
        if ($e.Key -eq 'Escape' -and $script:themeLayer.Visibility -eq 'Visible') { Close-ThemePanel; $e.Handled = $true }
        elseif ($e.Key -eq 'Escape' -and $script:menuLayer.Visibility -eq 'Visible') { Close-Menu; $e.Handled = $true }
        elseif ($ctrl -and $e.Key -eq 'K') { $script:txtSearch.Focus() | Out-Null; $script:txtSearch.SelectAll(); $e.Handled = $true }
        elseif ($e.Key -eq 'Escape' -and $script:txtSearch.Text.Length -gt 0) { $script:txtSearch.Clear(); $e.Handled = $true }
        elseif ($e.Key -eq 'F5' -and (-not $script:Busy) -and (-not $script:ScanBusy)) { Start-InstalledScan; $e.Handled = $true }
        elseif ($ctrl -and $e.Key -eq 'S') { Export-Selection; $e.Handled = $true }
        elseif ($ctrl -and $e.Key -eq 'O') { Import-Selection; $e.Handled = $true }
    })

function Stop-Work {
        if ($script:Sync) {
            $script:Sync.Cancel = $true
            # kill the running winget / installer right now (and everything it started)
            try { $pr = $script:Sync.Proc; if ($pr -and -not $pr.HasExited) { Stop-Tree $pr.Id } } catch { }
        }
        $script:btnCancel.IsEnabled = $false
        Write-Log $script:T.cancelling
}
$btnCancel.Add_Click({ Stop-Work })

# ----------------------------------------------------------------------------
# 9b. Self-update from GitHub Releases
# ----------------------------------------------------------------------------
$script:UpdateInfo = $null

function ConvertTo-VersionObject {
    param([string]$Text)
    try {
        $m = [regex]::Match($Text, '\d+(\.\d+){0,3}')
        if (-not $m.Success) { return $null }
        $v = $m.Value
        while (($v -split '\.').Count -lt 4) { $v += '.0' }
        return [version]$v
    }
    catch { return $null }
}

function Format-ReleaseNotes {
    param([string]$Md)
    if ([string]::IsNullOrWhiteSpace($Md)) { return $script:T.updNoNotes }
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($raw in ($Md -split "`r?`n")) {
        $l = $raw.TrimEnd()
        if ($l -match '^\s*\*\*Full Changelog\*\*') { continue }
        if ($l -match '^\s*[-*+]\s+(.*)$') { $l = [string][char]0x2022 + ' ' + $Matches[1] }
        $l = $l -replace '^\s*#{1,6}\s*', ''
        $l = $l -replace '\*\*|__|`', ''
        $out.Add($l)
    }
    $txt = ((($out -join "`n") -replace "(\n){3,}", "`n`n")).Trim()
    if ($txt.Length -gt 1500) { $txt = $txt.Substring(0, 1500).TrimEnd() + '...' }
    if (-not $txt) { return $script:T.updNoNotes }
    return $txt
}

function Start-UpdateCheck {
    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'MTA'
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($repo)
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                $ProgressPreference = 'SilentlyContinue'
                $h = @{ 'User-Agent' = 'MeshalBox-Updater'; 'Accept' = 'application/vnd.github+json' }
                $r = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $h -TimeoutSec 12
                $a = @($r.assets | Where-Object { $_.name -eq 'MeshalBox.exe' }) | Select-Object -First 1
                $url = ''; $size = [long]0; $dig = ''
                if ($a) { $url = [string]$a.browser_download_url; $size = [long]$a.size; if ($a.digest) { $dig = [string]$a.digest } }
                [pscustomobject]@{ Ok = $true; Tag = [string]$r.tag_name; Notes = [string]$r.body; Page = [string]$r.html_url; Url = $url; Size = $size; Digest = $dig }
            }
            catch { [pscustomobject]@{ Ok = $false; Error = $_.Exception.Message } }
        }).AddArgument($script:UpdateRepo)
    $script:UpdCheck = @{ Ps = $ps; Rs = $rs; Handle = $ps.BeginInvoke(); Ticks = 0 }

    $t = New-Object System.Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(500)
    $script:UpdCheckTimer = $t
    $t.Add_Tick({
            $c = $script:UpdCheck
            $c.Ticks++
            if (-not $c.Handle.IsCompleted -and $c.Ticks -lt 80) { return }
            $script:UpdCheckTimer.Stop()
            $res = $null
            try { if ($c.Handle.IsCompleted) { $res = @($c.Ps.EndInvoke($c.Handle)) | Select-Object -First 1 } } catch { }
            try { $c.Ps.Dispose(); $c.Rs.Dispose() } catch { }
            if ($res -and $res.Ok) {
                $remote = ConvertTo-VersionObject $res.Tag
                $local  = ConvertTo-VersionObject $script:AppVersion
                if ($remote -and $local -and $remote -gt $local) {
                    $script:UpdateInfo = $res
                    $script:btnUpdate.Visibility = 'Visible'
                    Write-Log ($script:T.updHead + ' ' + $res.Tag)
                }
            }
        })
    $t.Start()
}

function Start-UpdateDownload {
    param($U)
    $script:Busy = $true
    Update-Selection
    $script:btnUpdate.IsEnabled = $false
    $script:txtProgress.Text = $script:T.updDownloading

    $dir  = Join-Path ([IO.Path]::GetTempPath()) 'MeshalBox_update'
    $dest = Join-Path $dir 'MeshalBox_new.exe'

    $rs = [runspacefactory]::CreateRunspace()
    $rs.ApartmentState = 'MTA'
    $rs.Open()
    $ps = [powershell]::Create()
    $ps.Runspace = $rs
    [void]$ps.AddScript({
            param($url, $dir, $dest)
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                $ProgressPreference = 'SilentlyContinue'
                if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Path $dir -Force) }
                if (Test-Path $dest) { Remove-Item $dest -Force }
                Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing -Headers @{ 'User-Agent' = 'MeshalBox-Updater' } -TimeoutSec 300
                [pscustomobject]@{ Ok = $true }
            }
            catch { [pscustomobject]@{ Ok = $false; Error = $_.Exception.Message } }
        }).AddArgument($U.Url).AddArgument($dir).AddArgument($dest)
    $script:UpdDl = @{ Ps = $ps; Rs = $rs; Handle = $ps.BeginInvoke(); Dest = $dest; Dir = $dir; Info = $U }

    $t = New-Object System.Windows.Threading.DispatcherTimer
    $t.Interval = [TimeSpan]::FromMilliseconds(400)
    $script:UpdDlTimer = $t
    $t.Add_Tick({
            $d = $script:UpdDl
            if (-not $d.Handle.IsCompleted) { return }
            $script:UpdDlTimer.Stop()
            $res = $null
            try { $res = @($d.Ps.EndInvoke($d.Handle)) | Select-Object -First 1 } catch { }
            try { $d.Ps.Dispose(); $d.Rs.Dispose() } catch { }

            $err = ''
            if (-not $res -or -not $res.Ok) { if ($res) { $err = $res.Error } else { $err = 'download failed' } }
            else {
                try {
                    $f = Get-Item -LiteralPath $d.Dest -ErrorAction Stop
                    if ($f.Length -lt 50000) { $err = 'file too small' }
                    elseif ($d.Info.Size -gt 0 -and $f.Length -ne $d.Info.Size) { $err = 'size mismatch' }
                    else {
                        $head = New-Object byte[] 2
                        $fs = [IO.File]::OpenRead($d.Dest); try { [void]$fs.Read($head, 0, 2) } finally { $fs.Dispose() }
                        if ($head[0] -ne 0x4D -or $head[1] -ne 0x5A) { $err = 'not an executable file' }
                    }
                    if (-not $err -and $d.Info.Digest -match '^sha256:([0-9a-fA-F]{64})$') {
                        $hash = (Get-FileHash -LiteralPath $d.Dest -Algorithm SHA256).Hash
                        if ($hash -ne $Matches[1]) { $err = 'checksum mismatch' }
                    }
                }
                catch { $err = $_.Exception.Message }
            }

            if ($err) {
                try { Remove-Item -LiteralPath $d.Dest -Force -ErrorAction SilentlyContinue } catch { }
                $script:Busy = $false
                Update-Selection
                $script:btnUpdate.IsEnabled = $true
                $script:txtProgress.Text = $script:T.ready
                Show-Notice -Kind err -Text ($script:T.updFail -f ' ', $err)
                return
            }
            Apply-Update $d.Dest $d.Dir
        })
    $t.Start()
}

function Apply-Update {
    param([string]$NewExe, [string]$Dir)
    try {
        $self = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
        $bat  = Join-Path $Dir 'apply_update.cmd'
        $lines = @(
            '@echo off',
            'chcp 65001 >nul',
            ('set "NEW={0}"' -f $NewExe),
            ('set "OLD={0}"' -f $self),
            'set /a N=0',
            ':retry',
            'move /y "%NEW%" "%OLD%" >nul 2>&1',
            'if not errorlevel 1 goto done',
            'set /a N+=1',
            'if %N% GEQ 40 goto done',
            'ping -n 2 127.0.0.1 >nul',
            'goto retry',
            ':done',
            'start "" "%OLD%"',
            '(goto) 2>nul & del "%~f0"'
        )
        [IO.File]::WriteAllText($bat, ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
        Start-Process -FilePath $env:ComSpec -ArgumentList ('/d /c ""{0}""' -f $bat) -WindowStyle Hidden
        $script:Busy = $false
        $window.Close()
    }
    catch {
        $script:Busy = $false
        Update-Selection
        $script:btnUpdate.IsEnabled = $true
        $script:txtProgress.Text = $script:T.ready
        Show-Notice -Kind err -Text ($script:T.updFail -f ' ', $_.Exception.Message)
    }
}

function Invoke-UpdateClick {
    $u = $script:UpdateInfo
    if (-not $u) { return }
    if ($script:Busy) { Show-Notice -Kind warn -Text $script:T.updBusy; return }

    $canAuto = $script:IsCompiledExe -and $u.Url -and ($u.Digest -match '^sha256:[0-9a-fA-F]{64}$') -and ($u.Url -like ('https://github.com/{0}/releases/download/*' -f $script:UpdateRepo))
    $newVer = $u.Tag -replace '^[vV]', ''
    if ($canAuto) { $goText = $script:T.updNow } else { $goText = $script:T.updOpen }
    $ans = Show-Dialog -Title $script:T.updHead -Message ($script:T.updVer -f $script:AppVersion, $newVer) `
        -Notes ($script:T.updNotes + "`n" + (Format-ReleaseNotes $u.Notes)) -Buttons @(
        @{ Id = 'later'; Text = $script:T.updLater; Cancel = $true },
        @{ Id = 'go'; Text = $goText; Kind = 'primary'; Focus = $true })
    if ($ans -ne 'go') { return }

    if ($canAuto) { Start-UpdateDownload $u }
    else {
        $page = $u.Page
        if (-not $page) { $page = 'https://github.com/{0}/releases/latest' -f $script:UpdateRepo }
        try { Start-Process $page } catch { }
    }
}

$script:IsCompiledExe = $IsCompiledExe
$script:AppVersion    = $AppVersion
$script:UpdateRepo    = $UpdateRepo
$script:btnUpdate.Add_Click({ Invoke-UpdateClick })

$window.Add_Closing({
        param($s, $e)
        if ($script:Busy) {
            $e.Cancel = $true
            if ($script:InstallTimer.IsEnabled) {
                $r = Show-Dialog -Title $script:T.closeTitle -Message $script:T.closeBody -Buttons @(
                    @{ Id = 'keep'; Text = $script:T.btnKeep; Cancel = $true; Focus = $true },
                    @{ Id = 'stop'; Text = $script:T.btnStopClose; Kind = 'danger' })
                if ($r -eq 'stop') { $script:CloseAfter = $true; Stop-Work }
            }
            else {
                [void](Show-Dialog -Title $script:T.closeUpdTitle -Message $script:T.closeUpd -Buttons @(@{ Id = 'ok'; Text = $script:T.btnClose; Kind = 'primary'; Cancel = $true; Focus = $true }))
            }
        }
    })

# ----------------------------------------------------------------------------
# 10. Start
# ----------------------------------------------------------------------------
try {
    Import-LogoPack
    [void](Apply-BundledLogos)
    Initialize-Categories
    Set-Theme $script:Theme
    Apply-Language
    Set-ViewMode $script:SavedView
    $lstCats.SelectedIndex = 0
    $script:IsAdminNow = $isAdmin

    # Slim scrollbars: force the width directly on every ScrollViewer's vertical bar (does not depend on style lookup)
    function Set-ThinScrollBars($node) {
        $n = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($node)
        for ($i = 0; $i -lt $n; $i++) {
            $c = [System.Windows.Media.VisualTreeHelper]::GetChild($node, $i)
            if ($c -is [System.Windows.Controls.ScrollViewer]) {
                try {
                    [void]$c.ApplyTemplate()
                    $sb = $c.Template.FindName('PART_VerticalScrollBar', $c)
                    if ($sb) { $sb.Width = 8; $sb.MinWidth = 0 }
                } catch { }
            }
            Set-ThinScrollBars $c
        }
    }
    $window.Add_ContentRendered({
            try { Set-ThinScrollBars $window } catch { }
            if ($script:Started) { return }
            $script:Started = $true
            if ($SignalFile) { $script:GateSw.Restart(); Set-StartupStatus 'logos' }
            try { Start-StoreLogos } catch { Write-DebugLog ('Start-StoreLogos: ' + $_.Exception.Message) }
            [void](Load-CachedIcons)
            Start-IconDownloads
            Start-InstalledScan
            try { Initialize-WgIndex } catch { Write-DebugLog ('Initialize-WgIndex: ' + $_.Exception.Message) }
            $wg = Get-Command winget -ErrorAction SilentlyContinue
            if ($wg) { Write-Log ($script:T.wingetOk -f $wg.Source) } else { Write-Log $script:T.noWinget }
            if (-not $script:IsAdminNow) { Write-Log $script:T.adminWarn }
            if (-not $wg) { Show-WingetMissing } elseif (-not $script:IsAdminNow) { Show-Notice -Kind warn -Text $script:T.adminWarn }
            if ($script:CatalogSkipped -gt 0) { Write-Log ($script:T.catSkipped -f $script:CatalogSkipped) }
            if (-not $NoUpdateCheck) { try { Start-UpdateCheck } catch { } }
        })

    # ------------------------------------------------------------------------------------------
    # Launcher mode (-SignalFile): the window is created off-screen and shown only when logos and the
    # installed-apps scan are ready (each with a time limit), so the person never sees it fill up.
    # Run directly (no -SignalFile) the window simply opens at once, as before.
    # ------------------------------------------------------------------------------------------
    function Set-StartupStatus([string]$Phase) {
        if (-not $SignalFile) { return }
        try { [System.IO.File]::WriteAllText(($SignalFile + '.status'), $Phase) } catch { }
    }
    if ($SignalFile) {
        try { Remove-Item -LiteralPath $SignalFile -Force -ErrorAction SilentlyContinue } catch { }
        $script:GateOpen = $false
        $script:GateProcSw = [System.Diagnostics.Stopwatch]::StartNew()
        $script:GateSw = [System.Diagnostics.Stopwatch]::StartNew()
        $window.WindowStartupLocation = 'Manual'
        $window.Left = -20000; $window.Top = -20000
        $window.ShowInTaskbar = $false
        $window.ShowActivated = $false
        function Open-Gate([string]$Why) {
            if ($script:GateOpen) { return }
            $script:GateOpen = $true
            try { $script:GateTimer.Stop() } catch { }
            try {
                $wa = [System.Windows.SystemParameters]::WorkArea
                $w = [Math]::Min($window.ActualWidth, $wa.Width); $h = [Math]::Min($window.ActualHeight, $wa.Height)
                if ($w -le 0) { $w = $window.Width }; if ($h -le 0) { $h = $window.Height }
                $window.Left = $wa.Left + [Math]::Max(0, ($wa.Width - $w) / 2)
                $window.Top = $wa.Top + [Math]::Max(0, ($wa.Height - $h) / 2)
                $window.ShowInTaskbar = $true
                $window.Topmost = $true; [void]$window.Activate(); $window.Topmost = $false
            } catch { Write-DebugLog ('Open-Gate: ' + $_.Exception.Message) }
            Write-DebugLog ('Startup: window shown ({0}) after {1:N1}s in the app, {2:N1}s since the process started' -f $Why, $script:GateSw.Elapsed.TotalSeconds, $script:GateProcSw.Elapsed.TotalSeconds)
            Set-StartupStatus 'ready'
            try { [System.IO.File]::WriteAllText($SignalFile, 'ready') } catch { }
        }
        $script:GateTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:GateTimer.Interval = [TimeSpan]::FromMilliseconds(250)
        $script:GateTimer.Add_Tick({
                try {
                    if (-not $script:Started) {
                        if ($script:GateProcSw.Elapsed.TotalSeconds -ge 15) { Open-Gate 'safety: window never rendered' }
                        return
                    }
                    $t = $script:GateSw.Elapsed.TotalSeconds
                    $icons = $true; if ($script:IconTimer -and $script:IconTimer.IsEnabled) { $icons = $false }
                    $scan = (-not $script:ScanBusy)
                    $grid = (-not $script:GridTimer.IsEnabled)
                    if (-not $script:GateLogged -and $icons) { $script:GateLogged = $true; Write-DebugLog ('Startup: logos ready after {0:N1}s' -f $t) }
                    if (-not $script:GateLogged2 -and $scan) { $script:GateLogged2 = $true; Write-DebugLog ('Startup: installed-apps scan finished after {0:N1}s' -f $t) }
                    if ((-not $icons) -and ($t -lt 20)) { Set-StartupStatus 'logos' } elseif (-not $scan) { Set-StartupStatus 'scan' } else { Set-StartupStatus 'finish' }
                    $iconsOk = ($icons -or ($t -ge 20))
                    $scanOk = ($scan -or ($t -ge 15))
                    if (($iconsOk -and $scanOk -and $grid) -or ($t -ge 40)) {
                        $why = 'ready'; if ((-not $icons) -or (-not $scan)) { $why = 'time limit' }
                        Open-Gate $why
                    }
                } catch { Open-Gate ('error: ' + $_.Exception.Message) }
            })
        $script:GateTimer.Start()
    }

    [void]$window.ShowDialog()
}
catch {
    [void][System.Windows.MessageBox]::Show("Fatal error:`n$($_.Exception.Message)`n`n$($_.ScriptStackTrace)", 'MeshalBox', 'OK', 'Error')
}
finally {
    Write-MeshalGoodbye
}
