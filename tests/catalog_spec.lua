-- Run from the project root with mpv.com --no-config --idle --vo=null --script=tests/catalog_spec.lua
local mp = require "mp"
local utils = require "mp.utils"

local function run()
    local c = dofile("scripts/aiostreams/catalog.lua")
    assert(c.endpoint(" https://example.org/ ") == "https://example.org/api/v1/search")
    assert(c.endpoint("https://example.org/sub/api/v1/search") == "https://example.org/sub/api/v1/search")
    assert(c.endpoint("http://127.0.0.1:8181"))
    for _, bad in ipairs({"http://example.org", "https://example.org:99999", "https://a@b",
        "file:///test", "https://example.org/path?x=1", "https://example.org/manifest.json"}) do
        assert(not c.endpoint(bad))
    end
    local function direct(q, expected, id)
        local kind, result = c.direct(q)
        assert(kind == expected and result == id, "Unexpected interpretation of " .. q)
    end
    direct("TT0017925", "movie", "tt0017925")
    direct("tmdb:12:0:4", "series", "tmdb:12:0:4")
    direct("tt0795176:1:1", "series", "tt0795176:1:1")
    direct("series tt0795176", "series", "tt0795176")
    direct("anime kitsu:42:3", "anime", "kitsu:42:3")
    direct("kitsu:42:3", "anime", "kitsu:42:3")
    direct("Movie Night", nil, nil)
    assert(c.encode("Léon / &?") == "L%C3%A9on%20%2F%20%26%3F")
    local titles = c.titles("planet earth",
        {{name = "Escape from Planet Earth", id = "tt12345"}, {id = "invalid"}},
        {{name = "Planet Earth", id = "tt0795176"}, {name = "Duplicate", id = "tt0795176"}})
    assert(#titles == 2 and titles[1].kind == "series")
    local seasons = c.seasons(titles[1], {videos = {
        {season = 0, episode = 2}, {season = 1, episode = 5},
        {season = 1, episode = 1, name = "Pilot"}, {season = 1, number = 5}, {},
    }})
    assert(#seasons == 2 and seasons[2].name == "Specials" and #seasons[1].episodes == 2)
    assert(seasons[1].episodes[1].id == "tt0795176:1:1")
    local data = utils.parse_json([=[
      {"results":[
        {"url":null,"infoHash":"x"},
        {"url":"file:///C:/bad"},
        {"url":"magnet:?xt=x"},
        {"url":"https://example.org/a\r\nb"},
        {"url":"https://example.org/v","size":1073741824,"service":"test","cached":true,
         "requestHeaders":{"User-Agent":"Player","Referer":"https://example.org/",
            "X-Test":"one,two","X-Inject":"foo\r\nbar","Host":"invalid"},
         "parsedFile":{"resolution":"1080p","quality":"HD","languages":["English","Spanish"]}},
        {"url":"http://example.org/b","filename":"b.720p.mkv","cached":false}
      ]}
    ]=])
    local rows = c.streams(data)
    assert(#rows == 6 and rows[5].url:sub(-2) == "/v")
    for i = 1, 4 do assert(rows[i].url == nil and rows[i].tag == "Unavailable") end
    assert(rows[5].name:find("1080p") and rows[5].name:find("Cached"))
    assert(rows[5].detail:find("Spanish") and rows[6].name:find("720p"))
    local opts = c.play_options(rows[5], "Demo")
    assert(opts["user-agent"] == "Player" and opts.referrer == "https://example.org/")
    assert(opts["http-header-fields"] == "X-Test: one\\,two")
    assert(not c.play_options(rows[6], "Demo")["http-header-fields"])
    local formatted = c.streams({results = {
        {url = "https://example.org/a", name = "🧿 720p ⚡\nCached • Debrid",
         description = "🎬 A title\r\n🔆 BluRay\n📦 5.07 GB", size = 1024, parsedFile = {encode = "AVC"}},
        {name = "A source", description = "No video link", infoHash = "x"},
        {url = "https://example.org/b", name = "2160p", description = "Other"},
    }})
    assert(#formatted == 3 and formatted[1].name == "🧿 720p ⚡ Cached • Debrid")
    assert(formatted[1].detail == "🎬 A title\n🔆 BluRay\n📦 5.07 GB" and formatted[1].keywords:find("AVC"))
    assert(formatted[2].name == "A source" and not formatted[2].url and formatted[3].name == "2160p")
    local _, _, auth = c.failure(400, {error = {code = "USER_INVALID_DETAILS"}})
    assert(auth)
    assert(c.failure(429, nil):find("Too many"))
    print("All catalog tests passed")
end

local ok, err = pcall(run)
if not ok then mp.msg.error(err) end
mp.commandv("quit", ok and 0 or 1)
