vim.o.shell = "fish"
-- Over SSH, copy to the local clipboard with OSC 52. The terminal must support it.
-- LazyVim leaves the clipboard option empty over SSH, so set it here.
-- Paste uses the terminal paste shortcut, because most terminals block OSC 52 reads.
vim.opt.clipboard = "unnamedplus"
if vim.env.SSH_TTY then
  local osc52 = require("vim.ui.clipboard.osc52")
  local function paste()
    return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
  end
  vim.g.clipboard = {
    name = "OSC 52",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end

-- Setup LazyVim
require("lazy").setup({
  spec = {
    -- add LazyVim and import its plugins
    { "LazyVim/LazyVim", import = "lazyvim.plugins" },
    -- LazyVim extras
    { import = "lazyvim.plugins.extras.util.octo" },
    {
      "pwntester/octo.nvim",
      keys = {
        {
          "<leader>gv",
          "<cmd>Octo search is:pr is:open review-requested:@me<CR>",
          desc = "PRs Awaiting My Review (Octo)",
        },
      },
      opts = function(_, opts)
        opts.default_to_projects_v2 = false
        -- Auto-detect GitHub Enterprise host from git origin so octo strips github.com-only GraphQL fields.
        local remote = vim.fn.systemlist({ "git", "remote", "get-url", "origin" })[1] or ""
        local host = remote:match("^[^@]+@([^:/]+)") or remote:match("^https?://([^/]+)")
        if host and host ~= "" and host ~= "github.com" then
          opts.github_hostname = host
        end
      end,
    },
    -- Load custom plugins from lua/plugins/*.lua
    -- Your custom plugin configs override or extend LazyVim defaults
    { import = "plugins" },
    -- Disable nil_ls and configure nixd for Nix files
    {
      "neovim/nvim-lspconfig",
      opts = {
        servers = {
          nil_ls = {
            enabled = false,
          },
          nixd = {
            enabled = true,
          },
        },
      },
    },
  },
  defaults = {},
  install = { colorscheme = { "tokyonight", "habamax" } },
  checker = {},
  performance = {
    rtp = {
      -- disable some rtp plugins
      disabled_plugins = {
        "gzip",
        -- "matchit",
        -- "matchparen",
        -- "netrwPlugin",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
      },
    },
  },
})
