-- BMZ 0.5.6はjudgegraphを回転しない。レーンを避け、BGAと楽曲詳細の間に置く。
-- 現在位置の白線はjudgegraph自身が描画する。
return function (id)
    local x = is1P() and 531 or 21
    local y, w, h = 346, 1363, 22
    return {
        destination = {
            {id = "white", dst = {{x = x, y = y, w = w, h = h, r = 19, g = 25, b = 34, angle = 90}}},
            {id = id, dst = {{x = x, y = y, w = w, h = h, angle = 90}}},
            {id = "bpmgraph", dst = {{x = x, y = y, w = w, h = h, angle = 90}}},
        }
    }
end
