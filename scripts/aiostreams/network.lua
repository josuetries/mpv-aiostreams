local mp = require "mp"
local utils = require "mp.utils"
local catalog = require "catalog"
local M = {}
local jobs = {}
local system = utils.join_path(os.getenv("SystemRoot") or "C:\\Windows", "System32")
M.windows = mp.get_property("platform") == "windows" or package.config:sub(1, 1) == "\\"
local helper = utils.join_path(mp.get_script_directory(), M.windows and "request.ps1" or "request.py")
local curl = M.windows and utils.join_path(system, "curl.exe") or "curl"
local cinemeta = "https://v3-cinemeta.strem.io"

function M.cancel()
    local pending = jobs
    jobs = {}
    for job in pairs(pending) do mp.abort_async_command(job) end
end

local function start(args, callback, env)
    local job
    job = mp.command_native_async({
        name = "subprocess", args = args, playback_only = false, env = env,
        capture_stdout = true, capture_stderr = true, capture_size = 17 * 1024^2,
    }, function(success, result)
        if not jobs[job] then return end
        jobs[job] = nil
        if not success or not result then callback(-1, ""); return end
        callback(result.status, result.stdout or "")
    end)
    jobs[job] = true
end

local function public_get(path, callback)
    start({curl, "--disable", "--silent", "--fail", "--compressed",
           "--max-time", "18", "--connect-timeout", "8", "--max-filesize", "16000000",
           "--proto", "=https", "--url", cinemeta .. path},
        function(code, raw)
            local obj = code == 0 and utils.parse_json(raw)
            callback(type(obj) == "table" and obj or {})
        end)
end

function M.titles(query, callback)
    local pending, lists, failed = 2, {}, 0
    local function fetch(kind)
        public_get("/catalog/" .. kind .. "/top/search=" .. catalog.encode(query) .. ".json",
            function(obj)
                if type(obj.metas) ~= "table" then failed = failed + 1 end
                lists[kind] = type(obj.metas) == "table" and obj.metas or {}
                pending = pending - 1
                if pending == 0 then
                    callback(catalog.titles(query, lists.movie, lists.series), failed)
                end
            end)
    end
    fetch("movie")
    fetch("series")
end

function M.seasons(show, callback)
    public_get("/meta/series/" .. catalog.encode(show.id) .. ".json", function(response)
        callback(catalog.seasons(show, response.meta))
    end)
end

local function request(args, callback, env)
    local command = M.windows and {utils.join_path(system, "WindowsPowerShell\\v1.0\\powershell.exe"),
                     "-NoLogo", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                     "-File", helper} or {"python3", "-I", helper}
    for _, arg in ipairs(args) do command[#command + 1] = arg end
    start(command, callback, env)
end

function M.login(server, uuid, password, callback)
    -- Windows mpv may not pass stdin_data. Set the login only for this short-lived
    -- helper, without putting credentials in the command line or a temporary file.
    local env = {"MPV_AIO_LOGIN=" .. uuid .. ":" .. password, "MPV_AIO_SERVER=" .. server}
    for _, key in ipairs({"SystemRoot", "SystemDrive", "WINDIR", "PATH", "TEMP", "TMP",
                          "APPDATA", "LOCALAPPDATA", "USERPROFILE", "ProgramFiles", "ProgramData",
                          "HOME", "LANG", "LC_ALL"}) do
        local value = os.getenv(key)
        if value then env[#env + 1] = key .. "=" .. value end
    end
    request({"-SaveLogin"}, callback, env)
end

function M.streams(kind, id, callback)
    request({"-Type", kind, "-Id", id}, function(code, raw)
        if code == -1 or code == -3 or code == 127 then
            callback(nil, "Missing helper", M.windows and "Check Windows PowerShell." or "Check that python3 is on mpv's PATH.")
            return
        end
        if code == 10 then
            callback(nil, "Sign in to AIOStreams", "Use the UUID and password for your profile.", true)
            return
        end
        if code ~= 0 then
            callback(nil, "Could not contact AIOStreams", "Check your connection and try again.")
            return
        end
        local status, body = raw:match("^(%d%d%d)%s+(.*)$")
        local obj = body and utils.parse_json(body)
        if status ~= "200" or type(obj) ~= "table" or obj.success == false
            or type(obj.data) ~= "table" or type(obj.data.results) ~= "table" then
            callback(nil, catalog.failure(tonumber(status), obj))
            return
        end
        local streams = catalog.streams(obj.data)
        if #streams == 0 then
            local hint = "Try a different title or check your AIOStreams sources."
            if type(obj.data.errors) == "table" and #obj.data.errors > 0 then
                hint = "Some sources reported errors. Check your profile or try again."
            end
            callback(nil, "No streams found", hint)
            return
        end
        callback(streams)
    end)
end

return M
