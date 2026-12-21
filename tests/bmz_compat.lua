-- リポジトリのルートで lua5.2 tests/bmz_compat.lua を実行する。
package.path = "lua/?.lua;" .. package.path
local report = print
print = function () end
io.open = function () return nil end -- テスト中はユーザーデータを読み書きしない

local numbers = {[74] = 100, [90] = 120, [91] = 120, [160] = 120, [1164] = 9}
local text = {[1010] = "beatoraja 0.8.9"}
local position = 0
local function zero() return 0 end
package.loaded.main_state = {
    text = function (n) return text[n] or "" end,
    number = function (n) return numbers[n] or 0 end,
    judge = function (i) return numbers[110 + i] or 0 end,
    option = function (n) return n == 153 end,
    float_number = function (n) return n == 101 and position or 0 end,
    timer = function () return -1 end, timer_off_value = -1,
    time = zero, gauge_type = zero, event_index = zero, rate = zero,
    rate_best = zero, rate_rival = zero,
}
package.loaded.timer_util = {}

local function loadSkin(name, isBmz, options)
    -- 各シーンの起動時と同様、前回のモジュールの設定を引き継がない。
    for key in pairs(package.loaded) do
        if key:match("^modules%.") or key:match("^result") or key == name then
            package.loaded[key] = nil
        end
    end
    bmz = isBmz and {} or nil
    skin_config = {option = options or {}, offset = {}, get_path = function (path) return path end}
    return dofile("lua/" .. name .. ".luaskin")
end

local function find(list, id)
    for i, item in ipairs(list) do
        if item.id == id then return item, i end
    end
end

for _, isBmz in ipairs({false, true}) do
    for _, thickness in ipairs({965, 966}) do
        local skin = loadSkin("select", isBmz, {["選曲バーの太さ"] = thickness})
        local bars = find(skin.imageset, "bar").images
        assert(#bars == (isBmz and 11 or 8))
        local bg = isBmz and "listBackdrop" or "songlistBg"
        assert(find(skin.image, bg) and find(skin.destination, bg))
        local h = thickness == 965 and 32 or 24
        assert(skin.songlist.text[1].dst[1].h == (isBmz and math.floor(h * 1.448 + 0.5) or h))
    end

    for _, side in ipairs({900, 901}) do
        local skin = loadSkin("play_7", isBmz, {["プレイ位置"] = side})
        local _, frame = find(skin.destination, "grooveAndScoreFrame")
        for _, id in ipairs({"bombAnimation150", "bombAnimation151", "bombAnimation271"}) do
            local _, bomb = find(skin.destination, id)
            assert((frame < bomb) == isBmz)
        end
        if isBmz then
            local cursor = find(skin.destination, "sidePosition").dst[1]
            assert(cursor.x == (side == 900 and 0 or skin.w - cursor.w))
            local timer = find(skin.customTimers, CUSTOM_TIMERS.SIDE_GRAPH).timer
            local first = find(skin.graph, "sideJudge1_1").value
            local second = find(skin.graph, "sideJudge2_1").value
            numbers[110], numbers[111], position = 2, 1, 0.05
            timer()
            timer()
            assert(first() == 3 / 20 and find(skin.graph, "sideJudge1_2").value() == 1 / 20)
            numbers[110], position = 3, 0.15
            timer()
            assert(first() == 3 / 20 and second() == 1 / 20)
            numbers[110], numbers[111], position = 0, 0, 0
            timer()
            assert(first() == 0 and second() == 0)
        else
            assert(find(skin.destination, "judgesGraph").dst[1].angle == -90)
            assert(not find(skin.destination, "sidePosition"))
        end
    end
end

local timing = loadSkin("play_7", true, {["サイド部分のグラフ"] = 10002})
numbers[412], numbers[415] = 3, 1
find(timing.customTimers, CUSTOM_TIMERS.SIDE_GRAPH).timer()
assert(find(timing.graph, "sideJudge1_2").value() == 4 / 20)
assert(find(timing.graph, "sideJudge1_3").value() == 1 / 20)
local disabled = loadSkin("play_7", true, {["サイド部分のグラフ"] = 10000})
assert(not find(disabled.destination, "sidePosition"))
assert(not find(disabled.customTimers, CUSTOM_TIMERS.SIDE_GRAPH))

for _, rule in ipairs({"beatoraja", "LR2oraja", "DX", ""}) do
    text[1011] = rule
    local skin = loadSkin("result", true)
    local expected = rule == "" and "bmz-player" or "bmz-player (" .. rule .. ")"
    assert(find(skin.text, "clientName").constantText == expected)
    assert(find(skin.text, "clientName").size == find(skin.destination, "clientName").dst[1].h)
end
text[1010] = "LR2oraja ~Endless Dream~"
assert(find(loadSkin("result", false).text, "clientName").constantText == text[1010])
report("BMZ / beatoraja skin checks passed")
