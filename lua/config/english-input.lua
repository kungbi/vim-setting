if vim.fn.has("mac") == 0 then
  return
end

-- Use macOS Text Input Sources directly so switching never waits on a shell.
local function setup()
  local ffi = require("ffi")
  ffi.cdef([[
    const void *CFStringCreateWithCString(const void *, const char *, unsigned int);
    void CFRelease(const void *);
    void *TISCopyInputSourceForLanguage(const void *);
    int TISSelectInputSource(void *);
  ]])
  local cf = ffi.load("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation")
  local carbon = ffi.load("/System/Library/Frameworks/Carbon.framework/Carbon")
  local utf8 = 0x08000100 -- kCFStringEncodingUTF8
  local en = ffi.gc(cf.CFStringCreateWithCString(nil, "en", utf8), cf.CFRelease)

  local function select_english()
    local source = carbon.TISCopyInputSourceForLanguage(en)
    if source == nil then
      vim.notify_once("macOS 키보드 설정에서 영어 입력기(ABC)를 추가해 주세요.", vim.log.levels.WARN)
      return
    end
    local status = carbon.TISSelectInputSource(source)
    cf.CFRelease(source)
    if status ~= 0 then
      vim.notify_once("영어 입력기로 전환하지 못했습니다. 오류 코드 " .. status, vim.log.levels.WARN)
    end
  end

  select_english()
  vim.api.nvim_create_autocmd({ "FocusGained", "InsertLeave" }, {
    group = "auto_english_input",
    callback = function(event)
      if event.event == "InsertLeave" or vim.fn.mode() == "n" then
        select_english()
      end
    end,
  })
end

-- UIEnter runs for both the dashboard and direct file opens, but not headless jobs.
vim.api.nvim_create_autocmd("UIEnter", {
  group = vim.api.nvim_create_augroup("auto_english_input", { clear = true }),
  once = true,
  callback = function()
    local ok, err = pcall(setup)
    if not ok then
      vim.notify(
        "영어 입력기 자동 전환을 시작하지 못했습니다. " .. tostring(err),
        vim.log.levels.WARN
      )
    end
  end,
})
