# AGENTS.md

Personal dotfiles for a Fedora + Hyprland (Wayland) desktop. Originally based on
[ML4W](https://github.com/mylinuxforwork/dotfiles), now heavily customized.

## Symlinks: hands off

The repo mirrors `$HOME`. Config folders are symlinked whole, e.g.
`~/.config/hypr -> ~/dotfiles/.config/hypr`; a few home files such as `~/.bashrc` are linked individually.

- **Never create, change, or remove symlinks unless the user specifically asks for it.** The user manages them by hand.
- This includes indirect ways: no `stow`, no install/bootstrap scripts, no moving existing config from `~/.config` into the repo and linking it back.
- When adding a new config folder, create it in the repo only, then tell the user it still needs linking. You may show the `ln -s` command, but don't run it.

**Edits are live.** Because folders are symlinked, changing a file here changes the running system's config
immediately, and some programs reload on save. Keep files in a working state between edits.

## Layout

| Path | Purpose |
| --- | --- |
| `.config/hypr/` | Hyprland config (Lua), hyprlock, hypridle, hyprpaper, helper scripts |
| `.config/quickshell/` | Current top bar, notifications, power menu, media player |
| `.config/matugen/` | Color templates and their output paths |
| `.config/ml4w/` | ML4W scripts and settings; still used by keybindings and wallpaper scripts |
| `.config/nvim/` | LazyVim; plugin overrides in `lua/plugins/` |
| `.config/zshrc/`, `.config/bashrc/` | Shell config fragments, sourced in filename order |
| `.config/waybar/` | Previous bar, replaced by Quickshell; don't edit it for bar changes |

Other folders in `.config/` are named after the program they configure.

## Hyprland

- The config is **Lua**, using the `hl.*` API (`hl.config`, `hl.bind`, `hl.window_rule`, `hl.on`). Don't write
  old hyprlang syntax or add `.conf` files for it. hyprlock, hypridle and hyprpaper have their own `.conf` files.
- `hyprland.lua` loads the modules in `conf/`. Several of those (e.g. `conf/monitor.lua`, `conf/keybinding.lua`)
  only `require` one variant from a subfolder. Check which variant is active before editing;
  keybindings currently come from `conf/keybindings/custom.lua`, not `default.lua`.
- Autostart programs go in `conf/autostart.lua`.
- Check changes with `hyprland --verify-config`, and `hyprctl configerrors` after a reload.

## Quickshell

- `shell.qml` holds the whole UI. `Theme.qml` is a singleton that reads `colors.json` and updates live.
- Use `Theme` properties instead of hardcoded colors.
- Blur for the bar comes from the `quickshell-bar` layer rule in `.config/hypr/conf/custom.lua`.

## Generated colors

`.config/hypr/scripts/wallpaper.sh` runs matugen, which generates colors from the wallpaper. Don't hand-edit
these outputs, they get overwritten. Edit the template in `.config/matugen/templates/` instead:

- `hypr/colors.lua`, `quickshell/colors.json`, `rofi/colors.rasi`
- `wlogout/colors.css`, `swaync/colors.css`, `nwg-dock-hyprland/colors.css`
- `btop/themes/matugen.theme`, `ghostty/themes/Auto`

`.config/matugen/config.toml` is the source of truth for this list. The Hyprland template is named
`hyprland-colors.conf` but outputs Lua.

## Shell

- Put changes in the fragments under `.config/zshrc/` or `.config/bashrc/`, not in the `.zshrc`/`.bashrc` loaders.
- The active `~/.zshrc` is a separate file outside this repo; the repo's `.zshrc` is linked as
  `~/.zshrc.pre-oh-my-zsh`. Editing the repo's `.zshrc` therefore doesn't affect the running shell.

## Git

- The working tree is usually dirty: matugen and apps (btop, OpenDeck, qt6ct, waypaper, lazy.nvim) rewrite their
  own files. Don't revert or clean up changes you didn't make.
- Commit only when asked, and stage only the files relevant to the task, never `git add -A`.
- Commit messages are short, lowercase and without prefixes, e.g. `add spotify player to quickshell`.
- Don't commit secrets, tokens, or caches.

## Working style

- Keep changes small and match the surrounding style.
- Don't restart or kill desktop components, change the wallpaper, or install packages without asking.
