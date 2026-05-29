plugin = {}

local PLUGIN_NAME = "AppMan"
local PLUGIN_VERSION = "0.1.0"
local REQUIRED_BINARY = "appman"
local APP_MANAGER_URL = "https://raw.githubusercontent.com/ivan-hc/AM/main/APP-MANAGER"
local BASE_COMMAND_ENV_PREFIX = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh"

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function lower(value)
    return string.lower(tostring(value or ""))
end

local function first_nonempty(...)
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if value ~= nil then
            local text = trim(value)
            if text ~= "" then
                return text
            end
        end
    end

    return nil
end

local function starts_with(value, prefix)
    return tostring(value or ""):sub(1, #prefix) == prefix
end

local function shell_quote(value)
    return "'" .. tostring(value or ""):gsub("'", "'\\''") .. "'"
end

local function join_path(...)
    local parts = { ... }
    local path = ""

    for _, part in ipairs(parts) do
        local text = tostring(part or "")
        if text ~= "" then
            if path == "" then
                path = text
            else
                path = path:gsub("/+$", "") .. "/" .. text:gsub("^/+", "")
            end
        end
    end

    return path
end

local function split_lines(value)
    local text = tostring(value or ""):gsub("\r\n", "\n")
    local lines = {}

    for line in (text .. "\n"):gmatch("(.-)\n") do
        local normalized = line:gsub("\r$", "")
        table.insert(lines, normalized)
    end

    return lines
end

local function split_pipe_fields(line)
    local fields = {}
    local input = tostring(line or "")
    local start_index = 1

    while true do
        local separator_index = string.find(input, "|", start_index, true)
        if separator_index == nil then
            table.insert(fields, trim(string.sub(input, start_index)))
            break
        end

        table.insert(fields, trim(string.sub(input, start_index, separator_index - 1)))
        start_index = separator_index + 1
    end

    return fields
end

local function get_field(value, key)
    if value == nil then
        return nil
    end

    local value_type = type(value)
    if value_type == "table" or value_type == "userdata" then
        local ok, field = pcall(function()
            return value[key]
        end)
        if ok then
            return field
        end
    end

    return nil
end

local function read_proc_environ_value(name)
    if os ~= nil and type(os.getenv) == "function" then
        local current = os.getenv(tostring(name or ""))
        if current ~= nil and current ~= "" then
            return trim(current)
        end
    end

    local handle = io.open("/proc/self/environ", "rb")
    if handle == nil then
        return nil
    end

    local payload = handle:read("*a")
    handle:close()
    if payload == nil or payload == "" then
        return nil
    end

    local prefix = tostring(name or "") .. "="
    for entry in tostring(payload):gmatch("[^%z]+") do
        if starts_with(entry, prefix) then
            return trim(entry:sub(#prefix + 1))
        end
    end

    return nil
end

local function emit_event(context, name, payload)
    if context == nil or context.events == nil then
        return
    end

    local fn = context.events[name]
    if type(fn) == "function" then
        fn(payload)
    end
end

local function begin_step(context, label)
    if context == nil or context.tx == nil then
        return
    end

    local fn = context.tx.begin_step
    if type(fn) == "function" then
        fn(label)
    end
end

local function tx_success(context)
    if context == nil or context.tx == nil then
        return
    end

    local fn = context.tx.success
    if type(fn) == "function" then
        fn()
    end
end

local function tx_failed(context, message)
    if context == nil or context.tx == nil then
        return
    end

    local fn = context.tx.failed
    if type(fn) == "function" then
        fn(message)
    end
end

local function log_warn(context, message)
    if context == nil or context.log == nil then
        return
    end

    local fn = context.log.warn
    if type(fn) == "function" then
        fn(message)
    end
end

local function normalize_run_result(first, second, third, fourth, fifth)
    if type(first) == "table" then
        return first
    end

    local result = {}

    local function merge_exec_like(value)
        local probes = {
            "success",
            "ok",
            "stdout",
            "stderr",
            "exitCode",
            "exit_code",
            "code",
            "status",
        }

        for _, key in ipairs(probes) do
            local ok, item = pcall(function()
                return value[key]
            end)
            if ok and item ~= nil and result[key] == nil then
                result[key] = item
            end
        end
    end

    local function merge_table(value)
        for key, item in pairs(value or {}) do
            result[key] = item
        end
    end

    local function apply_scalar(value)
        local value_type = type(value)
        if value_type == "table" then
            merge_table(value)
        elseif value_type == "userdata" then
            merge_exec_like(value)
        elseif value_type == "boolean" then
            if result.success == nil then
                result.success = value
            end
        elseif value_type == "number" then
            if result.exitCode == nil then
                result.exitCode = value
            end
        elseif value_type == "string" then
            if result.stdout == nil then
                result.stdout = value
            elseif result.stderr == nil then
                result.stderr = value
            end
        end
    end

    apply_scalar(first)
    apply_scalar(second)
    apply_scalar(third)
    apply_scalar(fourth)
    apply_scalar(fifth)

    if result.exitCode == nil then
        result.exitCode = result.exit_code or result.code or result.status
    end
    if result.success == nil and result.ok ~= nil then
        result.success = result.ok
    end
    if result.success == nil and result.exitCode ~= nil then
        result.success = result.exitCode == 0
    end

    return result
end

local function is_command_success(result)
    if type(result) ~= "table" then
        return false
    end

    if result.success or result.ok then
        return true
    end

    local exit_code = result.exitCode or result.exit_code or result.code or result.status
    return exit_code == 0
end

local function failed_result(message)
    return {
        success = false,
        exitCode = 1,
        stdout = "",
        stderr = trim(message),
    }
end

local function read_package_flags(package)
    local raw_flags = get_field(package, "flags")
    local flags = {}

    if type(raw_flags) == "table" or type(raw_flags) == "userdata" then
        local ok = pcall(function()
            for _, flag in ipairs(raw_flags) do
                local text = lower(trim(flag))
                if text ~= "" then
                    table.insert(flags, text)
                end
            end
        end)
        if ok then
            return flags
        end
    end

    return {}
end

local function package_has_flag(package, wanted)
    local flag_name = lower(trim(wanted))
    if flag_name == "" then
        return false
    end

    for _, flag in ipairs(read_package_flags(package)) do
        if flag == flag_name then
            return true
        end
    end

    return false
end

local run_command

local function fallback_appman_paths()
    local home = first_nonempty(read_proc_environ_value("HOME"), ".")
    local config_root = join_path(home, ".config")
    local cache_root = join_path(home, ".cache")
    local data_root = join_path(home, ".local", "share")
    local apps_root = join_path(home, "Applications")
    local xdg_cache_home = read_proc_environ_value("XDG_CACHE_HOME")
    local reqpack_cache_root = xdg_cache_home ~= nil and xdg_cache_home ~= ""
        and join_path(xdg_cache_home, "reqpack")
        or join_path(home, ".cache", "reqpack")

    return {
        home = home,
        configRoot = config_root,
        cacheRoot = cache_root,
        dataRoot = data_root,
        appsRoot = apps_root,
        appmanConfigDir = join_path(config_root, "appman"),
        appmanConfigPath = join_path(config_root, "appman", "appman-config"),
        bootstrapCacheDir = join_path(reqpack_cache_root, "plugins", "am"),
        bootstrapCliPath = join_path(reqpack_cache_root, "plugins", "am", "appman"),
    }
end

local function resolve_appman_paths(context)
    local result = run_command(
        context,
        "printf '%s\\n%s\\n' \"${HOME:-.}\" \"${XDG_CACHE_HOME:-${HOME:-.}/.cache}/reqpack\""
    )
    if not is_command_success(result) then
        return fallback_appman_paths()
    end

    local lines = split_lines(result.stdout)
    local home = first_nonempty(lines[1])
    local reqpack_cache_root = first_nonempty(lines[2])
    if home == nil or reqpack_cache_root == nil then
        return fallback_appman_paths()
    end

    local config_root = join_path(home, ".config")
    local cache_root = join_path(home, ".cache")
    local data_root = join_path(home, ".local", "share")

    return {
        home = home,
        configRoot = config_root,
        cacheRoot = cache_root,
        dataRoot = data_root,
        appsRoot = join_path(home, "Applications"),
        appmanConfigDir = join_path(config_root, "appman"),
        appmanConfigPath = join_path(config_root, "appman", "appman-config"),
        bootstrapCacheDir = join_path(reqpack_cache_root, "plugins", "am"),
        bootstrapCliPath = join_path(reqpack_cache_root, "plugins", "am", "appman"),
    }
end

local function build_command_env_prefix(paths)
    return BASE_COMMAND_ENV_PREFIX
        .. " XDG_CONFIG_HOME=" .. shell_quote(paths.configRoot)
        .. " XDG_CACHE_HOME=" .. shell_quote(paths.cacheRoot)
        .. " XDG_DATA_HOME=" .. shell_quote(paths.dataRoot)
        .. " HOME=" .. shell_quote(paths.home)
end

run_command = function(context, command)
    local first, second, third, fourth, fifth

    if context ~= nil and context.exec ~= nil and type(context.exec.run) == "function" then
        first, second, third, fourth, fifth = context.exec.run(command)
        return normalize_run_result(first, second, third, fourth, fifth)
    end

    first, second, third, fourth, fifth = reqpack.exec.run(command)
    return normalize_run_result(first, second, third, fourth, fifth)
end

local function command_exists(binary, context)
    local name = trim(binary)
    if name == "" then
        return false
    end

    return is_command_success(run_command(context, "command -v " .. shell_quote(name) .. " >/dev/null 2>&1"))
end

local function file_exists(context, path)
    return is_command_success(run_command(context, "test -f " .. shell_quote(path) .. " >/dev/null 2>&1"))
end

local function executable_exists(context, path)
    return is_command_success(run_command(context, "test -x " .. shell_quote(path) .. " >/dev/null 2>&1"))
end

local function ensure_appman_setup(context, paths)
    if file_exists(context, paths.appmanConfigPath) then
        return true
    end

    local result = run_command(
        context,
        "mkdir -p " .. shell_quote(paths.appmanConfigDir)
            .. " && mkdir -p " .. shell_quote(paths.appsRoot)
            .. " && printf '%s\\n' " .. shell_quote(paths.appsRoot) .. " > " .. shell_quote(paths.appmanConfigPath)
    )
    if not is_command_success(result) then
        return false, trim(result.stderr) ~= "" and trim(result.stderr) or "failed to write appman config"
    end

    return true
end

local function bootstrap_appman(context, paths)
    local bootstrap_command = nil
    if command_exists("wget", context) then
        bootstrap_command = "mkdir -p " .. shell_quote(paths.bootstrapCacheDir)
            .. " && wget -q " .. shell_quote(APP_MANAGER_URL)
            .. " -O " .. shell_quote(paths.bootstrapCliPath)
            .. " && chmod a+x " .. shell_quote(paths.bootstrapCliPath)
    elseif command_exists("curl", context) then
        bootstrap_command = "mkdir -p " .. shell_quote(paths.bootstrapCacheDir)
            .. " && curl -fsSL " .. shell_quote(APP_MANAGER_URL)
            .. " -o " .. shell_quote(paths.bootstrapCliPath)
            .. " && chmod a+x " .. shell_quote(paths.bootstrapCliPath)
    else
        return false, "appman bootstrap requires wget or curl"
    end

    local result = run_command(context, bootstrap_command)
    if not is_command_success(result) then
        return false, trim(result.stderr) ~= "" and trim(result.stderr) or "appman bootstrap failed"
    end

    return true
end

local function resolve_appman_cli(context, paths)
    if command_exists(REQUIRED_BINARY, context) then
        return shell_quote(REQUIRED_BINARY)
    end

    if executable_exists(context, paths.bootstrapCliPath) then
        return shell_quote(paths.bootstrapCliPath)
    end

    local ok, message = bootstrap_appman(context, paths)
    if not ok then
        return nil, message
    end

    return shell_quote(paths.bootstrapCliPath)
end

local function build_appman_command(paths, cli, arguments)
    return build_command_env_prefix(paths) .. " " .. cli .. " " .. trim(arguments)
end

local function invoke_appman(context, arguments)
    local paths = resolve_appman_paths(context)

    local ok, message = ensure_appman_setup(context, paths)
    if not ok then
        return failed_result(message)
    end

    local cli, cli_error = resolve_appman_cli(context, paths)
    if cli == nil then
        return failed_result(cli_error or "appman bootstrap failed")
    end

    if starts_with(trim(arguments), "printf '") then
        local piped_command = trim(arguments):gsub("|%s*$", "")
        local prefix, pipe_tail = piped_command:match("^(printf%s+'.-')%s*|%s*(.*)$")
        if prefix ~= nil and pipe_tail ~= nil and trim(pipe_tail) ~= "" then
            return run_command(context, prefix .. " | " .. build_appman_command(paths, cli, pipe_tail))
        end
    end

    return run_command(context, build_appman_command(paths, cli, arguments))
end

local function package_name(package)
    local name = get_field(package, "name")
    if name ~= nil then
        return trim(name)
    end

    return trim(package)
end

local function package_action(package)
    local action = get_field(package, "action")
    if type(action) == "number" then
        if action == 1 then
            return "install"
        end
        if action == 2 then
            return "remove"
        end
        if action == 3 then
            return "update"
        end
    end

    return lower(trim(action))
end

local function strip_ansi(value)
    return tostring(value or ""):gsub("\27%[[0-9;]*m", "")
end

local function normalize_display_name(value)
    return trim(tostring(value or ""):gsub("%*+$", ""))
end

local function non_empty(value)
    local text = trim(value)
    if text == "" or text == "-" then
        return nil
    end

    return text
end

local function make_package_id(name, version)
    local package_name_value = trim(name)
    local package_version_value = trim(version)
    if package_name_value == "" then
        return nil
    end
    if package_version_value == "" then
        return package_name_value
    end
    return package_name_value .. "@" .. package_version_value
end

local function join_description_lines(lines)
    local chunks = {}
    local current = {}

    for _, line in ipairs(lines or {}) do
        local text = trim(line)
        if text == "" then
            if #current > 0 then
                table.insert(chunks, table.concat(current, " "))
                current = {}
            end
        else
            table.insert(current, text)
        end
    end

    if #current > 0 then
        table.insert(chunks, table.concat(current, " "))
    end

    return table.concat(chunks, "\n\n")
end

local function first_paragraph(value)
    local text = trim(value)
    if text == "" then
        return nil
    end

    local paragraph = text:match("^([^\n]+)")
    return non_empty(paragraph or text)
end

local function empty_result(context, event_name)
    local items = {}
    emit_event(context, event_name, items)
    return items
end

local function parse_list_output(output)
    local items = {}

    for _, raw_line in ipairs(split_lines(strip_ansi(output))) do
        local line = trim(raw_line)
        if starts_with(line, "◆") then
            local fields = split_pipe_fields(line:gsub("^◆%s*", ""))
            local name = nil
            local version = nil
            local package_type = nil
            local repository = nil
            local size = nil

            if #fields >= 5 then
                name = normalize_display_name(fields[1])
                repository = trim(fields[2])
                version = trim(fields[3])
                package_type = trim(fields[4])
                size = non_empty(fields[5])
            elseif #fields >= 4 then
                name = normalize_display_name(fields[1])
                version = trim(fields[2])
                package_type = trim(fields[3])
                size = non_empty(fields[4])
            end

            if name ~= nil and name ~= "" and version ~= nil and version ~= "" and package_type ~= nil and package_type ~= "" then
                table.insert(items, {
                    system = "am",
                    name = name,
                    packageId = name,
                    version = version,
                    latestVersion = version,
                    status = "installed",
                    installed = true,
                    packageType = package_type,
                    repository = non_empty(repository),
                    size = size,
                    installedSize = size,
                    binaries = { name },
                })
            end
        end
    end

    return items
end

local function parse_search_output(output)
    local items = {}
    local lookup = {}
    local current = nil

    for _, raw_line in ipairs(split_lines(strip_ansi(output))) do
        local line = trim(raw_line)
        if line == "" then
            current = nil
        elseif starts_with(line, "Search results for ") or starts_with(line, "SEARCH RESULTS FOR ") then
            current = nil
        elseif starts_with(line, "No search results") then
            current = nil
        elseif starts_with(line, "◆") then
            local name, summary = line:gsub("^◆%s*", ""):match("^(.-)%s*:%s*(.*)$")
            if name ~= nil then
                local item_name = normalize_display_name(name)
                if item_name ~= "" then
                    current = lookup[item_name]
                    if current == nil then
                        current = {
                            system = "am",
                            name = item_name,
                            packageId = item_name,
                            summary = trim(summary),
                            status = "available",
                            installed = false,
                        }
                        lookup[item_name] = current
                        table.insert(items, current)
                    elseif trim(summary) ~= "" then
                        current.summary = trim(summary)
                    end
                end
            end
        elseif current ~= nil then
            current.summary = trim((trim(current.summary) ~= "" and (current.summary .. " ") or "") .. line)
        end
    end

    return items
end

local function parse_info_output(output)
    local item = {
        system = "am",
    }
    local description_lines = {}
    local source_pending = false
    local saw_invalid_message = false

    for _, raw_line in ipairs(split_lines(strip_ansi(output))) do
        local line = trim(raw_line)
        if line == "" then
            if #description_lines > 0 then
                table.insert(description_lines, "")
            end
        elseif line:find("not a valid package", 1, true) ~= nil or line:find("not available", 1, true) ~= nil then
            saw_invalid_message = true
        elseif starts_with(line, "PACKAGE:") then
            item.name = normalize_display_name(trim(line:sub(#"PACKAGE:" + 1)))
        elseif starts_with(line, "STATUS:") then
            local status_text = trim(line:sub(#"STATUS:" + 1))
            local normalized_status = lower(status_text)
            if starts_with(normalized_status, "installed") then
                item.installed = true
                item.status = "installed"
            else
                item.installed = false
                item.status = normalized_status ~= "" and normalized_status or status_text
            end
        elseif starts_with(line, "Installed version:") then
            item.version = trim(line:sub(#"Installed version:" + 1))
            item.latestVersion = item.version
            item.packageId = item.name
        elseif starts_with(line, "Disk usage:") then
            local disk_usage = non_empty(line:sub(#"Disk usage:" + 1))
            item.size = disk_usage
            item.installedSize = disk_usage
            source_pending = false
        elseif starts_with(line, "SOURCE:") then
            local source_value = trim(line:sub(#"SOURCE:" + 1))
            if source_value ~= "" then
                item.homepage = source_value
                item.sourceUrl = source_value
                source_pending = false
            else
                source_pending = true
            end
        elseif starts_with(line, "DATABASE:") then
            item.repository = non_empty(line:sub(#"DATABASE:" + 1))
            source_pending = false
        else
            if source_pending then
                item.homepage = line
                item.sourceUrl = line
                source_pending = false
            elseif item.name ~= nil then
                table.insert(description_lines, line)
            end
        end
    end

    local description = join_description_lines(description_lines)
    if description ~= "" then
        item.description = description
        item.summary = first_paragraph(description)
    end

    if saw_invalid_message or item.name == nil or trim(item.name) == "" then
        return nil
    end

    local normalized_status = lower(trim(item.status))
    if normalized_status:find("not a valid package", 1, true) ~= nil or normalized_status:find("not available", 1, true) ~= nil then
        return nil
    end

    if item.packageId == nil then
        item.packageId = item.name
    end

    if item.status == nil or trim(item.status) == "" then
        item.status = item.installed and "installed" or "available"
    end

    if item.binaries == nil or #item.binaries == 0 then
        item.binaries = { item.name }
    end

    return item
end

local function find_item_by_name(items, name)
    local wanted = trim(name)
    if wanted == "" then
        return nil
    end

    for _, item in ipairs(items or {}) do
        if trim(item.name) == wanted then
            return item
        end
    end

    return nil
end

local function query_list_items(context)
    local result = invoke_appman(context, "-f --byname")
    if not is_command_success(result) then
        log_warn(context, trim(result.stderr) ~= "" and trim(result.stderr) or "appman list query failed")
        return {}
    end

    return parse_list_output(result.stdout)
end

local function run_mutation(context, label, arguments, event_name, payload, failure_message)
    begin_step(context, label)

    local result = invoke_appman(context, arguments)
    if not is_command_success(result) then
        tx_failed(context, trim(result.stderr) ~= "" and trim(result.stderr) or trim(result.stdout) ~= "" and trim(result.stdout) or failure_message)
        return false
    end

    emit_event(context, event_name, payload)
    tx_success(context)
    return true
end

local function run_package_commands(context, step_label, packages, command_builder, success_event, failure_message)
    if packages == nil or #packages == 0 then
        return true
    end

    begin_step(context, step_label)
    for _, package in ipairs(packages) do
        local name = package_name(package)
        if name == "" then
            tx_failed(context, "appman package name missing")
            return false
        end

        local arguments, package_error = command_builder(context, package)
        if arguments == nil then
            tx_failed(context, trim(package_error) ~= "" and trim(package_error) or failure_message)
            return false
        end

        local result = invoke_appman(context, arguments)
        if not is_command_success(result) then
            tx_failed(context, trim(result.stderr) ~= "" and trim(result.stderr) or trim(result.stdout) ~= "" and trim(result.stdout) or failure_message)
            return false
        end
    end

    emit_event(context, success_event, packages)
    tx_success(context)
    return true
end

function plugin.getName()
    return PLUGIN_NAME
end

function plugin.getVersion()
    return PLUGIN_VERSION
end

function plugin.getRequirements()
    return {}
end

function plugin.getCategories()
    return { "User", "AppImage", "Wrapper" }
end

function plugin.getMissingPackages(packages)
    local missing = {}
    local installed_lookup = {}

    for _, item in ipairs(query_list_items(nil)) do
        installed_lookup[item.name] = item
    end

    for _, package in ipairs(packages or {}) do
        local name = package_name(package)
        local action = package_action(package)

        if name ~= "" then
            if action == "remove" then
                if installed_lookup[name] ~= nil then
                    table.insert(missing, package)
                end
            elseif action == "update" then
                if installed_lookup[name] ~= nil then
                    table.insert(missing, package)
                end
            elseif installed_lookup[name] == nil then
                table.insert(missing, package)
            end
        end
    end

    return missing
end

function plugin.install(context, packages)
    return run_package_commands(
        context,
        "install appman packages",
        packages,
        function(run_context, package)
            local name = package_name(package)
            if package_has_flag(package, "sandbox") then
                if not command_exists("aisap", run_context) and not command_exists("sas", run_context) then
                    return nil, "sandbox requires aisap or sas"
                end
                return "printf 'n\\n' | -i --sandbox " .. shell_quote(name)
            end

            return "-i " .. shell_quote(name)
        end,
        "installed",
        "appman install failed"
    )
end

function plugin.installLocal(context, path)
    local local_path = trim(path)
    begin_step(context, "install local appman script")

    if local_path == "" then
        tx_failed(context, "local package path missing")
        return false
    end

    local result = invoke_appman(context, "-i " .. shell_quote(local_path))
    if not is_command_success(result) then
        tx_failed(context, trim(result.stderr) ~= "" and trim(result.stderr) or trim(result.stdout) ~= "" and trim(result.stdout) or "appman local install failed")
        return false
    end

    emit_event(context, "installed", { path = local_path, localTarget = true })
    tx_success(context)
    return true
end

function plugin.remove(context, packages)
    return run_package_commands(
        context,
        "remove appman packages",
        packages,
        function(_, package)
            return "-R " .. shell_quote(package_name(package))
        end,
        "deleted",
        "appman remove failed"
    )
end

function plugin.update(context, packages)
    if packages == nil or #packages == 0 then
        return run_mutation(
            context,
            "update appman packages",
            "-u --apps",
            "updated",
            { scope = "apps" },
            "appman update failed"
        )
    end

    return run_package_commands(
        context,
        "update appman packages",
        packages,
        function(_, package)
            return "-u " .. shell_quote(package_name(package))
        end,
        "updated",
        "appman update failed"
    )
end

function plugin.list(context)
    local items = query_list_items(context)
    emit_event(context, "listed", items)
    return items
end

function plugin.outdated(context)
    return empty_result(context, "outdated")
end

function plugin.search(context, prompt)
    local query = trim(prompt)
    if query == "" then
        return empty_result(context, "searched")
    end

    local result = invoke_appman(context, "-q " .. shell_quote(query))
    if not is_command_success(result) then
        log_warn(context, trim(result.stderr) ~= "" and trim(result.stderr) or "appman search query failed")
        return empty_result(context, "searched")
    end

    local items = parse_search_output(result.stdout)
    emit_event(context, "searched", items)
    return items
end

function plugin.info(context, name)
    local query = trim(name)
    if query == "" then
        emit_event(context, "informed", {})
        return {}
    end

    local result = invoke_appman(context, "-a " .. shell_quote(query))
    if not is_command_success(result) then
        log_warn(context, trim(result.stderr) ~= "" and trim(result.stderr) or "appman info query failed")
        emit_event(context, "informed", {})
        return {}
    end

    local item = parse_info_output(result.stdout)
    if item == nil then
        emit_event(context, "informed", {})
        return {}
    end

    emit_event(context, "informed", item)
    return item
end

function plugin.resolvePackage(context, package)
    local name = package_name(package)
    if name == "" then
        return nil
    end

    local installed_item = find_item_by_name(query_list_items(context), name)
    if installed_item ~= nil then
        return installed_item
    end

    local search_item = find_item_by_name(plugin.search(context, name), name)
    if search_item ~= nil then
        return search_item
    end

    local info_item = plugin.info(context, name)
    if type(info_item) == "table" and trim(info_item.name) ~= "" then
        return info_item
    end

    return nil
end

function plugin.getSecurityMetadata()
    return {
        role = "package-manager",
        capabilities = { "exec", "network" },
        ecosystemScopes = { "appimage", "portable-app" },
        writeScopes = {
            { kind = "reqpack-cache", value = "" },
            { kind = "user-home-subpath", value = ".config/appman" },
            { kind = "user-home-subpath", value = ".cache/appman" },
            { kind = "user-home-subpath", value = ".local/share/AM" },
            { kind = "user-home-subpath", value = ".local/share/applications" },
            { kind = "user-home-subpath", value = ".local/share/icons" },
            { kind = "user-home-subpath", value = ".local/share/bash-completion" },
            { kind = "user-home-subpath", value = ".config/fish/completions" },
            { kind = "user-home-subpath", value = ".local/bin" },
            { kind = "user-home-subpath", value = "Applications" },
            { kind = "user-home-subpath", value = ".local/am-sandboxes" },
        },
        networkScopes = {
            { scheme = "https" },
        },
        privilegeLevel = "none",
        purlType = "generic",
    }
end

function plugin.init()
    return true
end

function plugin.shutdown()
    return true
end

return plugin
