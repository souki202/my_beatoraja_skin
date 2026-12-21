-- リポジトリのルートで lua5.2 tests/bmz_compat.lua を実行する。
package.path = "lua/?.lua;" .. package.path
local report = print
print = function () end
io.open = function () return nil end -- テスト中はユーザーデータを読み書きしない

local numbers = {[74] = 100, [90] = 120, [91] = 120, [160] = 120, [1164] = 9}
local text = {[1010] = "beatoraja 0.8.9"}
local function zero() return 0 end
package.loaded.main_state = {
    text = function (n) return text[n] or "" end,
    number = function (n) return numbers[n] or 0 end,
    judge = function (i) return numbers[110 + i] or 0 end,
    option = function (n) return n == 153 end,
    float_number = zero,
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
        local graph, graphIndex = find(skin.destination, "judgesGraph")
        local judges = graph.dst[1]
        local bpm = find(skin.destination, "bpmgraph").dst[1]
        assert(find(skin.judgegraph, "judgesGraph").type == 1)
        assert(find(skin.bpmgraph, "bpmgraph"))
        assert(judges.x == bpm.x and judges.y == bpm.y and judges.w == bpm.w and judges.h == bpm.h)
        if isBmz then
            local bga = find(skin.destination, "bgaFrame").dst[1]
            local detail = find(skin.destination, "musicDetailFrame").dst[1]
            for index, dest in ipairs(skin.destination) do
                local rect = dest.dst and dest.dst[1]
                if dest.id == "black" and rect and rect.w == skin.w and rect.h == 357 then
                    assert(index < graphIndex)
                end
            end
            assert(not judges.angle and not bpm.angle and judges.w > judges.h and judges.h > 0)
            assert(judges.x >= bga.x and judges.x + judges.w <= bga.x + bga.w)
            assert(judges.y >= detail.y + detail.h and judges.y + judges.h <= bga.y)
        else
            assert(judges.angle == -90 and bpm.angle == -90)
        end
    end

    local timing = loadSkin("play_7", isBmz, {["サイド部分のグラフ"] = 10002})
    assert(find(timing.judgegraph, "elGraph").type == 2)
    assert(find(timing.destination, "elGraph") and not find(timing.destination, "judgesGraph"))
    local off = loadSkin("play_7", isBmz, {["サイド部分のグラフ"] = 10000})
    for _, id in ipairs({"judgesGraph", "elGraph", "bpmgraph"}) do
        assert(not find(off.destination, id))
    end
end

for _, name in ipairs({"result", "result_simple", "result_course", "result_course_simple"}) do
    local skin = loadSkin(name, true)
    -- 通常文字の9行と発光文字の9行が対応し、各IDは1回だけ登録される。
    for i, prefix in ipairs({"aaa", "aa", "a", "b", "c", "d", "e", "f"}) do
        for _, suffix in ipairs({"Text", "BrightText"}) do
            local id = prefix .. suffix
            local count = 0
            for _, image in ipairs(skin.image) do
                if image.id == id then
                    count = count + 1
                    assert(image.y == image.h * (i + (suffix == "Text" and 0 or 9)))
                end
            end
            assert(count == 1)
            assert(find(skin.destination, id).op[1] == 299 + i)
        end
    end
    for _, dest in ipairs(skin.destination) do
        assert(not ((dest.id == "fText" or dest.id == "fBrightText") and dest.op[1] == 308))
    end
end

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
