local utils = require("tests.utils")

describe("Tabpage indicators - ", function()
  vim.opt.termguicolors = true

  local tabpages ---@module "bufferline.tabpages"
  local config ---@module "bufferline.config"

  before_each(function()
    vim.cmd("silent! tabonly")
    config = utils.reload("bufferline.config")
    tabpages = utils.reload("bufferline.tabpages")
  end)

  after_each(function() vim.cmd("silent! tabonly") end)

  it("should render plain numbers without separator caps", function()
    config.setup({ options = { separator_style = "slope", show_tab_indicators = true } })
    config.apply()
    vim.cmd("tabnew")
    local items = tabpages.get()
    assert.are.equal(2, #items)
    for _, item in ipairs(items) do
      -- a single segment: the name, with no slanted cap wrapped around it
      assert.are.equal(1, #item.component)
      assert.is_truthy(item.component[1].text:match("^%s*%d+%s*$"))
    end
  end)

  it("should draw the configured separator between the indicators", function()
    config.setup({ options = { tab_indicator = { separator = "·" } } })
    config.apply()
    vim.cmd("tabnew")
    local items = tabpages.get()
    assert.are.equal(3, #items)
    assert.are.equal("·", items[2].component[1].text)
  end)

  it("should append the current/total count when asked", function()
    config.setup({ options = { tab_indicator = { show_total = true } } })
    config.apply()
    vim.cmd("tabnew")
    local items = tabpages.get()
    assert.is_truthy(items[#items].component[1].text:match("2/2"))
  end)

  it("should blend the indicators into the bar in the minimal style", function()
    config.setup({ options = { tab_indicator = { style = "minimal" } } })
    config.apply()
    assert.are.equal(config.highlights.fill.bg, config.highlights.tab_selected.bg)
  end)

  it("should paint the focused tab in the block style", function()
    config.setup({ options = { tab_indicator = { style = "block" } } })
    config.apply()
    assert.are_not.equal(config.highlights.fill.bg, config.highlights.tab_selected.bg)
  end)
end)
