local ktlint = vim.fs.joinpath(vim.fn.stdpath("config"), "bin", "ktlint-with-java")

local function kotlin_main_class()
  local filename = vim.fn.substitute(vim.fn.expand("%:t:r"), "[^[:alnum:]_]", "_", "g")
  local class = filename:gsub("^%l", string.upper) .. "Kt"
  local namespace = ""
  local tree = vim.treesitter.get_parser(0, "kotlin"):parse()[1]
  local query = vim.treesitter.query.parse("kotlin", [[
    (package_header (identifier) @package)
    ((file_annotation (constructor_invocation
      (user_type) @_type
      (value_arguments (value_argument (string_literal (string_content) @class)))))
      (#any-of? @_type "JvmName" "kotlin.jvm.JvmName"))
  ]])
  for id, node in query:iter_captures(tree:root(), 0) do
    if query.captures[id] == "package" then
      namespace = vim.treesitter.get_node_text(node, 0):gsub("[`%s]", "") .. "."
    elseif query.captures[id] == "class" then
      class = vim.treesitter.get_node_text(node, 0)
    end
  end
  return namespace .. class
end

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        cssls = {},
        -- Godot serves GDScript from the running editor for the current project.
        gdscript = { mason = false, root_markers = { "project.godot" }, workspace_required = true },
        kotlin_language_server = { enabled = false },
        kotlin_lsp = {},
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "css", "gdscript", "gdshader", "groovy", "make", "scss" } },
  },
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(function(tool)
        return tool ~= "php-cs-fixer"
      end, opts.ensure_installed)
      table.insert(opts.ensure_installed, "phpcbf")
    end,
  },
  {
    "stevearc/conform.nvim",
    opts = function(_, opts)
      opts.formatters_by_ft.php = { "phpcbf" }
      opts.formatters.ktlint = { command = ktlint }
    end,
  },
  {
    "mfussenegger/nvim-lint",
    opts = { linters = { ktlint = { cmd = ktlint } } },
  },
  {
    "jay-babu/mason-nvim-dap.nvim",
    opts = { handlers = { kotlin = function() end } },
  },
  {
    "mfussenegger/nvim-dap",
    opts = function()
      local dap = require("dap")
      local adapter = dap.adapters.kotlin
      dap.adapters.kotlin = function(resolve, config)
        local tools_jdk = vim.env.PURPLEKNIGHT_JAVA_HOME
        if config.request == "attach" and tools_jdk and vim.fn.executable(tools_jdk .. "/bin/java") == 1 then
          local args = { "JAVA_HOME=" .. tools_jdk, adapter.command }
          vim.list_extend(args, adapter.args or {})
          resolve(vim.tbl_extend("force", adapter, { command = "/usr/bin/env", args = args }))
          return
        end
        if config.request == "launch" then
          local home = vim.env.JAVA_HOME
          local java = home and home ~= "" and home .. "/bin/java" or "java"
          local result = vim.system({ java, "-version" }, { text = true }):wait()
          local version = (result.stderr or ""):match('version "(.-)"')
          local major = version and tonumber(version:gsub("^1%.", ""):match("^%d+"))
          if major and major < 11 then
            vim.notify("Java " .. major .. ": start Maven or Gradle in debug mode on port 5005, then choose Attach to project JVM.", vim.log.levels.WARN)
            return
          end
        end
        resolve(adapter)
      end
      local function module_root()
        local markers = { "pom.xml", "build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts" }
        return vim.fs.root(0, { markers }) or vim.fn.getcwd()
      end
      for _, config in ipairs(dap.configurations.kotlin) do
        config.projectRoot = module_root
        if config.name == "This file" and config.request == "launch" then
          config.name = "Top-level main in this Kotlin file"
          config.mainClass = kotlin_main_class
        elseif config.request == "attach" then
          config.name = "Attach to project JVM (Maven/Gradle, port 5005)"
        end
      end
    end,
  },
}
