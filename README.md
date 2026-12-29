<p align="center">
  <img src="assets/app/logo.png" width="96" alt="SplitShell logo">
</p>

<h1 align="center">SplitShell</h1>

<p align="center">
  Split terminals, tmux-style sessions and reusable commands with parameters,<br>
  in one desktop app built with Flutter.
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20(beta)-35EE3F?style=flat-square">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.47-1B2824?style=flat-square&logo=flutter">
  <img alt="Status" src="https://img.shields.io/badge/status-early%20development-FFD479?style=flat-square">
</p>

<p align="center">
  <b>Official website: <a href="https://splitshell.app">splitshell.app</a></b>
</p>

<p align="center">
  <img src="assets/screenshots/sessions.png" width="900" alt="SplitShell with three panes: git history, a dev server and a test run">
</p>

---

## What it is

SplitShell is a terminal workspace for people who juggle many shells at once.

- **Sessions → windows → panes**, like tmux: group your work by project, keep several
  windows (tabs) per session and split each window into as many panes as you need.
- **Saved commands**: store the commands you type every day, organise them in
  collections and turn the variable parts into parameters (`{{branch}}`, `{{port}}`…).
  Run them with a form instead of retyping them.
- **Always there**: closing the window keeps everything running in the notification area.
  Sessions, windows and panes are restored the next time you open the app.

## Features

### Sessions
- Any number of sessions, each with its own windows and split panes.
- Windows are listed in the status bar at the bottom, tmux style.
- Drag sessions and windows (in the sidebar or the status bar) to reorder them.
- Split right / down, resize by dragging the gap between panes, move focus with the keyboard.
- **Go to any window** (`Ctrl+B` then `w`): search every session and window, with a live preview of
  its panes.
- **Focus mode** (`F11` or `Ctrl+B` then `f`): hides everything but the terminals. Move the mouse
  to the top or bottom edge of the window to bring back the title bar or the status bar.
- Each pane shows its shell and current folder (read from the prompt of PowerShell, cmd and Git Bash).
- Pick a different shell for a single pane from its header.
- Layout and working folders are restored on start; shells start again from scratch.
- Each restored pane suggests its **last command** in its header (`↺ npm run dev`): click it, or
  press `Ctrl+B` then `r`, to put it back in the prompt without running it. Can be turned off
  in Settings (this also deletes the saved commands).
- Stopped sessions don't run any process until you open them.

**Focus mode**: only the terminals.

<p align="center">
  <img src="assets/screenshots/focus-mode.png" width="900" alt="Focus mode: three terminal panes and nothing else">
</p>

**Light theme**, with the last command suggested in the header of the restored panes.

<p align="center">
  <img src="assets/screenshots/light-theme.png" width="900" alt="Light theme with last command suggestions in the pane headers">
</p>

### Saved commands
- Collections, search, and a **Use / Edit** view for every command.
- Parameters with a label, a type (**text, number, choice, folder**) and a default value.
- Live preview of the final command before running it.
- Run in the **active pane**, a **new pane** or a **new window**, with the shell you choose per command.
- `Ctrl+K` inserts a saved command into the active pane, without running it.

**Use**: fill in the parameters, check the preview and run.

<p align="center">
  <img src="assets/screenshots/saved-commands.png" width="900" alt="Saved commands: parameters form with a live preview of the command">
</p>

**Edit**: turn the variable parts of a command into parameters.

<p align="center">
  <img src="assets/screenshots/command-editor.png" width="900" alt="Command editor with typed parameters and default values">
</p>

**`Ctrl+K`**: insert a saved command without leaving the terminal.

<p align="center">
  <img src="assets/screenshots/insert-command.png" width="900" alt="Insert command palette open over the terminals">
</p>

### Desktop integration
- Custom title bar, bundled fonts (Quicksand and JetBrains Mono).
- Dark, light or system theme, with a custom accent color (one click to go back to the default green).
- Closes to the notification area; quit from the tray icon menu.
- One instance at a time: launching it again brings the running one to the front.
- Optional start with the system (starts hidden in the notification area).
- Asks for confirmation before quitting if a command is still running.

## Keyboard shortcuts

| Shortcut | Action |
|---|---|
| `Ctrl+B` then `%` | Split right |
| `Ctrl+B` then `"` | Split down |
| `Ctrl+B` then `c` | New window |
| `Ctrl+B` then `x` | Close pane |
| `Ctrl+B` then `n` / `p` / `1`…`9` | Next / previous / numbered window |
| `Ctrl+B` then `w` | Go to any session or window, with a live preview |
| `Ctrl+B` then arrows | Move between panes |
| `Ctrl+B` then `d` | Detach (hide the window, sessions keep running) |
| `F11` or `Ctrl+B` then `f` | Focus mode (only the terminals) |
| `Ctrl+B` then `r` | Insert the last command suggested in the pane header |
| `Ctrl+B` `Ctrl+B` | Send `Ctrl+B` to the shell |
| `Ctrl+K` | Insert a saved command |
| `Ctrl+Shift+E` / `Ctrl+Shift+O` | Split right / down |
| `Ctrl+Shift+W` | Close pane |
| `Alt+arrows` | Move between panes |
| `Ctrl+Shift+C` / `Ctrl+V` | Copy / paste (right click works too) |
| `Shift` + drag | Select text inside programs that use the mouse (e.g. Claude Code, vim) |
| `Shift` + wheel | Scroll sideways inside programs that support it |

## Saved command syntax

Write a name between double braces to create a parameter:

```text
git switch -c {{type}}/{{name}} && git push -u origin HEAD
```

Each parameter gets a field when you run the command. Multi-line commands run one line
after the other. Double braces are used on purpose: single braces clash with PowerShell
script blocks and bash expansions.

> **Multi-line commands and `Ctrl+K`**
> `Ctrl+K` pastes the command into the prompt without running it. Shells with *bracketed
> paste* (PowerShell 7, Git Bash, WSL) keep a multi-line command together in the prompt.
> **Windows PowerShell 5.1** and **cmd** don't support it: every line break acts like Enter,
> so the command ends up split across continuation prompts (`>>`). With those shells, run
> multi-line commands with **Run** from *Saved commands*, or write them on a single line
> (e.g. `foreach ($i in 1..10) { $i; Start-Sleep 1 }`).

## Install

> A **Windows installer is coming soon**. Until then, pick one of these two ways.

### Download the latest release

**Windows**

1. Download `SplitShell-<version>-windows-x64.tar.gz` from the
   [latest GitHub release](https://github.com/SplitShell/SplitShell/releases/latest)
   (also linked from [splitshell.app](https://splitshell.app)).
2. Extract it in any folder you like.
3. Run `SplitShell.exe`. To launch it like any other app, create a shortcut to it
   (desktop or Start menu) or pin it to the taskbar.

No setup needed: the Visual C++ runtime files are already in the archive. Keep `SplitShell.exe` next to its DLLs
and its `data/` folder, and move the whole folder if you want it somewhere else.

**Linux (beta)** (x64, glibc 2.35 or newer: Ubuntu 22.04+, Debian 12+, Fedora 36+)

> The Linux build is an **early beta**: it still needs proper testing and debugging on real desktops
> (GNOME, KDE, Wayland), so expect bugs. If you find one, please
> [open an issue](https://github.com/SplitShell/SplitShell/issues/new) with your distribution and desktop.

- Debian / Ubuntu: download `SplitShell-<version>-linux-x64.deb` and install it with
  `sudo apt install ./SplitShell-<version>-linux-x64.deb`.
- Other distributions: extract `SplitShell-<version>-linux-x64.tar.gz` and run
  `SplitShell/splitshell` (GTK 3 and OpenGL ES are required: `libgtk-3-0`, `libgles2`).

The tray icon needs a panel that shows it: KDE Plasma and Ubuntu do, plain GNOME needs the
[AppIndicator extension](https://github.com/ubuntu/gnome-shell-extension-appindicator). Without it,
launch SplitShell again to bring the window back and use `splitshell --quit` to quit.

### Clone and build

Clone the repository and run or build it with Flutter, as described in [Getting started](#getting-started).

## Getting started

### Requirements

- Flutter **3.47** or newer (Dart 3.13)
- Windows 10/11 with the **Desktop development with C++** workload of Visual Studio
  (needed by Flutter for Windows builds)
- or Linux with `clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxi-dev libstdc++-12-dev`

### Run

```bash
git clone https://github.com/SplitShell/SplitShell.git
cd SplitShell
flutter pub get
flutter run -d windows   # or: -d linux
```

Add `--release` to judge performance: debug builds are much slower.

### Build

```bash
flutter build windows --release   # or: flutter build linux --release
```

The app ends up in `build/windows/x64/runner/Release/` (`SplitShell.exe` plus its DLLs and `data/` folder)
or `build/linux/x64/release/bundle/`.

### Test

```bash
flutter analyze
flutter test
```

## Where data is stored

Everything lives in plain JSON files under `%APPDATA%\SplitShell` (Windows) or
`~/.local/share/app.splitshell` (Linux):

| File | Content |
|---|---|
| `commands.json` | Saved commands |
| `sessions.json` | Sessions, windows, pane layout, working folders and the last command of each pane |
| `settings.json` | Preferences |

Files are written atomically (temporary file + rename). A file that can't be parsed is
renamed to `*.corrupt-<timestamp>` instead of being overwritten.

SplitShell used to be called **CmdHelper**: on the first start, data from `%APPDATA%\CmdHelper` is
moved to `%APPDATA%\SplitShell` automatically, and an old "Start with Windows" entry is replaced.

## Project structure

```text
lib/
├─ main.dart        entry point: single instance, window, initial data
├─ controllers/     Riverpod state (sessions, commands, settings, navigation, app lifecycle)
├─ models/          data classes (sessions, panes, commands, settings, terminal session)
├─ services/        logic without UI (storage, templates, prompt parsing, window, tray...)
├─ screens/         the three sections and the app frame
├─ widgets/         reusable widgets (panes, sidebars, dialogs, palette, controls)
├─ theme/           palette, typography, metrics, terminal colors
└─ router/          navigator key and routes
packages/flutter_pty/   patched copy of flutter_pty (see below)
packages/xterm/         patched copy of xterm (see packages/xterm/SPLITSHELL_PATCH.md)
```

File names follow the `<name>.<folder>.dart` convention (e.g. `sessions.controllers.dart`).

## Built with

- [Flutter](https://flutter.dev) and [Riverpod](https://riverpod.dev)
- [xterm](https://pub.dev/packages/xterm) for terminal rendering
- [flutter_pty](https://pub.dev/packages/flutter_pty) for pseudo-terminals
- [window_manager](https://pub.dev/packages/window_manager), [tray_manager](https://pub.dev/packages/tray_manager),
  [launch_at_startup](https://pub.dev/packages/launch_at_startup), [file_selector](https://pub.dev/packages/file_selector)

### About the bundled `flutter_pty`

`packages/flutter_pty` is a local copy of `flutter_pty` 0.4.2 with fixes for Windows:
correct command-line quoting (paths with spaces such as `C:\Program Files\Git\bin\bash.exe`),
no duplicated executable in the command line, proper UTF-8 → UTF-16 conversion, and no
blocking `Sleep(1000)` on the UI thread. Details in `packages/flutter_pty/SPLITSHELL_PATCH.md`.
Don't replace it with the pub.dev version.

## Platform support

| Platform | Status |
|---|---|
| Windows | Supported and tested |
| Linux | **Beta**: packages available, still to be debugged and properly tested on real desktops |
| macOS | Builds are configured, not tested yet |

## Roadmap

- Linux: testing and debugging on real desktops, to get out of beta
- macOS testing and packaging
- Windows installer (coming soon)

## License

SplitShell is released under the [MIT License](LICENSE).
Fonts are distributed under the SIL Open Font License (see `assets/fonts/`).
