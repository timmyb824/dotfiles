-- https://www.npmjs.com/package/@github/copilot-language-server
-- Copied from nvim-lspconfig lsp/copilot.lua (our pinned lspconfig predates it).
-- Provides :LspCopilotSignIn / :LspCopilotSignOut on attach.

---@param bufnr integer,
---@param client vim.lsp.Client
local function sign_in(bufnr, client)
  client:request(
    ---@diagnostic disable-next-line: param-type-mismatch
    "signIn",
    vim.empty_dict(),
    function(err, result)
      if err then
        vim.notify(err.message, vim.log.levels.ERROR)
        return
      end
      if result.status == "AlreadySignedIn" then
        vim.notify("Already signed in as " .. result.user .. ".")
        return
      end

      if result.command then
        local code = result.userCode
        local uri = result.verificationUri or "https://github.com/login/device"
        pcall(vim.fn.setreg, "+", code)
        pcall(vim.fn.setreg, "*", code)
        -- Keep the code in :messages so it can be recovered later.
        vim.api.nvim_echo({ { ("Copilot sign-in: open %s and enter code %s"):format(uri, code) } }, true, {})
        -- Headless-friendly: show the code/URL in a blocking prompt (any device's browser works),
        -- then start the device flow, which polls GitHub until the code is entered.
        vim.fn.confirm(
          ("Open  %s\non any device and enter this code:\n\n    %s\n\nPress Enter here, then finish in the browser."):format(uri, code),
          "&OK"
        )
        client:exec_cmd(result.command, { bufnr = bufnr }, function(cmd_err, cmd_result)
          if cmd_err then
            vim.notify(cmd_err.message, vim.log.levels.ERROR)
            return
          end
          if cmd_result.status == "OK" then vim.notify("Signed in as " .. cmd_result.user .. ".") end
        end)
      end
    end
  )
end

---@param client vim.lsp.Client
local function sign_out(_, client)
  client:request(
    ---@diagnostic disable-next-line: param-type-mismatch
    "signOut",
    vim.empty_dict(),
    function(err, result)
      if err then
        vim.notify(err.message, vim.log.levels.ERROR)
        return
      end
      if result.status == "NotSignedIn" then vim.notify("Not signed in.") end
    end
  )
end

---@type vim.lsp.Config
return {
  cmd = {
    "copilot-language-server",
    "--stdio",
  },
  root_markers = { ".git" },
  init_options = {
    editorInfo = {
      name = "Neovim",
      version = tostring(vim.version()),
    },
    editorPluginInfo = {
      name = "Neovim",
      version = tostring(vim.version()),
    },
  },
  settings = {
    telemetry = {
      telemetryLevel = "off",
    },
  },
  on_attach = function(client, bufnr)
    vim.api.nvim_buf_create_user_command(bufnr, "LspCopilotSignIn", function() sign_in(bufnr, client) end, { desc = "Sign in Copilot with GitHub" })
    vim.api.nvim_buf_create_user_command(bufnr, "LspCopilotSignOut", function() sign_out(bufnr, client) end, { desc = "Sign out Copilot with GitHub" })
    if client:supports_method(vim.lsp.protocol.Methods.textDocument_inlineCompletion, bufnr) then
      vim.lsp.inline_completion.enable(true, { bufnr = bufnr })
      vim.keymap.set("i", "<C-f>", vim.lsp.inline_completion.get, { desc = "LSP: accept inline completion", buffer = bufnr })
      vim.keymap.set("i", "<C-g>", vim.lsp.inline_completion.select, { desc = "LSP: next inline completion", buffer = bufnr })
    end
  end,
}
