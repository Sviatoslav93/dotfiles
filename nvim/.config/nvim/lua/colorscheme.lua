-- Kanagawa Dragon/Lotus that follows the terminal (and so GNOME's light/dark
-- mode).
--
-- Nvim's built-in 'background' detection removes itself if anything sets
-- 'background' during startup (colorschemes do), so instead we read the
-- terminal's OSC 11 background-colour replies ourselves and pick the variant.
-- Nvim 0.11 doesn't subscribe to DEC 2031 theme-change notifications, so the
-- query is re-sent on FocusGained: toggle the GNOME theme, come back, it flips.

local themes = { dark = "kanagawa-dragon", light = "kanagawa-lotus" }

-- Kanagawa sets g:colors_name to plain "kanagawa" for every variant and leaves
-- 'background' alone, so track the applied variant here and set 'background'
-- ourselves (other plugins read it).
local current

local function apply(bg)
  if current == bg then
    return
  end
  current = bg
  vim.o.background = bg
  if not pcall(vim.cmd.colorscheme, themes[bg]) then
    -- Plugin missing: Nvim's built-in default scheme also follows 'background'.
    if vim.g.colors_name ~= "default" then
      pcall(vim.cmd.colorscheme, "default")
    end
  end
end

local group = vim.api.nvim_create_augroup("SystemTheme", { clear = true })

-- Main editor uses the terminal background; floats keep the theme's own
-- (opaque) NormalFloat/FloatBorder groups. Re-applied after every switch.
vim.api.nvim_create_autocmd("ColorScheme", {
  group = group,
  callback = function()
    vim.api.nvim_set_hl(0, "Normal", { bg = "none" })
  end,
})

-- Same parsing as Nvim's own detection ($VIMRUNTIME/lua/vim/_defaults.lua):
-- "ESC ] 11 ; rgb:RRRR/GGGG/BBBB" (or rgba:...), 1-4 hex digits per channel.
local function channel(hex)
  return tonumber(hex, 16) / tonumber(string.rep("f", #hex), 16)
end

vim.api.nvim_create_autocmd("TermResponse", {
  group = group,
  nested = true, -- let ColorScheme autocmds (lualine, the override above) run
  callback = function(args)
    local seq = type(args.data) == "table" and args.data.sequence or args.data
    if type(seq) ~= "string" then
      return
    end
    local r, g, b = seq:match("^\027%]11;rgba?:(%x%x?%x?%x?)/(%x%x?%x?%x?)/(%x%x?%x?%x?)")
    if not r then
      return
    end
    local luminance = 0.299 * channel(r) + 0.587 * channel(g) + 0.114 * channel(b)
    apply(luminance < 0.5 and "dark" or "light")
  end,
})

vim.api.nvim_create_autocmd("FocusGained", {
  group = group,
  callback = function()
    if #vim.api.nvim_list_uis() > 0 then
      io.stdout:write("\027]11;?\007")
    end
  end,
})

-- Until the terminal replies (Nvim queries OSC 11 itself at startup), start
-- from the current 'background' (defaults to dark).
apply(vim.o.background == "light" and "light" or "dark")
vim.api.nvim_set_hl(0, "Normal", { bg = "none" })
