# nvim config

Personal Neovim configuration based on [LazyVim](https://github.com/LazyVim/LazyVim).

## Requirements

- Neovim >= 0.12, built with LuaJIT; prefer a stable release. Locally verified with Neovim 0.12.1.
  The [locked nvim-treesitter revision](https://github.com/nvim-treesitter/nvim-treesitter/blob/4916d6592ede8c07973490d9322f187e07dfefac/README.md#requirements) requires Neovim 0.12 or later.
- Git
- [ripgrep](https://github.com/BurntSushi/ripgrep) (`rg`) for project search (`Space /`). Installed automatically with Homebrew when missing.
- [LazyGit](https://github.com/jesseduffield/lazygit) for the Git interface (`Space g g`)
- [Nerd Font v3](https://www.nerdfonts.com/) (for icons)
- Node.js (for LSP, Copilot)
- [luarocks](https://luarocks.org/) + magick (for image rendering)
- tmux with `allow-passthrough on` (for image rendering in tmux)

## Installation

Install Neovim and LazyGit before cloning this configuration. On macOS, run the following with [Homebrew](https://github.com/neovim/neovim/blob/master/INSTALL.md#homebrew-on-macos-or-linux).

```bash
brew install neovim lazygit
```

If you already have Neovim, run `brew install lazygit` and restart Neovim.
To update a Homebrew installation of Neovim, run `brew upgrade neovim`.

```bash
git clone https://github.com/kungbi/vim-setting ~/.config/nvim
nvim
```

When you open Neovim, it checks for `rg`. If missing, it runs `brew install ripgrep`
in the background. You can use `Space /` as soon as the installation finishes.
Headless runs skip this step. Without Homebrew, install `ripgrep` with your system
package manager. Check `:echo exepath('rg')` in Neovim to verify the executable path.

### English input on macOS

Neovim selects the system's English input source when the UI opens, when you
leave Insert mode, and when you return to Neovim in Normal mode. Switching
windows while typing in Insert mode preserves your input language. Enable an
English keyboard such as ABC in macOS settings. No extra utility is required.

### Sharing a Kotlin language server

Use `~/.config/nvim/kotlin-workspaces.json` to group independent Gradle builds
in the same Neovim session. Each key is a common parent directory. List the
Gradle project roots relative to that directory, including nested paths.

```json
{
  "~/code/backend": ["payments/api", "payments/worker", "accounts/auth"]
}
```

The directory where you run `nvim` determines which listed builds share a
server. With the example above, starting in `~/code/backend` or a parent
directory shares all three builds. Starting in `payments` shares only `api`
and `worker`. Starting in `payments/api` uses just that project.

The first Kotlin file in scope starts the shared server. Changing directories
with `:cd` leaves the scope unchanged. Files outside it, unlisted projects,
and groups with fewer than two available builds use their usual project roots.
Use separate keys for independent groups and list each project only once.
The file is local and ignored by Git.

Restart Neovim after changing the list. Open a Kotlin file in each project
and run `:checkhealth vim.lsp` to check the client IDs and roots.
While Kotlin imports projects, the statusline shows finished Gradle builds
such as `Gradle 2/19`. Failed builds count as finished and are flagged
separately. The counter disappears when import ends. Indexing can continue
afterward. Use `:KotlinBuildLog` to see the individual build messages.

### Check which Neovim starts

The shell chooses the executable before this configuration loads. Cloning this
repository does not change your shell's `PATH` or aliases. If multiple Neovim
installations exist, check the executable and version:

```bash
type -a nvim
nvim --version
```

For macOS/Homebrew users who want to select the Homebrew installation explicitly,
add these lines to `~/.zshrc` (or your shell's equivalent):

```bash
alias nvim="$(brew --prefix neovim)/bin/nvim"
alias vim='nvim'
alias vi='nvim'
```

Open a new terminal or run `source ~/.zshrc`, then check `nvim --version` again.
The Homebrew prefix is detected instead of assuming an Apple Silicon or Intel path.
Inside Neovim, `:echo v:progpath` shows the running executable and `:version` shows
its version. A `-dev` version identifies a development build.

## Plugins

### Editor

| Plugin | Description |
|--------|-------------|
| [neo-tree.nvim](https://github.com/nvim-neo-tree/neo-tree.nvim) | File explorer (`<leader>e`); single-child folder chains appear on one line |
| [snacks.nvim](https://github.com/folke/snacks.nvim) | Fuzzy file picker and project search |
| [oil.nvim](https://github.com/stevearc/oil.nvim) | File editing as a buffer |
| [blink.cmp](https://github.com/saghen/blink.cmp) | Completion engine |
| [vim-visual-multi](https://github.com/mg979/vim-visual-multi) | Multiple cursors |
| [mini.move](https://github.com/echasnovski/mini.move) | Move lines and blocks |
| [inc-rename.nvim](https://github.com/smjonas/inc-rename.nvim) | Incremental LSP rename preview |

### LSP / Language

| Plugin | Description |
|--------|-------------|
| [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig) | LSP configuration |
| [typescript-tools.nvim](https://github.com/pmizio/typescript-tools.nvim) | TypeScript/JavaScript LSP |
| [prisma.nvim](https://github.com/prisma/vim-prisma) | Prisma schema support |

### Testing

| Plugin | Description |
|--------|-------------|
| [neotest](https://github.com/nvim-neotest/neotest) + [neotest-jest](https://github.com/nvim-neotest/neotest-jest) | Test runner with Jest support |

### Git

| Plugin | Description |
|--------|-------------|
| [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim) | Git diff signs in gutter |
| [git-graph.nvim](https://github.com/isakbm/gitgraph.nvim) | Git graph viewer |

### UI

| Plugin | Description |
|--------|-------------|
| [catppuccin](https://github.com/catppuccin/nvim) | Colorscheme |
| [nvim-hlslens](https://github.com/kevinhwang91/nvim-hlslens) | Search count indicator |
| [nvim-scrollbar](https://github.com/petertriho/nvim-scrollbar) | Scrollbar with search markers |
| [image.nvim](https://github.com/3rd/image.nvim) | Image rendering (kitty backend) |
| [vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator) | Seamless tmux/nvim pane navigation |

## Key Mappings

### Project search

`Space /` searches for literal text by default. Type `Subscription.retrieve(`
directly. Press `Alt+r` in the search input to toggle regular expressions for
that search. The title shows `Regex` when regular expressions are enabled.

### Code navigation

When `gd`, `gD`, `gI`, `gy`, or `grr` opens a new file, `Ctrl+O` closes it
when you jump back to the original file. `Ctrl+I` reopens it at the previous
cursor position. Files already open, edited, pinned, or visible in another
window stay open. Jumps within one file work as usual.

### LazyGit

| Key | Action |
|-----|--------|
| `Space g g` | Open LazyGit at the Git repository root |
| `Space g G` | Open LazyGit in Neovim's current working directory |

LazyVim checks for `lazygit` at startup. If either shortcut shows an installation
hint, run `:echo exepath('lazygit')` in Neovim. An empty result means you need
to install LazyGit or add its directory to `PATH`, then restart Neovim.

### Code blocks

| Key | Action |
|-----|--------|
| `<leader>ut` | Toggle up to three lines of enclosing code at the top of the window |
| `<leader>ug` | Toggle colored indent guides and the thick line marking the current block |

### Multiple Cursors

| Key | Action |
|-----|--------|
| `<C-n>` | Select the word under the cursor; repeat to add the next occurrence |
| `n` / `N` | Add the next / previous occurrence while multiple selections are active |
| `\\A` | Select all occurrences (two backslashes, then uppercase `A`) |
| `c` | Replace the selected words together |
| `S)` / `S]` | Wrap each active selection in parentheses / brackets (also works for a single Visual selection) |
| `<Esc>` | Leave insert mode; press again to exit multiple selections |

Selecting an occurrence that is already selected keeps the current position.
The search count indicator (`nvim-hlslens`) is temporarily disabled during multiple
selections and restored on exit if it was previously enabled. These settings are
included in `lua/plugins/multicursor.lua`; they do not require shell aliases.

### File Explorer
| Key | Action |
|-----|--------|
| `<leader>e` | Toggle file explorer |
| `>` / `<` | Expand / shrink explorer width |

### Completion
| Key | Action |
|-----|--------|
| `<Tab>` / `<S-Tab>` | Next / prev item |
| `<C-j>` / `<C-k>` | Next / prev item |
| `<CR>` | Accept |

### Test (Neotest)
| Key | Action |
|-----|--------|
| `<leader>tt` | Run nearest test |
| `<leader>tf` | Run current file |
| `<leader>ts` | Run test suite |
| `<leader>to` | Show test output |
| `<leader>tp` | Toggle output panel |
| `<leader>tS` | Toggle summary |

### Navigation (tmux)
| Key | Action |
|-----|--------|
| `<C-h/j/k/l>` | Move between nvim/tmux panes |

## LazyVim Extras

- `ai.copilot` — GitHub Copilot
- `editor.inc-rename` — Incremental rename
- `lang.python` — Python support
- `test.core` — Neotest integration
- `ui.treesitter-context` — Keep enclosing code visible while scrolling
- `util.dot` — Dotfile support
- `util.mini-hipatterns` — Highlight patterns
