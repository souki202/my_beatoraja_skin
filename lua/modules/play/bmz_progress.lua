-- BMZ 0.5.6のjudgegraphはdst.angleを反映しないため、時間ごとの判定を横棒で積み上げる。
local state = require("main_state")

local JUDGES = {{0, 135, 255}, {0, 255, 135}, {255, 255, 0}, {255, 135, 0}, {255, 0, 0}}
local TIMING = {{69, 255, 69}, {0, 135, 255}, {255, 135, 0}}

local function build(x, y, width, height, earlyLate)
    local colors = earlyLate and TIMING or JUDGES
    local seconds = state.number(1163) * 60 + state.number(1164) + 1
    if seconds <= 0 then seconds = 120 end
    -- 通常は1秒ごと。長い曲でも行数とコールバック数を制限する。
    local count = math.min(seconds, 180)
    local rows, previous = {}, {}
    local scale, lastPosition = 20, 0

    local function update()
        local position = state.float_number(101)
        if position < lastPosition then
            rows, previous, scale = {}, {}, 20
        end
        lastPosition = position
        local index = math.min(count, math.floor(position * count) + 1)
        local row = rows[index] or {}
        rows[index] = row
        -- 同じ端から長い順に重ねるので、各色はその判定以降の累計幅を持つ。
        local total = 0
        for i = #colors, 1, -1 do
            local value
            if earlyLate and i > 1 then
                -- GREAT～POORのEARLY(412,414,...) / LATE(413,415,...)。
                value = 0
                for ref = 410 + i, 419, 2 do value = value + state.number(ref) end
            else
                value = state.judge(i - 1)
            end
            total = total + math.max(0, value - (previous[i] or 0))
            previous[i] = value
            row[i] = (row[i] or 0) + total
        end
        if row[1] > scale then scale = math.ceil(row[1] / 10) * 10 end
        return 0
    end

    local skin = {
        customTimers = {{id = CUSTOM_TIMERS.SIDE_GRAPH, timer = update}},
        graph = {},
        slider = {
            {id = "sidePosition", src = 999, x = 2, y = 0, w = 1, h = 1,
                type = 6, angle = 2, range = height - 3, changeable = false}
        },
        destination = {
            {id = "white", dst = {{x = x, y = y, w = width, h = height, r = 19, g = 25, b = 34, a = 215}}}
        },
    }
    local dst = skin.destination
    for i = 1, count do
        local top = y + height - math.floor((i - 1) * height / count)
        local bottom = y + height - math.floor(i * height / count)
        for j, color in ipairs(colors) do
            local id = "sideJudge" .. i .. "_" .. j
            skin.graph[#skin.graph+1] = {
                id = id, src = 999, x = 2, y = 0, w = 1, h = 1, angle = 0,
                value = function () return rows[i] and rows[i][j] / scale or 0 end
            }
            dst[#dst+1] = {
                id = id, dst = {{x = x, y = bottom, w = width, h = top - bottom - 1,
                    r = color[1], g = color[2], b = color[3]}}
            }
        end
    end
    dst[#dst+1] = {
        id = "sidePosition", dst = {{x = x, y = y + height - 3, w = width, h = 3}}
    }
    return skin
end

return build
