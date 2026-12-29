-- AIOStreams for mpv
local mp = require "mp"
-- mpv loads both script roots when a user also has a copy beside mpv.exe.
if mp.get_script_name():match("^aiostreams%d+$") then
    mp.keep_running = false
    return
end
local options = require "mp.options"
local catalog = require "catalog"
local network = require "network"
local view = require "view"
local opt = {open = false, hint = true}
options.read_options(opt, "aiostreams")

local page, recent, old_ime, playing
local bindings = {}
local bind_keys, search, submit, streams

local function redraw()
    if page then
        view.draw(page, recent ~= nil)
    elseif opt.hint and mp.get_property_native("idle-active") then
        view.draw(nil)
    else
        view.hide()
    end
end

local spinner = mp.add_periodic_timer(1/24, redraw)
spinner:stop()
mp.observe_property("osd-dimensions", "native", redraw)
mp.observe_property("idle-active", "bool", redraw)

local function show(next_page)
    if page and page.secret then page.input = "" end
    network.cancel()
    spinner:stop()
    if next_page and not page then
        old_ime = mp.get_property_native("input-ime")
        if old_ime ~= nil then mp.set_property_native("input-ime", true) end
        bind_keys()
    end
    page = next_page
    if not page then
        for _, name in ipairs(bindings) do mp.remove_key_binding(name) end
        bindings = {}
        if old_ime ~= nil then mp.set_property_native("input-ime", old_ime) end
        redraw()
        return
    end
    if page.kind == "loading" then spinner:resume() end
    redraw()
end

local function back()
    if page then show(page.prev) end
end

local function loading(prev, heading, hint)
    show({kind = "loading", title = "AIOStreams", prev = prev, heading = heading,
          hint = hint or "Press Esc to cancel."})
end

local function notice(prev, heading, hint, action, callback)
    show({kind = "notice", title = "AIOStreams", prev = prev, heading = heading,
          hint = hint, action = action or "Go back", callback = callback or back})
end

local function menu(prev, kind, title, rows, select)
    local p = {kind = kind, title = title, rows = rows, visible = rows, prev = prev,
               index = 1, first = 1, input = "", cursor = 1, select = select}
    show(p)
    return p
end

local function move(to)
    if not page or not page.rows or #page.visible == 0 then return end
    page.index = math.min(#page.visible, math.max(1, to))
    redraw()
end

local function change(value, cursor)
    if not page or not page.input or #value > 512 then return end
    page.input, page.cursor = value, cursor or #value + 1
    if page.rows then
        page.visible = {}
        for _, item in ipairs(page.rows) do
            local line = (item.name .. " " .. item.detail .. " " .. item.tag .. " " .. (item.keywords or "")):lower()
            local match = true
            for term in value:lower():gmatch("%S+") do
                if not line:find(term, 1, true) then match = false; break end
            end
            if match then page.visible[#page.visible + 1] = item end
        end
        page.first, page.index = 1, math.min(1, #page.visible)
    end
    redraw()
end

local function insert(s)
    if not page or not page.input then return end
    s = s:gsub("%c", " ")
    local at = page.cursor
    change(page.input:sub(1, at - 1) .. s .. page.input:sub(at), at + #s)
end

-- All cursor offsets are byte indices at the start of a UTF-8 code point.
local function edit(key)
    if not page or not page.input then return end
    local at, value = page.cursor, page.input
    local before = value:sub(1, at - 1):find("[^\128-\191][\128-\191]*$") or 1
    local after = value:find("[^\128-\191]", at + 1) or #value + 1
    if key == "BS" then
        if value == "" and page.rows then back(); return end
        change(value:sub(1, before - 1) .. value:sub(at), before)
        return
    elseif key == "DEL" then
        change(value:sub(1, at - 1) .. value:sub(after), at)
        return
    elseif key == "LEFT" then page.cursor = before
    elseif key == "RIGHT" then page.cursor = after
    elseif key == "HOME" then page.cursor = 1
    elseif key == "END" then page.cursor = #value + 1 end
    redraw()
end

local function play(row, title)
    local source = page
    if not row.url then
        notice(source, "No direct playback link", "This result has no HTTP or HTTPS stream for mpv.", "Show streams")
        return
    end
    local result, err = mp.command_native({"loadfile", row.url, "replace", -1,
                                           catalog.play_options(row, title)})
    if err then
        notice(source, "Could not open this stream", "Choose a different source and try again.")
        return
    end
    playing = type(result) == "table" and result.playlist_entry_id or nil
    show(nil)
    mp.set_property_native("pause", false)
end

mp.register_event("end-file", function(e)
    if playing and e.playlist_entry_id == playing then
        playing = nil
        if e.reason == "error" and recent and not page then
            notice(recent, "Playback failed", "This stream could not be opened. Try another result.",
                   "Show streams", function() show(recent) end)
        end
    end
end)

local function account(prompt, done)
    local server = {kind = "server", title = "AIOStreams server", prev = prompt,
        input = "", cursor = 1, placeholder = "https://your-server.example", action = "Next",
        hint = "Enter your trusted server URL or full Search API endpoint."}
    server.callback = function()
        local endpoint = catalog.endpoint(server.input)
        if not endpoint then
            server.hint = "Use HTTPS. Leave out credentials and query parameters."
            redraw()
            return
        end
        local profile = {kind = "profile", title = "Sign in to AIOStreams", prev = server,
            input = "", cursor = 1, placeholder = "Profile UUID", action = "Next",
            hint = "Use the UUID from your AIOStreams profile."}
        profile.callback = function()
            local id = profile.input:match("^%s*(.-)%s*$")
            if not id:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") then
                profile.hint = "Enter the full 36-character UUID, including dashes."
                redraw()
                return
            end
            local password = {kind = "password", secret = true, prev = profile, title = "Sign in to AIOStreams",
                input = "", cursor = 1, placeholder = "Profile password", action = "Save",
                hint = network.windows and "Encrypted for this Windows account." or "Saved as text in a private file (mode 0600)."}
            password.callback = function()
                if password.input == "" then return end
                local value = password.input
                loading(profile, "Saving your login…", "Saving your server and sign-in details.")
                network.login(endpoint, id, value, function(code)
                    if code == 0 then recent = nil; done()
                    else notice(profile, "Could not save the login", "Check the server, profile details and helper installation.") end
                end)
            end
            show(password)
        end
        show(profile)
    end
    show(server)
end

streams = function(prev, kind, id, label)
    local function retry() streams(prev, kind, id, label) end
    local function login() account(page, retry) end
    loading(prev, "Finding streams…", label)
    network.streams(kind, id, function(rows, heading, hint, auth)
        if rows then
            recent = menu(prev, "streams", label, rows, function(row) play(row, label) end)
        elseif auth then notice(prev, heading, hint, "Sign in", login)
        else notice(prev, heading, hint, "Try again", retry) end
    end)
end

local function manual(prev, show_title, id)
    show({kind = "manual", title = show_title, id = id, prev = prev, input = "", cursor = 1,
          placeholder = "Season and episode", hint = "Enter S01E02 or 1:2 for season 1, episode 2."})
end

local function choose_title(row)
    local prev = page
    if row.kind == "movie" then
        streams(prev, "movie", row.id, row.name)
        return
    end
    loading(prev, "Looking up episodes…", row.name)
    network.seasons(row, function(seasons)
        if #seasons == 0 then manual(prev, row.name, row.id); return end
        seasons[#seasons + 1] = {name = "Enter an episode", detail = "Type a season and episode number", tag = "Manual"}
        menu(prev, "seasons", row.name, seasons, function(season)
            if not season.episodes then manual(page, row.name, row.id); return end
            menu(page, "episodes", season.name .. "  ·  " .. row.name, season.episodes, function(ep)
                streams(page, "series", ep.id, ep.label)
            end)
        end)
    end)
end

local function lookup(query)
    local prev = page
    local kind, id = catalog.direct(query)
    if kind then
        if kind == "series" and (id:match("^tt%d+$") or id:match("^tmdb:%d+$")) then
            manual(prev, id, id)
        elseif #id > 160 then notice(prev, "This ID is too long", "Enter a shorter media ID.")
        else streams(prev, kind, id, id) end
        return
    end
    loading(prev, "Searching movies and series…", query)
    network.titles(query, function(rows, failed)
        if #rows > 0 then
            local title = "“" .. query .. "”"
            if failed > 0 then title = title .. "  (partial)" end
            menu(prev, "titles", title, rows, choose_title)
        elseif failed > 0 then
            notice(prev, "Title lookup unavailable", "Try again or use an IMDb or TMDB ID.",
                "Try again", function() lookup(query) end)
        else
            notice(prev, "No titles found", "Check the spelling or try an IMDb or TMDB ID.")
        end
    end)
end

search = function()
    show({kind = "search", title = "AIOStreams", input = "", cursor = 1,
          placeholder = "Search movies and series",
          hint = "Type a title or ID. Alt+I opens account setup."})
end

submit = function()
    local p = page
    if not p then return end
    if p.rows then
        local row = p.visible[p.index]
        if row then p.select(row) end
    elseif p.callback then p.callback()
    elseif p.input then
        local query = p.input:match("^%s*(.-)%s*$")
        if query == "" then return end
        if p.kind == "search" then
            if query:match("^%a+://") or query:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-") then
                p.hint = "Use Alt+I to enter a server or profile UUID."
                redraw()
            else lookup(query) end
        elseif p.kind == "manual" then
            local s, e = query:lower():match("^s?(%d+)%s*[:ex]%s*(%d+)$")
            if s and #s <= 4 and #e <= 5 then
                s, e = tonumber(s), tonumber(e)
                streams(p, "series", p.id .. ":" .. s .. ":" .. e, string.format("%s  S%02dE%02d", p.title, s, e))
            else
                p.hint = "Use S01E02 or 1:2. Include both the season and episode."
                redraw()
            end
        end
    end
end

local function last()
    if recent then show(recent) else search() end
end

local function click()
    local hit = view.hit()
    if type(hit) == "number" then move(hit); submit()
    elseif hit == "back" then back()
    elseif hit == "close" then show(nil)
    elseif hit == "recent" then last()
    elseif hit == "new" then search()
    elseif hit == "clear" then change("")
    elseif hit == "submit" then submit() end
end

bind_keys = function()
    local function bind(key, fn, repeatable, complex)
        local name = "aio-input-" .. (#bindings + 1)
        bindings[#bindings + 1] = name
        mp.add_forced_key_binding(key, name, fn, {repeatable = repeatable, complex = complex})
    end
    bind("ANY_UNICODE", function(ev)
        if ev.key_text and (ev.event == "down" or ev.event == "press" or ev.event == "repeat") then
            insert(ev.key_text)
        end
    end, true, true)
    bind("ENTER", submit)
    bind("KP_ENTER", submit)
    bind("ESC", back)
    bind("Ctrl+u", function() change("") end)
    bind("Ctrl+v", function()
        mp.commandv("update-clipboard", "text")
        insert(mp.get_property("clipboard/text", ""))
    end)
    for _, key in ipairs({"BS", "DEL", "LEFT", "RIGHT", "HOME", "END"}) do
        bind(key, function() edit(key) end, true)
    end
    for key, step in pairs({UP = -1, DOWN = 1, WHEEL_UP = -1, WHEEL_DOWN = 1}) do
        bind(key, function() if page and page.rows then move(page.index + step) end end, true)
    end
    for key, direction in pairs({PGUP = -1, PGDWN = 1}) do
        bind(key, function()
            if page and page.rows then move(page.index + direction * (page.capacity or 1)) end
        end, true)
    end
    bind("MOUSE_MOVE", function()
        local hit = view.hit()
        if type(hit) == "number" and hit ~= page.index then move(hit) end
    end)
    bind("MBTN_LEFT", click)
    bind("MBTN_LEFT_DBL", function() end)
    bind("MBTN_RIGHT", back)
end

mp.add_key_binding("Alt+s", "search", function()
    if page then show(nil) else search() end
end)
mp.add_key_binding("Ctrl+f", "find", search)
mp.add_key_binding("Alt+r", "results", last)
mp.add_key_binding("Alt+i", "account", function() account(nil, search) end)
if opt.open then mp.add_timeout(0, search) end
