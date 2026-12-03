# Troubleshooting

Start with the shell check, then the Vim one:

```bash
~/vsprojects/.vimrc/scripts/doctor.sh
```

```vim
:ALEInfo
```

## `:ALEInfo`

Run it in the buffer that misbehaves. The useful parts are:

| Section | What to look for |
| --- | --- |
| `Current Filetype` | `c`, `cpp`, `sh`, `python`, `java`. Other filetypes have no linters, by design |
| `Enabled Linters` | e.g. `['clangd']`. Empty means the filetype isn't configured |
| `Linter Variables` | `g:ale_c_clangd_executable`: the clangd actually used |
| `Command History` | the exact command run and its output. A clangd that failed to start shows here |

`E492: Not an editor command: ALEInfo` means ALE isn't loaded. See the next section.

## Plugins or vim-plug missing

Vim prints `vimrc: no C/C++ diagnostics (missing ALE plugin)` once when you open a C/C++ file.

- `ls ~/.vim/autoload/plug.vim ~/.vim/plugged` should show `plug.vim`, `ale`, and `auto-pairs`.
- Run `scripts/install.sh`. If the install fails, open Vim and run `:PlugInstall` to see vim-plug's own error window. It is usually network trouble or a missing `git`.
- `:PlugStatus` shows each plugin's state.
- If `~/.vimrc` isn't the symlink, you're editing a different config. Check with `ls -l ~/.vimrc`, and fix it with `scripts/install.sh`, which backs up the old file.

## clangd not found or PATH problems

The message is `vimrc: no C/C++ diagnostics (missing clangd)`.

- Check `command -v clangd` in the **same environment Vim starts from**. A GUI or IDE launcher may have a shorter PATH than your shell.
- **macOS:** `/usr/bin/clangd` comes with Xcode or the Command Line Tools. If the tools are missing, run `xcode-select --install`, or `brew install llvm`. The vimrc finds Homebrew's keg-only clangd through `brew --prefix llvm` without any PATH change.
- **Debian:** `sudo apt-get install clangd`.
- To force one specific binary, add this before the vimrc's Plugins section:

  ```vim
  let g:ale_c_clangd_executable = '/path/to/clangd'
  let g:ale_cpp_clangd_executable = '/path/to/clangd'
  ```
- The vimrc looks up clangd once per Vim session. After installing it, restart Vim; re-sourcing the vimrc is not enough.
- `ruff`, `shellcheck`, `pyright-langserver`, `javac`, and `sourcekit-lsp` must also be on Vim's PATH. On Debian, pipx installs into `~/.local/bin`, so run `pipx ensurepath`.

## Missing headers (`'stdio.h' file not found`)

1. Test outside Vim with `clangd --check=file.c`. It prints the compile command, the flags source (`compile_flags.txt` / `compile_commands.json` / fallback), and every diagnostic.
2. **macOS:** check `xcrun --show-sdk-path`. If it fails, reinstall the Command Line Tools or run `sudo xcode-select -s /Applications/Xcode.app`. Don't paste an SDK path into the vimrc or a committed flags file.
3. **Debian:** `sudo apt-get install build-essential` provides `/usr/include`.
4. If your **own** headers aren't found, add `-Iinclude` (relative to the project root) to the project's `compile_flags.txt`.

clangd reports only the **first** missing header in the block of `#include`s at the top of a file. Clang treats a missing header as fatal and reports nothing more in that pass. In projects that give clangd their settings (a `compile_commands.json`, `compile_flags.txt`, or `.clangd` above the file), the vimrc marks the others: once clangd's results arrive, it asks clangd which includes it resolved and flags each of the rest as `[includes] Error: 'x.h' file not found`. Without one of those files you get clangd's report as is, because every include that needs an include path would look missing. Includes inside `#if`/`#ifdef` blocks (other than an include guard) aren't marked, because an inactive include looks the same as a missing one. Neither are includes inside `/* */` comments, which clangd ignores. If clangd is turned off for a buffer, or the settings file is removed, the marks go away at the next check.

clangd's guide to system headers: <https://clangd.llvm.org/guides/system-headers>.

## Compile database discovery

For each file, clangd looks upward from the file's directory for `compile_commands.json` (also inside a `build/` subdirectory at each level) or `compile_flags.txt`. The nearest one wins. With neither, it guesses flags, which usually means the wrong `-std` and no include paths.

- `clangd --check=file.c 2>&1 | grep -i 'compil'` shows which database it loaded.
- CMake: `cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON` writes `build/compile_commands.json`, which clangd finds.
- Make: `bear -- make` (Debian: `apt install bear`; macOS: `brew install bear`) writes `compile_commands.json` in the current directory.
- Generated databases contain absolute paths. Keep them out of git (`.gitignore` here already ignores them).
- When you add or change a database, restart clangd with `:ALEStopAllLSPs`. The next edit starts it again.

## Swift projects

ALE runs `sourcekit-lsp`. On macOS, `/usr/bin/sourcekit-lsp` comes with Xcode or the Command Line Tools (`xcrun --find sourcekit-lsp` shows which one). On Linux it comes with the toolchain from <https://www.swift.org/install/>.

The vimrc starts it in the nearest folder with a `Package.swift`, else the nearest with a `buildServer.json`, else the file's own folder.

- **Swift packages** (`Package.swift`) need nothing else. sourcekit-lsp indexes the package in the background, so `gr` can be incomplete for the first minute in a new package.
- **Xcode projects** (`.xcodeproj` / `.xcworkspace`) aren't understood by sourcekit-lsp on its own. You get false errors such as `No such module 'UIKit'` and missing completion. Fix this with `xcode-build-server` (`brew install xcode-build-server`, or `scripts/setup-macos.sh --extras`). In the project root, run one of these:

  ```bash
  xcode-build-server config -project MyApp.xcodeproj -scheme MyApp
  xcode-build-server config -workspace MyApp.xcworkspace -scheme MyApp
  ```

  That writes `buildServer.json`. Build once in Xcode (or with `xcodebuild`) so the index exists, then run `:ALEStopAllLSPs`. Build again after adding files or targets so new files are picked up.
- `buildServer.json` contains absolute paths. Keep it out of git.
- A loose `.swift` file outside any project gets the standard library and the macOS SDK, but nothing from other files.
- To check outside Vim, `swift build` in a package or `xcodebuild -scheme MyApp build` in an Xcode project shows the compiler's own errors.

## Diagnostic timing

- ALE checks after you stop typing for `g:ale_lint_delay` ms (200 by default; Java uses 1500), when you leave Insert mode, and on save. Unsaved changes are checked; clangd gets the buffer contents directly.
- If nothing updates, run `:ALELint` and then `:ALEInfo`. Check `Command History` and whether clangd is running.
- On the first open of a file, clangd can take a second or two to parse it and its headers.
- Diagnostics come from Clang. GCC may warn about different things, so keep building with your real compiler.

## Completion

- The menu appears on its own in C/C++. If it doesn't, check `:echo g:ale_completion_enabled` (should be `1`) and `:ALEInfo`.
- `Tab`/`Shift-Tab` move through the menu, `Enter` or `Ctrl-Y` accepts the picked item, and `Ctrl-E` cancels. Enter with nothing picked inserts a newline.
- No struct members after `.`? The variable's type must be known to clangd. Check for an error earlier in the file (`]e`) and that the header is found.
- Python completion needs pyright (`npm install -g pyright`). ruff only gives diagnostics.
- Header auto-insertion is described in [keybindings.md](keybindings.md#completion-global).

## Colors look wrong on the Raspberry Pi console

The Linux text console (no desktop, or Ctrl-Alt-F1..F6) shows 8 colors and has no italics. 24-bit colors collapse to red and blue there, and italic text (comments, `int`, `static`, `struct`) shows as reverse video, both directly and through tmux. The vimrc detects the console (`$TERM` is `linux`, or tmux's `#{client_termname}` is) and switches to a 16-color palette with no italics.

- Check: `:echo &termguicolors` should be `0` on the console and `1` in a desktop terminal.
- Inside tmux, Vim checks each second which terminal tmux last had input from, and switches between the 16-color palette and the 24-bit theme. After moving between the console and another terminal, the colors follow within a second or two of your first keypress there.
- Force a choice with `let g:amoled_black_shiny_16_colors = 1` (or `0`) before the vimrc loads.
- For the full theme, run Vim in a desktop terminal: the palette needs 24-bit color, which the console can't show.

## Esc is slow to leave Insert mode

The vimrc sets `ttimeoutlen=50`. Inside tmux, tmux also holds Esc for 500 ms by default; add `set -sg escape-time 10` to `~/.tmux.conf` and run `tmux source ~/.tmux.conf`.

## Mapping conflicts

```vim
:verbose imap <CR>
:verbose imap <Tab>
:verbose imap <S-Tab>
:verbose imap <C-H>
:verbose nmap gd
```

| Symptom | Likely cause |
| --- | --- |
| Ctrl-Backspace deletes one character | The terminal sends `^?` instead of `^H`, so the `<C-H>` mapping never sees it. Check your terminal's key settings. auto-pairs does not map `<C-H>` in this setup |
| `<CR>` shows a buffer-local auto-pairs mapping | Something set `g:AutoPairsMapCR` back to 1. The vimrc's own `<CR>` mapping already calls auto-pairs; with both, accepting a completion can also run brace expansion |
| `gd`/`K` do Vim's default in a C file | ALE wasn't loaded when the buffer opened. Check `:ALEInfo`, then `:edit` the file again |
| Typing `å` or `©` does something odd | Only if you re-enabled auto-pairs' Alt shortcuts (see keybindings.md) |

## Emergency

- `vim -Nu NONE file` opens Vim without this configuration.
- `vim --cmd 'let g:ale_enabled = 0' file` opens it with ALE disabled.
- `:ALEDisable` / `:ALEEnable` turn ALE off and on in the current session.
