local function on_install(result)
  if result.code ~= 0 then
    vim.notify(
      "ripgrep 설치 실패. 터미널에서 `brew install ripgrep`을 실행해 주세요.",
      vim.log.levels.WARN
    )
  elseif vim.fn.executable("rg") == 0 then
    vim.notify(
      "rg를 찾을 수 없습니다. Homebrew의 bin 경로를 PATH에 추가해 주세요.",
      vim.log.levels.WARN
    )
  else
    vim.notify("ripgrep 설치 완료. 이제 Space / 로 검색할 수 있습니다.")
  end
end

-- Keep headless runs free of Homebrew installs.
vim.api.nvim_create_autocmd("UIEnter", {
  once = true,
  desc = "Install ripgrep for project search if missing",
  callback = function()
    if vim.fn.executable("rg") == 1 then
      return
    end

    local brew = vim.fn.exepath("brew")
    if brew == "" then
      vim.notify(
        "Space / 검색에는 ripgrep(rg)이 필요합니다. 설치와 PATH를 확인해 주세요.",
        vim.log.levels.WARN
      )
      return
    end

    vim.notify("Space / 검색에 필요한 ripgrep을 설치하고 있습니다.")
    local env = { HOMEBREW_NO_AUTO_UPDATE = "1", HOMEBREW_NO_INSTALL_CLEANUP = "1" }
    vim.system({ brew, "install", "ripgrep" }, { env = env }, vim.schedule_wrap(on_install))
  end,
})
