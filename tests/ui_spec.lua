---@diagnostic disable: need-check-nil
local utils = require("tests.utils")
local constants = require("bufferline.constants")
local MockBuffer = utils.MockBuffer

---@param name string
---@param attr "fg" | "bg"
---@return string?
local function hl_color(name, attr)
  local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
  return hl[attr or "fg"] and ("#%06x"):format(hl[attr or "fg"]) or nil
end

---@param name string
---@return string?
local function hl_fg(name) return hl_color(name, "fg") end

describe("UI Tests", function()
  local ui ---@module 'bufferline.ui'
  local config ---@module 'bufferline.config'
  local state ---@module 'bufferline.state'

  before_each(function()
    ui = utils.reload("bufferline.ui")
    config = utils.reload("bufferline.config")
    state = utils.reload("bufferline.state")
  end)

  describe("Render tabline", function()
    it("should convert a list of segments to a tabline string", function()
      local components = {
        { text = "|", highlight = "BufferlineIndicatorSelected" },
        { text = " ", highlight = "BufferlineSelected" },
        {
          text = "buffer.txt",
          highlight = "BufferlineSelected",
          attr = { extends = { { id = "example" } } },
        },
        ui.set_id({ text = " ", highlight = "BufferlineExample" }, "example"),
        { text = "x", highlight = "BufferlineCloseButton" },
      }
      local str = ui.to_tabline_str(components)
      assert.equal(
        "%#BufferlineIndicatorSelected#|%#BufferlineSelected# %#BufferlineSelected#buffer.txt%#BufferlineSelected# %#BufferlineCloseButton#x",
        str
      )
    end)

    it("should not render an indicator if the style is underline", function()
      config.setup({ options = { indicator = { style = "underline" } } })
      config.apply()
      local result = ui.add_indicator({ tab = MockBuffer:new({}), highlights = {} })
      assert.is_truthy(result)
      assert.is_equal(result.text, " ")
    end)

    it("should render an indicator if the style is icon", function()
      config.setup({ highlights = { indicator_selected = { hl_group = "IndicatorSelected" } } })
      config.apply()
      local result = ui.add_indicator({ tab = MockBuffer:new({}), highlights = {} })
      assert.is_truthy(result)
      assert.is_equal(result.text, constants.indicator)
    end)

    it("should not truncate the tab name if disabled", function()
      config.setup({ options = { truncate_names = false } })
      config.apply()
      local segment = ui.get_name({
        tab = { name = "a_very_very_very_very_long_name_that_i_use.js", icon = "x" },
        current_highlights = {},
      })
      assert.is_equal(segment.text, "a_very_very_very_very_long_name_that_i_use.js")
    end)

    it("should truncate the tab name if enabled", function()
      config.setup({ options = { truncate_names = true } })
      config.apply()
      local segment = ui.get_name({
        tab = { name = "a_very_very_very_very_long_name_that_i_use.js", icon = "x" },
        current_highlights = {},
      })
      assert.is_equal(segment.text, "a_very_very_very_…")
    end)
  end)

  describe("Hover events - ", function()
    it("should set the state with on hover of a tab", function()
      config.setup({ options = { hover = { reveal = { "close" } } } })
      config.apply()
      state.set({
        visible_components = {
          {
            id = 1,
            name = "file-1.text",
            length = 10,
          },
          {
            id = 2,
            name = "file-2.text",
            length = 15,
          },
        },
      })
      ui.on_hover_over(0, { cursor_pos = 12 })
      assert.is_truthy(state.hovered)
      assert.equal(state.hovered.id, 2)
    end)

    it("should remove the hovered item on mouse out", function()
      config.setup({ options = { hover = { reveal = { "close" } } } })
      config.apply()
      state.set({
        visible_components = {
          {
            id = 1,
            name = "file-1.text",
            length = 10,
          },
          {
            id = 2,
            name = "file-2.text",
            length = 15,
          },
        },
        hovered = {
          id = 2,
          name = "file-2.text",
          length = 15,
        },
      })
      ui.on_hover_out()
      assert.is_falsy(state.hovered)
    end)

    it("should blend the left cap of the first tab into the bar background", function()
      config.setup({ options = { separator_style = "slope" } })
      config.apply()
      local items = {
        ui.element({}, MockBuffer:new({ id = 1, name = "a.lua", _is_current = true })),
        ui.element({}, MockBuffer:new({ id = 2, name = "b.lua", _is_visible = true })),
      }
      state.set({ visible_components = items })
      local data = ui.tabline(items, {})
      -- nothing precedes the first tab: its cap is painted with the fill colour
      -- instead of the separator colour, so it reads as the tab's own edge
      local cap = data.segments[1][1]
      assert.is_truthy(cap.highlight:find("Edge", 1, true))
      assert.are.equal(config.highlights.fill.bg, hl_fg(cap.highlight))
      -- every later tab keeps the regular separator as the boundary
      local second = data.segments[2][1]
      assert.is_nil(second.highlight:find("Edge", 1, true))
    end)

    it("should blend the right cap of the last tab into the bar background", function()
      config.setup({ options = { separator_style = "slope" } })
      config.apply()
      local items = {
        ui.element({}, MockBuffer:new({ id = 1, name = "a.lua", _is_current = true })),
        ui.element({}, MockBuffer:new({ id = 2, name = "b.lua", _is_visible = true })),
      }
      state.set({ visible_components = items })
      local data = ui.tabline(items, {})
      -- the first tab keeps its right cap as the boundary with its neighbour
      assert.is_nil(data.segments[1][#data.segments[1]].highlight:find("Edge", 1, true))
      -- nothing follows the last tab, so its cap blends into the fill
      local cap = data.segments[2][#data.segments[2]]
      assert.is_truthy(cap.highlight:find("Edge", 1, true))
      assert.are.equal(config.highlights.fill.bg, hl_fg(cap.highlight))
    end)

    it("should blend the edge caps into an offset area", function()
      config.setup({ options = { separator_style = "slope" } })
      config.apply()
      local offset = require("bufferline.offset")
      local get = offset.get
      -- a sidebar is a background block: the cap has to be painted with the
      -- sidebar's colour, which is what `offset.get()` reports
      offset.get = function()
        return {
          left = "%#Directory#  ",
          left_size = 2,
          left_bg = "#123456",
          right = "%#Directory#  ",
          right_size = 2,
          right_bg = "#654321",
          total_size = 4,
        }
      end
      local items = {
        ui.element({}, MockBuffer:new({ id = 1, name = "a.lua", _is_current = true })),
        ui.element({}, MockBuffer:new({ id = 2, name = "b.lua", _is_visible = true })),
      }
      state.set({ visible_components = items })
      local ok, data = pcall(ui.tabline, items, {})
      offset.get = get
      assert.is_true(ok)
      assert.are.equal("#123456", hl_fg(data.segments[1][1].highlight))
      assert.are.equal("#654321", hl_fg(data.segments[2][#data.segments[2]].highlight))
    end)

    it("should not render a close icon if not hovered", function()
      config.setup({ options = { hover = { enabled = true, reveal = { "close" } } } })
      config.apply()
      local buf = MockBuffer:new({ id = 1, name = "file.txt", _is_current = false })
      local el = ui.element({}, buf)
      local segment = ui.to_tabline_str(el:component(1))
      assert.is_falsy(segment:match(config.options.buffer_close_icon))
    end)

    it("should render a close icon if hovered", function()
      config.setup({ options = { hover = { enabled = true, reveal = { "close" } } } })
      config.apply()
      local buf1 = MockBuffer:new({ id = 1, name = "file.txt", length = 10, _is_current = true })
      local buf2 = MockBuffer:new({
        id = 2,
        name = "next.txt",
        length = 10,
        _is_current = false,
        _is_visible = true,
      })
      state.set({ visible_components = { buf1, buf2 } })
      ui.on_hover_over(0, { cursor_pos = 5 })
      assert.equal(state.hovered, buf1)
      local b1 = ui.element({}, buf1)
      local b2 = ui.element({}, buf2)
      local s1 = ui.to_tabline_str(b1:component(1))
      assert.is_truthy(s1:match(config.options.buffer_close_icon))
      local s2 = ui.to_tabline_str(b2:component(1))
      assert.is_falsy(s2:match(config.options.buffer_close_icon))
    end)
  end)
end)
