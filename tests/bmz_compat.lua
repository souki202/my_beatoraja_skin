-- リポジトリのルートで lua5.2 tests/bmz_compat.lua を実行する。
-- リザルトのみの場合は lua5.2 tests/bmz_compat.lua result
-- スコア目標とランキングのみの場合は lua5.2 tests/bmz_compat.lua text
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

local function checkSelectAndPlay(isBmz)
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

local function checkTargetAndRanking()
    local state = package.loaded.main_state
    local oldIndex = state.event_index
    local types = {[380] = 1, [381] = 0, [382] = 2}
    state.event_index = function (id) return types[id] or 0 end
    numbers[179], numbers[180] = 1, 10
    numbers[390], numbers[391], numbers[392] = 1, 1, 3
    text[2], text[120], text[121] = "テスト", "", "YOU"

    local select = loadSkin("select", false, {["オプションのスコア目標表示"] = 941})
    local target = find(select.text, "activeRival").value
    assert(find(select.destination, "activeRival"))
    text[3] = "RANK AAA"
    assert(target() == "RANK AAA")
    text[3] = ""
    assert(target() == "Unusable")
    text[3] = "IR RANK TOP 10%"
    assert(target() == text[3])
    assert(find(select.text, "forwardRival1").ref == 209)
    assert(find(select.text, "backwardRival1").ref == 210)
    assert(find(select.text, "ranking1Name").value() == "YOU")
    assert(find(select.text, "ranking3Name").value() == "")
    assert(not find(loadSkin("select", false).destination, "activeRival"))

    local function visible(skin, id)
        local count = 0
        for _, dest in ipairs(skin.destination) do
            if dest.id == id and dest.draw() then count = count + 1 end
        end
        assert(count <= 1, id)
        return count == 1
    end
    for _, name in ipairs({"result", "result_course", "result2", "result2_course"}) do
        local glass = name:match("^result2")
        local prefix = glass and "rank" or "ranking"
        for _, option in ipairs({975, 976}) do
            local skin = loadSkin(name, false, {["ランキングの自分の名前表記"] = option})
            if not glass then find(skin.image, "rankingTabButton").act() end
            local function update()
                if glass then find(skin.customTimers, 10204).timer() end
                find(skin.customTimers, glass and 10202 or 10200).timer()
            end
            update()
            -- 本人のIR名は空欄。同順位の別人が "YOU" でも区別する。
            local label = option == 975 and text[2] or "YOU"
            assert(find(skin.text, prefix .. "1PlayerName").constantText == label)
            assert(visible(skin, prefix .. "1PlayerName") and not visible(skin, prefix .. "1Name"))
            assert(visible(skin, prefix .. "2Name") and not visible(skin, prefix .. "2PlayerName"))
            -- スクロールで行が入れ替わり、本人のIR名が登録名になった場合。
            types[380], types[381], text[121] = 0, 1, "IR user"
            numbers[390], numbers[391], numbers[179] = 11, 12, 12
            update()
            local own = prefix .. (glass and "2PlayerName" or "2SmallPlayerName")
            assert(visible(skin, own) and find(skin.text, own).constantText == label)
            if glass then
                assert(visible(skin, "rank11PlayerName") and find(skin.text, "rank11PlayerName").constantText == label)
            else
                find(skin.image, "privacyButton").act()
                assert(visible(skin, "ranking1SmallAnonymousName") and visible(skin, own))
                assert(not visible(skin, "ranking1SmallName"))
            end
            types[380], types[381], text[121] = 1, 0, "YOU"
            numbers[390], numbers[391], numbers[179] = 1, 1, 1
        end
    end
    -- 初期の0.9.0では種別が全行で Integer.MIN_VALUE になる。
    state.event_index = function () return -2147483648 end
    local ownRow = require("modules.commons.compat").isOwnRankingRow
    assert(not ownRow(1) and ownRow(2))
    text[121] = "Rival"
    assert(ownRow(1) and not ownRow(2))
    text[121] = ""
    assert(not ownRow(1) and not ownRow(2))
    numbers[391] = 2
    assert(ownRow(1) and not ownRow(2))
    state.event_index, text[2], text[120] = nil, "", "YOU"
    local legacy = loadSkin("result", false)
    assert(find(legacy.text, "ranking1PlayerName").constantText == "YOU")
    assert(require("modules.commons.compat").isOwnRankingRow(1))

    -- 旧版beatoraja・LR2orajaでは386～388だけが別用途で定義され、他のIDは例外になる。
    local calls = 0
    state.event_index = function (id)
        calls = calls + 1
        if id >= 386 and id <= 388 then return -2147483648 end
        error("unknown image index " .. id)
    end
    local oldSkin = loadSkin("result", false)
    find(oldSkin.image, "rankingTabButton").act()
    for own = 1, 10 do
        numbers[179] = own
        for i = 1, 10 do
            numbers[389 + i] = i
            text[119 + i] = i == own and "YOU" or "Rival " .. i
        end
        find(oldSkin.customTimers, 10200).timer()
        for i = 1, 10 do
            local id = "ranking" .. i .. (i <= 3 and "" or "Small")
            assert(visible(oldSkin, id .. "Name") == (i ~= own), id)
            assert(visible(oldSkin, id .. "PlayerName") == (i == own), id)
        end
        assert(visible(oldSkin, "rankInTop3Bg") == (own <= 3))
        assert(visible(oldSkin, "rankInBg") == (own > 3))
    end
    assert(calls == 1, "unsupported ranking type queried repeatedly")
    state.event_index = oldIndex
    numbers[179], numbers[180], text[2], text[3] = nil, nil, nil, nil
    for i = 1, 10 do numbers[389 + i], text[119 + i] = nil, nil end
end

local resultOnly = ... == "result"
if not resultOnly then
    checkTargetAndRanking()
    if ... == "text" then return report("Target / ranking checks passed") end
    checkSelectAndPlay(false)
    checkSelectAndPlay(true)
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

-- 比較表示中のルール(1012)や設定値(1013)が異なっていても、適用された主ルールを表示する。
text[1010], text[1012], text[1013] = "beatoraja 0.9.0", "Pulsus", "Bemuse"
for rule, expected in pairs({
    [""] = "beatoraja",
    beatoraja = "beatoraja",
    ["Lunatic Rave 2"] = "beatoraja (LR2)",
    raindrop = "beatoraja (raindrop)",
    Bemuse = "beatoraja (Bemuse)",
}) do
    text[1011] = rule
    assert(find(loadSkin("result", false).text, "clientName").constantText == expected)
end

local state = package.loaded.main_state
local function checkTabs(name, custom, order)
    local glass = name:match("^result2")
    text[150] = name:match("course") and "course" or ""
    local skin = loadSkin(name, false, {["カスタムゲージの結果出力"] = custom and 990 or 991})
    local tick = find(skin.customTimers, glass and 10100 or 10102).timer
    local now, key, held = 0, nil, false
    state.time = function () return now end
    state.key_pressed = function (code) return code == key end
    local function frame(expected, selectDown, arrow)
        now, held, key = now + 1, selectDown, arrow
        tick()
        if glass then
            assert(require("modules.result2.stagefile").getNowTab() == expected)
        else
            assert(find(skin.destination, expected .. "TabIcon").draw())
        end
    end

    -- 旧版の矢印操作、SELECT の長押し・押し直し、一周後と同時押しを確認。
    state.select_pressed = nil
    frame(order[2], false, KEY_CODE.DOWN)
    frame(order[1], false, KEY_CODE.UP)
    state.select_pressed = function () return held end
    for i = 1, #order do
        local nextTab = order[i % #order + 1]
        frame(nextTab, true)
        frame(nextTab, true)
        frame(nextTab, false)
    end
    frame(order[2], true, KEY_CODE.DOWN)
    frame(order[2], true)
end

local social = {"grooveGauge", "scoreGauge", "ranking", "lampsGraph"}
checkTabs("result", false, social)
checkTabs("result", true, {"grooveGauge", "customGrooveGauge", "scoreGauge", "ranking", "lampsGraph"})
checkTabs("result_course", true, social)
checkTabs("result2", false, {1, 2, 4})
checkTabs("result2", true, {1, 2, 3, 4})
checkTabs("result2_course", true, {1, 2, 4})
report(resultOnly and "Result checks passed" or "BMZ / beatoraja skin checks passed")
