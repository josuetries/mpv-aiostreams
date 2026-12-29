-- The menu is a single mpv OSD overlay. Coordinates are shared with mouse hit tests.
local mp = require "mp"
local assdraw = require "mp.assdraw"
local overlay = mp.create_osd_overlay("ass-events")
overlay.z = 1600
local M = {}
local windows = mp.get_property("platform") == "windows" or package.config:sub(1,1) == "\\"
local function face(bold)
    if windows then return bold and "Segoe UI Semibold" or "Segoe UI" end
    return bold and "sans-serif\\b1" or "sans-serif\\b0"
end
local boxes, scale
local mint, white, grey, border = "91E8CB", "F5F9F7", "B7C9C5", "405856"
local panel, raised, ink = "102221", "243B39", "102523"

local function color(rgb)
    return rgb:sub(5,6) .. rgb:sub(3,4) .. rgb:sub(1,2)
end

local function escape(s)
    return mp.command_native({"escape-ass", tostring(s)}) or ""
end

function M.hide()
    overlay:remove()
    boxes = nil
end

-- One right-aligned column, including the resting shortcut and transient states.
local function bounds()
    local w, h = mp.get_osd_size()
    if w < 1 or h < 1 then return end
    scale = math.max(620 / w, 500 / h, math.min(1.34, (1370 / h)^0.28))
    local W, H = math.floor(w * scale), math.floor(h * scale)
    overlay.res_x, overlay.res_y = W, H
    local width = math.floor(math.min(576, math.max(478, W * .265)))
    local top = math.floor(H * .058)
    return W - math.floor(W * .014) - width, top, width, H - 2 * top
end

function M.hit()
    if not boxes then return end
    local x, y = mp.get_mouse_pos()
    x, y = x * scale, y * scale
    for i = #boxes, 1, -1 do
        local b = boxes[i]
        if x >= b[1] and y >= b[2] and x < b[3] and y < b[4] then return b[5] end
    end
    return "close"
end

-- libass draws single-color glyphs. Tint the formatter's icons individually.
local accents = {
    ["🧿"]="739FFF", ["⚡"]="FFA252", ["🎬"]="C3B5E9", ["🔆"]="F6BE58",
    ["📦"]="D6AC83", ["📊"]="76C5CF", ["⏱"]="C4BBDC", ["🌎"]="70C9C3",
    ["📝"]="F1B585", ["🎥"]="C3B5E9", ["🔥"]="FF9157", ["⭐"]="FFD168",
}

local function formatted(s, rgb, bold)
    local font = face(bold)
    local reset = "{\\fn" .. font .. "\\1c&H" .. color(rgb) .. "&}"
    local str = escape(s):gsub("️", "")
    return (str:gsub("[\194-\244][\128-\191]*", function(c)
        if not accents[c] and c:byte() ~= 240 then return c end
        if not windows then return "{\\1c&H" .. color(accents[c] or rgb) .. "&}" .. c .. reset end
        return "{\\fnSegoe UI Emoji\\1c&H" .. color(accents[c] or rgb) .. "&}" .. c .. reset
    end))
end

local utf8char = "[^\128-\191][\128-\191]*"
local function weight(c)
    if c:match("[ilI1 .,:'|!%[%]()]") then return .25 end
    if c:match("[mwMW@]") then return .77 end
    if c == "️" then return 0 end
    if #c >= 3 and c ~= "•" then return .94 end
    return c:match("%u") and .59 or .47
end

local function shorten(s, size, width, from_end)
    local chars, used = {}, 0
    for c in s:gmatch(utf8char) do chars[#chars + 1] = c end
    for n = 1, #chars do
        local i = from_end and #chars - n + 1 or n
        used = used + weight(chars[i]) * size
        if used > width - size then
            if from_end then return "…" .. table.concat(chars, "", i + 1) end
            return table.concat(chars, "", 1, i - 1) .. "…"
        end
    end
    return s
end

-- Wrap independent formatter lines without splitting UTF-8 or long release names.
local function layout(row, width)
    if row.layout and row.layout.width == width then return row.layout end
    local result = {width = width, lines = {}, height = 0}
    local function wrap(s, bold)
        local size = bold and 22 or 19
        local line, advance = "", 0
        local function flush()
            local y = result.height
            result.lines[#result.lines + 1] = {y = y, bold = bold, size = size,
                text = formatted(line, bold and "F9FAF6" or "C1C8C4", bold)}
            result.height = y + (bold and 27 or 21)
            line, advance = "", 0
        end
        for token in s:gmatch("%S+%s*") do
            local span = 0
            for c in token:gmatch(utf8char) do span = span + size * weight(c) end
            if advance > 0 and advance + span > width then flush() end
            for c in token:gmatch(utf8char) do
                local length = size * weight(c)
                if advance + length > width then flush() end
                line, advance = line .. c, advance + length
            end
        end
        flush()
    end
    wrap(row.name, true)
    if row.detail ~= "" then
        for s in (row.detail .. "\n"):gmatch("(.-)\n") do wrap(s, false) end
    end
    result.height = result.height + 36
    row.layout = result
    return result
end

function M.draw(p, recent)
    local x, top, width, height = bounds()
    if not x then return end
    local H = overlay.res_y
    local left, right = x + 20, x + width - 20
    local a = assdraw.ass_new()
    boxes = {}
    local function area(x, y, width, height, action)
        boxes[#boxes + 1] = {x, y, x + width, y + height, action}
    end
    local function paint(x, y, rgb, alpha)
        a:new_event()
        a:pos(x, y)
        a:append(string.format("{\\an7\\bord0\\shad0\\1c&H%s&\\alpha&H%02X&}", color(rgb), alpha or 0))
        a:draw_start()
    end
    local function rect(x, y, width, height, radius, rgb, alpha)
        paint(x, y, rgb, alpha)
        a:round_rect_cw(0, 0, width, height, radius)
        a:draw_stop()
    end
    local function text(x, y, s, size, rgb, bold, align, maxwidth)
        a:new_event()
        a:pos(x, y)
        a:append(string.format("{\\an%d\\fn%s\\fs%d\\bord0\\shad0\\q2\\1c&H%s&}",
            align or 4, face(bold), size, color(rgb)))
        if maxwidth then
            a:append(string.format("{\\clip(%d,0,%d,%d)}", math.floor(x), math.floor(x + maxwidth), H))
        end
        a:append(escape(s))
    end
    local function logo(x, y)
        rect(x, y, 36, 36, 10, mint)
        paint(x + 13, y + 9, ink)
        a:move_to(0, 0)
        a:line_to(14, 9)
        a:line_to(0, 18)
        a:draw_stop()
    end
    local function search_icon(x, y)
        paint(x, y, grey)
        a:round_rect_cw(0, 0, 17, 17, 8.5)
        a:round_rect_ccw(2, 2, 15, 15, 6.5)
        a:move_to(14, 16)
        a:line_to(16, 14)
        a:line_to(23, 21)
        a:line_to(21, 23)
        a:draw_stop()
    end
    local function action(x, y, width, label, name)
        rect(x, y, width, 38, 9, mint)
        text(x + width/2, y + 18, label, 21, ink, true, 5)
        area(x, y, width, 38, name)
    end

    local function finish()
        overlay.data = a.text
        overlay:update()
    end
    if not p then
        boxes = nil
        rect(right - 225, top, 245, 45, 12, panel, 28)
        text(right - 209, top + 22, "Search AIOStreams", 20, white, true)
        text(right + 2, top + 22, "Ctrl+F", 20, mint, true, 6)
        return finish()
    end

    local function input_value(space, size)
        local before, after = p.input:sub(1, p.cursor - 1), p.input:sub(p.cursor)
        if p.secret then
            before, after = before:gsub(utf8char, "•"), after:gsub(utf8char, "•")
        end
        return shorten(before, size, space - 12, true) .. "│" .. after
    end
    local is_list, entry = p.rows ~= nil, p.input ~= nil and not p.rows
    local has_recent = p.kind == "search" and recent
    local row_h, list_start, footer = 72, 138, 58
    if p.kind ~= "streams" then
        if is_list then
            p.capacity = math.max(1, math.floor((height - list_start - footer) / row_h))
            local slots = math.min(p.capacity, math.max(1, #p.rows))
            height = list_start + slots * row_h + footer
            p.first = math.max(1, p.index - slots + 1, math.min(p.first, p.index, #p.visible - slots + 1))
        elseif entry then
            height = has_recent and 246 or 188
        else
            height = p.kind == "loading" and 194 or 232
        end
    end
    rect(x, top, width, height, 12, panel, 28)
    area(x, top, width, height, "none")

    if p.kind == "streams" then
        local bottom = top + height
        local inset, button = 25, x + width - 55
        local max_text = width - 120
        if p.input ~= "" then
            rect(x + 10, top + 10, width - 20, 44, 8, "263C3B")
            search_icon(x + 24, top + 21)
            text(x + 60, top + 31, input_value(width - 150, 20), 20, white, false, 4, width - 150)
            text(x + width - 25, top + 31, "Clear", 19, mint, true, 6)
            area(x + width - 90, top + 8, 90, 47, "clear")
            top = top + 60
        end
        local count = #p.visible
        local function entry(i) return layout(p.visible[i], max_text) end
        if count == 0 then
            text(x + width / 2, top + 55, "No matches for this filter", 21, grey, false, 5)
        else
            -- Fit whole rows, measuring from the selection back to the first visible item.
            local first, used = p.index, entry(p.index).height
            while first > 1 and (first > p.first or p.index == count) do
                local prev = entry(first - 1).height
                if used + prev > bottom - top then break end
                first, used = first - 1, used + prev
            end
            p.first = first
            local y, last = top, first
            for i = first, count do
                local row, block = p.visible[i], entry(i)
                if y + block.height > bottom and i > first then break end
                local selected = i == p.index
                local rh = math.min(block.height, bottom - y)
                local mid = math.floor(y + rh / 2)
                if selected then
                    rect(x + 5, y + 4, width - 10, rh - 8, 10, "91DACE", 219)
                    rect(x + 5, mid - 18, 3, 36, 1.5, "98E7D1")
                end
                area(x, y, width, rh, i)
                for _, line in ipairs(block.lines) do
                    local cy = y + 28 + line.y
                    if cy + 10 > y + rh then break end
                    a:new_event()
                    a:pos(x + inset, cy)
                    a:append(string.format("{\\an4\\fn%s\\fs%d\\bord0\\shad0\\q2\\1c&H%s&\\clip(%d,0,%d,%d)}",
                        face(line.bold), line.size, color(line.bold and "F9FAF6" or "C1C8C4"),
                        x + inset, button - 30, H))
                    a:append(line.text)
                end
                rect(button - 22, mid - 22, 44, 44, 22, selected and "A1E8D2" or "ECFFF9", selected and 0 or 230)
                local fg = selected and "122523" or white
                if row.url then
                    paint(button - 5, mid - 7, fg)
                    a:move_to(0, 0)
                    a:line_to(12, 7)
                    a:line_to(0, 14)
                    a:draw_stop()
                else
                    text(button, mid - 1, "–", 27, fg, true, 5)
                end
                last, y = i, y + rh
            end
            p.capacity = last - first + 1
            if count > p.capacity then
                local track = bottom - top - 24
                local thumb = math.max(16, math.floor(track * p.capacity / count))
                local offset = math.floor((track - thumb) * (first - 1) / (count - p.capacity))
                rect(x + width - 5, top + 12 + offset, 3, thumb, 1.5, "DEEEE9", 140)
            end
        end
        return finish()
    end

    local bottom = top + height
    local function label(px, py, value, size, rgb, bold, room)
        text(px, py, shorten(value, size, room), size, rgb, bold, 4, room)
    end
    if p.kind == "search" then
        logo(left, top + 17)
    else
        rect(left, top + 17, 36, 36, 10, raised)
        text(left + 18, top + 33, "‹", 36, white, true, 5)
        area(left - 6, top + 10, 48, 50, "back")
    end
    label(left + 49, top + 34, p.title, is_list and 22 or 24, white, true, width - (is_list and 191 or 134))
    if is_list then
        text(right - 46, top + 35, p.index .. " / " .. #p.visible, 18, grey, false, 6)
    end
    text(right - 12, top + 34, "×", 32, grey, false, 5)
    area(right - 34, top + 13, 46, 44, "close")

    if entry or is_list then
        local field_y, field_h = top + 70, entry and 56 or 50
        local mid = field_y + field_h / 2
        local field_w = width - 40
        rect(left, field_y, field_w, field_h, 11, entry and mint or border)
        rect(left + 1, field_y + 1, field_w - 2, field_h - 2, 10, raised)
        search_icon(left + 15, mid - 10)
        local field_space = field_w - (entry and 167 or 128)
        if p.input == "" then
            text(left + 50, mid, p.placeholder or "Filter these results", 21, grey, false, 4, field_space)
        else
            text(left + 50, mid, input_value(field_space, 21), 21, white, false, 4, field_space)
        end
        if entry then
            action(right - 105, mid - 19, 96, p.action or "Search", "submit")
            label(left, top + 155, p.hint, 18, grey, false, field_w)
            if has_recent then
                rect(left, top + 179, field_w, 47, 9, raised)
                text(left + 15, top + 202, "Last stream results", 20, white, true)
                text(right - 16, top + 202, "Alt+R   ›", 19, mint, true, 6)
                area(left, top + 179, field_w, 47, "recent")
            end
        else
            if p.input ~= "" then
                text(right - 15, mid, "Clear", 19, mint, true, 6)
                area(right - 74, field_y, 74, field_h, "clear")
            end
            for slot = 1, p.capacity do
                local n = p.first + slot - 1
                local row = p.visible[n]
                if not row then break end
                local ry, selected = top + list_start + (slot - 1) * row_h, n == p.index
                if selected then
                    rect(x + 8, ry, width - 16, row_h - 4, 10, "91DACE", 219)
                    rect(x + 8, ry + 16, 3, 36, 1.5, mint)
                end
                area(x + 8, ry, width - 16, row_h, n)
                local space = width - 142
                label(left + 4, ry + 21, row.name, 22, selected and mint or white, true, space)
                label(left + 4, ry + 47, row.detail, 18, grey, false, space)
                text(right - 4, ry + 34, row.tag .. "   ›", 19, selected and mint or grey, true, 6)
            end
            if #p.visible == 0 then
                text(x + width/2, top + list_start + 35, "No matches for this filter", 20, grey, false, 5)
            end
            rect(left, bottom - 49, field_w, 1, 0, border)
            text(left, bottom - 25, "↑ ↓   Browse     Enter   Select", 18, grey)
            text(right, bottom - 25, "Ctrl+F   New search", 18, mint, true, 6)
            area(right - 165, bottom - 47, 171, 44, "new")
        end
    else
        label(left, top + 88, p.heading, 24, white, true, width - 40)
        -- A long status or error message may need two lines in the narrow HUD.
        local hint = p.hint:gsub("%s+", " ")
        local first = shorten(hint, 19, width - 40)
        if first ~= hint then
            first = first:sub(1, -4):gsub("%s+%S*$", "")
            label(left, top + 141, hint:sub(#first + 1):gsub("^%s+", ""), 19, grey, false, width - 40)
        end
        text(left, top + 119, first, 19, grey, false, 4, width - 40)
        if p.kind == "loading" then
            rect(left, bottom - 26, width - 40, 4, 2, border)
            local t = (1 - math.cos(mp.get_time() * 4)) / 2
            rect(left + math.floor((width - 150) * t), bottom - 26, 110, 4, 2, mint)
        else
            action(left, bottom - 60, 158, p.action, "submit")
            text(right, bottom - 42, "Esc   Back", 19, grey, false, 6)
        end
    end
    finish()
end

return M
