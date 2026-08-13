# Neovim macOS Setup

A single bash script that installs Neovim and a complete, modern development
environment on macOS — Neovim, language servers, formatters, linters,
treesitter parsers, the [lazy.nvim](https://github.com/folke/lazy.nvim) plugin
manager, and a modular Lua config.

## Quick Start

```bash
chmod +x setup.sh
./setup.sh
```

That's it. The script is **idempotent** — re-running it only installs what's
missing and won't clobber your config (it backs up the existing one first).

## Requirements

- macOS (Darwin)
- Internet connection
- `sudo` may be prompted for the Xcode Command Line Tools and Homebrew
  installation (the only steps that need elevated privileges)

No other prerequisites — the script installs Homebrew itself if it's missing.

## What Gets Installed

### Neovim & Core Tooling

| Tool | Purpose |
|------|---------|
| `neovim` | The editor |
| `git`, `curl`, `unzip`, `make`, `cmake`, `gcc` | Build essentials |
| `tree-sitter` | Parser generator (CLI) |
| `node` / `npm` | JS/TS LSPs, formatters |
| `python@3.12` | Python LSPs, formatters |
| `go`, `rustup-init`, `ruby` | Language toolchains |
| `ripgrep`, `fd` | Telescope fuzzy-finder backends |
| `fzf`, `bat`, `eza`, `zoxide`, `jq` | Quality-of-life CLI tools |
| `lazygit`, `delta` | Git TUI and diff viewer |
| `font-jetbrains-mono-nerd-font` | Icon font for statuslines |

### Language Servers

- `ts_ls` (TypeScript/JavaScript)
- `pyright` (Python)
- `lua-language-server` (Lua)
- `rust-analyzer` (Rust)
- `gopls` (Go)
- `html`, `cssls`, `jsonls`, `eslint` (via `vscode-langservers-extracted`)
- `yaml-language-server`, `bash-language-server`, `vim-language-server`

### Formatters & Linters

- `prettier`, `eslint`, `eslint_d` (JS/TS)
- `stylua` (Lua)
- `shfmt` (Shell)
- `black`, `isort`, `ruff` (Python formatters)
- `flake8`, `mypy` (Python linters)
- `gofumpt` (Go)

### Plugins (via lazy.nvim)

| Plugin | Purpose |
|--------|---------|
| `tokyonight.nvim` | Colorscheme |
| `nvim-treesitter` | Syntax highlighting / folding |
| `telescope.nvim` + `telescope-fzf-native` | Fuzzy finder |
| `lualine.nvim` | Statusline |
| `bufferline.nvim` | Tab/buffer line |
| `which-key.nvim` | Keymap popup |
| `gitsigns.nvim` | Git signs in gutter |
| `nvim-tree.lua` | File explorer |
| `Comment.nvim` | Toggle comments |
| `nvim-autopairs` | Auto-close pairs |
| `indent-blankline.nvim` | Indent guides |
| `todo-comments.nvim` | Highlight TODO/FIXME |
| `mason.nvim` + `mason-lspconfig` | LSP installer |
| `nvim-lspconfig` | LSP client config |
| `none-ls.nvim` | Formatters/linters as LSP sources |
| `nvim-cmp` + sources + `LuaSnip` | Autocompletion & snippets |

## Config Layout

```
~/.config/nvim/
├── init.lua
└── lua/
    ├── config/
    │   ├── options.lua         # vim options
    │   ├── keymaps.lua         # key mappings
    │   ├── autocmds.lua        # autocommands
    │   ├── lazy-bootstrap.lua  # clone lazy.nvim
    │   └── lazy-plugins.lua    # lazy.nvim setup
    └── plugins/
        ├── tokyonight.lua
        ├── treesitter.lua
        ├── telescope.lua
        ├── lualine.lua
        ├── which-key.lua
        ├── gitsigns.lua
        ├── nvim-tree.lua
        ├── comment.lua
        ├── autopairs.lua
        ├── indent.lua
        ├── lsp.lua             # mason + lspconfig + nvim-cmp
        ├── none-ls.lua
        ├── todo.lua
        └── bufferline.lua
```

Each plugin is configured in its own file under `lua/plugins/` — lazy.nvim
auto-discovers them.

## Keymaps

Leader key is **Space**.

| Key | Action |
|-----|--------|
| `<leader>ff` | Find files |
| `<leader>fg` | Live grep |
| `<leader>fb` | Buffers |
| `<leader>fh` | Help tags |
| `<leader>fo` | Recent files |
| `<leader>e` | Toggle file explorer |
| `<leader>sv` / `sh` / `se` / `sx` | Split vertical / horizontal / equal / close |
| `<S-h>` / `<S-l>` | Prev / next buffer |
| `<leader>bd` | Delete buffer |
| `<leader>w` / `q` / `Q` | Save / quit / force-quit-all |
| `gd` | Go to definition |
| `gD` | Go to declaration |
| `gi` | Go to implementation |
| `gr` | References |
| `K` | Hover documentation |
| `<leader>rn` | Rename symbol |
| `<leader>ca` | Code action |
| `<leader>lf` | Format buffer |
| `[d` / `]d` | Prev / next diagnostic |
| `<leader>e` (diagnostic) | Show diagnostic float |
| `<leader>y` / `Y` | Yank to system clipboard |

## Usage

```bash
./setup.sh              # full install (default)
./setup.sh --config     # only (re)write the starter config + bootstrap plugins
./setup.sh --uninstall  # remove user config/data/cache (keeps the binary)
./setup.sh --dry-run    # print commands without executing
./setup.sh --help       # show help
```

### Flags

| Flag | Description |
|------|-------------|
| `--config` | Skip package installation; only write the config and bootstrap plugins |
| `--uninstall` | Remove `~/.config/nvim`, `~/.local/share/nvim`, `~/.local/state/nvim`, `~/.cache/nvim` (prompts for confirmation; the Neovim binary is untouched) |
| `--dry-run` | Print every command instead of executing it |
| `--help`, `-h` | Show usage |

## After Installation

Open Neovim and run these to verify everything is healthy:

```vim
:checkhealth          " overall health
:Lazy                 " plugin manager UI
:TSUpdate             " update treesitter parsers
:Mason                " LSP/formatter/linter installer UI
:LspInfo              " LSP status for current buffer
```

## Logs

Every run is logged to:

```
/tmp/nvim-setup-YYYYMMDD-HHMMSS.log
```

The path is printed at the start of each run.

## Customization

- **Add a plugin**: create `~/.config/nvim/lua/plugins/<name>.lua` returning a
  lazy.nvim spec. It's picked up automatically on next launch.
- **Change options/keymaps**: edit `lua/config/options.lua` or
  `lua/config/keymaps.lua`.
- **Add a language server**: append its name to the `ensure_installed` list in
  `lua/plugins/lsp.lua` (mason-lspconfig) and to the `servers` table in the
  `nvim-lspconfig` setup function in the same file.
- **Add a formatter/linter**: add a `none-ls` builtin source in
  `lua/plugins/none-ls.lua`.

## Uninstall

```bash
./setup.sh --uninstall
```

This removes all Neovim user data (config, plugins, state, cache) but leaves
the `neovim` binary and Homebrew packages installed. To fully remove packages:

```bash
brew uninstall neovim
brew autoremove   # remove now-unused dependencies
```

## Troubleshooting

**`xcode-select --install` hangs**
The install dialog opens in the GUI. Complete it in the App Store prompt, then
re-run `./setup.sh`.

**Headless bootstrap warnings (`:Lazy! sync` / `:TSUpdateSync` / `:MasonInstallAll`)**
These are non-fatal — lazy.nvim finishes any pending installs on the first
interactive launch. Just open `nvim` and let it settle.

**Icons show as boxes / question marks**
Ensure a Nerd Font is installed and set as your terminal font:
`brew install --cask font-jetbrains-mono-nerd-font` then select
"JetBrainsMono Nerd Font" in your terminal's preferences.

**`clipboard=unnamedplus` not working on macOS**
Install `pbcopy`/`pbpaste` (included by default) or run
`brew install reattach-to-user-namespace` if you're inside tmux.

**Python provider errors in `:checkhealth`**
```bash
pip3 install --user pynvim
```

**Node provider errors in `:checkhealth`**
```bash
npm install -g neovim
```

## Notes

- The script backs up an existing `~/.config/nvim` to
  `~/.config/nvim.bak.<timestamp>` before overwriting.
- `--uninstall` prompts for confirmation and only removes user data — it never
  touches the Neovim binary or Homebrew packages.
- All installs are idempotent: `brew list`, `npm list -g`, and
  `python importlib.util.find_spec` are checked before installing.
