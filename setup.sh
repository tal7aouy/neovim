#!/usr/bin/env bash
#
# setup.sh - Comprehensive Neovim setup script for macOS
#
# Installs Neovim, language servers, formatters, linters, treesitter
# tooling, a plugin manager (lazy.nvim), and a sensible starter config.
#
# Usage:
#   chmod +x setup.sh
#   ./setup.sh            # full install
#   ./setup.sh --config   # only (re)write the starter config
#   ./setup.sh --uninstall
#
set -euo pipefail

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------
NVIM_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvim"
NVIM_DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
NVIM_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/nvim"
NVIM_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/nvim"

LOG_FILE="/tmp/nvim-setup-$(date +%Y%m%d-%H%M%S).log"
DRY_RUN=0

# Colors
if [[ -t 1 ]]; then
    C_RESET='\033[0m'
    C_BOLD='\033[1m'
    C_RED='\033[31m'
    C_GREEN='\033[32m'
    C_YELLOW='\033[33m'
    C_BLUE='\033[34m'
    C_CYAN='\033[36m'
else
    C_RESET=''; C_BOLD=''; C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_CYAN=''
fi

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
log()  { printf "${C_BLUE}[setup]${C_RESET} %s\n" "$*" | tee -a "$LOG_FILE"; }
ok()   { printf "${C_GREEN}[ok]${C_RESET}    %s\n" "$*" | tee -a "$LOG_FILE"; }
warn() { printf "${C_YELLOW}[warn]${C_RESET}  %s\n" "$*" | tee -a "$LOG_FILE"; }
err()  { printf "${C_RED}[err]${C_RESET}    %s\n" "$*" | tee -a "$LOG_FILE" >&2; }
die()  { err "$*"; exit 1; }

have() { command -v "$1" >/dev/null 2>&1; }

run() {
    log "$ $*"
    if (( DRY_RUN )); then
        echo "[dry-run] $*"
    else
        "$@" 2>&1 | tee -a "$LOG_FILE"
    fi
}

brew_install() {
    local pkg="$1"
    if brew list --versions "$pkg" >/dev/null 2>&1; then
        ok "brew: $pkg already installed"
    else
        log "brew install $pkg"
        run brew install "$pkg"
    fi
}

npm_install_global() {
    local pkg="$1"
    if npm list -g "$pkg" >/dev/null 2>&1; then
        ok "npm: $pkg already installed (global)"
    else
        run npm install -g "$pkg"
    fi
}

pip_install() {
    local pkg="$1"
    if python3 -c "import importlib, sys; sys.exit(0 if importlib.util.find_spec('${pkg//-/_}') else 1)" 2>/dev/null; then
        ok "pip: $pkg already installed"
    else
        run pip3 install --user "$pkg"
    fi
}

ensure_dir() {
    local d="$1"
    if [[ ! -d "$d" ]]; then
        mkdir -p "$d"
        ok "created dir: $d"
    fi
}

backup_dir() {
    local d="$1"
    if [[ -d "$d" ]]; then
        local bak="${d}.bak.$(date +%Y%m%d-%H%M%S)"
        mv "$d" "$bak"
        warn "backed up existing $d -> $bak"
    fi
}

# ---------------------------------------------------------------------------
# Steps
# ---------------------------------------------------------------------------
check_macos() {
    if [[ "$(uname -s)" != "Darwin" ]]; then
        die "This script is for macOS only (got $(uname -s))."
    fi
}

ensure_xcode_cli() {
    if ! have xcode-select; then
        log "Installing Xcode Command Line Tools..."
        run xcode-select --install || true
        warn "After the CLI tools finish installing, re-run this script."
        exit 0
    fi
    ok "Xcode Command Line Tools present"
}

ensure_homebrew() {
    if have brew; then
        ok "Homebrew present ($(brew --version | head -1))"
    else
        log "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
            || die "Homebrew install failed"
        # Make brew available in this shell
        if [[ -x /opt/homebrew/bin/brew ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
        elif [[ -x /usr/local/bin/brew ]]; then
            eval "$(/usr/local/bin/brew shellenv)"
        fi
        ok "Homebrew installed"
    fi
    run brew update
}

install_neovim() {
    brew_install neovim
    # Verify
    if have nvim; then
        ok "nvim: $(nvim --version | head -1)"
    else
        die "nvim not found on PATH after install"
    fi
}

install_core_deps() {
    # Build tools / runtime deps
    brew_install git
    brew_install unzip
    brew_install curl
    brew_install make
    brew_install cmake
    brew_install gcc
    brew_install tree-sitter

    # Languages
    brew_install node        # for LSPs / formatters via npm
    brew_install python@3.12
    brew_install ruby
    brew_install go
    brew_install rustup-init

    # Fuzzy finder (Telescope dependency)
    brew_install ripgrep
    brew_install fd

    # Optional but very nice
    brew_install lazygit
    brew_install delta
    brew_install jq
    brew_install fzf
    brew_install bat
    brew_install eza
    brew_install zoxide

    # Fonts with Nerd Font glyphs (icons in statusline / telescope)
    brew_install --cask font-jetbrains-mono-nerd-font || warn "font cask skipped"
}

install_language_servers() {
    # LSP servers
    npm_install_global typescript-language-server
    npm_install_global typescript
    npm_install_global vscode-langservers-extracted   # html, cssls, jsonls, eslint
    npm_install_global pyright
    npm_install_global yaml-language-server
    npm_install_global bash-language-server
    npm_install_global vim-language-server
    npm_install_global diagnostic-languageserver

    # Lua
    brew_install lua-language-server

    # Rust
    if have rustup; then
        run rustup component add rust-analyzer
    fi

    # Go tools
    if have go; then
        run go install golang.org/x/tools/gopls@latest
        run go install github.com/go-delve/delve@latest
    fi
}

install_formatters_linters() {
    # Formatters
    npm_install_global prettier
    npm_install_global eslint
    npm_install_global eslint_d
    brew_install shfmt
    brew_install stylua
    brew_install rustfmt || true

    # Python formatters / linters
    pip_install black
    pip_install ruff
    pip_install isort
    pip_install flake8
    pip_install mypy

    # Go
    if have go; then
        run go install mvdan.cc/gofumpt@latest
        run go install github.com/go-delve/delve@latest
    fi
}

install_treesitter_parsers() {
    # Treesitter parsers are installed from inside nvim via :TSUpdate,
    # but we pre-install the CLI for any manual compilation needs.
    brew_install tree-sitter
}

write_config() {
    log "Writing starter config to $NVIM_CONFIG_DIR"

    # Back up existing config
    backup_dir "$NVIM_CONFIG_DIR"

    ensure_dir "$NVIM_CONFIG_DIR"
    ensure_dir "$NVIM_CONFIG_DIR/lua"
    ensure_dir "$NVIM_CONFIG_DIR/lua/plugins"

    # --- init.lua -----------------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/init.lua" <<'LUA'
-- init.lua  -  entry point
require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.lazy-bootstrap")
require("config.lazy-plugins")
LUA

    ensure_dir "$NVIM_CONFIG_DIR/lua/config"

    # --- options ------------------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/config/options.lua" <<'LUA'
local o = vim.o
local opt = vim.opt

-- General
o.termguicolors = true
o.encoding = "utf-8"
o.fileencoding = "utf-8"
o.clipboard = "unnamedplus"
o.cmdheight = 2
o.completeopt = { "menu", "menuone", "noselect" }
o.confirm = true
o.mouse = "a"
o.splitbelow = true
o.splitright = true
o.timeoutlen = 400
o.updatetime = 250
o.writebackup = false

-- UI
opt.number = true
opt.relativenumber = true
opt.signcolumn = "yes"
opt.cursorline = true
opt.showmode = false
opt.wrap = false
opt.scrolloff = 8
opt.sidescrolloff = 8

-- Indentation
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.smartindent = true
o.autoindent = true
o.cindent = true

-- Search
o.ignorecase = true
o.smartcase = true
o.hlsearch = false
o.incsearch = true

-- Folding (via treesitter)
opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
opt.foldlevel = 99

-- Persistent undo
opt.undofile = true
opt.undodir = vim.fn.stdpath("state") .. "/undo"
LUA

    # --- keymaps ------------------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/config/keymaps.lua" <<'LUA'
local map = vim.keymap.set

-- Leader
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Better window navigation
map("n", "<C-h>", "<C-w>h", { desc = "Move to left window" })
map("n", "<C-j>", "<C-w>j", { desc = "Move to lower window" })
map("n", "<C-k>", "<C-w>k", { desc = "Move to upper window" })
map("n", "<C-l>", "<C-w>l", { desc = "Move to right window" })

-- Resize with arrows
map("n", "<C-Up>",    "<cmd>resize +2<CR>", { desc = "Increase window height" })
map("n", "<C-Down>",  "<cmd>resize -2<CR>", { desc = "Decrease window height" })
map("n", "<C-Left>",  "<cmd>vertical resize -2<CR>", { desc = "Decrease window width" })
map("n", "<C-Right>", "<cmd>vertical resize +2<CR>", { desc = "Increase window width" })

-- Split
map("n", "<leader>sv", "<C-w>v", { desc = "Vertical split" })
map("n", "<leader>sh", "<C-w>s", { desc = "Horizontal split" })
map("n", "<leader>se", "<C-w>=", { desc = "Equal splits" })
map("n", "<leader>sx", "<cmd>close<CR>", { desc = "Close split" })

-- Buffers
map("n", "<S-h>", "<cmd>bprevious<CR>", { desc = "Prev buffer" })
map("n", "<S-l>", "<cmd>bnext<CR>", { desc = "Next buffer" })
map("n", "<leader>bd", "<cmd>bdelete<CR>", { desc = "Delete buffer" })

-- Clear search highlight
map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })

-- Save / quit
map("n", "<leader>w", "<cmd>write<CR>", { desc = "Save file" })
map("n", "<leader>q", "<cmd>quit<CR>", { desc = "Quit" })
map("n", "<leader>Q", "<cmd>qa!<CR>", { desc = "Force quit all" })

-- Move lines
map("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move line down", silent = true })
map("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move line up", silent = true })

-- Keep yanked text when pasting over
map("x", "p", '"_dP', { desc = "Paste without yanking replaced text" })

-- System clipboard
map({ "n", "v" }, "<leader>y", '"+y', { desc = "Yank to clipboard" })
map("n", "<leader>Y", '"+Y', { desc = "Yank line to clipboard" })

-- Diagnostics
map("n", "[d", vim.diagnostic.goto_prev, { desc = "Prev diagnostic" })
map("n", "]d", vim.diagnostic.goto_next, { desc = "Next diagnostic" })
map("n", "<leader>e", vim.diagnostic.open_float, { desc = "Show diagnostic" })
map("n", "<leader>dl", "<cmd>Telescope diagnostics<CR>", { desc = "List diagnostics" })
LUA

    # --- autocmds -----------------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/config/autocmds.lua" <<'LUA'
local aug = vim.api.nvim_create_augroup("UserConfig", { clear = true })

-- Highlight on yank
vim.api.nvim_create_autocmd("TextYankPost", {
    group = aug,
    callback = function() vim.highlight.on_yank() end,
})

-- Return to last position when opening a file
vim.api.nvim_create_autocmd("BufReadPost", {
    group = aug,
    callback = function()
        local mark = vim.api.nvim_buf_get_mark(0, '"')
        if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(0) then
            vim.api.nvim_win_set_cursor(0, mark)
        end
    end,
})

-- Auto-resize splits on window resize
vim.api.nvim_create_autocmd("VimResized", {
    group = aug,
    command = "wincmd =",
})
LUA

    # --- lazy bootstrap -----------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/config/lazy-bootstrap.lua" <<'LUA'
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({
        "git", "clone", "--filter=blob:none",
        "https://github.com/folke/lazy.nvim.git",
        "--branch=stable",
        lazypath,
    })
end
vim.opt.rtp:prepend(lazypath)
LUA

    # --- plugins spec -------------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/config/lazy-plugins.lua" <<'LUA'
require("lazy").setup("plugins", {
    install = { colorscheme = { "tokyonight" } },
    checker = { enabled = true, frequency = 86400 },
    change_detection = { notify = false },
})
LUA

    # --- plugins: tokyonight ------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/tokyonight.lua" <<'LUA'
return {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = { style = "night" },
    config = function(_, opts)
        require("tokyonight").setup(opts)
        vim.cmd.colorscheme("tokyonight")
    end,
}
LUA

    # --- plugins: treesitter ------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/treesitter.lua" <<'LUA'
return {
    "nvim-treesitter/nvim-treesitter",
    build = ":TSUpdate",
    event = { "BufReadPost", "BufNewFile" },
    opts = {
        ensure_installed = {
            "bash", "c", "cpp", "css", "dockerfile", "go", "gomod",
            "html", "javascript", "json", "lua", "make", "markdown",
            "markdown_inline", "python", "regex", "rust", "toml",
            "typescript", "vim", "vimdoc", "yaml",
        },
        highlight = { enable = true },
        indent = { enable = true },
    },
    config = function(_, opts)
        require("nvim-treesitter.configs").setup(opts)
    end,
}
LUA

    # --- plugins: telescope -------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/telescope.lua" <<'LUA'
return {
    "nvim-telescope/telescope.nvim",
    branch = "0.1.x",
    dependencies = {
        "nvim-lua/plenary.nvim",
        { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
    },
    cmd = "Telescope",
    keys = {
        { "<leader>ff", "<cmd>Telescope find_files<CR>",  desc = "Find files" },
        { "<leader>fg", "<cmd>Telescope live_grep<CR>",   desc = "Live grep" },
        { "<leader>fb", "<cmd>Telescope buffers<CR>",     desc = "Buffers" },
        { "<leader>fh", "<cmd>Telescope help_tags<CR>",   desc = "Help tags" },
        { "<leader>fo", "<cmd>Telescope oldfiles<CR>",    desc = "Recent files" },
        { "<leader>fs", "<cmd>Telescope lsp_document_symbols<CR>",  desc = "Document symbols" },
        { "<leader>fw", "<cmd>Telescope lsp_workspace_symbols<CR>", desc = "Workspace symbols" },
        { "<leader>fr", "<cmd>Telescope lsp_references<CR>",        desc = "References" },
    },
    opts = {},
    config = function(_, opts)
        local t = require("telescope")
        t.setup(opts)
        pcall(t.load_extension, "fzf")
    end,
}
LUA

    # --- plugins: lualine ---------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/lualine.lua" <<'LUA'
return {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    event = "VeryLazy",
    opts = { options = { theme = "tokyonight" } },
}
LUA

    # --- plugins: which-key -------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/which-key.lua" <<'LUA'
return {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {},
}
LUA

    # --- plugins: gitsigns --------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/gitsigns.lua" <<'LUA'
return {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {},
}
LUA

    # --- plugins: nvim-tree -------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/nvim-tree.lua" <<'LUA'
return {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    cmd = "NvimTreeToggle",
    keys = {
        { "<leader>e", "<cmd>NvimTreeToggle<CR>", desc = "Toggle file explorer" },
    },
    opts = {
        view = { width = 30 },
        renderer = { group_empty = true },
        filters = { dotfiles = false },
    },
}
LUA

    # --- plugins: Comment ---------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/comment.lua" <<'LUA'
return {
    "numToStr/Comment.nvim",
    event = "VeryLazy",
    opts = {},
}
LUA

    # --- plugins: autopairs -------------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/autopairs.lua" <<'LUA'
return {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = {},
}
LUA

    # --- plugins: indent-blankline -----------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/indent.lua" <<'LUA'
return {
    "lukas-reineke/indent-blankline.nvim",
    event = { "BufReadPost", "BufNewFile" },
    opts = {
        char = "│",
        show_current_context = true,
        show_current_context_start = false,
    },
}
LUA

    # --- plugins: lspconfig + cmp + mason ----------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/lsp.lua" <<'LUA'
return {
    -- Mason: install LSPs / formatters / linters
    {
        "williamboman/mason.nvim",
        cmd = "Mason",
        opts = {},
    },
    {
        "williamboman/mason-lspconfig.nvim",
        dependencies = { "williamboman/mason.nvim" },
        opts = {
            ensure_installed = {
                "lua_ls", "ts_ls", "pyright", "rust_analyzer",
                "gopls", "html", "cssls", "jsonls", "yamlls",
                "bashls", "vimls",
            },
        },
    },

    -- LSP
    {
        "neovim/nvim-lspconfig",
        event = { "BufReadPre", "BufNewFile" },
        dependencies = {
            "williamboman/mason-lspconfig.nvim",
            "hrsh7th/cmp-nvim-lsp",
        },
        config = function()
            local lspconfig = require("lspconfig")
            local caps = require("cmp_nvim_lsp").default_capabilities(
                vim.lsp.protocol.make_client_capabilities()
            )

            local servers = {
                "lua_ls", "ts_ls", "pyright", "rust_analyzer", "gopls",
                "html", "cssls", "jsonls", "yamlls", "bashls", "vimls",
            }
            for _, s in ipairs(servers) do
                lspconfig[s].setup({ capabilities = caps })
            end

            -- Lua-specific
            lspconfig.lua_ls.setup({
                settings = {
                    Lua = {
                        diagnostics = { globals = { "vim" } },
                        workspace = { checkThirdParty = false },
                    },
                },
            })

            -- Diagnostic signs / display
            local diag = vim.diagnostic
            diag.config({
                virtual_text = { prefix = "●", spacing = 4 },
                signs = true,
                underline = true,
                update_in_insert = false,
                severity_sort = true,
                float = { border = "rounded", source = "if_many" },
            })

            -- Keymaps on LSP attach
            vim.api.nvim_create_autocmd("LspAttach", {
                group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
                callback = function(ev)
                    local b = function(lhs, rhs, d)
                        vim.keymap.set("n", lhs, rhs,
                            { buffer = ev.buf, desc = "LSP: " .. d })
                    end
                    b("gd", vim.lsp.buf.definition, "go to definition")
                    b("gD", vim.lsp.buf.declaration, "go to declaration")
                    b("gi", vim.lsp.buf.implementation, "go to implementation")
                    b("gr", vim.lsp.buf.references, "references")
                    b("K",  vim.lsp.buf.hover, "hover doc")
                    b("<leader>rn", vim.lsp.buf.rename, "rename")
                    b("<leader>ca", vim.lsp.buf.code_action, "code action")
                    b("<leader>lf", function() vim.lsp.buf.format({ async = true }) end, "format")
                end,
            })
        end,
    },

    -- Completion
    {
        "hrsh7th/nvim-cmp",
        event = "InsertEnter",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp",
            "hrsh7th/cmp-buffer",
            "hrsh7th/cmp-path",
            "hrsh7th/cmp-cmdline",
            "L3MON4D3/LuaSnip",
            "saadparwaiz1/cmp_luasnip",
            "rafamadriz/friendly-snippets",
        },
        config = function()
            local cmp = require("cmp")
            local luasnip = require("luasnip")
            require("luasnip.loaders.from_vscode").lazy_load()

            cmp.setup({
                snippet = {
                    expand = function(args)
                        luasnip.lsp_expand(args.body)
                    end,
                },
                mapping = cmp.mapping.preset.insert({
                    ["<C-b>"] = cmp.mapping.scroll_docs(-4),
                    ["<C-f>"] = cmp.mapping.scroll_docs(4),
                    ["<C-Space>"] = cmp.mapping.complete(),
                    ["<C-e>"] = cmp.mapping.abort(),
                    ["<CR>"] = cmp.mapping.confirm({ select = true }),
                    ["<Tab>"] = cmp.mapping(function(fallback)
                        if cmp.visible() then cmp.select_next_item()
                        elseif luasnip.expand_or_jumpable() then luasnip.expand_or_jump()
                        else fallback() end
                    end, { "i", "s" }),
                    ["<S-Tab>"] = cmp.mapping(function(fallback)
                        if cmp.visible() then cmp.select_prev_item()
                        elseif luasnip.jumpable(-1) then luasnip.jump(-1)
                        else fallback() end
                    end, { "i", "s" }),
                }),
                sources = cmp.config.sources({
                    { name = "nvim_lsp" },
                    { name = "luasnip" },
                    { name = "path" },
                }, {
                    { name = "buffer" },
                }),
            })

            cmp.setup.cmdline({ "/", "?" }, {
                mapping = cmp.mapping.preset.cmdline(),
                sources = { { name = "buffer" } },
            })
            cmp.setup.cmdline(":", {
                mapping = cmp.mapping.preset.cmdline(),
                sources = cmp.config.sources(
                    { { name = "path" } },
                    { { name = "cmdline" } }
                ),
            })
        end,
    },
}
LUA

    # --- plugins: none-ls (formatters/linters via LSP) ---------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/none-ls.lua" <<'LUA'
return {
    "nvimtools/none-ls.nvim",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "nvim-lua/plenary.nvim", "williamboman/mason.nvim" },
    opts = function()
        local nls = require("null-ls")
        return {
            sources = {
                -- Formatters
                nls.builtins.formatting.prettier.with({ prefer_local = "node_modules/.bin" }),
                nls.builtins.formatting.stylua,
                nls.builtins.formatting.shfmt,
                nls.builtins.formatting.black,
                nls.builtins.formatting.isort,
                nls.builtins.formatting.ruff,
                nls.builtins.formatting.gofumpt,

                -- Linters
                nls.builtins.diagnostics.eslint_d,
                nls.builtins.diagnostics.flake8,
                nls.builtins.diagnostics.mypy,
            },
        }
    end,
}
LUA

    # --- plugins: todo-comments --------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/todo.lua" <<'LUA'
return {
    "folke/todo-comments.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    event = { "BufReadPost", "BufNewFile" },
    opts = {},
}
LUA

    # --- plugins: bufferline -----------------------------------------------
    cat > "$NVIM_CONFIG_DIR/lua/plugins/bufferline.lua" <<'LUA'
return {
    "akinsho/bufferline.nvim",
    version = "*",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    event = "VeryLazy",
    opts = {
        options = {
            diagnostics = "nvim_lsp",
            offsets = {
                { filetype = "NvimTree", text = "Explorer", highlight = "Directory" },
            },
        },
    },
}
LUA

    ok "Config written to $NVIM_CONFIG_DIR"
}

bootstrap_plugins() {
    if ! have nvim; then die "nvim not found, cannot bootstrap plugins"; fi
    log "Bootstrapping plugins (lazy.nvim will install on first launch)..."
    # Headless install so the user doesn't have to wait interactively
    run nvim --headless "+Lazy! sync" +qa || warn "headless sync had issues; first launch will finish setup"
    # Install treesitter parsers
    run nvim --headless "+TSUpdateSync" +qa || warn "TSUpdateSync had issues; run :TSUpdate inside nvim"
    # Mason install
    run nvim --headless "+MasonInstallAll" +qa || warn "MasonInstallAll had issues; run :Mason inside nvim"
    ok "Plugin bootstrap done"
}

print_summary() {
    cat <<EOF

${C_BOLD}${C_GREEN}================ Neovim setup complete ================${C_RESET}

${C_BOLD}Neovim:${C_RESET}        $(nvim --version | head -1)
${C_BOLD}Config dir:${C_RESET}    $NVIM_CONFIG_DIR
${C_BOLD}Data dir:${C_RESET}      $NVIM_DATA_DIR
${C_BOLD}Log:${C_RESET}           $LOG_FILE

${C_BOLD}Next steps:${C_RESET}
  1. Open Neovim:        ${C_CYAN}nvim${C_RESET}
  2. Check plugin health: ${C_CYAN}:checkhealth${C_RESET}
  3. Update plugins:      ${C_CYAN}:Lazy sync${C_RESET}
  4. Update parsers:      ${C_CYAN}:TSUpdate${C_RESET}
  5. Manage LSPs:         ${C_CYAN}:Mason${C_RESET}

${C_BOLD}Useful keymaps (leader = Space):${C_RESET}
  <leader>ff  find files        <leader>fg  live grep
  <leader>fb  buffers           <leader>fh  help
  <leader>e   file explorer     <leader>q   quit
  gd  definition   K  hover     <leader>ca  code action
  <leader>rn  rename            <leader>lf  format

EOF
}

uninstall() {
    warn "This will remove:"
    warn "  - $NVIM_CONFIG_DIR"
    warn "  - $NVIM_DATA_DIR"
    warn "  - $NVIM_STATE_DIR"
    warn "  - $NVIM_CACHE_DIR"
    read -r -p "Proceed? [y/N] " ans
    case "$ans" in
        y|Y) ;;
        *) die "Aborted";;
    esac
    rm -rf "$NVIM_CONFIG_DIR" "$NVIM_DATA_DIR" "$NVIM_STATE_DIR" "$NVIM_CACHE_DIR"
    ok "Neovim user data removed (Neovim binary itself untouched)."
}

usage() {
    cat <<EOF
Usage: $0 [OPTION]

Options:
  --config      Only (re)write the starter config (do not install packages)
  --uninstall   Remove Neovim user config/data/cache (keeps the binary)
  --dry-run     Print commands without executing them
  --help, -h    Show this help
  (none)        Full install: deps + Neovim + LSPs + config + plugins
EOF
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
    local mode="full"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --config)    mode="config";;
            --uninstall) mode="uninstall";;
            --dry-run)   DRY_RUN=1;;
            --help|-h)   usage; exit 0;;
            *) die "Unknown option: $1 (try --help)";;
        esac
        shift
    done

    : > "$LOG_FILE"
    log "Log file: $LOG_FILE"

    case "$mode" in
        uninstall)
            check_macos
            uninstall
            ;;
        config)
            check_macos
            write_config
            bootstrap_plugins
            print_summary
            ;;
        full)
            check_macos
            ensure_xcode_cli
            ensure_homebrew
            install_neovim
            install_core_deps
            install_language_servers
            install_formatters_linters
            install_treesitter_parsers
            write_config
            bootstrap_plugins
            print_summary
            ;;
    esac
}

main "$@"
