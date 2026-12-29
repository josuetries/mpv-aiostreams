-- Convert metadata and AIOStreams responses into the rows used by the player.
local M = {}

function M.endpoint(s)
    s = s:match("^%s*(.-)%s*$"):gsub("/+$", "")
    local scheme, authority, path = s:match("^(https?)://([^/]+)(.*)$")
    if not authority or path:find("[^%w%._/%-]") or path:find("//", 1, true) then return end
    local host, port = authority:match("^([%w%.%-]+):(%d+)$")
    if not host then host = authority:match("^[%w%.%-]+$") end
    if not host or (port and (tonumber(port) < 1 or tonumber(port) > 65535)) then return end
    if scheme ~= "https" and host ~= "127.0.0.1" then return end
    for part in path:gmatch("[^/]+") do
        if part == "." or part == ".." or part == "manifest.json" then return end
    end
    return s:match("/api/v1/search$") and s or s .. "/api/v1/search"
end

local function clean(s)
    if type(s) ~= "string" and type(s) ~= "number" then return "" end
    return tostring(s):gsub("[%c%s]+", " "):match("^%s*(.-)%s*$")
end

local function join(values, separator)
    local out = {}
    for _, s in ipairs(values) do
        s = clean(s)
        if s ~= "" then out[#out + 1] = s end
    end
    return table.concat(out, separator or "   ·   ")
end

local function list(v)
    return type(v) == "table" and v or {}
end

local function tags(v)
    return type(v) == "table" and join(v, ", ") or clean(v)
end

function M.encode(s)
    return (s:gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", c:byte()) end))
end

function M.direct(query)
    query = clean(query)
    local kind, id = query:match("^(%a+) ([%w][%w:_%-]*)$")
    kind = kind and kind:lower()
    if (kind == "anime" or kind == "movie" or kind == "series") and
        (id:find(":") or id:match("^tt%d+$") or id:match("^%d+$")) then
        return kind, id
    end
    local lower = query:lower()
    if lower:match("^tt%d+$") or lower:match("^tmdb:%d+$") then return "movie", lower end
    if lower:match("^tt%d+:%d+:%d+$") or lower:match("^tmdb:%d+:%d+:%d+$") then
        return "series", lower
    end
    if lower:match("^kitsu:%d+:%d+$") then return "anime", lower end
end

function M.titles(query, movies, shows)
    local rows, seen = {}, {}
    local function add(meta, kind, rank)
        if type(meta) ~= "table" then return end
        local title, id = clean(meta.name), clean(meta.imdb_id or meta.id)
        if title == "" or not id:match("^tt%d+$") or seen[kind .. id] then return end
        seen[kind .. id] = true
        local year = clean(meta.releaseInfo or meta.year)
        rows[#rows + 1] = {
            name = title, detail = join({year, id}), tag = kind == "movie" and "Movie" or "Series",
            id = id, kind = kind, rank = title:lower() == query:lower() and 0 or rank,
            order = #rows + 1,
        }
    end
    -- Preserve each catalog's order, interleaving movies and shows after exact matches.
    for i = 1, math.max(#movies, #shows) do
        add(movies[i], "movie", i)
        add(shows[i], "series", i)
    end
    table.sort(rows, function(a, b)
        if a.rank == b.rank then return a.order < b.order end
        return a.rank < b.rank
    end)
    return rows
end

function M.seasons(show, metadata)
    local seasons, by_number, seen = {}, {}, {}
    for _, v in ipairs(list(list(metadata).videos)) do
        v = list(v)
        local s, e = tonumber(v.season), tonumber(v.episode or v.number)
        if s and e and s >= 0 and e >= 0 and s < 10000 and e < 100000
            and s % 1 == 0 and e % 1 == 0 then
            local id = show.id .. ":" .. s .. ":" .. e
            if not by_number[s] then
                by_number[s] = {number = s, name = s == 0 and "Specials" or "Season " .. s,
                                episodes = {}, tag = "Browse"}
                seasons[#seasons + 1] = by_number[s]
            end
            if not seen[id] then
                seen[id] = true
                local episodes, name = by_number[s].episodes, clean(v.name or v.title)
                local code = string.format("S%02dE%02d", s, e)
                episodes[#episodes + 1] = {
                    id = id, number = e, tag = code, kind = "series",
                    name = name ~= "" and name or "Episode " .. e, detail = show.name,
                    label = show.name .. "  " .. code,
                }
            end
        end
    end
    table.sort(seasons, function(a, b)
        if a.number == 0 or b.number == 0 then return b.number == 0 and a.number ~= 0 end
        return a.number < b.number
    end)
    for _, season in ipairs(seasons) do
        table.sort(season.episodes, function(a, b) return a.number < b.number end)
        season.detail = #season.episodes .. (#season.episodes == 1 and " episode" or " episodes")
    end
    return seasons
end

local function size_label(n)
    n = tonumber(n)
    if not n or n <= 0 then return "" end
    if n >= 1024^3 then return string.format("%.2f GiB", n / 1024^3) end
    return string.format("%.0f MiB", n / 1024^2)
end

local function playable(url)
    return type(url) == "string" and url:match("^https?://[^/%s]+") and not url:find("[%c\\]")
end

local function multiline(value)
    if type(value) ~= "string" then return "" end
    return value:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("[%z\1-\9\11-\31]", " "):match("^%s*(.-)%s*$")
end

function M.streams(data)
    local rows = {}
    for _, stream in ipairs(list(data.results)) do
        if type(stream) == "table" then
            local r = stream
            local p = list(r.parsedFile)
            local resolution = clean(p.resolution or r.resolution)
            local filename = clean(r.filename)
            if resolution == "" then resolution = filename:lower():match("(%d%d%d%d?p)") or "" end
            local status = r.cached == true and "Cached" or (r.cached == false and "Uncached" or "")
            local summary = join({resolution, clean(p.quality or r.quality), tags(p.encode or r.encode),
                               tags(p.visualTags), size_label(r.size), clean(r.service), status})
            local extra = join({clean(r.addon), tags(p.languages or r.languages), clean(r.indexer), filename})
            local name, detail = clean(r.name), multiline(r.description)
            -- The Stremio name is one heading in the sidebar. Keep description line breaks.
            if name == "" then name = summary end
            if name == "" then name = clean(r.type) end
            if name == "" then name = "Stream " .. (#rows + 1) end
            if detail == "" and clean(r.name) == "" then detail = extra end
            local url = playable(r.url) and r.url or nil
            rows[#rows + 1] = {
                name = name, detail = detail, keywords = summary .. " " .. extra,
                tag = url and "Play" or "Unavailable", url = url, headers = list(r.requestHeaders),
            }
        end
    end
    return rows
end

-- Per-file options only. Never forward the search account to a stream.
function M.play_options(row, title)
    local opts, fields = {["force-media-title"] = title, ytdl = "no"}, {}
    for key, value in pairs(row.headers) do
        if type(key) == "string" and key:match("^[%w%-]+$") and type(value) == "string"
            and not value:find("%c") then
            local name = key:lower()
            if name == "user-agent" then opts["user-agent"] = value
            elseif name == "referer" then opts.referrer = value
            elseif name ~= "host" and name ~= "content-length" and name ~= "connection"
                and name ~= "transfer-encoding" and name ~= "proxy-authorization" then
                -- mpv string-list options escape embedded commas with a backslash.
                fields[#fields + 1] = key .. ": " .. value:gsub("\\", "\\\\"):gsub(",", "\\,")
            end
        end
    end
    if #fields > 0 then opts["http-header-fields"] = table.concat(fields, ",") end
    return opts
end

function M.failure(status, envelope)
    local err = list(list(envelope).error)
    if status == 401 or status == 403 or err.code == "USER_INVALID_DETAILS"
        or clean(err.message):lower():find("invalid credentials", 1, true) then
        return "AIOStreams rejected your login", "Check your profile UUID and password, then try again.", true
    end
    if status == 429 then return "Too many requests", "Wait a minute before trying again." end
    if status and status >= 500 then return "AIOStreams is unavailable", "Server error " .. status .. ". Try again later." end
    if status == 400 then return "AIOStreams rejected the search", "Check the media type, ID and episode number." end
    return "Could not read the stream list", "Unexpected server response. Try again later."
end

return M
