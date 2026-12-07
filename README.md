<p align="center">
  <img src="Assets/banner.png" alt="MeshalBox — install many programs in one go" width="100%">
</p>

<p align="center">
  <a href="#quick-start"><img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?style=flat-square&logo=windows&logoColor=white" alt="Windows 10 | 11"></a>
  <img src="https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?style=flat-square&logo=powershell&logoColor=white" alt="PowerShell 5.1+">
  <img src="https://img.shields.io/badge/Powered%20by-WinGet-E8455F?style=flat-square" alt="Powered by WinGet">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-22C55E?style=flat-square" alt="MIT License"></a>
</p>

<p align="center">
  <b>English</b> · <a href="README-ar.md">العربية</a>
</p>

---

**MeshalBox** is a free Windows app for setting up a PC quickly. Pick the programs you want from a clean, organized catalog, press **Install**, and MeshalBox installs them all for you, one after another, from their official sources. The interface is fully bilingual: English and Arabic, with a complete right-to-left layout.

<a id="contents"></a>

## <img src="Assets/icons/contents.svg" width="24" height="24" alt=""> Contents

- [Screenshot](#screenshot)
- [Quick start](#quick-start)
- [Features](#features)
- [Profiles](#profiles)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Requirements](#requirements)
- [Other ways to run](#other-ways-to-run)
- [Where MeshalBox keeps its files](#where-meshalbox-keeps-its-files)
- [Project structure](#project-structure)
- [Adding or fixing an app](#adding-or-fixing-an-app)
- [FAQ](#faq)
- [License](#license)

<a id="screenshot"></a>

## <img src="Assets/icons/screenshot.svg" width="24" height="24" alt=""> Screenshot

<p align="center">
  <a href="Assets/screenshot.png"><img src="Assets/screenshot.png" alt="MeshalBox main window: app cards grouped by category" width="100%"></a>
  <br><sub>Click the image to see it full size.</sub>
</p>

<a id="quick-start"></a>

## <img src="Assets/icons/quick-start.svg" width="24" height="24" alt=""> Quick start

Open **PowerShell** and run:

```powershell
irm https://raw.githubusercontent.com/iMeshall/MeshalBox/main/Scripts/install.ps1 | iex
```

Accept the Windows (UAC) prompt, and MeshalBox opens. That's it.

The launcher checks GitHub for the newest version on every start, downloads it only when something changed, and opens MeshalBox with Administrator rights. Nothing else is installed on your PC.

> [!TIP]
> Want to see what you are running first? The launcher is a short, readable script: [`Scripts/install.ps1`](Scripts/install.ps1).

<a id="features"></a>

## <img src="Assets/icons/features.svg" width="24" height="24" alt=""> Features

**Find and install**
- **17,000+ apps.** A hand-picked catalog of 600+ well-known programs with logos and short descriptions, plus search across everything WinGet offers.
- **Install in one go.** Select as many apps as you like and install them all with a single click. Progress is shown per app and for the whole list.
- **Clear categories.** Browsers, Gaming, Emulators, Peripherals, Communication, Media, Development, Utilities, Benchmark, Security, Productivity, Design, Cloud, Runtimes, Microsoft, Self-hosted and Store Apps.
- **Instant search.** Press `Ctrl + K` and start typing.

**Keep your PC in shape**
- **Installed detection.** MeshalBox shows which apps are already on your PC, with an *Installed* tab of its own. Rescan any time with `F5`.
- **Upgrade all.** Bring every installed app up to date in one click.
- **Uninstall with deep clean.** Remove apps just as easily. Choose **Uninstall + deep clean** and MeshalBox also finds what the app left behind: folders, registry keys, startup entries and scheduled tasks. You review the list before anything is deleted, and personal files such as documents and saved games are left unticked.
- **Safe to undo.** Deleted folders go to the Recycle Bin, and registry keys are backed up first. Leftover shortcuts and start-with-Windows entries of a removed app are cleaned up automatically.

**Made for your PC**
- **Device Detection.** Finds your mouse, keyboard, headset and other peripherals and suggests the official software for them.
- **Profiles.** One click selects a ready-made set of apps for gamers, streamers, developers and more ([see below](#profiles)).
- **Microsoft Store apps.** Store apps install the same way as everything else, with no Store window to click through.
- **Emulators, ready to set up.** RPCS3 (PS3) and Vita3K (PS Vita) also get their official system firmware, downloaded straight from PlayStation's website. PCSX2, DuckStation, ePSXe and xemu get a folder on your desktop with step-by-step instructions for adding the BIOS. BIOS files are copyrighted, so MeshalBox never downloads them.

**Your way**
- **English and Arabic.** Switch at any time; the whole layout flips to right-to-left in Arabic.
- **Themes.** Dark and light modes with 10 color palettes: Classic Black, Steel, Dark Frost, Midnight Navy, Cyber Violet, Black & Red, Emerald, Royal Gold, Mocha and Ocean Teal.
- **Grid or list view.** Pick the layout you prefer.
- **Save and load selections.** Export your app list to a file and import it on another PC (`Ctrl + S` / `Ctrl + O`).
- **Fast and smooth.** Opens in about two seconds, with short animations that switch themselves off when Windows animations are turned off.

<a id="profiles"></a>

## <img src="Assets/icons/profiles.svg" width="24" height="24" alt=""> Profiles

Profiles **select** apps for you. Nothing is installed until you press **Install**, so you can still add or remove apps first. Apps that are already on your PC are skipped.

| Profile | What it selects |
|---|---|
| **Gamer** | Brave, WinRAR, Steam, Discord, your graphics card's app, the runtimes games need, and the software for your own mouse, keyboard and headset |
| **Streamer & Creator** | OBS, an audio mixer, Twitch chat, screenshots and video editing |
| **Developer** | VS Code, Git, GitHub Desktop, Node.js, Python, Windows Terminal, PowerShell 7 and Postman |
| **New PC essentials** | 7-Zip, VLC, Everything search, PowerToys and the common runtimes |
| **PC health check** | Hardware info, temperatures, disk health and speed, a stress test and an internet speed test |
| **Student & Office** | Documents, PDFs, notes, online classes and meetings, cloud storage and translation |
| **Designer** | Photo editing, drawing, vector design, 3D and video editing |

<a id="keyboard-shortcuts"></a>

## <img src="Assets/icons/shortcuts.svg" width="24" height="24" alt=""> Keyboard shortcuts

| Keys | Action |
|---|---|
| `Ctrl + K` or `Ctrl + F` | Search |
| `Esc` | Clear the search |
| `F5` | Rescan installed apps |
| `Ctrl + S` | Export your selection |
| `Ctrl + O` | Import a selection |

<a id="requirements"></a>

## <img src="Assets/icons/requirements.svg" width="24" height="24" alt=""> Requirements

- Windows 10 or Windows 11
- Windows PowerShell 5.1 (built into Windows) or PowerShell 7
- WinGet. It comes with current Windows; if it is missing, install **App Installer** from the Microsoft Store.
- An internet connection

<a id="other-ways-to-run"></a>

## <img src="Assets/icons/run.svg" width="24" height="24" alt=""> Other ways to run

**From a downloaded copy**

1. Download the repository (**Code → Download ZIP**) and extract it.
2. Keep the folder structure as it is (`MeshalBox.ps1` next to the `Data` folder).
3. Right-click `MeshalBox.ps1` → **Run with PowerShell**, or run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\MeshalBox.ps1
   ```

**Options**

| Option | What it does |
|---|---|
| `-Language en` / `ar` | Open in English or Arabic. The default, `auto`, uses your last choice, then the Windows language. |
| `-NoElevate` | Do not ask for Administrator rights. |
| `-NoUpdateCheck` | Skip the check for a newer version. |
| `-AppsFile <path>` | Use a different app catalog file. |

```powershell
powershell -ExecutionPolicy Bypass -File .\MeshalBox.ps1 -Language ar
```

<a id="where-meshalbox-keeps-its-files"></a>

## <img src="Assets/icons/files.svg" width="24" height="24" alt=""> Where MeshalBox keeps its files

| Folder | What is inside |
|---|---|
| `%LOCALAPPDATA%\MeshalBox` | The downloaded app (when started with the one-line command) and caches that make it open fast, such as logos |
| `%APPDATA%\MeshalBox` | Your settings (language, theme, view), the log file `meshalbox.log`, and registry backups from deep clean in `Backups` (kept for 30 days) |

To remove MeshalBox completely, close it and delete both folders. The programs you installed with it stay on your PC.

<a id="project-structure"></a>

## <img src="Assets/icons/structure.svg" width="24" height="24" alt=""> Project structure

```
MeshalBox/
├── MeshalBox.ps1           # the app
├── Scripts/
│   └── install.ps1         # the one-line launcher
├── Data/
│   ├── applications.json   # the app catalog
│   ├── profiles.json       # the profiles
│   └── vendors.json        # peripherals and their software (Device Detection)
├── logos/                  # app logos, named by app id
├── Assets/                 # app icon and README images
├── README.md
├── README-ar.md
└── LICENSE
```

<a id="adding-or-fixing-an-app"></a>

## <img src="Assets/icons/add-app.svg" width="24" height="24" alt=""> Adding or fixing an app

Apps live in [`Data/applications.json`](Data/applications.json). A typical entry looks like this:

```json
{
  "id": "Google.Chrome",
  "en": "Google Chrome",
  "ar": "جوجل كروم",
  "category": "Browsers",
  "domain": "chrome.com",
  "desc": "Google's fast browser with sync, extensions, and a huge app store.",
  "descAr": "متصفح جوجل السريع والشائع، يدعم المزامنة والإضافات ومتجرًا ضخمًا من التطبيقات."
}
```

| Field | Meaning |
|---|---|
| `id` | The app's WinGet package id (for example from `winget search chrome`) |
| `en` / `ar` | Name in English and Arabic |
| `category` | One of the existing categories (for example `Browsers`, `Gaming`, `Utilities`) |
| `domain` | The app's website, used to find its logo |
| `desc` / `descAr` | One short line in English and Arabic |

To ship a logo with the app, add a PNG to `logos/` named after the app id, for example `logos/Google.Chrome.png`.

Suggestions and fixes are welcome: open an [issue](https://github.com/iMeshall/MeshalBox/issues) or a pull request.

<a id="faq"></a>

## <img src="Assets/icons/faq.svg" width="24" height="24" alt=""> FAQ

<details>
<summary><b>Is it safe?</b></summary>

MeshalBox installs apps through WinGet, the official Windows Package Manager, which downloads each program from its publisher's own source. The code is open, and the launcher is a short script you can read before running it.
</details>

<details>
<summary><b>Why does it ask for Administrator rights?</b></summary>

Most installers need them. Asking once at the start means you are not interrupted by a separate prompt for every app. If you only want to browse, you can start it with `-NoElevate`.
</details>

<details>
<summary><b>How do I update MeshalBox?</b></summary>

You don't have to. The one-line command always opens the newest version.
</details>

<details>
<summary><b>What exactly does deep clean delete?</b></summary>

Only what you leave ticked in the list it shows you. Folders are moved to the Recycle Bin, so you can restore them. Registry keys are saved to a backup file in `%APPDATA%\MeshalBox\Backups` before they are removed. Folders that are in use are skipped.
</details>

<details>
<summary><b>An app failed to install. What now?</b></summary>

**If it was a network problem** (the app shows **⚠ Network**), the app itself is fine: its download server could not be reached from your connection. MeshalBox tells you why and offers **Try again**. When the server's address could not be found (DNS), which can also mean your network or provider blocks the site, it also offers **Fix and try again**: with your permission, it switches this PC to Cloudflare's public DNS (1.1.1.1) just for the retry, then puts your own DNS settings back. Your settings are saved first, and MeshalBox never changes DNS without asking.

**For any other failure**, open **Log** at the bottom of the window to see what WinGet reported. The full log is saved in `%APPDATA%\MeshalBox\meshalbox.log`. If you think the app's entry is wrong, please open an issue and attach that file.
</details>

<details>
<summary><b>Do I have to download anything myself?</b></summary>

No. Every app is downloaded and installed automatically. The only exception is a few keyboards whose settings live in the browser: for those, MeshalBox puts a desktop shortcut to the maker's official web tool.
</details>

<a id="license"></a>

## <img src="Assets/icons/license.svg" width="24" height="24" alt=""> License

MeshalBox is released under the [MIT License](LICENSE).

App names and logos belong to their respective owners and are shown only to identify each program.
