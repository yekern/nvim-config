return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    -- flavour = "auto", -- latte, frappe, macchiato, mocha
    opts = { flavour = "frappe", transparent_background = true,integrations = {
        cmp = true,
        gitsigns = true,
        nvimtree = true
      }
    },
    config = function(_, opts)
      require("catppuccin").setup(opts)
      vim.cmd.colorscheme("catppuccin")
    end,
  },
}
