<img src="Delete%20Browser%20Data%20Icon.png" alt="Delete Browser Data" width="128">

# Delete Browser Data
![platform][platform-Jamf-shield] ![language][language-zshell-shield] ![ui][ui-swiftDialog-shield]

**macOS** script for use in **Jamf** that clears cache, history, and cookies from installed browsers on a Mac computer.

---

## Overview

| Script | Browser Picker | Progress Dialog | Per-Browser Clearing | Preserves Bookmarks | Logs Actions |
|--------|---------------|-----------------|----------------------|---------------------|--------------|
| [Delete Browser Data.zsh](Delete%20Browser%20Data.zsh) | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Presents a swiftDialog browser picker so the user selects which browsers to clear
- Quits each selected browser before clearing its data
- Removes cache, history, cookies, and session restore files for each selected browser
- Preserves bookmarks, extensions, and preferences for Chrome and Edge
- Shows a progress dialog while clearing and a completion dialog when done
- Logs every removed file to a timestamped log file in the user's Logs folder

---

## Where It Looks

**Script:**
```
Delete Browser Data.zsh
```

**Safari:**
- `~/Library/Safari/History.db` (and `-shm`, `-wal`)
- `~/Library/Safari/CloudTabs.db` (and `-shm`, `-wal`)
- `~/Library/Safari/PerSitePreferences.db`
- `~/Library/Safari/Downloads.plist`
- `~/Library/Safari/SearchDescriptions.plist`
- `~/Library/Safari/RecentlyClosedTabs.plist`
- `~/Library/Safari/LocalStorage`
- `~/Library/Safari/Favicon Cache`
- `~/Library/Safari/Touch Icons Cache`
- `~/Library/Cookies`

**Google Chrome:**
- `~/Library/Application Support/Google/Chrome/Default`

**Firefox:**
- `~/Library/Application Support/Firefox/Profiles`

**Microsoft Edge:**
- `~/Library/Application Support/Microsoft Edge/Default`

**Log file:**
```
~/Library/Logs/ORG/Delete Browser Data <date>.log
```

---

## How It Works

1. **Build browser list**
   - Checks which browsers are installed and builds a swiftDialog JSON checkbox list
   - All switches default to off — the user selects which browsers to clear

2. **Show browser picker**
   - Presents a swiftDialog window with a toggle switch for each installed browser
   - User clicks Delete to proceed or Cancel to exit

3. **Show progress dialog**
   - Opens a swiftDialog progress bar as the logged-in user
   - Updates the progress text as each browser is cleared

4. **Clear selected browsers**
   - Quits the browser via osascript before clearing
   - Safari: removes history, cookies, cache, and session restore files
   - Chrome / Edge: backs up bookmarks and extensions to a temp folder, wipes the profile directory, then restores saved files
   - Firefox: removes history, cookie, and cache files from each profile folder

5. **Show completion dialog**
   - Dismisses the progress dialog and presents a Done dialog the user confirms

---

## Usage

Intended to be deployed as a Jamf policy via Self Service (Software Center):

- Does not require root — runs as the logged-in user via Jamf
- Requires a logged-in user
- Requires swiftDialog 2.3.3 or later
- Each browser is quit before its data is cleared; open tabs are not preserved

**Parameters:**

None

---

## Notes for Developers

- Chrome and Edge use a backup/restore pattern to preserve bookmarks, extensions, and managed extension settings across the wipe
- Firefox iterates over all profile subdirectories under the Profiles folder and removes known cache and history files from each
- The progress dialog runs via `sudo -u <logged_in_user>` and communicates through a `/var/tmp` command file with `644` permissions
- The command file and browser temp directories are cleaned up in `cleanupAndExit`, which is called by all exit paths

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
[ui-swiftDialog-shield]: https://img.shields.io/badge/ui-swiftDialog-yellow