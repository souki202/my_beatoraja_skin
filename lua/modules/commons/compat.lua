-- APIの存在で分岐する。限定的なluajava facadeを完全なJava環境と扱わない。
local main_state = require("main_state")
local compat = {isBmz = type(bmz) == "table"}
local javaClasses = {}
local java
local hasRankingPlayerTypes

-- IRの名前は空文字や登録名の場合もある。順位が同じでも、行ごとのプレイヤー種別で本人を判別できる。
function compat.isOwnRankingRow(index)
    -- 旧版のevent_indexは未定義のIDで例外になる。386～388は別用途にもあるため、先頭の380で一度だけ確認する。
    if hasRankingPlayerTypes == nil then
        hasRankingPlayerTypes = not compat.isBmz and main_state.event_index ~= nil and pcall(main_state.event_index, 380)
    end
    if hasRankingPlayerTypes then
        local kind = main_state.event_index(380 + index - 1)
        if kind == 0 or kind == 1 or kind == 2 then return kind == 1 end
    end
    -- 種別が未対応、または未取得（初期の0.9.0など）の場合は順位と名前で判定する。
    local rank = main_state.number(179)
    if not rank or rank <= 0 or rank ~= main_state.number(390 + index - 1) then return false end
    local name = main_state.text(120 + index - 1)
    if name == "YOU" then return true end
    if name and name ~= "" then return false end
    -- 同順位に別の本人候補がある場合、空欄だけでは判別できない。
    for i = 1, 10 do
        if i ~= index and main_state.number(390 + i - 1) == rank then
            local other = main_state.text(120 + i - 1)
            if not other or other == "" or other == "YOU" then return false end
        end
    end
    return true
end

function compat.getJava()
    if java == nil then
        local ok, value = pcall(require, "luajava")
        java = ok and value or false
    end
    return java or nil
end

function compat.javaClass(name)
    if javaClasses[name] == nil then
        local j = compat.getJava()
        local ok, value = pcall(function () return j.bindClass(name) end)
        javaClasses[name] = ok and value or false
    end
    return javaClasses[name] or nil
end

function compat.hasMethod(object, name)
    if object == nil then return false end
    local ok, value = pcall(function () return object[name] end)
    return ok and value ~= nil
end

function compat.makeDirectory(path)
    if main_state.file_mkdir then
        local ok, result = pcall(main_state.file_mkdir, path)
        return ok and result == true
    end
    local ok, result = pcall(function ()
        local file = compat.getJava().newInstance("java.io.File", path)
        return file:isDirectory() or file:mkdirs()
    end)
    return ok and result == true
end

function compat.openFile(path, mode)
    if mode and (string.find(mode, "w", 1, true) or string.find(mode, "a", 1, true)) then
        local parent = string.match(path, "^(.*)[/\\][^/\\]+$")
        if parent then compat.makeDirectory(parent) end
    end
    local ok, file, err = pcall(io.open, path, mode or "r")
    if not ok then return nil, file end
    return file, err
end

function compat.deleteFile(path)
    if main_state.file_delete then
        local ok, result = pcall(main_state.file_delete, path)
        return ok and result == true
    end
    if os and os.remove then
        local ok, result = pcall(os.remove, path)
        return ok and result == true
    end
    return false
end

-- 0.8.8以前だけで旧配置からコピーする。新APIの拒否を別の手段で迂回しない。
function compat.copyLegacyFile(path, legacyPath)
    if main_state.file_mkdir then return false end
    local ok, exists = pcall(function ()
        return compat.getJava().newInstance("java.io.File", path):exists()
    end)
    -- 読めない既存ファイルも上書きしない。不在を確認できた旧版だけでコピーする。
    if not ok or exists then return false end
    local existing = compat.openFile(path, "r")
    if existing then existing:close() return false end
    local old = compat.openFile(legacyPath, "r")
    if not old then return false end
    local data = old:read("*a")
    old:close()
    if data == nil then return false end
    local file = compat.openFile(path, "w")
    if not file then return false end
    local result = file:write(data)
    file:close()
    return result ~= nil
end

function compat.listFiles(path)
    local paths = {}
    if main_state.file_list then
        local ok, result = pcall(main_state.file_list, path)
        if ok and type(result) == "string" then
            for name in string.gmatch(result, "[^\r\n]+") do
                local okFile, isFile = pcall(function ()
                    local file = compat.getJava().newInstance("java.io.File", name)
                    if compat.hasMethod(file, "isFile") then return file:isFile() end
                end)
                -- 初期facadeやluajavaなしの環境では、読み取り可能なファイルだけを使う。
                if not okFile or isFile == nil then
                    local file = compat.openFile(name, "rb")
                    isFile = file ~= nil
                    if file then file:close() end
                end
                if isFile then
                    paths[#paths + 1] = string.gsub(name, "\\", "/")
                end
            end
        end
    else
        local ok, files = pcall(function ()
            return compat.getJava().newInstance("java.io.File", path):listFiles()
        end)
        if ok and files then
            for i = 1, #files do
                local file = files[i]
                local isFile, filePath = pcall(function ()
                    if type(file) == "string" then return file end
                    if file:isFile() then return tostring(file:getPath()) end
                end)
                if isFile and filePath then
                    paths[#paths + 1] = string.gsub(filePath, "\\", "/")
                end
            end
        end
    end
    table.sort(paths)
    return paths
end

-- BMZのベクターフォントはsizeとdst.hの大きい方を行高として描く。
-- Source Han Sansの1emに対する行高は (ascender - descender) / unitsPerEm。
local SOURCE_HAN_LINE_HEIGHT = (1160 + 288) / 1000

function compat.adjustText(skin)
    if not compat.isBmz then return skin end
    local fonts, texts = {}, {}
    for _, font in ipairs(skin.font or {}) do
        if string.find(font.path, "SourceHanSans-", 1, true) then fonts[font.id] = true end
    end
    for _, text in ipairs(skin.text or {}) do
        if fonts[text.font] then texts[text.id] = text end
    end

    local function adjust(destinations, offsetY)
        for _, dest in ipairs(destinations or {}) do
            local text = texts[dest.id]
            if text then
                local shift = 0
                for _, frame in ipairs(dest.dst or {}) do
                    if frame.h and frame.h > 0 then
                        local height = math.floor(frame.h * SOURCE_HAN_LINE_HEIGHT + 0.5)
                        shift = math.floor((height - frame.h) / 2)
                        frame.h = height
                        -- 高解像度用にsizeだけを倍にした文字も表示枠に合わせる。
                        text.size = math.min(text.size, height)
                    end
                    if frame.y then frame.y = frame.y - shift + offsetY end
                end
            end
        end
    end
    adjust(skin.destination, 0)
    -- 選曲バー下端のランプと英字の下端が重ならないようにする。
    if skin.songlist then adjust(skin.songlist.text, 5) end
    return skin
end

return compat
