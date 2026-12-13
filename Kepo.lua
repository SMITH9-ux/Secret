--[[
    ╔═══════════════════════════════════════════════════════════════╗
    ║                 ⚡ INDO-KOST ULTRA HUB v2.5 ⚡                 ║
    ║                    👑 SMITH GANTENG 👑                        ║
    ║       Modern Cyber Dark Edition - All-In-One Automation       ║
    ║  - Auto Plant: Multi-Plot Selection + Auto TP ke Plot         ║
    ║  - Auto Clean: Remote Signal + Auto Prompt + TP Jarak Jauh    ║
    ║  - Anti-AFK: Cegah Kick Idle 20 Menit (Tombol Terpisah)       ║
    ║  - Alur Clean: Bersih > Tunggu Sampah > Ambil > Buang         ║
    ║  - Anti-Detect: Jitter TP + Random Delay + Rate Limit         ║
    ║  - Kompatibel multi-executor (fallback otomatis)              ║
    ║  - Auto Acc Penyewa + Spin Gratis saat 10 Penyewa (Terpisah)  ║
    ║  - High-End Glassmorphism UI with UIGradient & Micro-Tweens   ║
    ╚═══════════════════════════════════════════════════════════════╝
--]]

-- SERVICES
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local okCoreGui, CoreGui = pcall(function() return game:GetService("CoreGui") end)
if not okCoreGui then CoreGui = nil end

local okVirtualUser, VirtualUser = pcall(function() return game:GetService("VirtualUser") end)
if not okVirtualUser then VirtualUser = nil end

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ========================================================
-- CONFIGURATION & STATE
-- ========================================================
local isScriptRunning = true
local Connections = {}

-- ========================================================
-- INDEKS RINGAN (ANTI-LAG): daftar TextLabel/TextButton di PlayerGui dan ValueBase di LocalPlayer
-- Dibangun sekali, lalu diperbarui lewat event. Menggantikan GetDescendants() berulang yang
-- membuat tabel ribuan objek dan memicu garbage collection (penyebab FPS turun).
-- ========================================================
local GuiTexts = {}      -- set: [TextLabel|TextButton] = true
local PlayerValues = {}  -- set: [ValueBase] = true
do
    local function addGui(d)
        if d:IsA("TextLabel") or d:IsA("TextButton") then GuiTexts[d] = true end
    end
    local function addVal(d)
        if d:IsA("ValueBase") then PlayerValues[d] = true end
    end
    for _, d in ipairs(PlayerGui:GetDescendants()) do addGui(d) end
    for d in pairs(PlayerValues) do addVal(d) end
    table.insert(Connections, PlayerGui.DescendantAdded:Connect(addGui))
    table.insert(Connections, PlayerGui.DescendantRemoving:Connect(function(d) GuiTexts[d] = nil end))
    table.insert(Connections, LocalPlayer.DescendantAdded:Connect(addVal))
    table.insert(Connections, LocalPlayer.DescendantRemoving:Connect(function(d) PlayerValues[d] = nil end))
end

-- CACHE DESCENDANT WORKSPACE (RINGAN)
-- Sebelumnya tiap scan memanggil Workspace:GetDescendants() yang membuat tabel ribuan objek
-- setiap kali (berat + memicu lag GC). Sekarang daftar dibuat SEKALI saat pertama dipakai,
-- lalu dijaga lewat event DescendantAdded/Removing. Tidak ada biaya sama sekali kalau tidak ada fitur yang scan.
local getWorldDescendants = (function()
    local list, index, count = nil, {}, 0

    local function add(obj)
        if index[obj] then return end
        count += 1
        list[count] = obj
        index[obj] = count
    end

    local function remove(obj)
        local i = index[obj]
        if not i then return end
        local last = list[count]
        list[i] = last
        index[last] = i
        list[count] = nil
        index[obj] = nil
        count -= 1
    end

    return function()
        if list then return list end
        list = {}
        table.insert(Connections, Workspace.DescendantAdded:Connect(add))
        table.insert(Connections, Workspace.DescendantRemoving:Connect(remove))
        for _, obj in ipairs(Workspace:GetDescendants()) do add(obj) end
        return list
    end
end)()

-- 1. Auto Plant Configuration
local PlantConfig = {
    CROP_NAME = "Cabai",
    BUY_COUNT = 100,
    INTER_ACTION_DELAY = 0.15,
    CYCLE_COOLDOWN = 0.10,
    DEFAULT_LAHAN = "Semua Plot 4",
    USE_TELEPORT = true, -- Auto TP: teleport ke tiap plot sebelum menanam
    TP_SETTLE_DELAY = 0.05, -- jeda singkat setelah teleport sebelum tanam
    PLOT4_RADIUS = 1000, -- radius (studs) auto plant khusus Plot 4; plot di luar radius dilewati
    PLOT_DETECT_RADIUS = 8 -- radius (studs) dari titik plot lahan untuk mengenali bibit yang ditanam
}

local LAHAN_LIST = {
    ["Plot 4 Kanan 1"] = {
        Vector3.new(-524.1873168945312, 15.5, -308.36993408203125),
        Vector3.new(-539.720703125, 15.5, -309.0425720214844),
        Vector3.new(-557.5257568359375, 15.5, -310.53521728515625),
        Vector3.new(-575.1414794921875, 15.5, -312.2712097167969),
        Vector3.new(-594.4540405273438, 15.5, -311.93402099609375),
        Vector3.new(-627.4417114257812, 15.499998092651367, -313.681640625),
        Vector3.new(-610.0003662109375, 15.5, -309.58355712890625),
    },
    ["Plot 4 Kanan 2"] = {
        Vector3.new(-481.1759033203125, 15.5, -312.5938720703125),
        Vector3.new(-447.9565734863281, 15.500000953674316, -313.7166748046875),
        Vector3.new(-429.1582946777344, 15.500000953674316, -313.7612609863281),
        Vector3.new(-413.0259094238281, 15.5, -314.4434814453125),
        Vector3.new(-395.03643798828125, 15.5, -314.36480712890625),
        Vector3.new(-378.6339111328125, 15.500000953674316, -315.72528076171875),
    },
    ["Plot 4 Kiri A"] = {
        Vector3.new(-376.51953125, 15.499998092651367, -238.30813598632812),
        Vector3.new(-395.7886657714844, 15.5, -238.7544403076172),
        Vector3.new(-411.9199523925781, 15.5, -238.71746826171875),
        Vector3.new(-430.12469482421875, 15.5, -238.633544921875),
        Vector3.new(-446.92437744140625, 15.5, -238.82785034179688),
        Vector3.new(-464.1773986816406, 15.5, -238.52267456054688),
        Vector3.new(-479.4200439453125, 15.5, -237.79177856445312),
    },
    ["Plot 4 Kiri B"] = {
        Vector3.new(-626.8344116210938, 15.5, -230.7158660888672),
        Vector3.new(-523.2505493164062, 15.5, -229.5054931640625),
        Vector3.new(-540.0543823242188, 15.5, -229.42343139648438),
        Vector3.new(-558.4065551757812, 15.5, -228.7265167236328),
        Vector3.new(-574.9323120117188, 15.5, -229.35032653808594),
        Vector3.new(-592.9701538085938, 15.5, -228.72628784179688),
        Vector3.new(-609.5208740234375, 15.5, -228.6973114013672),
    },
}

local function mergePlotGroups(names)
    local combined = {}
    for _, name in ipairs(names) do
        local plots = LAHAN_LIST[name]
        if plots then
            for _, pos in ipairs(plots) do
                table.insert(combined, pos)
            end
        end
    end
    return combined
end

local LAHAN_CATEGORIES = {
    "Semua Plot 4",
    "Plot 4 Kanan 1",
    "Plot 4 Kanan 2",
    "Plot 4 Kiri A",
    "Plot 4 Kiri B"
}

local LAHAN_PRESETS = {
    ["Semua Plot 4"]   = mergePlotGroups({"Plot 4 Kanan 1", "Plot 4 Kanan 2", "Plot 4 Kiri A", "Plot 4 Kiri B"}),
    ["Plot 4 Kanan 1"] = LAHAN_LIST["Plot 4 Kanan 1"],
    ["Plot 4 Kanan 2"] = LAHAN_LIST["Plot 4 Kanan 2"],
    ["Plot 4 Kiri A"]  = LAHAN_LIST["Plot 4 Kiri A"],
    ["Plot 4 Kiri B"]  = LAHAN_LIST["Plot 4 Kiri B"],
}

local currentLahanIndex = 1
for idx, name in ipairs(LAHAN_CATEGORIES) do
    if name == PlantConfig.DEFAULT_LAHAN then
        currentLahanIndex = idx
        break
    end
end

local function getActivePlots()
    local name = LAHAN_CATEGORIES[currentLahanIndex]
    return LAHAN_PRESETS[name] or {}
end

-- 2. Auto Clean Configuration
local CleanConfig = {
    TargetName = "kotoran",
    TargetMaterial = Enum.Material.Plastic,
    DefaultKosanID = "", -- kosong: ID owner dideteksi otomatis dari kosan sendiri
    DefaultRadius = 9999, -- Default Jarak Jauh (9999 studs untuk jangkauan global)
    DefaultLoop = 0.1, -- Dipercepat dari 0.5s ke 0.1s
    MinLoopInterval = 0.02,
}

local CleanState = {
    CurrentKosanID = CleanConfig.DefaultKosanID,
    KosanOwner = "",
    RoomNumber = "",
    Radius = CleanConfig.DefaultRadius,
    LoopInterval = CleanConfig.DefaultLoop,
    USE_TELEPORT = true, -- Mode Jarak Jauh (Auto TP ke kotoran)
    AutoKosan = true,     -- Auto deteksi kosan sendiri + hanya bersihkan kotoran di kosan kita
    KosanDetected = false,-- true kalau kosan sendiri berhasil ditemukan
    KosanModel = nil,     -- Model/Folder kosan kita (hasil deteksi)
    LastDetect = 0
}

local function parseKosanID(idString)
    local parts = string.split(tostring(idString), "_")
    local a, b = parts[1], parts[2]
    if a == nil or a == "" then a = "-" end
    if b == nil or b == "" then b = "-" end
    return a, b
end
CleanState.KosanOwner, CleanState.RoomNumber = parseKosanID(CleanState.CurrentKosanID)

-- ========================================================
-- AUTO-DETECT KOSAN SENDIRI (berdasarkan UserId, tanpa input manual)
-- ========================================================
-- Mencari model/folder kosan di Workspace yang ID atau attribute-nya cocok
-- dengan UserId milik kita sendiri (format umum game ini: "UserID_RoomID",
-- contoh "UserID_RoomID"), lalu mengisi CleanState otomatis.
-- CATATAN: ini pencarian berdasarkan pola nama/attribute yang sudah dipakai
-- di bagian lain script (lihat extractKosanId & isOwnedByMe). Kalau struktur
-- kosan di game berbeda dari dugaan, hasilnya bisa tidak ketemu — di situasi
-- itu silakan isi manual seperti biasa lewat kotak ID KOSAN.
local function autoDetectOwnKosan()
    local myId = tostring(LocalPlayer.UserId)
    local myName = string.lower(LocalPlayer.Name)
    local myDisp = string.lower(LocalPlayer.DisplayName)
    local idPat = myId .. "_%d+"
    local char = LocalPlayer.Character

    local function isMe(v)
        local sv = string.lower(tostring(v))
        return sv == myId or sv == myName or sv == myDisp
    end

    local function ownerLikeKey(k)
        local lk = string.lower(tostring(k))
        return string.find(lk, "owner", 1, true) or string.find(lk, "pemilik", 1, true)
            or string.find(lk, "user", 1, true) or string.find(lk, "player", 1, true)
            or string.find(lk, "uid", 1, true)
    end

    -- container (Model/Folder) untuk sebuah objek hasil temuan
    local function containerOf(obj)
        if obj:IsA("BasePart") then
            local p = obj.Parent
            if p and p ~= Workspace and (p:IsA("Model") or p:IsA("Folder")) then return p end
        end
        return obj
    end

    -- cari Model/Folder yang namanya persis sama dengan ID (untuk ID yang dipelajari dari server)
    local function findInstByName(id)
        for _, obj in ipairs(getWorldDescendants()) do
            if obj.Name == id and (obj:IsA("Model") or obj:IsA("Folder")) then return obj end
        end
        return nil
    end

    -- 0. ID yang dikirim server ke kita (paling akurat; dipelajari dari event KosanStateService)
    if CleanState.LearnedKosanID then
        return true, CleanState.LearnedKosanID, findInstByName(CleanState.LearnedKosanID)
    end

    -- 1. Data di LocalPlayer: attribute / Value berisi "UserID_RoomID"
    do
        local okA, pAttrs = pcall(function() return LocalPlayer:GetAttributes() end)
        if okA and pAttrs then
            for _, v in pairs(pAttrs) do
                local m = string.match(tostring(v), idPat)
                if m then return true, m, nil end
            end
        end
        for d in pairs(PlayerValues) do
            if d:IsA("ValueBase") then
                local okV, val = pcall(function() return d.Value end)
                if okV and val ~= nil then
                    local m = string.match(tostring(val), idPat)
                    if m then return true, m, nil end
                end
            end
        end
    end

    -- 2. Scan nama objek + Value di Workspace (nama mengandung "UserID_RoomID")
    local plainInst, ownerInst, ownerId = nil, nil, nil
    local world = getWorldDescendants()
    for _, obj in ipairs(world) do
        if obj:IsA("Model") or obj:IsA("Folder") or obj:IsA("BasePart") then
            local n = obj.Name
            local m = string.match(n, idPat)
            if m then return true, m, containerOf(obj) end

            -- nama sama persis dengan UserId / nama kita (bukan karakter kita)
            if not plainInst and (obj:IsA("Model") or obj:IsA("Folder")) then
                local ln = string.lower(n)
                if (n == myId or ln == myName or ln == myDisp)
                    and not (char and (obj == char or obj:IsDescendantOf(char)))
                    and not Players:GetPlayerFromCharacter(obj) then
                    plainInst = obj
                end
            end
        elseif obj:IsA("ValueBase") then
            local okV, val = pcall(function() return obj.Value end)
            if okV and val ~= nil then
                local m = string.match(tostring(val), idPat)
                if m then return true, m, containerOf(obj.Parent or obj) end
                if not ownerInst and ownerLikeKey(obj.Name) and isMe(val)
                    and obj.Parent and obj.Parent ~= Workspace
                    and not (char and obj:IsDescendantOf(char)) then
                    ownerInst = obj.Parent
                end
            end
        end
    end

    -- 3. Scan Attribute Model/Folder: nilai berisi "UserID_RoomID", atau Owner = kita
    for _, obj in ipairs(world) do
        if obj:IsA("Model") or obj:IsA("Folder") then
            local okAttr, attrs = pcall(function() return obj:GetAttributes() end)
            if okAttr and attrs and next(attrs) ~= nil then
                local ownerHit = false
                for k, v in pairs(attrs) do
                    local m = string.match(tostring(v), idPat)
                    if m then return true, m, obj end
                    if ownerLikeKey(k) and isMe(v) then ownerHit = true end
                end
                if ownerHit and not (char and (obj == char or obj:IsDescendantOf(char))) then
                    local idv = attrs.KosanID or attrs.kosanId or attrs.Id or attrs.ID
                        or attrs.RoomId or attrs.RoomNumber or attrs.Room or attrs.Kamar
                    if idv ~= nil then
                        local sid = tostring(idv)
                        if string.match(sid, "^%d+_%d+$") then
                            return true, sid, obj
                        end
                        return true, myId .. "_" .. sid, obj
                    end
                    ownerInst = ownerInst or obj
                end
            end
        end
    end

    -- 4. Cadangan: model bernama UserId/nama kita, atau model dengan Owner = kita (ID tidak eksplisit)
    if plainInst then return true, plainInst.Name, plainInst end
    if ownerInst then return true, ownerInst.Name, ownerInst end
    return false, nil, nil
end

-- Cetak diagnostik ke console (F9) supaya struktur kosan di game bisa dilihat kalau deteksi gagal
local lastKosanDump = 0
local function dumpKosanDiagnostics()
    if os.clock() - lastKosanDump < 20 then return end
    lastKosanDump = os.clock()
    local myId, myName = tostring(LocalPlayer.UserId), LocalPlayer.Name
    local lname = string.lower(myName)
    local char = LocalPlayer.Character
    print("========== [IndoKost] DIAGNOSTIK KOSAN ==========")
    print("UserId:", myId, "| Nama:", myName, "| Display:", LocalPlayer.DisplayName)
    print("ID dari server:", CleanState.LearnedKosanID or "(belum ada)")

    print("Anak langsung Workspace:")
    local n = 0
    for _, c in ipairs(Workspace:GetChildren()) do
        n += 1
        if n > 40 then print("   ...") break end
        print("  ", c.ClassName, c.Name, "(" .. #c:GetChildren() .. " anak)")
    end

    print("Objek yang namanya mengandung UserId/nama kita (maks 15):")
    local hits = 0
    for _, obj in ipairs(getWorldDescendants()) do
        local ln = string.lower(obj.Name)
        if string.find(ln, myId, 1, true) or (#lname >= 4 and string.find(ln, lname, 1, true)) then
            if not (char and (obj == char or obj:IsDescendantOf(char))) then
                hits += 1
                print("  ", obj.ClassName, obj:GetFullName())
                if hits >= 15 then break end
            end
        end
    end
    if hits == 0 then print("   (tidak ada)") end

    print("Contoh path objek kotoran (maks 3):")
    local dirt = 0
    local tname = string.lower(CleanConfig.TargetName)
    for _, obj in ipairs(getWorldDescendants()) do
        if obj:IsA("BasePart") and string.lower(obj.Name) == tname then
            dirt += 1
            print("  ", obj:GetFullName())
            if dirt >= 3 then break end
        end
    end
    if dirt == 0 then print("   (tidak ada kotoran di Workspace saat ini)") end

    print("Attribute LocalPlayer:")
    local okA, pAttrs = pcall(function() return LocalPlayer:GetAttributes() end)
    if okA and pAttrs and next(pAttrs) ~= nil then
        for k, v in pairs(pAttrs) do print("  ", k, "=", tostring(v)) end
    else
        print("   (kosong)")
    end
    print("======== kirim output ini ke pembuat script ========")
end

-- Terapkan hasil deteksi ke CleanState (dipanggil saat start & lewat tombol GUI)
local function applyDetectedKosan(showLog)
    local ok, id, inst = autoDetectOwnKosan()
    if ok and id and id ~= "" then
        CleanState.CurrentKosanID = id
        CleanState.KosanModel = inst
        CleanState.KosanDetected = true
        CleanState.KosanOwner, CleanState.RoomNumber = parseKosanID(id)
        if showLog then
            print("[IndoKost] Kosan sendiri terdeteksi otomatis: " .. id)
        end
        return true, id
    end
    if showLog then
        warn("[IndoKost] Kosan sendiri tidak terdeteksi otomatis, silakan isi manual di kotak ID KOSAN. Lihat diagnostik di console (F9).")
        pcall(dumpKosanDiagnostics)
    end
    return false, nil
end

-- Coba deteksi otomatis sekali saat script dimuat (diam-diam, tidak mengganggu kalau gagal)
pcall(function() applyDetectedKosan(false) end)

-- ========================================================
-- HELPER: SAFE TELEPORT (JARAK JAUH)
-- ========================================================
local function safeTeleport(targetPos: Vector3)
    local char = LocalPlayer.Character
    if not char then return end

    local hum = char:FindFirstChildWhichIsA("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")

    if hum and hum.Sit then
        hum.Sit = false
    end

    if hrp then
        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)
        local _adPos = (AntiDetect and AntiDetect.cfg.Enabled) and AntiDetect.jitterPos(targetPos) or targetPos
        hrp.CFrame = CFrame.new(_adPos + Vector3.new(0, 3, 0))
    end
end

-- ========================================================
-- COMPAT LAYER (MULTI-EXECUTOR)
-- ========================================================
-- Menekan ProximityPrompt: pakai fireproximityprompt bila ada,
-- jika tidak ada pakai simulasi tahan tombol (InputHoldBegin/End)
local function firePrompt(prompt)
    if typeof(fireproximityprompt) == "function" then
        local ok = pcall(fireproximityprompt, prompt)
        if ok then return true end
    end

    local ok = pcall(function()
        prompt:InputHoldBegin()
        task.wait((prompt.HoldDuration or 0) + 0.05)
        prompt:InputHoldEnd()
    end)
    return ok
end

local function getExecutorName()
    if typeof(identifyexecutor) == "function" then
        local ok, name, version = pcall(identifyexecutor)
        if ok and name then
            return tostring(name) .. (version and (" " .. tostring(version)) or "")
        end
    end
    return "Unknown"
end

print(string.format("[IndoKost] Executor: %s | fireproximityprompt: %s | firesignal: %s | gethui: %s",
    getExecutorName(),
    typeof(fireproximityprompt) == "function" and "ya" or "fallback",
    typeof(firesignal) == "function" and "ya" or "fallback",
    typeof(gethui) == "function" and "ya" or "CoreGui/PlayerGui"))

-- ========================================================
-- NETWORK RESOLVERS
-- ========================================================
-- Knit Tanam Service
local function resolvePlantRemote(remoteName: string)
    local success, remote = pcall(function()
        return ReplicatedStorage
            :WaitForChild("NKSystem", 5)
            :WaitForChild("Packages", 5)
            :WaitForChild("Knit", 5)
            :WaitForChild("Services", 5)
            :WaitForChild("TanamService", 5)
            :WaitForChild("RF", 5)
            :WaitForChild(remoteName, 5)
    end)
    return if success then remote else nil
end

local beliBibitRF = resolvePlantRemote("BeliBibit")
local tanamRF = resolvePlantRemote("Tanam")

-- Kosan Clean Remote
local CleanEvent = nil
pcall(function()
    CleanEvent = ReplicatedStorage
        :WaitForChild("NKSystem", 5)
        :WaitForChild("Packages", 5)
        :WaitForChild("Knit", 5)
        :WaitForChild("Services", 5)
        :WaitForChild("KosanStateService", 5)
        :WaitForChild("RE", 5)
        :WaitForChild("CleanProgress", 5)
end)

-- Belajar ID kosan kita dari event server (KosanStateService.RE.*): kalau ada argumen
-- berisi "UserID_RoomID" milik kita, itu ID kosan yang dipakai game. Pasif, tanpa scan.
pcall(function()
    local pat = tostring(LocalPlayer.UserId) .. "_%d+"
    local function scan(v, depth)
        local t = type(v)
        if t == "string" then
            return string.match(v, pat)
        elseif t == "table" and depth < 3 then
            for _, x in pairs(v) do
                local r = scan(x, depth + 1)
                if r then return r end
            end
        end
        return nil
    end
    local folder = CleanEvent and CleanEvent.Parent
    if not folder then return end
    for _, re in ipairs(folder:GetChildren()) do
        if re:IsA("RemoteEvent") then
            table.insert(Connections, re.OnClientEvent:Connect(function(...)
                for i = 1, select("#", ...) do
                    local id = scan((select(i, ...)), 1)
                    if id and id ~= CleanState.LearnedKosanID then
                        CleanState.LearnedKosanID = id
                        if CleanState.AutoKosan and CleanState.DetectNow then
                            pcall(CleanState.DetectNow, false)
                        end
                    end
                end
            end))
        end
    end
end)

-- Kirim permintaan bersih ke SERVER (FireServer). Jangan pakai firesignal pada OnClientEvent:
-- itu menjalankan handler progress milik game dengan argumen yang salah tipe (error string < number / clamp).
local function fireCleanSignal(targetId)
    if not CleanEvent then return end
    pcall(function() CleanEvent:FireServer(targetId, "Kotor", true) end)
end

local function findNearestDirt()
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return nil end
    local rootPos = char.HumanoidRootPart.Position

    -- Auto Kosan: kalau kosan kita sudah terdeteksi, abaikan kotoran di kosan orang lain
    local isMine = nil
    if CleanState.AutoKosan then
        -- OWNER ONLY: tanpa kosan sendiri yang terdeteksi, jangan bersihkan apa pun
        if not (CleanState.KosanDetected and CleanState.MakeOwnerCheck) then return nil end
        isMine = CleanState.MakeOwnerCheck()
    end

    local targetName = CleanConfig.TargetName:lower()
    local nearest, minDist = nil, CleanState.Radius
    for _, obj in ipairs(getWorldDescendants()) do
        if obj:IsA("BasePart") and obj.Name:lower() == targetName then
            if obj.Material == CleanConfig.TargetMaterial then
                local dist = (obj.Position - rootPos).Magnitude
                if dist <= minDist and (not isMine or isMine(obj)) then
                    minDist = dist
                    nearest = obj
                end
            end
        end
    end
    return nearest
end

-- ========================================================
-- AUTO SAMPAH (BAGIAN DARI AUTO CLEAN): AMBIL + BUANG
-- ========================================================
local TrashConfig = {
    -- Kata kunci (huruf kecil). Dicocokkan dengan nama/teks ProximityPrompt
    -- dan nama 3 parent di atasnya. Sesuaikan dengan nama objek di game.
    PickupKeywords  = { "sampah", "trash", "garbage", "litter" },
    DisposeKeywords = { "tong sampah", "tempat sampah", "trashcan", "trash can", "trash bin", "dustbin", "buang", "dispose" },
    CleanDoneStreak = 3, -- berapa kali cek berturut-turut tanpa kotoran sebelum cek persen kebersihan

    -- Tunggu kebersihan rumah 100% sebelum lanjut ke sampah
    RequireFullClean = true,
    CleanPercentKeywords = { "bersih", "clean", "kebersihan", "kotor" }, -- teks/nama UI persen kebersihan
    CleanPercentTimeout = 0, -- detik. 0 = tunggu 100% tanpa batas waktu; isi mis. 120 agar tidak macet

    -- Deteksi "penuh" (mode gabungan: ambil sampai penuh dulu, baru buang)
    MaxCarry = 5, -- kapasitas bawa sampah. SESUAIKAN dengan game
    FullKeywords = { "penuh", "inventory full", "backpack full", "bag full" },
    NoPromptLimit = 3,        -- berapa kali berturut-turut tidak ada target sebelum ganti fase
    DisposePhaseTimeout = 20, -- detik, batas maksimal fase buang sebelum balik ambil

    -- Kecepatan buang sampah (burst: 1x cari tong + 1x TP, lalu tembak berturut-turut)
    DisposeSettleDelay = 0.03,  -- jeda setelah TP ke tong sebelum mulai buang
    DisposeStartDelay = 0,      -- detik, jeda sebelum mulai membuang (bisa diubah dari GUI)
    DisposeFireDelay = 0.04,    -- jeda antar buang sampah di tong yang sama
    DisposeLoopInterval = 0.1,  -- jeda antar loop selama fase BUANG (menggantikan LoopInterval)

    -- Tunggu pembuangan selesai dulu baru pindah (supaya tidak keburu TP sebelum server memproses)
    WaitDisposeDone = true,      -- true = tetap di tong sampai sampah benar-benar habis
    DisposeConfirmTimeout = 0.5, -- detik, batas tunggu sampah habis dari tas (lewat ini tetap lanjut)
    DisposeRetryDelay = 0.1,     -- jeda tembak ulang untuk sisa sampah yang belum terbuang
    DisposeAfterDelay = 0.1,     -- jeda tambahan setelah selesai, memberi waktu server memproses

    -- Buang hanya ke tong milik kosan sendiri
    OwnBinOnly = true,          -- true = hanya tong yang cocok dengan ID kosan / owner kita
    DisposeFallbackRadius = 150 -- studs. Bila tidak ada tong yang cocok owner, pakai tong terdekat
                                -- dari lokasi ambil sampah dalam radius ini. 0 = tanpa fallback
}

local TrashState = {
    Enabled = true,         -- ikut alur sampah setelah rumah bersih
    Phase = "BERSIH",       -- "BERSIH" > "TUNGGU" > "AMBIL" > "BUANG"
    PickupCount = 0,
    DisposeCount = 0,
    PickedSinceDispose = 0,
    DisposedThisPhase = 0,
    ToolDetected = false,   -- true bila sampah terdeteksi sebagai Tool di Backpack
    NoticeCached = false,
    HomePos = nil,          -- lokasi terakhir ambil sampah (jangkar kosan sendiri)
    LastBinLogged = nil
}

local onTrashUpdate = function() end -- diisi oleh GUI

local function hasKeyword(text, list)
    for _, kw in ipairs(list) do
        if string.find(text, kw, 1, true) then
            return true
        end
    end
    return false
end

local function promptSignature(prompt)
    local parts = { prompt.Name, prompt.ActionText, prompt.ObjectText }
    local inst = prompt.Parent
    for _ = 1, 3 do
        if not inst or inst == Workspace then break end
        table.insert(parts, inst.Name)
        inst = inst.Parent
    end
    return string.lower(table.concat(parts, " "))
end

local function promptPosition(prompt)
    local parent = prompt.Parent
    if not parent then return nil end
    if parent:IsA("BasePart") then
        return parent.Position
    elseif parent:IsA("Attachment") then
        return parent.WorldPosition
    elseif parent:IsA("Model") then
        local ok, pivot = pcall(function() return parent:GetPivot() end)
        if ok then return pivot.Position end
    end
    return nil
end

-- Token identitas kosan sendiri (huruf kecil, minimal 4 karakter agar tidak salah cocok)
local function ownerTokens()
    local tokens = {}
    local function add(v)
        v = string.lower(tostring(v or ""))
        if #v >= 4 and v ~= "-" then table.insert(tokens, v) end
    end
    add(CleanState.CurrentKosanID) -- UserID_RoomID lengkap
    add(CleanState.KosanOwner)     -- UserID pemilik
    add(LocalPlayer.UserId)
    add(LocalPlayer.Name)
    add(LocalPlayer.DisplayName)
    return tokens
end

-- Apakah objek (atau salah satu parent-nya sampai Workspace) milik kosan kita?
-- Dicek lewat nama dan Attribute (mis. Owner / UserId / KosanID).
local function isOwnedByMe(inst, tokens)
    local node = inst
    while node and node ~= Workspace and node ~= game do
        local lname = string.lower(node.Name)
        for _, tk in ipairs(tokens) do
            if string.find(lname, tk, 1, true) then return true end
        end

        local okAttr, attrs = pcall(function() return node:GetAttributes() end)
        if okAttr and attrs then
            for _, value in pairs(attrs) do
                local sv = string.lower(tostring(value))
                for _, tk in ipairs(tokens) do
                    if sv == tk or string.find(sv, tk, 1, true) then return true end
                end
            end
        end

        node = node.Parent
    end
    return false
end

-- Pemeriksa kepemilikan untuk kotoran: di dalam model kosan kita, atau cocok token owner
CleanState.MakeOwnerCheck = function()
    local model = CleanState.KosanModel
    if model and not model.Parent then model = nil end
    local tokens = ownerTokens()
    return function(obj)
        if model and obj:IsDescendantOf(model) then return true end
        return isOwnedByMe(obj, tokens)
    end
end

local function logBinChoice(prompt, owned)
    if prompt == TrashState.LastBinLogged then return end
    TrashState.LastBinLogged = prompt
    if prompt then
        print(string.format("[IndoKost] Tong dipilih (%s): %s",
            owned and "cocok owner" or "fallback terdekat", prompt:GetFullName()))
    else
        warn("[IndoKost] Tidak ada tong milik kosan sendiri yang ditemukan (cek ID kosan / DisposeFallbackRadius)")
    end
end

local function findNearestTrashPrompt(isDispose)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end

    -- OWNER ONLY (Auto Kosan ON): hanya prompt milik kosan sendiri, tanpa cadangan ke kosan orang lain
    if CleanState.AutoKosan then
        if not (CleanState.KosanDetected and CleanState.MakeOwnerCheck) then return nil end
        local isMine = CleanState.MakeOwnerCheck()
        local bestOwn, bestOwnDist = nil, math.huge
        for _, obj in ipairs(getWorldDescendants()) do
            if obj:IsA("ProximityPrompt") and obj.Enabled then
                local sig = promptSignature(obj)
                local isBin = hasKeyword(sig, TrashConfig.DisposeKeywords)
                local match
                if isDispose then
                    match = isBin
                else
                    match = (not isBin) and hasKeyword(sig, TrashConfig.PickupKeywords)
                end
                if match then
                    local pos = promptPosition(obj)
                    if pos then
                        local dist = (pos - hrp.Position).Magnitude
                        if dist < bestOwnDist and isMine(obj) then
                            bestOwnDist = dist
                            bestOwn = obj
                        end
                    end
                end
            end
        end
        return bestOwn
    end

    local ownOnly = isDispose and TrashConfig.OwnBinOnly
    local tokens = ownOnly and ownerTokens() or nil
    local anchor = TrashState.HomePos or hrp.Position

    local best, bestDist = nil, math.huge   -- terdekat (atau terdekat milik sendiri)
    local fb, fbDist = nil, math.huge       -- cadangan: terdekat dari jangkar kosan

    for _, obj in ipairs(getWorldDescendants()) do
        if obj:IsA("ProximityPrompt") and obj.Enabled then
            local sig = promptSignature(obj)
            local isBin = hasKeyword(sig, TrashConfig.DisposeKeywords)
            local match
            if isDispose then
                match = isBin
            else
                -- Pick up: cocok "sampah" tapi BUKAN tempat sampah
                match = (not isBin) and hasKeyword(sig, TrashConfig.PickupKeywords)
            end

            if match then
                local pos = promptPosition(obj)
                if pos then
                    local dist = (pos - hrp.Position).Magnitude
                    if ownOnly then
                        if isOwnedByMe(obj, tokens) then
                            if dist < bestDist then
                                bestDist = dist
                                best = obj
                            end
                        elseif TrashConfig.DisposeFallbackRadius > 0 then
                            local d2 = (pos - anchor).Magnitude
                            if d2 <= TrashConfig.DisposeFallbackRadius and d2 < fbDist then
                                fbDist = d2
                                fb = obj
                            end
                        end
                    elseif dist < bestDist then
                        bestDist = dist
                        best = obj
                    end
                end
            end
        end
    end

    if ownOnly then
        local chosen = best or fb
        logBinChoice(chosen, best ~= nil)
        return chosen
    end
    return best
end

-- Hitung sampah yang sedang dibawa (Tool di Backpack / Character)
local function getCarriedTrash()
    local n = 0
    local function scan(container)
        if not container then return end
        for _, item in ipairs(container:GetChildren()) do
            if item:IsA("Tool") and hasKeyword(string.lower(item.Name), TrashConfig.PickupKeywords) then
                n += 1
            end
        end
    end
    scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
    scan(LocalPlayer.Character)
    return n
end

-- Cek notifikasi "penuh" yang tampil di layar
local function guiShown(obj)
    local inst = obj
    while inst and inst ~= PlayerGui do
        if inst.Name == "IndoKostUltraHub" then return false end
        if inst:IsA("GuiObject") and not inst.Visible then return false end
        if inst:IsA("ScreenGui") and not inst.Enabled then return false end
        inst = inst.Parent
    end
    return true
end

local lastNoticeScan = 0
local function fullNoticeVisible()
    if os.clock() - lastNoticeScan < 1 then
        return TrashState.NoticeCached
    end
    lastNoticeScan = os.clock()

    local found = false
    for obj in pairs(GuiTexts) do
        if obj:IsA("TextLabel") and obj.Text ~= "" and obj.TextTransparency < 1 and guiShown(obj) then
            if hasKeyword(string.lower(obj.Text), TrashConfig.FullKeywords) then
                found = true
                break
            end
        end
    end
    TrashState.NoticeCached = found
    return found
end

local function isTrashFull()
    local carried = getCarriedTrash()
    if carried > 0 then TrashState.ToolDetected = true end

    -- 1) Jumlah sampah di tas mencapai kapasitas
    if carried >= TrashConfig.MaxCarry then return true end
    -- 2) Muncul notifikasi tas penuh di layar
    if fullNoticeVisible() then return true end
    -- 3) Cadangan (sampah bukan Tool): hitung jumlah pick up
    if not TrashState.ToolDetected and TrashState.PickedSinceDispose >= TrashConfig.MaxCarry then
        return true
    end
    return false
end

local function isTrashEmpty()
    if TrashState.DisposedThisPhase < 1 then return false end
    if TrashState.ToolDetected then
        return getCarriedTrash() == 0
    end
    local need = math.clamp(TrashState.PickedSinceDispose, 1, TrashConfig.MaxCarry)
    return TrashState.DisposedThisPhase >= need
end

-- Baca persen kebersihan rumah dari UI game (teks berisi angka + "%")
-- Return: angka 0-100, atau nil bila tidak ditemukan
local lastPctScan = 0
local cachedPct = nil
local function readCleanPercent()
    if os.clock() - lastPctScan < 0.5 then
        return cachedPct
    end
    lastPctScan = os.clock()

    local found = nil
    for obj in pairs(GuiTexts) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and guiShown(obj) then
            local text = string.lower(obj.Text)
            local num = string.match(text, "(%d+%.?%d*)%s*%%")
            if num then
                -- Cocokkan teks + nama objek & 3 parent dengan kata kunci kebersihan
                local parts = { text, obj.Name }
                local inst = obj.Parent
                for _ = 1, 3 do
                    if not inst or inst == PlayerGui then break end
                    table.insert(parts, string.lower(inst.Name))
                    inst = inst.Parent
                end
                if hasKeyword(table.concat(parts, " "), TrashConfig.CleanPercentKeywords) then
                    found = tonumber(num)
                    break
                end
            end
        end
    end

    cachedPct = found
    return found
end

-- Return: "noprompt" | "nofire" | "ok"
local function trashStep(isDispose)
    local prompt = findNearestTrashPrompt(isDispose)
    if not prompt then return "noprompt" end

    if CleanState.USE_TELEPORT then
        local pos = promptPosition(prompt)
        if pos then
            safeTeleport(pos)
            task.wait(0.06)
        end
    end

    local ok = pcall(function()
        prompt.RequiresLineOfSight = false
        prompt.MaxActivationDistance = 999999
        prompt.HoldDuration = 0
        if not firePrompt(prompt) then error("firePrompt gagal") end
    end)

    if not ok then return "nofire" end

    if isDispose then
        TrashState.DisposeCount += 1
        TrashState.DisposedThisPhase += 1
    else
        local hp = promptPosition(prompt)
        if hp then TrashState.HomePos = hp end
        TrashState.PickupCount += 1
        TrashState.PickedSinceDispose += 1
    end
    return "ok"
end

local isCleanRunning = false
local cleanThread = nil

-- Buang cepat: cari tong 1x, TP 1x, lalu buang semua sampah berturut-turut
-- Return: "noprompt" | "nofire" | "ok"
local function disposeBurst()
    local prompt = findNearestTrashPrompt(true)
    if not prompt then return "noprompt" end

    if CleanState.USE_TELEPORT then
        local pos = promptPosition(prompt)
        if pos then
            safeTeleport(pos)
            task.wait(TrashConfig.DisposeSettleDelay)
        end
    end

    if TrashConfig.DisposeStartDelay > 0 and isCleanRunning and isScriptRunning then
        task.wait(TrashConfig.DisposeStartDelay)
    end

    pcall(function()
        prompt.RequiresLineOfSight = false
        prompt.MaxActivationDistance = 999999
        prompt.HoldDuration = 0
    end)

    local shots
    if TrashState.ToolDetected then
        shots = math.max(getCarriedTrash(), 1)
    else
        shots = math.clamp(TrashState.PickedSinceDispose, 1, TrashConfig.MaxCarry)
    end

    local fired = 0
    for _ = 1, shots do
        if not isCleanRunning or not isScriptRunning then break end
        if not prompt.Parent or not prompt.Enabled then break end

        if not firePrompt(prompt) then break end
        fired += 1
        TrashState.DisposeCount += 1
        TrashState.DisposedThisPhase += 1

        if TrashState.ToolDetected and getCarriedTrash() == 0 then break end
        task.wait(TrashConfig.DisposeFireDelay)
    end

    -- Tunggu sampai benar-benar terbuang sebelum pindah ke tempat lain
    if fired > 0 and TrashConfig.WaitDisposeDone then
        local t0 = os.clock()
        if TrashState.ToolDetected then
            -- masih ada sampah di tas: tetap di tong dan tembak ulang sampai habis / timeout
            while isCleanRunning and isScriptRunning and getCarriedTrash() > 0
                and os.clock() - t0 < TrashConfig.DisposeConfirmTimeout do
                if prompt.Parent and prompt.Enabled then
                    firePrompt(prompt)
                end
                task.wait(TrashConfig.DisposeRetryDelay)
            end
        end
        if TrashConfig.DisposeAfterDelay > 0 and isCleanRunning and isScriptRunning then
            task.wait(TrashConfig.DisposeAfterDelay)
        end
    end

    return fired > 0 and "ok" or "nofire"
end

local function setCleanPhase(phase)
    local prev = TrashState.Phase
    TrashState.Phase = phase
    if phase == "BUANG" then
        TrashState.DisposedThisPhase = 0
    elseif phase == "BERSIH" and prev == "BUANG" then
        TrashState.PickedSinceDispose = 0
    end
    onTrashUpdate()
end

-- ========================================================
-- BACKGROUND WORKERS (DILENGKAPI JARAK JAUH)
-- ========================================================
local isPlantRunning = false


local function executePlantCycle()
    local activePlots = getActivePlots()
    if #activePlots == 0 then return end

    -- Radius khusus Plot 4: hanya tanam plot yang berjarak <= PLOT4_RADIUS dari karakter
    local lahanName = LAHAN_CATEGORIES[currentLahanIndex] or ""
    -- (dilewati bila Auto TP aktif, karena karakter akan teleport ke plotnya sendiri)
    if not PlantConfig.USE_TELEPORT and string.sub(lahanName, 1, 6) == "Plot 4" then
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local inRange = {}
            for _, plotPos in ipairs(activePlots) do
                if (plotPos - hrp.Position).Magnitude <= PlantConfig.PLOT4_RADIUS then
                    table.insert(inRange, plotPos)
                end
            end
            activePlots = inRange
        end

        if #activePlots == 0 then
            task.wait(1) -- tidak ada plot dalam radius, cek lagi sebentar
            return
        end
    end

    if beliBibitRF then
        local buySuccess, buyErr = pcall(function()
            return beliBibitRF:InvokeServer(PlantConfig.CROP_NAME, PlantConfig.BUY_COUNT)
        end)
        if not buySuccess then
            warn("[AutoFarm Error]: Beli bibit gagal:", buyErr)
        end
    end

    task.wait((AntiDetect and AntiDetect.cfg.Enabled) and AntiDetect.jitterDelay(PlantConfig.INTER_ACTION_DELAY) or PlantConfig.INTER_ACTION_DELAY)

    for index, plotPos in ipairs(activePlots) do
        if not isPlantRunning or not isScriptRunning then break end

        if PlantConfig.USE_TELEPORT then
            safeTeleport(plotPos)
            task.wait(PlantConfig.TP_SETTLE_DELAY)
            if not isPlantRunning or not isScriptRunning then break end
        end

        if tanamRF then
            local plantSuccess, plantErr = pcall(function()
                return tanamRF:InvokeServer(PlantConfig.CROP_NAME, plotPos)
            end)
            if not plantSuccess then
                warn(string.format("[AutoFarm Error]: Plot #%d gagal: %s", index, tostring(plantErr)))
            end
        end

        task.wait(PlantConfig.INTER_ACTION_DELAY)
    end
end

local function startPlantingLoop()
    plantThread = task.spawn(function()
        while isPlantRunning and isScriptRunning do
            executePlantCycle()
            task.wait(PlantConfig.CYCLE_COOLDOWN)
        end
    end)
end

local function stopPlantingLoop()
    isPlantRunning = false
    if plantThread then
        task.cancel(plantThread)
        plantThread = nil
    end
end

local function cleanDirtStep(target)
    -- Mode Jarak Jauh: Teleport ke dekat kotoran
    if CleanState.USE_TELEPORT then
        safeTeleport(target.Position)
        task.wait((AntiDetect and AntiDetect.cfg.Enabled) and AntiDetect.jitterDelay(0.02) or 0.02)
    end

    fireCleanSignal(CleanState.CurrentKosanID)

    -- Bypass jarak ProximityPrompt kotoran
    local prompt = target:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        prompt.RequiresLineOfSight = false
        prompt.MaxActivationDistance = 999999
        prompt.HoldDuration = 0
        if prompt.Enabled then
            pcall(firePrompt, prompt)
        end
    end
end

-- Alur: BERSIH (kotoran) > TUNGGU (sampah muncul) > AMBIL (sampai penuh) > BUANG > BERSIH ...
local function startCleaningLoop()
    cleanThread = task.spawn(function()
        local noDirtStreak = 0
        local noPromptStreak = 0
        local disposeStart = 0
        local waitFullStart = nil

        setCleanPhase("BERSIH")

        while isCleanRunning and isScriptRunning do
            -- Auto Kosan: kalau model kosan hilang / belum ketemu, coba deteksi ulang tiap 10 detik
            if CleanState.AutoKosan then
                local m = CleanState.KosanModel
                if CleanState.KosanDetected and m and not m.Parent then
                    CleanState.KosanDetected = false
                end
                if not CleanState.KosanDetected and os.clock() - CleanState.LastDetect > 10 then
                    CleanState.LastDetect = os.clock()
                    if CleanState.DetectNow then pcall(CleanState.DetectNow, false) end
                end
            end

            local phase = TrashState.Phase

            if not TrashState.Enabled then
                -- Mode sampah dimatikan: hanya bersihkan kotoran seperti biasa
                phase = "BERSIH"
                if TrashState.Phase ~= "BERSIH" then setCleanPhase("BERSIH") end
            end

            if phase == "BERSIH" then
                if TrashState.Enabled then
                    TrashState.CleanPercent = readCleanPercent()
                end

                local target = findNearestDirt()
                if target then
                    noDirtStreak = 0
                    waitFullStart = nil
                    cleanDirtStep(target)
                else
                    noDirtStreak += 1
                    if TrashState.Enabled and noDirtStreak >= TrashConfig.CleanDoneStreak then
                        -- Tidak ada kotoran: pastikan kebersihan sudah 100% dulu
                        local pct = TrashConfig.RequireFullClean and TrashState.CleanPercent or nil
                        local done = (pct == nil) or (pct >= 100)

                        if not done and TrashConfig.CleanPercentTimeout > 0 then
                            waitFullStart = waitFullStart or os.clock()
                            if os.clock() - waitFullStart >= TrashConfig.CleanPercentTimeout then
                                done = true
                            end
                        end

                        if done then
                            noDirtStreak = 0
                            waitFullStart = nil
                            -- Rumah 100% bersih -> tunggu sampah muncul
                            setCleanPhase("TUNGGU")
                        end
                    end
                end

            elseif phase == "TUNGGU" then
                if findNearestDirt() then
                    -- Ada kotoran baru: bersihkan dulu
                    setCleanPhase("BERSIH")
                elseif findNearestTrashPrompt(false) then
                    -- Sampah sudah muncul: mulai ambil
                    noPromptStreak = 0
                    setCleanPhase("AMBIL")
                end

            elseif phase == "AMBIL" then
                local result = trashStep(false)
                noPromptStreak = (result == "ok") and 0 or (noPromptStreak + 1)

                local full = isTrashFull()
                local noMore = noPromptStreak >= TrashConfig.NoPromptLimit
                local carrying = getCarriedTrash() > 0 or TrashState.PickedSinceDispose > 0

                if full or (noMore and carrying) then
                    -- Penuh (atau sampah habis tapi masih bawa) -> buang
                    noPromptStreak = 0
                    disposeStart = os.clock()
                    setCleanPhase("BUANG")
                elseif noMore then
                    -- Tidak ada sampah lagi dan tidak membawa apa-apa -> tunggu lagi
                    noPromptStreak = 0
                    setCleanPhase("TUNGGU")
                end

            elseif phase == "BUANG" then
                local result = disposeBurst()
                noPromptStreak = (result == "ok") and 0 or (noPromptStreak + 1)

                local timedOut = (os.clock() - disposeStart) >= TrashConfig.DisposePhaseTimeout
                local noBin = noPromptStreak >= TrashConfig.NoPromptLimit
                if isTrashEmpty() or timedOut or noBin then
                    noPromptStreak = 0
                    noDirtStreak = 0
                    setCleanPhase("BERSIH")
                end
            end

            onTrashUpdate()
            if TrashState.Phase == "BUANG" then
                task.wait(math.min(CleanState.LoopInterval, TrashConfig.DisposeLoopInterval))
            else
                task.wait(CleanState.LoopInterval)
            end
        end
    end)
end

local function stopCleaningLoop()
    isCleanRunning = false
    if cleanThread then
        task.cancel(cleanThread)
        cleanThread = nil
    end
    TrashState.Phase = "BERSIH"
    TrashState.PickedSinceDispose = 0
    TrashState.DisposedThisPhase = 0
    TrashState.CleanPercent = nil
    onTrashUpdate()
end

-- ========================================================
-- AUTO ACC PENYEWA
-- ========================================================
local TenantConfig = {
    Interval = 0.5,        -- detik antar permintaan terima penyewa (dipercepat agar tawaran tidak keburu hilang)
    SpinAt = 10,           -- spin gratis saat jumlah penyewa mencapai angka ini
    SpinPollInterval = 2,  -- detik antar pengecekan jumlah penyewa
    -- Kata kunci untuk mencari jumlah penyewa di UI / attribute (huruf kecil)
    TenantKeywords = { "penyewa", "tenant" },

    -- Filter harga sewa (rupiah)
    PriceFilter = true,           -- true = hanya terima penyewa yang harganya dalam rentang
    MinPrice = 40000000,          -- minimal 40 juta
    MaxPrice = 70000000,          -- maksimal 70 juta
    PriceTolerance = 1000,        -- toleransi pembulatan harga (rupiah)
    RejectOutOfRange = true,      -- true = tolak yang di luar rentang, false = hanya dilewati
    OfferTTL = 10,                -- detik: tawaran dari event server dianggap masih berlaku
    AcceptIfUnknown = false,      -- true = terima juga bila harga tidak terbaca (MELEWATI filter harga)
    UnknownWaitSec = 4,           -- detik menunggu harga terbaca sebelum AcceptIfUnknown berlaku
    NotifyResult = true,          -- true = tampilkan notif saat penyewa DITERIMA / DITOLAK
    -- GUI yang namanya mengandung kata ini TIDAK dianggap tawaran penyewa (mis. tablet)
    IgnoreGuiNames = { "tablet" }
}

local TenantState = {
    Running = false,
    CallCount = 0,
    AcceptCount = 0,
    SpinEnabled = false,
    SpinArmed = true,      -- siap spin; aktif lagi setelah jumlah penyewa turun di bawah SpinAt
    SpinBaseline = 0,      -- cadangan: jumlah penyewa diterima yang sudah dipakai untuk spin
    SpinCount = 0,
    DetectedTenants = nil, -- jumlah penyewa terdeteksi
    DetectSource = "-",
    LastPrice = nil,       -- harga penyewa terakhir yang terbaca
    PriceStatus = "Rentang: 40 jt - 70 jt"
}

local tenantRF = nil
local tenantThread = nil
local onTenantUpdate = function() end -- diisi oleh GUI

local function getTenantRemote()
    if tenantRF and tenantRF.Parent then return tenantRF end
    pcall(function()
        tenantRF = ReplicatedStorage
            :WaitForChild("NKSystem", 5)
            :WaitForChild("Packages", 5)
            :WaitForChild("Knit", 5)
            :WaitForChild("Services", 5)
            :WaitForChild("PenyewaService", 5)
            :WaitForChild("RF", 5)
            :WaitForChild("Respond", 5)
    end)
    return tenantRF
end

local spinRF = nil
local function getSpinRemote()
    if spinRF and spinRF.Parent then return spinRF end
    pcall(function()
        spinRF = ReplicatedStorage
            :WaitForChild("NKSystem", 5)
            :WaitForChild("Packages", 5)
            :WaitForChild("Knit", 5)
            :WaitForChild("Services", 5)
            :WaitForChild("GachaService", 5)
            :WaitForChild("RF", 5)
            :WaitForChild("SpinX10WithFree", 5)
    end)
    return spinRF
end

-- Deteksi jumlah penyewa saat ini.
-- Return: jumlah (angka), sumber ("UI" / "Attr"), atau nil bila tidak ditemukan
local function readTenantCount()
    -- 1) UI: teks seperti "Penyewa: 10/10" atau "Penyewa 10"
    for obj in pairs(GuiTexts) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and guiShown(obj) then
            local text = string.lower(obj.Text)

            -- murah dulu: label harus punya angka, baru bangun string gabungan nama parent
            if string.find(text, "%d") then
            local parts = { text, string.lower(obj.Name) }
            local inst = obj.Parent
            for _ = 1, 3 do
                if not inst or inst == PlayerGui then break end
                table.insert(parts, string.lower(inst.Name))
                inst = inst.Parent
            end

            if hasKeyword(table.concat(parts, " "), TenantConfig.TenantKeywords) then
                -- Format "x/y" (mis. 10/10)
                local cur = string.match(text, "(%d+)%s*/%s*%d+")
                if cur then return tonumber(cur), "UI" end

                -- Format "penyewa: 10"
                for _, kw in ipairs(TenantConfig.TenantKeywords) do
                    local n = string.match(text, kw .. "%D*(%d+)")
                    if n then return tonumber(n), "UI" end
                end
            end
            end -- if string.find(text, "%d")
        end
    end

    -- 2) Attribute pemain
    local okAttr, attrs = pcall(function() return LocalPlayer:GetAttributes() end)
    if okAttr and attrs then
        for name, value in pairs(attrs) do
            if type(value) == "number" and hasKeyword(string.lower(name), TenantConfig.TenantKeywords) then
                return value, "Attr"
            end
        end
    end

    -- 3) leaderstats / Value di dalam pemain
    for child in pairs(PlayerValues) do
        if (child:IsA("NumberValue") or child:IsA("IntValue"))
            and hasKeyword(string.lower(child.Name), TenantConfig.TenantKeywords) then
            return child.Value, "Value"
        end
    end

    return nil, "-"
end

local spinRF = nil
local function getSpinRemote()
    if spinRF and spinRF.Parent then return spinRF end
    pcall(function()
        spinRF = ReplicatedStorage
            :WaitForChild("NKSystem", 5)
            :WaitForChild("Packages", 5)
            :WaitForChild("Knit", 5)
            :WaitForChild("Services", 5)
            :WaitForChild("GachaService", 5)
            :WaitForChild("RF", 5)
            :WaitForChild("SpinX10WithFree", 5)
    end)
    return spinRF
end

local function doSpin()
    local rf = getSpinRemote()
    if not rf then
        warn("[AutoSpin]: Remote GachaService.SpinX10WithFree tidak ditemukan")
        return false
    end

    local ok, result = pcall(function()
        return rf:InvokeServer()
    end)
    if ok then
        TenantState.SpinCount += 1
    else
        warn("[AutoSpin Error]:", result)
    end
    return ok
end

-- Watcher: spin gacha otomatis saat penyewa sudah 10
local spinWatcher = nil

local function startSpinWatcher()
    if spinWatcher then return end
    spinWatcher = task.spawn(function()
        while TenantState.SpinEnabled and isScriptRunning do
            local count, source = readTenantCount()
            TenantState.DetectedTenants = count
            TenantState.DetectSource = source

            if count ~= nil then
                if count >= TenantConfig.SpinAt then
                    if TenantState.SpinArmed then
                        TenantState.SpinArmed = false -- cegah spin berulang selama penyewa masih >= 10
                        doSpin()
                    end
                else
                    TenantState.SpinArmed = true -- penyewa turun: siap spin lagi saat mencapai 10
                end
            else
                -- Cadangan: jumlah penyewa tidak terbaca -> hitung dari yang diterima script
                if TenantState.AcceptCount - TenantState.SpinBaseline >= TenantConfig.SpinAt then
                    TenantState.SpinBaseline += TenantConfig.SpinAt
                    doSpin()
                end
            end

            onTenantUpdate()
            task.wait(TenantConfig.SpinPollInterval)
        end
        spinWatcher = nil
    end)
end

local function stopSpinWatcher()
    TenantState.SpinEnabled = false
    if spinWatcher then
        task.cancel(spinWatcher)
        spinWatcher = nil
    end
end

-- ========================================================
-- FILTER HARGA PENYEWA (terima hanya yang harganya dalam rentang Min-Max)
-- Harga dibaca dari: (1) event server PenyewaService.RE.*  (2) popup UI yang punya tombol "Terima".
-- Kalau harga tidak terbaca, penyewa TIDAK diterima (aman) dan diagnostik dicetak ke console (F9).
-- ========================================================
local TenantPrice = (function()
    local offer = nil          -- { price, at, src } dari event server
    local eventLog = {}        -- sampel event terakhir (untuk diagnostik)
    local seenAny = false      -- pernah berhasil membaca harga?
    local runStart = os.clock()
    local lastDump = 0
    local ownGui = nil         -- ScreenGui hub ini sendiri (diabaikan saat scan UI)

    -- "Rp 45.000.000" / "45jt" / "45,5 juta" / "45000000" -> angka rupiah
    local function parsePrice(text, keyed)
        local t = string.lower(tostring(text))
        local n = string.match(t, "(%d+[%.,]?%d*)%s*juta") or string.match(t, "(%d+[%.,]?%d*)%s*jt")
        if n then
            local v = tonumber((string.gsub(n, ",", ".")))
            if v then return v * 1000000 end
        end
        local g = string.match(t, "%d%d?%d?[%.,]%d%d%d[%.,]%d%d%d[%.,%d]*")
        if g then
            local v = tonumber((string.gsub(g, "[%.,]", "")))
            if v then return v end
        end
        if string.find(t, "rp", 1, true) then
            local g1 = string.match(t, "rp%s*(%d+[%.,]%d%d%d)")
            if g1 then
                local v = tonumber((string.gsub(g1, "[%.,]", "")))
                if v then return v end
            end
            local plain = string.match(t, "rp%s*(%d%d%d%d%d+)")
            if plain then return tonumber(plain) end
        end
        if keyed then
            local v = tonumber(t)
            if v and v >= 1000 then return v end
        end
        return nil
    end

    local function shortDump(v, depth)
        local t = type(v)
        if t == "table" then
            if depth >= 3 then return "{...}" end
            local parts, n = {}, 0
            for k, x in pairs(v) do
                n += 1
                if n > 12 then parts[#parts + 1] = "..." break end
                parts[#parts + 1] = tostring(k) .. "=" .. shortDump(x, depth + 1)
            end
            return "{" .. table.concat(parts, ", ") .. "}"
        elseif t == "string" then
            return '"' .. string.sub(v, 1, 40) .. '"'
        end
        return tostring(v)
    end

    local PRICE_KEYS = { "harga", "price", "sewa", "tarif", "bayar", "rent", "cost", "biaya", "fee", "amount", "nominal", "uang", "money", "cash", "value", "offer", "tawar" }
    local function keyIsPrice(k)
        local lk = string.lower(tostring(k))
        for _, w in ipairs(PRICE_KEYS) do
            if string.find(lk, w, 1, true) then return true end
        end
        return false
    end

    local function extract(v, depth, keyed, loose)
        local t = type(v)
        if t == "number" then
            if keyed and v >= 1000 then return v end
            -- fallback: angka polos 1 jt - 500 jt tanpa nama field (timestamp/UserId sengaja di luar batas) (hanya dipakai bila tidak ada yang lain)
            if loose and v >= 1000000 and v <= 500000000 then return v end
        elseif t == "string" then
            return parsePrice(v, keyed)
        elseif t == "table" and depth < 4 then
            for k, x in pairs(v) do -- prioritas: field yang namanya "harga/price/..."
                if keyIsPrice(k) then
                    local r = extract(x, depth + 1, true, loose)
                    if r then return r end
                end
            end
            for _, x in pairs(v) do
                if type(x) == "table" or type(x) == "string" then
                    local r = extract(x, depth + 1, false, loose)
                    if r then return r end
                end
            end
            if loose then
                for _, x in pairs(v) do
                    if type(x) == "number" then
                        local r = extract(x, depth + 1, false, true)
                        if r then return r end
                    end
                end
            end
        end
        return nil
    end

    local function onEvent(re, ...)
        local args = { ... }
        if #eventLog < 10 then
            eventLog[#eventLog + 1] = re.Name .. ": " .. shortDump(args, 0)
        end
        local price = extract(args, 0, false, false) or extract(args, 0, false, true)
        if price then
            offer = { price = price, at = os.clock(), src = "event:" .. re.Name }
            seenAny = true
            onTenantUpdate()
        end
    end

    -- pasang listener ke semua RemoteEvent PenyewaService (di thread terpisah, tidak menahan load)
    task.spawn(function()
        pcall(function()
            local re = ReplicatedStorage
                :WaitForChild("NKSystem", 10)
                :WaitForChild("Packages", 10)
                :WaitForChild("Knit", 10)
                :WaitForChild("Services", 10)
                :WaitForChild("PenyewaService", 10)
                :WaitForChild("RE", 10)
            local function hook(r)
                if r:IsA("RemoteEvent") then
                    table.insert(Connections, r.OnClientEvent:Connect(function(...) onEvent(r, ...) end))
                end
            end
            for _, r in ipairs(re:GetChildren()) do hook(r) end
            table.insert(Connections, re.ChildAdded:Connect(hook))
        end)
    end)

    local function isVisible(obj)
        local cur = obj
        while cur and cur ~= game do
            if cur:IsA("GuiObject") and not cur.Visible then return false end
            if cur:IsA("ScreenGui") and not cur.Enabled then return false end
            cur = cur.Parent
        end
        return true
    end

    local function isAcceptText(t)
        if #t > 30 then return false end -- label panjang = kalimat biasa, bukan tombol
        if string.find(t, "tolak", 1, true) or string.find(t, "kasih", 1, true)
            or string.find(t, "reject", 1, true) or string.find(t, "decline", 1, true) then
            return false
        end
        return string.find(t, "terima", 1, true) ~= nil or string.find(t, "accept", 1, true) ~= nil
    end

    local function inIgnoredGui(obj)
        local cur = obj
        while cur and cur ~= game do
            local n = string.lower(cur.Name)
            for _, kw in ipairs(TenantConfig.IgnoreGuiNames or {}) do
                if string.find(n, string.lower(kw), 1, true) then return true end
            end
            cur = cur.Parent
        end
        return false
    end

    local function findAcceptButton()
        for d in pairs(GuiTexts) do
            if (d:IsA("TextButton") or d:IsA("TextLabel")) and isAcceptText(string.lower(d.Text))
                and not (ownGui and d:IsDescendantOf(ownGui)) and isVisible(d)
                and not inIgnoredGui(d) then
                return d
            end
        end
        return nil
    end

    local function centerOf(g)
        local p, s = g.AbsolutePosition, g.AbsoluteSize
        return p.X + s.X / 2, p.Y + s.Y / 2
    end

    -- Popup UI: cari tombol "Terima" yang tampil, lalu ambil label harga di sekitarnya
    local function readUI()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if not pg then return nil end
        local acceptBtn = findAcceptButton()
        if not acceptBtn then return nil end
        local cur = acceptBtn
        for _ = 1, 5 do
            cur = cur.Parent
            if not cur or cur:IsA("ScreenGui") then break end
            local nearest, nearestDist, hinted = nil, math.huge, nil
            local bx, by = centerOf(acceptBtn)
            for _, d in ipairs(cur:GetDescendants()) do
                if d:IsA("TextLabel") and d ~= acceptBtn and isVisible(d) then
                    local p = parsePrice(d.Text, false)
                    if p and p >= 1000 then
                        -- harga yang paling dekat secara posisi di layar dengan tombol Terima
                        local x, y = centerOf(d)
                        local dist = math.abs(x - bx) + math.abs(y - by)
                        if dist < nearestDist then nearest, nearestDist = p, dist end
                        if not hinted and (keyIsPrice(d.Name) or (d.Parent and keyIsPrice(d.Parent.Name))
                            or keyIsPrice(string.lower(d.Text))) then
                            hinted = p
                        end
                    end
                end
            end
            -- level terdekat yang punya harga menang; utamakan label bernama harga/sewa/price, lalu yang terdekat
            if hinted or nearest then return hinted or nearest end
        end
        return nil
    end

    local function getOfferPrice()
        if offer and os.clock() - offer.at < (TenantConfig.OfferTTL or 10) then
            return offer.price, offer.src
        end
        offer = nil
        local p = readUI()
        if p then
            seenAny = true
            return p, "ui"
        end
        return nil, nil
    end

    local function fmt(price)
        if price == math.huge then return "∞" end
        local s = string.format("%.2f", price / 1000000)
        s = string.gsub(s, "0+$", "")
        s = string.gsub(s, "%.$", "")
        return s .. " jt"
    end

    local function dump()
        lastDump = os.clock()
        print("========== [IndoKost] DIAGNOSTIK HARGA PENYEWA ==========")
        print("Filter:", fmt(TenantConfig.MinPrice), "-", fmt(TenantConfig.MaxPrice), "| harga pernah terbaca:", seenAny)
        pcall(function()
            local svc = ReplicatedStorage.NKSystem.Packages.Knit.Services.PenyewaService
            for _, folder in ipairs(svc:GetChildren()) do
                local names = {}
                for _, c in ipairs(folder:GetChildren()) do names[#names + 1] = c.ClassName .. ":" .. c.Name end
                print("PenyewaService." .. folder.Name .. " =", table.concat(names, ", "))
            end
        end)
        print("Event server yang tertangkap (maks 10):")
        if #eventLog == 0 then print("   (belum ada event)") end
        for _, line in ipairs(eventLog) do print("  ", line) end
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if pg then
            print("Tombol/label terkait di layar (maks 15):")
            local n = 0
            for d in pairs(GuiTexts) do
                if (d:IsA("TextButton") or d:IsA("TextLabel")) and not (ownGui and d:IsDescendantOf(ownGui)) and isVisible(d) then
                    local t = string.lower(d.Text)
                    if isAcceptText(t) or string.find(t, "tolak", 1, true) or string.find(t, "rp", 1, true)
                        or string.find(t, "juta", 1, true) then
                        n += 1
                        print("  ", d.ClassName, d:GetFullName(), "=", d.Text)
                        if n >= 15 then break end
                    end
                end
            end
            if n == 0 then print("   (tidak ada)") end
        end
        print("======== kirim output ini ke pembuat script ========")
    end

    local rejectPrice, rejectStreak = nil, 0
    local unknownSince = nil

    -- return: ikut Respond? , jawaban (true = terima, false = tolak)
    -- Aturan:
    --  * Ada 2 sumber harga: popup di layar (UI) dan event server. Bila SALAH SATU masuk rentang -> TERIMA.
    --  * TOLAK hanya bila semua sumber di luar rentang DAN harga yang sama terbaca 2x berturut-turut
    --    (mencegah menolak penyewa bagus gara-gara salah baca / event basi).
    local function decide()
        local evPrice, evSrc
        if offer and os.clock() - offer.at < (TenantConfig.OfferTTL or 10) then
            evPrice, evSrc = offer.price, offer.src
        else
            offer = nil
        end
        local uiPrice = readUI()
        if uiPrice then seenAny = true end

        if not evPrice and not uiPrice then
            rejectPrice, rejectStreak = nil, 0
            TenantState.PriceStatus = "⏳ Menunggu tawaran / harga belum terbaca"
            if not seenAny and os.clock() - runStart > 25 and os.clock() - lastDump > 90 then
                task.spawn(dump)
            end
            if TenantConfig.AcceptIfUnknown and findAcceptButton() then
                unknownSince = unknownSince or os.clock()
                if os.clock() - unknownSince >= (TenantConfig.UnknownWaitSec or 4) then
                    TenantState.PriceStatus = "⚠️ harga tidak terbaca → diterima (AcceptIfUnknown)"
                    TenantState.LastPrice = nil
                    onTenantUpdate()
                    return true, true
                end
            else
                unknownSince = nil
            end
            onTenantUpdate()
            return false
        end
        unknownSince = nil

        local tol = TenantConfig.PriceTolerance or 0
        local function inRange(p)
            return p ~= nil and p >= TenantConfig.MinPrice - tol and p <= TenantConfig.MaxPrice + tol
        end

        local price, src
        if inRange(uiPrice) then
            price, src = uiPrice, "ui"
        elseif inRange(evPrice) then
            price, src = evPrice, evSrc
        else
            price, src = (uiPrice or evPrice), (uiPrice and "ui" or evSrc)
        end

        TenantState.LastPrice = price
        local note = ""
        if uiPrice and evPrice and math.abs(uiPrice - evPrice) > 1000 then
            note = " [UI " .. fmt(uiPrice) .. " / event " .. fmt(evPrice) .. "]"
        end

        if inRange(price) then
            rejectPrice, rejectStreak = nil, 0
            TenantState.PriceStatus = "✅ " .. fmt(price) .. " → diterima (" .. tostring(src) .. ")" .. note
            onTenantUpdate()
            return true, true
        end

        if TenantConfig.RejectOutOfRange then
            if rejectPrice and math.abs(rejectPrice - price) <= 1000 then
                rejectStreak += 1
            else
                rejectPrice, rejectStreak = price, 1
            end
            if rejectStreak >= 2 then
                TenantState.PriceStatus = "❌ " .. fmt(price) .. " di luar rentang → ditolak" .. note
                onTenantUpdate()
                return true, false
            end
            TenantState.PriceStatus = "🔎 " .. fmt(price) .. " di luar rentang, mengonfirmasi..." .. note
            onTenantUpdate()
            return false
        end

        TenantState.PriceStatus = "⏭ " .. fmt(price) .. " di luar rentang → dilewati" .. note
        onTenantUpdate()
        return false
    end

    return {
        decide = decide,
        consume = function() offer = nil; rejectPrice, rejectStreak = nil, 0 end,
        hasOffer = function()
            if offer and os.clock() - offer.at < (TenantConfig.OfferTTL or 10) then return true end
            return findAcceptButton() ~= nil
        end,
        reset = function() runStart = os.clock() end,
        fmt = fmt,
        dump = dump,
        parsePrice = parsePrice,
        setOwnGui = function(g) ownGui = g end,
    }
end)()

-- RIWAYAT PENYEWA DITERIMA (di memori, hilang saat script di-reload)
local TenantHistory = {}
local onTenantHistoryChange = function() end -- diisi oleh GUI

local function addTenantHistory(price)
    local okT, t = pcall(function() return os.date("%H:%M:%S") end)
    TenantHistory[#TenantHistory + 1] = { time = okT and t or "--:--:--", price = price }
    onTenantHistoryChange()
end

local function clearTenantHistory()
    table.clear(TenantHistory)
    onTenantHistoryChange()
end

-- Notifikasi hasil keputusan penyewa (bawaan Roblox, tampil di layar)
local lastNotif = { key = nil, at = 0 }

local function notifyTenant(accepted, price)
    if not TenantConfig.NotifyResult then return end
    -- jangan ulangi notif yang sama (jenis + harga) dalam 8 detik
    local key = (accepted and "A" or "R") .. tostring(price)
    if key == lastNotif.key and os.clock() - lastNotif.at < 8 then return end
    lastNotif.key, lastNotif.at = key, os.clock()
    local priceText = price and TenantPrice.fmt(price) or "tidak terbaca"
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = accepted and "✅ Penyewa DITERIMA" or "❌ Penyewa DITOLAK",
            Text = "Harga: " .. priceText,
            Duration = 4,
        })
    end)
end

local function startTenantWorker()
    if tenantThread and coroutine.status(tenantThread) ~= "dead" then return end
    TenantPrice.reset()
    tenantThread = task.spawn(function()
        while TenantState.Running and isScriptRunning do
            local okLoop, errLoop = pcall(function()
                local rf = getTenantRemote()
                if rf then
                    local doRespond, answer = true, true
                    if TenantConfig.PriceFilter then
                        doRespond, answer = TenantPrice.decide()
                    end
                    if doRespond then
                        -- ada tawaran penyewa sungguhan di layar/event? (server bisa membalas true tanpa penyewa)
                        local offerSeen = TenantPrice.hasOffer()
                        local ok, result = pcall(function()
                            return rf:InvokeServer(answer) -- true = terima penyewa, false = tolak
                        end)
                        if ok then
                            TenantState.CallCount += 1
                            if result == true and answer and offerSeen then
                                TenantState.AcceptCount += 1
                                addTenantHistory(TenantState.LastPrice)
                            end
                            if TenantConfig.PriceFilter and result ~= false then TenantPrice.consume() end
                            -- notif hanya saat keputusan benar-benar terjadi:
                            -- DITERIMA = server membalas true; DITOLAK = jawaban false yang dibalas server
                            if not offerSeen then
                                -- tidak ada penyewa: jangan notif / catat
                            elseif answer == true and result == true then
                                notifyTenant(true, TenantState.LastPrice)
                            elseif answer == false and result ~= nil then
                                notifyTenant(false, TenantState.LastPrice)
                            end
                            onTenantUpdate()
                        else
                            warn("[AutoAccPenyewa Error]:", result)
                        end
                    end
                else
                    warn("[AutoAccPenyewa]: Remote PenyewaService.Respond tidak ditemukan")
                end
            end)
            if not okLoop then
                warn("[AutoAccPenyewa] error (worker tetap jalan):", errLoop)
            end
            task.wait(TenantConfig.Interval)
        end
        tenantThread = nil
    end)
end

local function stopTenantWorker()
    TenantState.Running = false
    if tenantThread then
        task.cancel(tenantThread)
        tenantThread = nil
    end
end

-- Penjaga: kalau worker mati padahal masih ON (mis. terganggu saat script/fitur lain aktif), nyalakan lagi
task.spawn(function()
    while isScriptRunning do
        task.wait(3)
        if TenantState.Running and (not tenantThread or coroutine.status(tenantThread) == "dead") then
            tenantThread = nil
            startTenantWorker()
        end
    end
end)

-- ========================================================
-- ANTI-AFK (CEGAH KICK IDLE 20 MENIT)
-- ========================================================
local isAntiAfkRunning = false
local antiAfkConn = nil
local antiAfkThread = nil
local ANTI_AFK_INTERVAL = 55 -- detik, sinyal cadangan berkala

local function antiAfkPulse()
    local ok = pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end)

    if not ok then
        -- Cadangan bila VirtualUser tidak tersedia di executor
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 1, true, game, 0)
            task.wait(0.05)
            vim:SendMouseButtonEvent(0, 0, 1, false, game, 0)
        end)
    end
end

local function startAntiAfk()
    if antiAfkConn then return end

    -- Respon saat Roblox mendeteksi karakter idle
    antiAfkConn = LocalPlayer.Idled:Connect(antiAfkPulse)

    -- Sinyal cadangan berkala
    antiAfkThread = task.spawn(function()
        while isAntiAfkRunning and isScriptRunning do
            task.wait(ANTI_AFK_INTERVAL)
            if not isAntiAfkRunning or not isScriptRunning then break end
            antiAfkPulse()
        end
    end)
end

local function stopAntiAfk()
    isAntiAfkRunning = false
    if antiAfkConn then
        antiAfkConn:Disconnect()
        antiAfkConn = nil
    end
    if antiAfkThread then
        task.cancel(antiAfkThread)
        antiAfkThread = nil
    end
end

-- ========================================================
-- ANTI-DETECT MODULE
-- ========================================================
local AntiDetect = (function()
    local cfg = {
        Enabled         = true,
        TpJitter        = true,
        JitterRange     = 0.6,
        JitterY         = 0.0,
        DelayJitter     = true,
        DelayJitterMin  = 0.02,
        DelayJitterMax  = 0.08,
        RateLimit       = true,
        MinRateInterval = 0.08,
    }
    local state = { LastInvoke = 0, BlockCount = 0, JitterCount = 0 }

    local function jitterPos(pos)
        if not cfg.Enabled or not cfg.TpJitter then return pos end
        local rx = (math.random() * 2 - 1) * cfg.JitterRange
        local rz = (math.random() * 2 - 1) * cfg.JitterRange
        local ry = (math.random() * 2 - 1) * cfg.JitterY
        state.JitterCount += 1
        return Vector3.new(pos.X + rx, pos.Y + ry, pos.Z + rz)
    end

    local function jitterDelay(base)
        if not cfg.Enabled or not cfg.DelayJitter then return base end
        local noise = cfg.DelayJitterMin + math.random() * (cfg.DelayJitterMax - cfg.DelayJitterMin)
        return base + noise
    end

    local function checkRate()
        if not cfg.Enabled or not cfg.RateLimit then return end
        local now = os.clock()
        local gap = now - state.LastInvoke
        if gap < cfg.MinRateInterval then
            state.BlockCount += 1
            task.wait(cfg.MinRateInterval - gap + 0.005)
        end
        state.LastInvoke = os.clock()
    end

    local function safeInvoke(rf, ...)
        checkRate()
        return pcall(function(...) return rf:InvokeServer(...) end, ...)
    end

    local function safeFire(re, ...)
        checkRate()
        pcall(function(...) re:FireServer(...) end, ...)
    end

    return { cfg = cfg, state = state, jitterPos = jitterPos, jitterDelay = jitterDelay, checkRate = checkRate, safeInvoke = safeInvoke, safeFire = safeFire }
end)()

-- Semua logika ternak/traktor/kotoran/rute dibungkus satu fungsi agar tidak
-- melebihi batas 200 variabel local di tingkat atas. Antarmuka lewat tabel TernakHub.
local TernakHub = (function()
    local cb = {
        traktor = function() end,
        dung = function() end,
        route = function() end,
        masukkan = function() end,
        pakan = function() end
    }
    local RunService = game:GetService("RunService")

    -- ========================================================
    -- AUTO SPAWN & MENGEMUDI TRAKTOR (TraktorService)
    -- Dua fitur terpisah: Auto Spawn dan Auto Mengemudi punya tombol ON/OFF masing-masing
    -- ========================================================
    local TraktorConfig = {
        VehicleType = "Traktor",  -- argumen pertama Spawn
        SpawnInterval = 5,        -- detik cek traktor sudah ada atau belum
        SpawnWaitTimeout = 5,     -- detik menunggu traktor muncul setelah Spawn
        DriveInterval = 3,        -- detik cek perlu mulai mengemudi atau tidak
        AutoBoard = true,         -- TP ke traktor lalu duduk di kursinya sebelum MulaiMengemudi
        BoardSettleDelay = 0.3,   -- jeda setelah TP / mencoba duduk sebelum dicek
        BoardRetries = 3          -- jumlah percobaan naik per traktor
    }

    local TraktorState = {
        SpawnRunning = false,
        DriveRunning = false,
        SpawnCount = 0,
        DriveCount = 0,
        LastDrivenModel = nil,   -- traktor terakhir yang sudah dikemudikan
        LastDrivenChar = nil     -- karakter saat itu (bila respawn, mengemudi diulang)
    }

    local traktorSpawnThread = nil
    local traktorDriveThread = nil
    local traktorRemotes = {}

    local function getTraktorRemote(kind, name)
        local key = kind .. "." .. name
        local cached = traktorRemotes[key]
        if cached and cached.Parent then return cached end

        local ok, remote = pcall(function()
            return ReplicatedStorage
                :WaitForChild("NKSystem", 5)
                :WaitForChild("Packages", 5)
                :WaitForChild("Knit", 5)
                :WaitForChild("Services", 5)
                :WaitForChild("TraktorService", 5)
                :WaitForChild(kind, 5)
                :WaitForChild(name, 5)
        end)
        if ok and remote then
            traktorRemotes[key] = remote
            return remote
        end
        return nil
    end

    -- Traktor milik sendiri: workspace.KendaraanTraktor.Traktor_<UserId>
    local function findMyTraktor()
        local folder = Workspace:FindFirstChild("KendaraanTraktor")
        if not folder then return nil end

        local exact = folder:FindFirstChild("Traktor_" .. tostring(LocalPlayer.UserId))
        if exact then return exact end

        local tokens = ownerTokens()
        for _, child in ipairs(folder:GetChildren()) do
            local lname = string.lower(child.Name)
            for _, tk in ipairs(tokens) do
                if string.find(lname, tk, 1, true) then return child end
            end
        end
        return nil
    end

    -- Pengaturan rute menyetir + nama model traktor yang dikemudikan
    local RouteConfig = {
        ModelName = "Traktor_Kotoran", -- nama/id model di workspace.KendaraanTraktor (nama persis, atau awalan + ID kita)
        -- Profil rute (satu aktif sekali waktu karena memakai traktor yang sama):
        Profiles = {
            { -- 1: rute Plot 8 (Kandang_1 .. Kandang_8)
                Name = "Plot 8",
                KandangNames = { "Kandang_1", "Kandang_2", "Kandang_3", "Kandang_4",
                                 "Kandang_5", "Kandang_6", "Kandang_7", "Kandang_8" },
                KandangSelected = { true, true, true, true, true, true, true, true },
                -- Bila nama Kandang_N sama di beberapa plot: utamakan yang berada di bawah objek
                -- bernama mengandung kata kunci ini (huruf kecil). Hanya preferensi, bukan syarat.
                PlotKeywords = { "plot 8", "plot_8", "plot8" }
            },
            { -- 3: Rute Pakan, palung_1 -> palung_2 (kasih pakan saat tiba di tiap palung)
                Name = "Pakan",
                KandangNames = { "palung_1", "palung_2" },
                KandangSelected = { true, true },
                PlotKeywords = {},
                StartAtNearest = false, -- selalu mulai dari palung_1 (urutan tetap: palung_1 lalu palung_2)
                DwellTime = 0.3,        -- detik diam di tiap palung (setelah isi pakan) sebelum lanjut (dipercepat ke 0.3 detik)
                LockTargets = true,     -- kunci tujuan ke palung satu kandang saja (abaikan palung kandang sebelah)
                FeedArgs = { 1, 2 } -- argumen IsiPakan untuk tiap tujuan (palung_1 -> 1, palung_2 -> 2)
            }
        },
        Speed = 45,             -- studs/detik (dipercepat dari 25 untuk mengejar kotoran lebih cepat)
        TurnSpeed = 12,         -- kecepatan menghadap arah jalan (makin besar makin cepat)
        ArriveDistance = 4,     -- jarak (studs) dianggap sudah sampai di kandang
        DwellTime = 1.5,        -- detik berhenti di tiap kandang sebelum lanjut
        Loop = true,            -- true = ulangi terus (kandang terakhir -> pertama)
        StartAtNearest = true,  -- mulai dari kandang terpilih yang terdekat
        UseTargetY = false,     -- true = ikuti Y tujuan; false = pertahankan tinggi traktor sekarang
        HeightOffset = 0,       -- tambahan tinggi bila UseTargetY = true
        RequireSeated = true,   -- hanya gerak bila karakter duduk di traktor (agar posisi tersinkron ke server)
        AutoStartDrive = true   -- bila belum duduk, jalankan MulaiMengemudi otomatis (sekali per traktor)
    }

    -- Traktor yang dikemudikan: milik sendiri berawalan ModelName > nama persis ModelName > Traktor_<UserId>
    local function findDriveTraktor()
        local folder = Workspace:FindFirstChild("KendaraanTraktor")
        if not folder then return nil end

        local want = string.lower(RouteConfig.ModelName)
        local tokens = ownerTokens()
        local exactMatch, ownedMatch = nil, nil

        for _, child in ipairs(folder:GetChildren()) do
            local lname = string.lower(child.Name)
            if lname == want then
                exactMatch = child
            elseif string.find(lname, want, 1, true) == 1 and isOwnedByMe(child, tokens) then
                ownedMatch = child
            end
        end

        return ownedMatch or exactMatch or findMyTraktor()
    end

    local function spawnTraktor()
        local rf = getTraktorRemote("RF", "Spawn")
        if not rf then
            warn("[Traktor] Remote TraktorService.Spawn tidak ditemukan")
            return false
        end

        local okCall, result = pcall(function()
            return rf:InvokeServer(TraktorConfig.VehicleType, nil)
        end)

        if okCall and type(result) == "table" and result.ok then
            TraktorState.SpawnCount += 1
            print("[Traktor] Spawn OK")
            return true
        end

        warn("[Traktor] Spawn gagal/ditolak server")
        return false
    end

    local function driveTraktor(model)
        if typeof(firesignal) ~= "function" then
            warn("[Traktor] Executor tidak mendukung firesignal, mengemudi otomatis tidak bisa dijalankan")
            return false
        end

        local re = getTraktorRemote("RE", "MulaiMengemudi")
        if not re then
            warn("[Traktor] Remote TraktorService.MulaiMengemudi tidak ditemukan")
            return false
        end

        local okFire, err = pcall(function()
            firesignal(re.OnClientEvent, model, {})
        end)
        if not okFire then
            warn("[Traktor Error]:", err)
            return false
        end

        TraktorState.DriveCount += 1
        print("[Traktor] Mulai mengemudi: " .. model.Name)
        return true
    end

    -- TP ke traktor yang di-spawn lalu duduk di kursinya.
    -- Return true bila sudah duduk (atau bila tidak ada kursi/prompt yang bisa dicek)
    local function boardTraktor(model)
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then return false end

        local function seated()
            return hum.SeatPart ~= nil and hum.SeatPart:IsDescendantOf(model)
        end
        if seated() then return true end -- sudah duduk, jangan TP (TP melepas dari kursi)

        local seat = model:FindFirstChildWhichIsA("VehicleSeat", true) or model:FindFirstChildWhichIsA("Seat", true)
        local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
        local basePos = seat and seat.Position or model:GetPivot().Position

        if not seat and not prompt then
            -- Kursi/prompt tidak terdeteksi: cukup TP ke traktor, sisanya ditangani MulaiMengemudi
            safeTeleport(basePos)
            task.wait(TraktorConfig.BoardSettleDelay)
            return true
        end

        for _ = 1, TraktorConfig.BoardRetries do
            if not isScriptRunning then return false end

            safeTeleport(basePos)
            task.wait(TraktorConfig.BoardSettleDelay)

            if seat then
                pcall(function() seat:Sit(hum) end) -- bila API tersedia di executor/game
                pcall(function() hrp.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end) -- menyentuh kursi -> duduk otomatis
                task.wait(TraktorConfig.BoardSettleDelay)
                if seated() then break end
            end

            if prompt and prompt.Enabled then
                pcall(function()
                    prompt.RequiresLineOfSight = false
                    prompt.MaxActivationDistance = 999999
                    prompt.HoldDuration = 0
                end)
                pcall(firePrompt, prompt)
                task.wait(TraktorConfig.BoardSettleDelay)
                if seated() then break end
            end
        end

        if seated() then
            print("[Traktor] Duduk di traktor: " .. model.Name)
            return true
        end
        warn("[Traktor] Gagal naik ke traktor " .. model.Name .. " (kursi/prompt tidak merespons)")
        return false
    end

    -- Naik traktor (bila AutoBoard) lalu mulai mengemudi
    local function startDriving(model)
        if TraktorConfig.AutoBoard and not boardTraktor(model) then
            return false
        end
        return driveTraktor(model)
    end

    local function startTraktorSpawnWorker()
        if traktorSpawnThread then return end
        traktorSpawnThread = task.spawn(function()
            while TraktorState.SpawnRunning and isScriptRunning do
                if not findDriveTraktor() then
                    if spawnTraktor() then
                        local waited = 0
                        while TraktorState.SpawnRunning and waited < TraktorConfig.SpawnWaitTimeout and not findDriveTraktor() do
                            task.wait(0.25)
                            waited += 0.25
                        end
                    end
                    cb.traktor()
                end
                task.wait(TraktorConfig.SpawnInterval)
            end
            traktorSpawnThread = nil
        end)
    end

    local function stopTraktorSpawnWorker()
        TraktorState.SpawnRunning = false
        if traktorSpawnThread then
            task.cancel(traktorSpawnThread)
            traktorSpawnThread = nil
        end
    end

    local function startTraktorDriveWorker()
        if traktorDriveThread then return end
        traktorDriveThread = task.spawn(function()
            while TraktorState.DriveRunning and isScriptRunning do
                local model = findDriveTraktor()
                local char = LocalPlayer.Character
                -- Mengemudi sekali per traktor / per karakter (hindari memicu event berulang)
                if model and char and (model ~= TraktorState.LastDrivenModel or char ~= TraktorState.LastDrivenChar) then
                    if startDriving(model) then
                        TraktorState.LastDrivenModel = model
                        TraktorState.LastDrivenChar = char
                        cb.traktor()
                    end
                end
                task.wait(TraktorConfig.DriveInterval)
            end
            traktorDriveThread = nil
        end)
    end

    local function stopTraktorDriveWorker()
        TraktorState.DriveRunning = false
        TraktorState.LastDrivenModel = nil
        TraktorState.LastDrivenChar = nil
        if traktorDriveThread then
            task.cancel(traktorDriveThread)
            traktorDriveThread = nil
        end
    end


    -- ========================================================
    -- AUTO KASIH PAKAN (TernakService.IsiPakan)
    -- Dipakai tombol Auto Kasih Pakan (berkala) dan Rute Pakan (saat tiba di palung)
    -- ========================================================
    local PakanConfig = {
        Slots = { 1, 2 },        -- argumen IsiPakan untuk tombol Auto Kasih Pakan (berkala)
        Interval = 0.3,          -- detik antar siklus (berkala) - dipercepat ke 0.3 detik
        CallDelay = 0.3,         -- detik antar pemanggilan IsiPakan
        CallsPerStop = 1,        -- jumlah IsiPakan tiap kali tiba di palung (Rute Pakan)

        -- Tunggu habis baru isi: IsiPakan hanya dipanggil bila palung terdeteksi kosong
        WaitUntilEmpty = false,  -- ON: isi hanya saat palung habis (default OFF, semua fitur Ternak mulai OFF)
        CheckInterval = 0.3,     -- detik antar pengecekan (Auto Kasih Pakan berkala saat Tunggu Habis ON)
        MinRefillGap = 0.3,      -- detik minimum antar pengisian palung yang sama
        UnknownProbe = true,     -- status tak terbaca: tetap coba isi (server menolak bila belum habis)
        ProbeCooldown = 15       -- detik antar percobaan isi saat status tak terbaca
    }

    local PakanState = {
        Running = false,
        Fill = 0,                -- pemanggilan yang berhasil (ok = true)
        Skip = 0,                -- ditolak server (mis. pakan penuh / stok habis)
        LastStok = nil,
        LastNama = "-",
        Busy = false,
        Status = {},             -- status terakhir per slot: "empty" | "filled" | "unknown"
        StatusLog = {},          -- untuk mencatat perubahan status di console
        LastFill = {},           -- waktu isi berhasil terakhir per slot
        LastProbe = {}           -- waktu percobaan terakhir saat status tak terbaca
    }

    local pakanThread = nil
    local pakanRF = nil

    local function getPakanRemote()
        if pakanRF and pakanRF.Parent then return pakanRF end
        pcall(function()
            pakanRF = ReplicatedStorage
                :WaitForChild("NKSystem", 5)
                :WaitForChild("Packages", 5)
                :WaitForChild("Knit", 5)
                :WaitForChild("Services", 5)
                :WaitForChild("TernakService", 5)
                :WaitForChild("RF", 5)
                :WaitForChild("IsiPakan", 5)
        end)
        return pakanRF
    end

    -- ----- Deteksi palung habis -----
    local PAKAN_EMPTY_WORDS = { "kosong", "empty", "habis" }
    local PAKAN_FILLED_WORDS = { "terisi", "filled", "full", "penuh" }
    local PAKAN_AMOUNT_WORDS = { "pakan", "isi", "food", "feed", "stok", "stock", "jumlah", "amount", "level", "persen", "percent", "kapasitas" }

    local function pakanHasWord(lname, words)
        for _, w in ipairs(words) do
            if string.find(lname, w, 1, true) then return true end
        end
        return false
    end

    -- Tafsirkan pasangan nama/nilai (Attribute / Value) menjadi "empty" / "filled" / nil
    local function interpretPalungValue(name, value)
        local lname = string.lower(tostring(name))
        local t = type(value)
        if pakanHasWord(lname, PAKAN_EMPTY_WORDS) then
            if t == "boolean" then return value and "empty" or "filled" end
            return nil
        end
        if pakanHasWord(lname, PAKAN_FILLED_WORDS) then
            if t == "boolean" then return value and "filled" or "empty" end
            if t == "number" then return value > 0 and "filled" or "empty" end
            return nil
        end
        if pakanHasWord(lname, PAKAN_AMOUNT_WORDS) then
            if t == "number" then return value > 0 and "filled" or "empty" end
            if t == "boolean" then return value and "filled" or "empty" end
            if t == "string" then
                local lv = string.lower(value)
                if lv == "" or lv == "0" or lv == "kosong" or lv == "empty" or lv == "habis" then return "empty" end
                if lv == "terisi" or lv == "penuh" or lv == "full" or lv == "filled" then return "filled" end
            end
        end
        return nil
    end

    -- Tafsirkan teks pada label (mis. "0/100", "25%", "Kosong", "Habis")
    local function interpretPalungText(text)
        local l = string.lower(tostring(text or ""))
        if l == "" then return nil end
        if pakanHasWord(l, PAKAN_EMPTY_WORDS) then return "empty" end
        local cur = string.match(l, "(%d+%.?%d*)%s*/%s*%d+")
        if cur then return tonumber(cur) <= 0 and "empty" or "filled" end
        local pct = string.match(l, "(%d+%.?%d*)%s*%%")
        if pct then return tonumber(pct) <= 0 and "empty" or "filled" end
        if pakanHasWord(l, PAKAN_FILLED_WORDS) then return "filled" end
        return nil
    end

    -- Baca status satu palung dari Attribute, Value, dan teks label di dalamnya
    -- Return: "empty" | "filled" | "unknown", ringkasan (untuk log)
    local function readPalungState(obj)
        local nEmpty, nFilled = 0, 0
        local info = {}

        local function tally(r, label)
            if r == "empty" then
                nEmpty += 1
            elseif r == "filled" then
                nFilled += 1
            end
            table.insert(info, label)
        end

        local nodes = { obj }
        for _, d in ipairs(obj:GetDescendants()) do
            table.insert(nodes, d)
            if #nodes >= 120 then break end
        end

        for _, node in ipairs(nodes) do
            local okA, attrs = pcall(function() return node:GetAttributes() end)
            if okA and attrs then
                for k, v in pairs(attrs) do
                    tally(interpretPalungValue(k, v), tostring(k) .. "=" .. tostring(v))
                end
            end
            if node:IsA("ValueBase") then
                local okV, v = pcall(function() return node.Value end)
                if okV then tally(interpretPalungValue(node.Name, v), node.Name .. "=" .. tostring(v)) end
            end
            if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
                local okT, text = pcall(function() return node.Text end)
                if okT and text and text ~= "" then
                    tally(interpretPalungText(text), "teks:" .. string.sub(tostring(text), 1, 24))
                end
            end
        end

        local status = "unknown"
        if nEmpty > nFilled then
            status = "empty"
        elseif nFilled > nEmpty then
            status = "filled"
        end
        local summary = table.concat(info, ", ")
        if #summary > 200 then summary = string.sub(summary, 1, 200) .. "..." end
        return status, summary
    end

    -- Cari objek palung bernama persis (mis. "palung_1"): milik sendiri > terdekat. Di-cache.
    local palungCache = {}
    local function findPalungObject(name)
        local cached = palungCache[name]
        if cached and cached.Parent then return cached end

        local lname = string.lower(name)
        local tokens = ownerTokens()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local origin = hrp and hrp.Position

        local best, bestOwned, bestDist = nil, false, math.huge
        for _, obj in ipairs(getWorldDescendants()) do
            if string.lower(obj.Name) == lname and (obj:IsA("BasePart") or obj:IsA("Model") or obj:IsA("Folder")) then
                local owned = isOwnedByMe(obj, tokens)
                local dist = 0
                if origin then
                    local p = obj:IsA("BasePart") and obj.Position or nil
                    if not p and obj:IsA("Model") then
                        local ok, cf = pcall(function() return obj:GetPivot() end)
                        p = ok and cf and cf.Position or nil
                    end
                    if p then dist = (p - origin).Magnitude end
                end
                if not best or (owned and not bestOwned) or (owned == bestOwned and dist < bestDist) then
                    best, bestOwned, bestDist = obj, owned, dist
                end
            end
        end
        palungCache[name] = best
        return best
    end

    -- Perlu diisi sekarang? (hanya bila palung habis, saat WaitUntilEmpty ON)
    local function shouldFeed(slot, palungName)
        if not PakanConfig.WaitUntilEmpty then return true end

        local now = os.clock()
        local lastFill = PakanState.LastFill[slot]
        if lastFill and now - lastFill < PakanConfig.MinRefillGap then return false end

        local name = palungName or ("palung_" .. tostring(slot))
        local obj = findPalungObject(name)
        local status, summary = "unknown", ""
        if obj then
            status, summary = readPalungState(obj)
        end

        if PakanState.StatusLog[slot] ~= status then
            PakanState.StatusLog[slot] = status
            print(string.format("[Pakan] %s => %s | %s", name, status,
                obj and (summary ~= "" and summary or "(tidak ada Attribute/Value/teks)") or "(objek tidak ditemukan)"))
        end
        PakanState.Status[slot] = status
        cb.pakan()

        if status == "empty" then return true end
        if status == "filled" then return false end

        -- Tidak terbaca: coba isi berkala, server yang menolak bila belum habis
        if PakanConfig.UnknownProbe then
            local lastProbe = PakanState.LastProbe[slot]
            if not lastProbe or now - lastProbe >= PakanConfig.ProbeCooldown then
                PakanState.LastProbe[slot] = now
                return true
            end
        end
        return false
    end

    -- IsiPakan:InvokeServer(slot). Return true bila server menjawab ok = true
    local function feedSlot(slot)
        if PakanState.Busy then return false end
        local rf = getPakanRemote()
        if not rf then
            warn("[Pakan] Remote TernakService.IsiPakan tidak ditemukan")
            return false
        end

        PakanState.Busy = true
        local okCall, result = pcall(function()
            return rf:InvokeServer(slot)
        end)
        PakanState.Busy = false

        if okCall and type(result) == "table" and result.ok then
            PakanState.Fill += 1
            PakanState.LastStok = result.stok
            PakanState.LastNama = tostring(result.nama or "-")
            print(string.format("[Pakan] IsiPakan(%s) OK | %s stok: %s | jumlah: %s",
                tostring(slot), PakanState.LastNama, tostring(result.stok), tostring(result.jumlah)))
            cb.pakan()
            return true
        end

        PakanState.Skip += 1
        warn(string.format("[Pakan] IsiPakan(%s) gagal/ditolak server", tostring(slot)))
        if not okCall then
            warn("[Pakan Error]:", result)
        elseif type(result) == "table" and result.stok ~= nil then
            PakanState.LastStok = result.stok
        end
        cb.pakan()
        return false
    end

    -- Isi pakan hanya bila perlu (palung habis bila WaitUntilEmpty ON)
    -- Return: sudahDicoba, berhasil
    local function feedSlotIfNeeded(slot, palungName)
        if not shouldFeed(slot, palungName) then return false, false end
        local ok = feedSlot(slot)
        if ok then PakanState.LastFill[slot] = os.clock() end
        return true, ok
    end

    local function startPakanWorker()
        if pakanThread then return end
        pakanThread = task.spawn(function()
            while PakanState.Running and isScriptRunning do
                for _, slot in ipairs(PakanConfig.Slots) do
                    if not (PakanState.Running and isScriptRunning) then break end
                    local attempted = feedSlotIfNeeded(slot)
                    if attempted then task.wait(PakanConfig.CallDelay) end
                end
                task.wait(PakanConfig.WaitUntilEmpty and PakanConfig.CheckInterval or PakanConfig.Interval)
            end
            pakanThread = nil
        end)
    end

    local function stopPakanWorker()
        PakanState.Running = false
        if pakanThread then
            task.cancel(pakanThread)
            pakanThread = nil
        end
    end

    -- ========================================================
    -- HELPER POSISI & STATUS KENDARAAN (TERNAK)
    -- ========================================================
    local function objPosition(obj)
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Attachment") then return obj.WorldPosition end
        if obj:IsA("ProximityPrompt") then return promptPosition(obj) end
        if obj:IsA("Model") then
            local ok, cf = pcall(function() return obj:GetPivot() end)
            if ok and cf then return cf.Position end
        end
        local sum, n = Vector3.zero, 0
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") then
                sum += d.Position
                n += 1
            end
        end
        return n > 0 and sum / n or nil
    end

    local function isSeatedIn(model)
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local seat = hum and hum.SeatPart
        return seat ~= nil and seat:IsDescendantOf(model)
    end

    -- ========================================================
    -- AUTO MASUKIN KOTORAN DOMBA KE MESIN CONVERT
    -- Auto TP ke mesin convert saat tangki traktor sudah mencapai TankThreshold (300)
    -- lalu otomatis kembali lagi ke posisi/tempat sebelumnya.
    -- ========================================================
    local MasukkanConfig = {
        TankThreshold = 300, -- Masukkan saat isi tangki >= angka ini (default 300)
        Interval = 2,        -- detik antar cek/ulang bila Masukkan gagal saat tangki sudah penuh
        Debounce = 1.5,      -- jeda minimum antar pemicu Masukkan dari event
        AutoTeleport = true, -- Auto TP ke mesin convert saat tangki penuh lalu kembali ke tempat semula
        ConvertPos = nil,    -- Posisi manual Vector3 mesin convert (bila nil, auto-detect dari Workspace)
        SettleDelay = 0.4,   -- detik tunggu di mesin convert sebelum InvokeServer
        ReturnDelay = 0.3    -- detik tunggu setelah convert sebelum TP balik
    }

    local MasukkanState = {
        Running = false,
        Count = 0,   -- jumlah Masukkan yang berhasil
        Fail = 0,    -- jumlah yang ditolak/gagal
        Last = nil,  -- status berhasil/gagal terakhir (untuk log saat berubah)
        Tank = nil,      -- isi tangki terakhir dari event Berubah
        EventConn = nil, -- koneksi listener Berubah
        Busy = false,
        LastTrigger = 0,
        SavedConvertPos = nil
    }

    local CONVERT_KEYWORDS = {
        "convert", "mesin_convert", "mesinconvert", "mesin convert",
        "converter", "convertmachine", "mesinpupuk", "mesin_pupuk", "mesin pupuk"
    }

    -- Cari posisi mesin convert di Workspace
    local function findConvertTarget()
        if MasukkanConfig.ConvertPos then
            return MasukkanConfig.ConvertPos, nil
        end
        if MasukkanState.SavedConvertPos then
            return MasukkanState.SavedConvertPos, nil
        end

        local tokens = ownerTokens()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local origin = hrp and hrp.Position or Vector3.zero

        -- 1. Cari ProximityPrompt di Workspace (aksi convert / masukkan kotoran / pupuk)
        local bestPrompt, bestPromptPos, bestPromptScore, bestPromptDist = nil, nil, -1, math.huge
        for _, obj in ipairs(getWorldDescendants()) do
            if obj:IsA("ProximityPrompt") and obj.Enabled then
                local act = string.lower(obj.ActionText or "")
                local objTxt = string.lower(obj.ObjectText or "")
                local name = string.lower(obj.Name)
                local full = act .. " " .. objTxt .. " " .. name

                if not string.find(full, "pakan", 1, true) and not string.find(full, "makan", 1, true) and not string.find(full, "palung", 1, true) then
                    local matched = false
                    for _, kw in ipairs(CONVERT_KEYWORDS) do
                        if string.find(full, kw, 1, true) then
                            matched = true
                            break
                        end
                    end
                    if not matched and (string.find(full, "masukkan", 1, true) or string.find(full, "masuk", 1, true)) then
                        matched = true
                    end

                    if matched then
                        local pos = promptPosition(obj)
                        if pos then
                            local owned = isOwnedByMe(obj, tokens)
                            local score = owned and 2 or 1
                            local dist = (pos - origin).Magnitude
                            if score > bestPromptScore or (score == bestPromptScore and dist < bestPromptDist) then
                                bestPrompt = obj
                                bestPromptPos = pos
                                bestPromptScore = score
                                bestPromptDist = dist
                            end
                        end
                    end
                end
            end
        end

        if bestPrompt and bestPromptPos then
            return bestPromptPos, bestPrompt
        end

        -- 2. Cari Model / BasePart di Workspace dengan nama mengandung kata kunci convert
        local bestObj, bestObjPos, bestObjScore, bestObjDist = nil, nil, -1, math.huge
        for _, obj in ipairs(getWorldDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and not obj:IsDescendantOf(char) then
                local lname = string.lower(obj.Name)
                local matched = false
                for _, kw in ipairs(CONVERT_KEYWORDS) do
                    if string.find(lname, kw, 1, true) then
                        matched = true
                        break
                    end
                end

                if matched then
                    local pos = objPosition(obj)
                    if pos then
                        local owned = isOwnedByMe(obj, tokens)
                        local score = owned and 2 or 1
                        local dist = (pos - origin).Magnitude
                        if score > bestObjScore or (score == bestObjScore and dist < bestObjDist) then
                            bestObj = obj
                            bestObjPos = pos
                            bestObjScore = score
                            bestObjDist = dist
                        end
                    end
                end
            end
        end

        if bestObj and bestObjPos then
            return bestObjPos, nil
        end

        return nil, nil
    end

    local masukkanThread = nil

    local function masukkanKotoran()
        if MasukkanState.Busy then return false end
        MasukkanState.Busy = true
        MasukkanState.LastTrigger = os.clock()

        local traktor = findDriveTraktor()
        local seated = traktor and isSeatedIn(traktor)

        local prevCFrame = nil
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")

        -- Simpan posisi/CFrame sebelumnya agar bisa balik lagi
        if seated and traktor then
            prevCFrame = traktor:GetPivot()
        elseif hrp then
            prevCFrame = hrp.CFrame
        end

        -- Auto Teleport ke Mesin Convert bila diaktifkan
        local didTeleport = false
        if MasukkanConfig.AutoTeleport then
            local targetPos, prompt = findConvertTarget()
            if targetPos then
                didTeleport = true
                print(string.format("[Masukkan Kotoran] TP ke Convert di (%.1f, %.1f, %.1f)", targetPos.X, targetPos.Y, targetPos.Z))
                if seated and traktor and traktor.Parent then
                    traktor:PivotTo(CFrame.new(targetPos + Vector3.new(0, 2.5, 0)))
                    local root = traktor.PrimaryPart or traktor:FindFirstChildWhichIsA("BasePart", true)
                    if root then
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero
                    end
                else
                    safeTeleport(targetPos)
                end

                task.wait(MasukkanConfig.SettleDelay)

                if prompt and prompt.Enabled then
                    pcall(function()
                        prompt.RequiresLineOfSight = false
                        prompt.MaxActivationDistance = 999999
                        prompt.HoldDuration = 0
                    end)
                    pcall(firePrompt, prompt)
                end
            else
                warn("[Masukkan Kotoran] Mesin convert tidak terdeteksi di workspace! Silakan klik 'Set Pos Convert' di tab Ternak.")
            end
        end

        local okCall, result = pcall(function()
            local Event = game:GetService("ReplicatedStorage").NKSystem.Packages.Knit.Services.ConvertService.RF.Masukkan
            return Event:InvokeServer()
        end)

        local success = okCall and result ~= nil and result ~= false
        if success and type(result) == "table" and result.ok == false then
            success = false
        end

        if success then
            MasukkanState.Count += 1
            MasukkanState.Tank = nil -- tunggu data tangki baru dari event Berubah
        else
            MasukkanState.Fail += 1
        end

        if MasukkanState.Last ~= success then
            MasukkanState.Last = success
            if success then
                print("[Masukkan Kotoran] OK - Berhasil convert kotoran!")
            else
                warn("[Masukkan Kotoran] Gagal/ditolak server | " .. tostring(result))
            end
        end

        -- Balik lagi ke tempat semula setelah convert
        if didTeleport and prevCFrame then
            task.wait(MasukkanConfig.ReturnDelay)
            print("[Masukkan Kotoran] Balik lagi ke tempat sebelumnya...")
            if seated and traktor and traktor.Parent and isSeatedIn(traktor) then
                traktor:PivotTo(prevCFrame)
                local root = traktor.PrimaryPart or traktor:FindFirstChildWhichIsA("BasePart", true)
                if root then
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.AssemblyAngularVelocity = Vector3.zero
                end
            else
                safeTeleport(prevCFrame.Position)
            end
            task.wait(0.2)
        end

        MasukkanState.Busy = false
        cb.masukkan()
        return success
    end

    -- ========================================================
    -- DETEKSI TANGKI TRAKTOR (MULTI-SOURCE: REMOTE, UI, MODEL, ATTR)
    -- ========================================================
    local TANK_KEYWORDS = { "tangki", "muatan", "kotoran", "tank", "dung", "kapasitas" }

    -- Ekstraksi angka isi tangki dari berbagai format data
    local function parseTankValue(raw)
        if type(raw) == "number" then
            return raw
        end
        if type(raw) == "string" then
            local cur = string.match(raw, "(%d+)%s*/%s*%d+")
            if cur then return tonumber(cur) end
            local n = string.match(raw, "(%d+)")
            if n then return tonumber(n) end
            return nil
        end
        if type(raw) == "table" then
            local fields = { "tangki", "muatan", "isi", "kotoran", "tank", "amount", "current", "value", "val", "count", "kapasitas" }
            for _, f in ipairs(fields) do
                local v = raw[f] or raw[string.upper(string.sub(f, 1, 1)) .. string.sub(f, 2)]
                if v ~= nil then
                    local parsed = parseTankValue(v)
                    if parsed ~= nil then return parsed end
                end
            end
            for k, v in pairs(raw) do
                local lk = string.lower(tostring(k))
                for _, kw in ipairs(TANK_KEYWORDS) do
                    if string.find(lk, kw, 1, true) then
                        local parsed = parseTankValue(v)
                        if parsed ~= nil then return parsed end
                    end
                end
            end
        end
        return nil
    end

    -- Deteksi aktif isi tangki traktor dari UI, Model Traktor, Attributes, & Values
    local function readTraktorTank()
        -- 1. Baca dari UI layar (PlayerGui): HUD Traktor / status tangki
        for obj in pairs(GuiTexts) do
            if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and guiShown(obj) then
                local text = string.lower(obj.Text)
                local name = string.lower(obj.Name)
                local isTankRelated = false
                for _, kw in ipairs(TANK_KEYWORDS) do
                    if string.find(text, kw, 1, true) or string.find(name, kw, 1, true) then
                        isTankRelated = true
                        break
                    end
                end

                if isTankRelated then
                    local cur = string.match(text, "(%d+)%s*/%s*%d+")
                    if cur then return tonumber(cur), "UI" end
                    for _, kw in ipairs(TANK_KEYWORDS) do
                        local n = string.match(text, kw .. "%D*(%d+)")
                        if n then return tonumber(n), "UI" end
                    end
                end
            end
        end

        -- 2. Baca dari Model Traktor (Attributes, Children, dan BillboardGui/SurfaceGui)
        local traktor = findDriveTraktor()
        if traktor then
            local okAttr, attrs = pcall(function() return traktor:GetAttributes() end)
            if okAttr and attrs then
                for k, v in pairs(attrs) do
                    local lk = string.lower(tostring(k))
                    for _, kw in ipairs(TANK_KEYWORDS) do
                        if string.find(lk, kw, 1, true) then
                            local parsed = parseTankValue(v)
                            if parsed ~= nil then return parsed, "TraktorAttr" end
                        end
                    end
                end
            end

            for _, child in ipairs(traktor:GetDescendants()) do
                if child:IsA("ValueBase") then
                    local lc = string.lower(child.Name)
                    for _, kw in ipairs(TANK_KEYWORDS) do
                        if string.find(lc, kw, 1, true) then
                            local parsed = parseTankValue(child.Value)
                            if parsed ~= nil then return parsed, "TraktorVal" end
                        end
                    end
                elseif child:IsA("TextLabel") and child.Text ~= "" then
                    local text = string.lower(child.Text)
                    local cur = string.match(text, "(%d+)%s*/%s*%d+")
                    if cur then return tonumber(cur), "TraktorGui" end
                end
            end
        end

        -- 3. Baca dari Attributes / leaderstats LocalPlayer
        local okPAttr, pAttrs = pcall(function() return LocalPlayer:GetAttributes() end)
        if okPAttr and pAttrs then
            for k, v in pairs(pAttrs) do
                local lk = string.lower(tostring(k))
                for _, kw in ipairs(TANK_KEYWORDS) do
                    if string.find(lk, kw, 1, true) then
                        local parsed = parseTankValue(v)
                        if parsed ~= nil then return parsed, "PlayerAttr" end
                    end
                end
            end
        end

        for child in pairs(PlayerValues) do
            if child:IsA("ValueBase") then
                local lc = string.lower(child.Name)
                for _, kw in ipairs(TANK_KEYWORDS) do
                    if string.find(lc, kw, 1, true) then
                        local parsed = parseTankValue(child.Value)
                        if parsed ~= nil then return parsed, "PlayerVal" end
                    end
                end
            end
        end

        return nil, nil
    end

    local function tankReady()
        local tank = MasukkanState.Tank
        if tank == nil then
            local detected = readTraktorTank()
            if detected ~= nil then
                MasukkanState.Tank = detected
                tank = detected
                cb.masukkan()
            end
        end
        return tank ~= nil and tank >= MasukkanConfig.TankThreshold
    end

    -- Listener TraktorService.RE.Berubah: server mengirim isi tangki tiap berubah
    local function connectMasukkanTank()
        if MasukkanState.EventConn then return true end
        local re = getTraktorRemote("RE", "Berubah")
        if not re then
            warn("[Masukkan Kotoran] Remote TraktorService.RE.Berubah tidak ditemukan")
            return false
        end

        MasukkanState.EventConn = re.OnClientEvent:Connect(function(...)
            local args = { ... }
            local tank = nil
            for _, arg in ipairs(args) do
                tank = parseTankValue(arg)
                if tank ~= nil then break end
            end

            if not tank then
                tank = readTraktorTank()
            end

            if not tank then return end

            MasukkanState.Tank = tank
            cb.masukkan()

            if not MasukkanState.Running or not isScriptRunning then return end
            if tank < MasukkanConfig.TankThreshold then return end
            if os.clock() - MasukkanState.LastTrigger < MasukkanConfig.Debounce then return end

            print(string.format("[Masukkan Kotoran] Tangki %d/%d tercapai -> TP ke Convert & masukkan", tank, MasukkanConfig.TankThreshold))
            task.spawn(masukkanKotoran)
        end)
        return true
    end

    local function disconnectMasukkanTank()
        if MasukkanState.EventConn then
            MasukkanState.EventConn:Disconnect()
            MasukkanState.EventConn = nil
        end
        MasukkanState.Tank = nil
    end

    local function startMasukkanWorker()
        if masukkanThread then return end
        masukkanThread = task.spawn(function()
            connectMasukkanTank()
            -- Cadangan: perbarui tangki secara berkala bila belum ada event
            while MasukkanState.Running and isScriptRunning do
                local liveTank = readTraktorTank()
                if liveTank ~= nil and liveTank ~= MasukkanState.Tank then
                    MasukkanState.Tank = liveTank
                    cb.masukkan()
                end

                if tankReady() and not MasukkanState.Busy then
                    masukkanKotoran()
                end
                task.wait(MasukkanConfig.Interval)
            end
            masukkanThread = nil
        end)
    end

    local function stopMasukkanWorker()
        MasukkanState.Running = false
        if masukkanThread then
            task.cancel(masukkanThread)
            masukkanThread = nil
        end
        disconnectMasukkanTank()
    end

    -- ========================================================
    -- DETEKSI KOTORAN KAMBING (SAAT MEMAKAI TRAKTOR)
    -- Target: objek bernama "Kotoran_Kambing__Kotoran"
    -- Kotoran yang terdeteksi didatangi lebih dulu oleh Setir Rute (bila aktif)
    -- ========================================================
    local DungConfig = {
        TargetName = "Kotoran_Kambing__Kotoran",
        FuzzyPrefix = "kotoran_kambing", -- cadangan bila nama persis tidak ada (mis. ada angka/ID tambahan). "" = nonaktif
        DetectInterval = 0.1, -- detik antar pemindaian (dipercepat dari 1s ke 0.1s agar instan)
        ArriveDistance = 6,   -- jarak (studs) traktor dianggap sudah sampai di kotoran (diperluas agar cepat terambil)
        RetryCooldown = 1.5,  -- detik sebelum kotoran yang sama dianggap lagi (dipercepat dari 4s)
        RequireOwned = false, -- true = hanya kotoran milik kosan sendiri
        OnlyWhenDriving = true -- true = mendeteksi hanya saat sedang memakai traktor
    }

    local DungState = {
        Running = false,
        Detected = 0,         -- jumlah kotoran terdeteksi saat ini
        Collected = 0,        -- jumlah kotoran yang sudah didatangi traktor
        Target = nil,         -- kotoran yang sedang dituju
        LastLogged = nil,
        Recent = {}
    }

    local dungThread = nil


    -- Pindai kotoran: milik sendiri > nama persis > terdekat dari posisi traktor
    local function scanDung(fromPos)
        local exactName = string.lower(DungConfig.TargetName)
        local prefix = DungConfig.FuzzyPrefix ~= "" and string.lower(DungConfig.FuzzyPrefix) or nil
        local tokens = ownerTokens()
        local now = os.clock()

        local best, bestOwned, bestQuality, bestDist = nil, false, 0, math.huge
        local count = 0

        for _, obj in ipairs(getWorldDescendants()) do
            if obj:IsA("BasePart") or obj:IsA("Model") or obj:IsA("ProximityPrompt") then
                local lname = string.lower(obj.Name)
                local quality = 0
                if lname == exactName then
                    quality = 2
                elseif prefix and string.find(lname, prefix, 1, true) == 1 then
                    quality = 1
                end

                if quality > 0 then
                    local recent = DungState.Recent[obj]
                    if not (recent and now - recent < DungConfig.RetryCooldown) then
                        local pos = objPosition(obj)
                        if pos then
                            local owned = isOwnedByMe(obj, tokens)
                            if owned or not DungConfig.RequireOwned then
                                count += 1
                                local dist = (pos - fromPos).Magnitude
                                local better
                                if owned ~= bestOwned then
                                    better = owned
                                elseif quality ~= bestQuality then
                                    better = quality > bestQuality
                                else
                                    better = dist < bestDist
                                end
                                if not best or better then
                                    best, bestOwned, bestQuality, bestDist = obj, owned, quality, dist
                                end
                            end
                        end
                    end
                end
            end
        end

        return best, count, bestOwned
    end

    local function startDungWorker()
        if dungThread then return end
        dungThread = task.spawn(function()
            while DungState.Running and isScriptRunning do
                local model = findDriveTraktor()
                local driving = model ~= nil and (isSeatedIn(model) or not RouteConfig.RequireSeated)

                if driving or not DungConfig.OnlyWhenDriving then
                    local fromPos = nil
                    if model then
                        fromPos = model:GetPivot().Position
                    else
                        local char = LocalPlayer.Character
                        local hrp = char and char:FindFirstChild("HumanoidRootPart")
                        fromPos = hrp and hrp.Position
                    end

                    if fromPos then
                        local best, count, owned = scanDung(fromPos)
                        DungState.Detected = count

                        -- Pertahankan target yang sedang dituju agar tidak berpindah-pindah
                        local cur = DungState.Target
                        if not (cur and cur.Parent) then
                            DungState.Target = best
                            if best and DungState.LastLogged ~= best then
                                DungState.LastLogged = best
                                print(string.format("[Kotoran Kambing] Terdeteksi (%s): %s",
                                    owned and "cocok owner" or "terdekat", best:GetFullName()))
                            end
                        end
                    end
                else
                    DungState.Target = nil
                    DungState.Detected = 0
                end

                cb.dung()
                task.wait(DungConfig.DetectInterval)
            end
            dungThread = nil
        end)
    end

    local function stopDungWorker()
        DungState.Running = false
        if dungThread then
            task.cancel(dungThread)
            dungThread = nil
        end
        DungState.Target = nil
        DungState.Detected = 0
        table.clear(DungState.Recent)
    end

    -- ========================================================
    -- AUTO SETIR TRAKTOR KE KANDANG (Plot 8: Kandang_5 .. Kandang_8)
    -- Prioritas: kotoran terdeteksi > kandang terpilih (berurutan)
    -- ========================================================
    local RouteState = {
        Running = false,
        Profile = 1,            -- indeks profil rute yang aktif (RouteConfig.Profiles)
        KIndex = 1,
        Laps = 0,
        Finished = false,
        NeedInit = true,
        KandangName = nil,
        KandangPos = nil,
        WarnedEmpty = false,
        Logged = {}
    }

    local routeThread = nil

    local function selectedKandangNames()
        local list = {}
        local prof = RouteConfig.Profiles[RouteState.Profile]
        if not prof then return list end
        for i, name in ipairs(prof.KandangNames) do
            if prof.KandangSelected[i] then
                table.insert(list, name)
            end
        end
        return list
    end

    -- Apakah salah satu parent objek bernama mengandung kata kunci plot (mis. "plot 8")?
    local function matchesPlot(obj, keywords)
        if not keywords or #keywords == 0 then return false end
        local node = obj.Parent
        while node and node ~= Workspace and node ~= game do
            local lname = string.lower(node.Name)
            for _, kw in ipairs(keywords) do
                if string.find(lname, kw, 1, true) then return true end
            end
            node = node.Parent
        end
        return false
    end

    -- Semua objek bernama persis `name` (Part/Model/Folder) beserta posisi dan status kepemilikan
    local function collectNamed(name)
        local lname = string.lower(name)
        local tokens = ownerTokens()
        local list = {}
        for _, obj in ipairs(getWorldDescendants()) do
            if string.lower(obj.Name) == lname and (obj:IsA("BasePart") or obj:IsA("Model") or obj:IsA("Folder")) then
                local pos = objPosition(obj)
                if pos then
                    table.insert(list, { obj = obj, pos = pos, owned = isOwnedByMe(obj, tokens) })
                end
            end
        end
        return list
    end

    -- Jumlah parent yang dimiliki bersama dua objek (makin banyak = makin satu kelompok/kandang)
    local function sharedAncestorCount(a, b)
        local setA = {}
        local node = a.Parent
        while node and node ~= Workspace and node ~= game do
            setA[node] = true
            node = node.Parent
        end
        local count = 0
        node = b.Parent
        while node and node ~= Workspace and node ~= game do
            if setA[node] then
                count += 1
            end
            node = node.Parent
        end
        return count
    end

    -- Kunci tujuan profil ke satu kelompok: objek pertama = yang terdekat dari traktor, objek berikutnya =
    -- yang paling satu kelompok (parent bersama terbanyak) dengan objek pertama, lalu yang terdekat.
    -- Milik sendiri diutamakan. Return: { [nama] = {obj=, pos=} }
    local function lockGroup(prof, fromPos)
        local locked = {}
        local anchor = nil
        local usedForeign = false

        for _, name in ipairs(prof.KandangNames) do
            local cands = collectNamed(name)
            local owned = {}
            for _, c in ipairs(cands) do
                if c.owned then table.insert(owned, c) end
            end
            if #owned > 0 then
                cands = owned
            elseif #cands > 0 then
                usedForeign = true
            end

            local best, bestShared, bestDist = nil, -1, math.huge
            for _, c in ipairs(cands) do
                local shared = anchor and sharedAncestorCount(anchor.obj, c.obj) or 0
                local dist = (c.pos - (anchor and anchor.pos or fromPos)).Magnitude
                if shared > bestShared or (shared == bestShared and dist < bestDist) then
                    best, bestShared, bestDist = c, shared, dist
                end
            end
            if best then
                locked[name] = best
                if not anchor then anchor = best end
                palungCache[name] = best.obj -- gerbang Tunggu Habis membaca palung yang sama
            end
        end

        local parts = {}
        for _, name in ipairs(prof.KandangNames) do
            local c = locked[name]
            table.insert(parts, name .. " = " .. (c and c.obj:GetFullName() or "(tidak ditemukan)"))
        end
        print("[Rute Traktor] Tujuan dikunci: " .. table.concat(parts, " | "))
        if usedForeign then
            warn("[Rute Traktor] Ada tujuan yang tidak cocok ID kosan sendiri, memakai yang terdekat")
        end
        return locked
    end

    -- Cari kandang bernama persis (mis. "Kandang_1"): milik sendiri > cocok kata kunci plot > terdekat
    local function findKandangPos(name, fromPos)
        -- Tujuan yang sudah dikunci (profil LockTargets) dipakai apa adanya, tanpa mencari yang lain
        local lockedEntry = RouteState.Locked and RouteState.Locked[name]
        if lockedEntry and lockedEntry.obj.Parent then
            local lp = objPosition(lockedEntry.obj)
            if lp then return lp end
        end

        local lname = string.lower(name)
        local tokens = ownerTokens()
        local prof = RouteConfig.Profiles[RouteState.Profile]
        local keywords = prof and prof.PlotKeywords or nil
        local bestPos, bestObj, bestScore, bestDist, bestOwned = nil, nil, -1, math.huge, false

        for _, obj in ipairs(getWorldDescendants()) do
            if string.lower(obj.Name) == lname and (obj:IsA("BasePart") or obj:IsA("Model") or obj:IsA("Folder")) then
                local pos = objPosition(obj)
                if pos then
                    local owned = isOwnedByMe(obj, tokens)
                    local score = (owned and 2 or 0) + (matchesPlot(obj, keywords) and 1 or 0)
                    local dist = (pos - fromPos).Magnitude
                    if score > bestScore or (score == bestScore and dist < bestDist) then
                        bestPos, bestObj, bestScore, bestDist, bestOwned = pos, obj, score, dist, owned
                    end
                end
            end
        end

        local logKey = tostring(RouteState.Profile) .. ":" .. name
        if bestObj and RouteState.Logged[logKey] ~= bestObj then
            RouteState.Logged[logKey] = bestObj
            print(string.format("[Rute Traktor] %s (%s): %s", name,
                bestOwned and "cocok owner" or "terdekat", bestObj:GetFullName()))
        end
        return bestPos
    end

    -- Satu langkah gerak menuju target. Return true bila sudah sampai.
    local function stepToward(model, dt, target, arriveDist)
        local pivot = model:GetPivot()
        local pos = pivot.Position
        local goalY = RouteConfig.UseTargetY and (target.Y + RouteConfig.HeightOffset) or pos.Y
        local goal = Vector3.new(target.X, goalY, target.Z)

        local delta = goal - pos
        local flat = Vector3.new(delta.X, 0, delta.Z)
        local dist = RouteConfig.UseTargetY and delta.Magnitude or flat.Magnitude
        if dist <= arriveDist then
            return true
        end

        local stepLen = math.min(RouteConfig.Speed * dt, delta.Magnitude)
        local newPos = pos + delta.Unit * stepLen

        local rot = pivot.Rotation
        if flat.Magnitude > 0.1 then
            local targetRot = CFrame.lookAt(Vector3.zero, flat.Unit, Vector3.yAxis)
            rot = rot:Lerp(targetRot, math.clamp(dt * RouteConfig.TurnSpeed, 0, 1))
        end

        model:PivotTo(CFrame.new(newPos) * rot)

        local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        return false
    end

    local function routeTick(model)
        if MasukkanState.Busy then
            task.wait(0.1)
            return
        end
        local pos = model:GetPivot().Position

        -- Prioritas 1: kotoran yang terdeteksi
        if DungState.Running and DungState.Target then
            local obj = DungState.Target
            if obj.Parent then
                local goal = objPosition(obj)
                if goal then
                    local dt = RunService.Heartbeat:Wait()
                    if stepToward(model, dt, goal, DungConfig.ArriveDistance) then
                        DungState.Recent[obj] = os.clock()
                        DungState.Target = nil
                        DungState.Collected += 1
                        cb.dung()
                    end
                    return
                end
            end
            DungState.Target = nil
        end

        -- Prioritas 2: kandang terpilih secara berurutan
        local list = selectedKandangNames()
        if #list == 0 then
            if not RouteState.WarnedEmpty then
                RouteState.WarnedEmpty = true
                warn("[Rute Traktor] Tidak ada kandang yang dipilih. Pilih minimal satu kandang di tab Ternak")
            end
            task.wait(1)
            return
        end
        RouteState.WarnedEmpty = false

        if RouteState.NeedInit then
            RouteState.NeedInit = false
            RouteState.KIndex = 1
            RouteState.KandangPos = nil
            local profInit = RouteConfig.Profiles[RouteState.Profile]
            -- Profil LockTargets (Rute Pakan): kunci tujuan ke satu kandang, abaikan palung kandang sebelah
            RouteState.Locked = nil
            if profInit and profInit.LockTargets then
                RouteState.Locked = lockGroup(profInit, pos)
            end
            local startNearest = RouteConfig.StartAtNearest
            if profInit and profInit.StartAtNearest ~= nil then
                startNearest = profInit.StartAtNearest -- profil boleh menimpa (Rute Pakan: selalu dari palung_1)
            end
            if startNearest then
                local bestI, bestD = 1, math.huge
                for i, name in ipairs(list) do
                    local p = findKandangPos(name, pos)
                    if p then
                        local d = (p - pos).Magnitude
                        if d < bestD then
                            bestI, bestD = i, d
                        end
                    end
                end
                RouteState.KIndex = bestI
            end
        end

        if RouteState.KIndex > #list then RouteState.KIndex = 1 end
        local name = list[RouteState.KIndex]

        if not RouteState.KandangPos or RouteState.KandangName ~= name then
            RouteState.KandangName = name
            RouteState.KandangPos = findKandangPos(name, pos)
            if not RouteState.KandangPos then
                warn("[Rute Traktor] " .. name .. " tidak ditemukan di workspace, dilewati")
                RouteState.KIndex += 1
                task.wait(1)
                return
            end
        end

        local dt = RunService.Heartbeat:Wait()
        if stepToward(model, dt, RouteState.KandangPos, RouteConfig.ArriveDistance) then
            -- Rute Pakan: kasih pakan di tujuan ini (palung_1 -> IsiPakan(1), palung_2 -> IsiPakan(2))
            local prof = RouteConfig.Profiles[RouteState.Profile]
            if prof and prof.FeedArgs then
                for i, nm in ipairs(prof.KandangNames) do
                    if nm == name and prof.FeedArgs[i] ~= nil then
                        for _ = 1, PakanConfig.CallsPerStop do
                            local attempted = feedSlotIfNeeded(prof.FeedArgs[i], nm)
                            if not attempted then break end
                            task.wait(PakanConfig.CallDelay)
                        end
                        break
                    end
                end
            end
            task.wait((prof and prof.DwellTime) or RouteConfig.DwellTime)
            RouteState.KandangPos = nil
            RouteState.KIndex += 1
            if RouteState.KIndex > #list then
                RouteState.Laps += 1
                if RouteConfig.Loop then
                    RouteState.KIndex = 1
                else
                    RouteState.KIndex = #list
                    RouteState.Finished = true
                end
            end
            cb.route()
        end
    end

    local function startRouteWorker()
        if routeThread then return end
        RouteState.NeedInit = true
        RouteState.Finished = false

        routeThread = task.spawn(function()
            local warnedSeat = false

            while RouteState.Running and isScriptRunning do
                local model = findDriveTraktor()
                local char = LocalPlayer.Character

                if not model or not char then
                    task.wait(1)
                else
                    -- Belum mengemudi: mulai otomatis sekali per traktor/karakter
                    if RouteConfig.AutoStartDrive and (model ~= TraktorState.LastDrivenModel or char ~= TraktorState.LastDrivenChar) then
                        if startDriving(model) then
                            TraktorState.LastDrivenModel = model
                            TraktorState.LastDrivenChar = char
                            cb.traktor()
                            task.wait(1)
                        end
                    end

                    if RouteConfig.RequireSeated and not isSeatedIn(model) then
                        if not warnedSeat then
                            warnedSeat = true
                            warn("[Rute Traktor] Karakter belum duduk di traktor. Nyalakan Auto Mengemudi / duduk manual, atau set RouteConfig.RequireSeated = false")
                        end
                        task.wait(1)
                    elseif RouteState.Finished then
                        task.wait(0.5)
                    else
                        warnedSeat = false
                        routeTick(model)
                    end
                end
            end
            routeThread = nil
        end)
    end

    local function stopRouteWorker()
        RouteState.Running = false
        if routeThread then
            task.cancel(routeThread)
            routeThread = nil
        end
    end

    -- Nyalakan rute profil idx (mematikan profil lain), atau matikan bila profil itu sudah aktif
    -- Return: indeks profil yang aktif, atau nil bila rute mati
    local function toggleRouteProfile(idx)
        if RouteState.Running and RouteState.Profile == idx then
            stopRouteWorker()
            return nil
        end
        RouteState.Profile = idx
        RouteState.Locked = nil
        RouteState.KIndex = 1
        RouteState.KandangPos = nil
        RouteState.KandangName = nil
        RouteState.Finished = false
        RouteState.NeedInit = true
        RouteState.WarnedEmpty = false
        RouteState.Laps = 0
        RouteState.Running = true
        startRouteWorker()
        return idx
    end

    return {
        cb = cb,
        PakanConfig = PakanConfig, PakanState = PakanState,
        findPalungObject = findPalungObject,
        readPalungState = readPalungState,
        startPakanWorker = startPakanWorker, stopPakanWorker = stopPakanWorker,
        MasukkanState = MasukkanState, MasukkanConfig = MasukkanConfig,
        startMasukkanWorker = startMasukkanWorker, stopMasukkanWorker = stopMasukkanWorker,
        readTraktorTank = readTraktorTank,
        findDriveTraktor = findDriveTraktor,
        boardTraktor = boardTraktor,
        driveTraktor = driveTraktor,
        spawnTraktor = spawnTraktor,
        startDriving = startDriving,
        isSeatedIn = isSeatedIn,
        TraktorState = TraktorState,
        startTraktorSpawnWorker = startTraktorSpawnWorker, stopTraktorSpawnWorker = stopTraktorSpawnWorker,
        startTraktorDriveWorker = startTraktorDriveWorker, stopTraktorDriveWorker = stopTraktorDriveWorker,
        DungConfig = DungConfig, DungState = DungState,
        startDungWorker = startDungWorker, stopDungWorker = stopDungWorker,
        RouteConfig = RouteConfig, RouteState = RouteState,
        startRouteWorker = startRouteWorker, stopRouteWorker = stopRouteWorker,
        toggleRouteProfile = toggleRouteProfile,
        stopAll = function()
            pcall(stopTraktorSpawnWorker)
            pcall(stopTraktorDriveWorker)
            pcall(stopMasukkanWorker)
            pcall(stopPakanWorker)
            pcall(stopDungWorker)
            pcall(stopRouteWorker)
        end
    }
end)()

-- ========================================================
-- AUTO GACHA BLINDBOX (INSTAN) - SpinX10WithMoney / SpinX10Natal + ClaimOneMultiReward
-- Satu putaran: spin x10 -> klaim 10 box sekaligus (instan) -> ulang.
-- Jeda buka box = 0 -> instan (10 box dikirim bersamaan), > 0 -> satu per satu.
-- Dibungkus satu fungsi agar tidak menambah variabel local di tingkat atas.
-- ========================================================
local BlindboxHub = (function()
    local GachaConfig = {
        SpinMode = "MONEY",      -- "MONEY" (SpinX10WithMoney) | "GOLD" (SpinX10Natal)
        ClaimDelay = 0,          -- jeda buka tiap box (detik). 0 = klaim 10 box sekaligus (instan)
        CycleCooldown = 0.05     -- jeda antar putaran 10x
    }

    local GachaState = {
        Running = false,
        Phase = "IDLE",          -- IDLE, SPINNING, OPENING, COMPLETED, ERROR
        BoxesOpened = 0,
        TotalOpened = 0,
        CycleCount = 0,
        CurrentResults = {},
        LastResultText = "Belum ada riwayat gacha. Tekan START untuk memulai."
    }

    local cb = { blindbox = function() end } -- diisi oleh GUI

    local spinMoneyRF = nil
    local spinGoldRF = nil
    local claimRF = nil
    local workerThread = nil

    local function getGachaRemote(name)
        local rf = nil
        pcall(function()
            rf = ReplicatedStorage
                :WaitForChild("NKSystem", 5)
                :WaitForChild("Packages", 5)
                :WaitForChild("Knit", 5)
                :WaitForChild("Services", 5)
                :WaitForChild("GachaService", 5)
                :WaitForChild("RF", 5)
                :WaitForChild(name, 5)
        end)
        return rf
    end

    local function parseItemNames(raw)
        local items = {}
        if type(raw) ~= "table" then return items end

        local function checkTable(t, depth)
            if depth > 4 or type(t) ~= "table" then return end
            local name = t.nama or t.name or t.Nama or t.Name or t.Item or t.Reward
            if name then
                local qty = t.jumlah or t.count or t.amount or t.stok or 1
                table.insert(items, string.format("%s (x%s)", tostring(name), tostring(qty)))
                return
            end
            for _, val in pairs(t) do
                if type(val) == "table" then
                    checkTable(val, depth + 1)
                elseif type(val) == "string" and #val > 2 and not (val == "ok" or val == "true") then
                    table.insert(items, val)
                end
            end
        end

        checkTable(raw, 1)
        return items
    end

    -- return: berhasil?, hasil pertama dari server, remote (di-cache ulang kalau hilang)
    local function invokeGacha(cachedRF, remoteName, ...)
        if not cachedRF or not cachedRF.Parent then
            cachedRF = getGachaRemote(remoteName)
        end
        if not cachedRF then
            warn("[AutoGacha]: Remote GachaService." .. remoteName .. " tidak ditemukan")
            return false, nil, cachedRF
        end

        local args = table.pack(...)
        local ok, packed = pcall(function()
            return table.pack(cachedRF:InvokeServer(table.unpack(args, 1, args.n)))
        end)
        if not ok or type(packed) ~= "table" then
            return false, packed, cachedRF
        end
        return true, packed[1], cachedRF
    end

    local function updateUI()
        cb.blindbox()
    end

    local function runGachaCycle()
        GachaState.BoxesOpened = 0
        table.clear(GachaState.CurrentResults)

        local isGold = (GachaConfig.SpinMode == "GOLD")
        GachaState.Phase = "SPINNING"
        GachaState.LastResultText = isGold
            and "Memutar Gacha 10x (Gold / Natal)..."
            or "Memutar Gacha 10x (Pakai Uang)..."
        updateUI()

        local okSpin, spinRes
        if isGold then
            okSpin, spinRes, spinGoldRF = invokeGacha(spinGoldRF, "SpinX10Natal")
        else
            okSpin, spinRes, spinMoneyRF = invokeGacha(spinMoneyRF, "SpinX10WithMoney")
        end

        if not okSpin or not spinRes then
            GachaState.Phase = "ERROR"
            GachaState.LastResultText = "Gagal menghubungi server gacha!"
            updateUI()
            return false
        end

        if type(spinRes) == "table" and spinRes.ok == false then
            GachaState.Phase = "ERROR"
            local msg = spinRes.msg or spinRes.message or "Uang tidak cukup / ditolak server"
            GachaState.LastResultText = "Spin ditolak: " .. tostring(msg)
            updateUI()
            return false
        end

        local rawResults = (type(spinRes) == "table" and (spinRes.results or spinRes.Results)) or spinRes
        local parsedItems = parseItemNames(rawResults)
        GachaState.CurrentResults = parsedItems

        GachaState.Phase = "OPENING"
        updateUI()

        if GachaConfig.ClaimDelay <= 0 then
            -- INSTAN: kirim klaim 10 box sekaligus
            local doneCount = 0
            for boxIndex = 1, 10 do
                if not GachaState.Running or not isScriptRunning then break end
                task.spawn(function()
                    local okClaim, _, updatedClaimRF = invokeGacha(claimRF, "ClaimOneMultiReward", boxIndex)
                    if updatedClaimRF then claimRF = updatedClaimRF end
                    doneCount += 1
                    GachaState.BoxesOpened = doneCount
                    if okClaim then
                        GachaState.TotalOpened += 1
                    end
                end)
            end

            local startWait = os.clock()
            while doneCount < 10 and (os.clock() - startWait) < 1.5 and GachaState.Running and isScriptRunning do
                task.wait(0.02)
            end
            GachaState.BoxesOpened = 10
        else
            -- satu per satu dengan jeda
            for boxIndex = 1, 10 do
                if not GachaState.Running or not isScriptRunning then break end
                local okClaim, _, updatedClaimRF = invokeGacha(claimRF, "ClaimOneMultiReward", boxIndex)
                if updatedClaimRF then claimRF = updatedClaimRF end
                GachaState.BoxesOpened = boxIndex
                if okClaim then
                    GachaState.TotalOpened += 1
                end
                updateUI()
                task.wait(GachaConfig.ClaimDelay)
            end
        end

        GachaState.Phase = "COMPLETED"
        GachaState.CycleCount += 1

        if #parsedItems > 0 then
            local preview = {}
            for i = 1, math.min(6, #parsedItems) do
                table.insert(preview, parsedItems[i])
            end
            local listText = table.concat(preview, ", ")
            if #parsedItems > 6 then
                listText = listText .. string.format(" (+%d lagi)", #parsedItems - 6)
            end
            GachaState.LastResultText = string.format("10 Box Selesai! Dapat: %s", listText)
        else
            GachaState.LastResultText = "10 Box Selesai! Hadiah berhasil masuk ke tas."
        end
        updateUI()
        return true
    end

    local function startGachaWorker()
        if workerThread then return end
        GachaState.Running = true
        workerThread = task.spawn(function()
            while GachaState.Running and isScriptRunning do
                local success = runGachaCycle()
                if not GachaState.Running or not isScriptRunning then break end
                if success then
                    if GachaConfig.CycleCooldown > 0 then
                        task.wait(GachaConfig.CycleCooldown)
                    end
                else
                    task.wait(2.0)
                end
            end
            GachaState.Running = false
            GachaState.Phase = "IDLE"
            workerThread = nil
            updateUI()
        end)
    end

    local function stopGachaWorker()
        GachaState.Running = false
        if workerThread then
            pcall(task.cancel, workerThread)
            workerThread = nil
        end
        GachaState.Phase = "IDLE"
        updateUI()
    end

    return {
        cb = cb,
        GachaConfig = GachaConfig, GachaState = GachaState,
        startGachaWorker = startGachaWorker, stopGachaWorker = stopGachaWorker,
        stopAll = stopGachaWorker
    }
end)()

-- ========================================================
-- HIGH-END CYBER GUI DESIGN (SMITH GANTENG)
-- ========================================================
-- Ukuran GUI sedang (menyesuaikan layar, tidak lebih kecil dari 340x445)
local viewport = (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
local WIN_WIDTH = math.clamp(530, 440, math.max(440, viewport.X - 20))
local WIN_HEIGHT = math.clamp(470, 410, math.max(410, viewport.Y - 40))
local MINI_HEIGHT = 46

local TWEEN_SMOOTH = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local TWEEN_FAST   = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Matikan instance lama bila script dijalankan ulang
do
    local genv = (typeof(getgenv) == "function" and getgenv()) or _G
    if genv.__IndoKostShutdown then
        pcall(genv.__IndoKostShutdown)
        genv.__IndoKostShutdown = nil
    end
end

local ScreenGui = Instance.new("ScreenGui")
TenantPrice.setOwnGui(ScreenGui)
ScreenGui.Name = "IndoKostUltraHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Pasang GUI: gethui > CoreGui > PlayerGui (otomatis pilih yang tersedia)
do
    if syn and typeof(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, ScreenGui)
    end

    local mounted = false

    if typeof(gethui) == "function" then
        local okHui, hui = pcall(gethui)
        if okHui and hui then
            pcall(function() ScreenGui.Parent = hui end)
            mounted = ScreenGui.Parent ~= nil
        end
    end

    if not mounted and CoreGui then
        pcall(function() ScreenGui.Parent = CoreGui end)
        mounted = ScreenGui.Parent ~= nil
    end

    if not mounted then
        ScreenGui.Parent = PlayerGui
    end
end

-- Main Window [JJK Theme]
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, WIN_WIDTH, 0, WIN_HEIGHT)
MainFrame.Position = UDim2.new(0.5, -WIN_WIDTH / 2, 0.18, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 4, 34)
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Active = true
MainFrame.Visible = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner", MainFrame)
MainCorner.CornerRadius = UDim.new(0, 16)

local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Color = Color3.fromRGB(255, 62, 165)
MainStroke.Thickness = 1.8

local MainGradient = Instance.new("UIGradient", MainFrame)
MainGradient.Rotation = 135
MainGradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0.0, Color3.fromRGB(30, 6, 48)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 4, 36)),
    ColorSequenceKeypoint.new(1.0, Color3.fromRGB(12, 2, 24))
})

-- Background tema GTA VI (Vice City sunset): gradien + matahari neon, digambar lewat kode
local SunsetBg = Instance.new("Frame")
SunsetBg.Name = "SunsetBg"
SunsetBg.Size = UDim2.new(1, 0, 1, 0)
SunsetBg.Position = UDim2.new(0, 0, 0, 0)
SunsetBg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
SunsetBg.BorderSizePixel = 0
SunsetBg.ZIndex = 0
SunsetBg.Parent = MainFrame
Instance.new("UICorner", SunsetBg).CornerRadius = UDim.new(0, 16)

local sunsetGrad = Instance.new("UIGradient", SunsetBg)
sunsetGrad.Rotation = 90
sunsetGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0.0, Color3.fromRGB(40, 6, 70)),
    ColorSequenceKeypoint.new(0.55, Color3.fromRGB(190, 36, 140)),
    ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 130, 60))
})

local NeonSun = Instance.new("Frame")
NeonSun.Name = "NeonSun"
NeonSun.Size = UDim2.new(0, 170, 0, 170)
NeonSun.AnchorPoint = Vector2.new(0.5, 0.5)
NeonSun.Position = UDim2.new(0.5, 0, 0.62, 0)
NeonSun.BackgroundColor3 = Color3.fromRGB(255, 200, 90)
NeonSun.BackgroundTransparency = 0.2
NeonSun.BorderSizePixel = 0
NeonSun.ZIndex = 0
NeonSun.Parent = SunsetBg
Instance.new("UICorner", NeonSun).CornerRadius = UDim.new(1, 0)

-- Dark overlay di atas wallpaper agar teks tetap terbaca
local BgOverlay = Instance.new("Frame")
BgOverlay.Name = "BgOverlay"
BgOverlay.Size = UDim2.new(1, 0, 1, 0)
BgOverlay.Position = UDim2.new(0, 0, 0, 0)
BgOverlay.BackgroundColor3 = Color3.fromRGB(10, 2, 20)
BgOverlay.BackgroundTransparency = 0.45
BgOverlay.BorderSizePixel = 0
BgOverlay.ZIndex = 1
BgOverlay.Parent = MainFrame
Instance.new("UICorner", BgOverlay).CornerRadius = UDim.new(0, 16)

-- ========================================================
-- HEADER BAR [JJK THEME]
-- ========================================================
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, MINI_HEIGHT)
Header.BackgroundColor3 = Color3.fromRGB(28, 6, 44)
Header.BorderSizePixel = 0
Header.ZIndex = 2
Header.Parent = MainFrame

local HeaderCorner = Instance.new("UICorner", Header)
HeaderCorner.CornerRadius = UDim.new(0, 16)

local HeaderStroke = Instance.new("UIStroke", Header)
HeaderStroke.Color = Color3.fromRGB(255, 62, 165)
HeaderStroke.Thickness = 1.2

local HeaderGrad = Instance.new("UIGradient", Header)
HeaderGrad.Rotation = 90
HeaderGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 8, 60)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 4, 36))
})

-- Gojo Avatar Image (JJK)
local GojoFrame = Instance.new("Frame")
GojoFrame.Size = UDim2.new(0, 36, 0, 36)
GojoFrame.Position = UDim2.new(0, 6, 0.5, -18)
GojoFrame.BackgroundColor3 = Color3.fromRGB(255, 62, 165)
GojoFrame.BorderSizePixel = 0
GojoFrame.Parent = Header
Instance.new("UICorner", GojoFrame).CornerRadius = UDim.new(0, 8)

local GojoFrameStroke = Instance.new("UIStroke", GojoFrame)
GojoFrameStroke.Color = Color3.fromRGB(0, 210, 200)
GojoFrameStroke.Thickness = 1.5

local GojoImage = Instance.new("TextLabel")
GojoImage.Name = "GojoImage"
GojoImage.Size = UDim2.new(1, 0, 1, 0)
GojoImage.Position = UDim2.new(0, 0, 0, 0)
GojoImage.BackgroundTransparency = 1
GojoImage.Font = Enum.Font.GothamBlack
GojoImage.Text = "VI"
GojoImage.TextColor3 = Color3.fromRGB(255, 245, 255)
GojoImage.TextSize = 11
GojoImage.TextWrapped = true
GojoImage.Parent = GojoFrame
Instance.new("UICorner", GojoImage).CornerRadius = UDim.new(0, 8)

-- Title & Creator Subtitle (Smith Ganteng)
local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -160, 0, 18)
TitleLabel.Position = UDim2.new(0, 50, 0, 6)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Font = Enum.Font.GothamBlack
TitleLabel.Text = "⚔ INDO-KOST HUB"
TitleLabel.TextColor3 = Color3.fromRGB(255, 245, 245)
TitleLabel.TextSize = 12
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = Header

-- JJK Red glow text gradient
local TitleGrad = Instance.new("UIGradient", TitleLabel)
TitleGrad.Rotation = 0
TitleGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 230, 230)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 180, 255))
})

local SubTitleLabel = Instance.new("TextLabel")
SubTitleLabel.Size = UDim2.new(1, -160, 0, 14)
SubTitleLabel.Position = UDim2.new(0, 50, 0, 25)
SubTitleLabel.BackgroundTransparency = 1
SubTitleLabel.Font = Enum.Font.GothamBold
SubTitleLabel.Text = "👑 SMITH GANTENG"
SubTitleLabel.TextColor3 = Color3.fromRGB(220, 160, 50)
SubTitleLabel.TextSize = 9
SubTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
SubTitleLabel.Parent = Header

-- Control Buttons (Minimize & Close) [JJK]
local HeaderControls = Instance.new("Frame")
HeaderControls.Name = "HeaderControls"
HeaderControls.Size = UDim2.new(0, 58, 1, 0)
HeaderControls.Position = UDim2.new(1, -64, 0, 0)
HeaderControls.BackgroundTransparency = 1
HeaderControls.ZIndex = 20
HeaderControls.Parent = Header

local function createHeaderIconBtn(symbol, bgHover, txtColor)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 26, 0, 26)
    btn.BackgroundColor3 = Color3.fromRGB(28, 10, 20)
    btn.BorderSizePixel = 0
    btn.Font = Enum.Font.GothamBold
    btn.Text = symbol
    btn.TextColor3 = txtColor or Color3.fromRGB(200, 150, 160)
    btn.TextSize = 11
    btn.AutoButtonColor = false
    btn.ZIndex = 21
    btn.Parent = HeaderControls
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local st = Instance.new("UIStroke", btn)
    st.Color = Color3.fromRGB(100, 20, 35)
    st.Thickness = 1

    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = bgHover }):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = Color3.fromRGB(28, 10, 20) }):Play()
    end)

    return btn
end

-- Posisi dibuat eksplisit: MINIMIZE di kiri, EXIT/CLOSE di kanan.
local MiniBtn = createHeaderIconBtn("—", Color3.fromRGB(60, 20, 40), Color3.fromRGB(220, 160, 180))
MiniBtn.Name = "MinimizeButton"
MiniBtn.Position = UDim2.new(0, 0, 0.5, -13)
MiniBtn.Active = true
MiniBtn.Selectable = true

local CloseBtn = createHeaderIconBtn("X", Color3.fromRGB(190, 40, 150), Color3.fromRGB(120, 230, 230))
CloseBtn.Name = "CloseButton"
CloseBtn.Position = UDim2.new(0, 32, 0.5, -13)
CloseBtn.Active = true
CloseBtn.Selectable = true
CloseBtn.ZIndex = 22


-- ========================================================
-- TAB BAR (PILL SEGMENTED CONTROLS) [JJK]
-- ========================================================
-- JJK Decorative Banner Strip (di bawah header, di atas tab bar)
local JJKBanner = Instance.new("Frame")
JJKBanner.Name = "JJKBanner"
JJKBanner.Size = UDim2.new(1, 0, 0, 5)
JJKBanner.Position = UDim2.new(0, 0, 0, MINI_HEIGHT + 1)
JJKBanner.BackgroundColor3 = Color3.fromRGB(190, 40, 150)
JJKBanner.BorderSizePixel = 0
JJKBanner.Parent = MainFrame
JJKBanner.Visible = false

local JJKBannerGrad = Instance.new("UIGradient", JJKBanner)
JJKBannerGrad.Rotation = 0
JJKBannerGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 20, 90)),
    ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 62, 165)),
    ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 62, 165)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 20, 90))
})

-- ========================================================
-- ANIMASI GUI (border neon, shimmer judul, banner mengalir, ember melayang)
-- ========================================================
do
    local RunService = game:GetService("RunService")
    local rng = Random.new()

    -- Border jendela: gradasi neon berputar
    MainStroke.Color = Color3.new(1, 1, 1)
    MainStroke.Thickness = 2
    local strokeGrad = Instance.new("UIGradient", MainStroke)
    strokeGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 62, 165)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 190, 70)),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(150, 60, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 62, 165))
    })

    -- MODE HEMAT: kalau true, efek dekoratif (ember, pulsa, border berputar) dimatikan
    -- total supaya HP/perangkat lemah tidak ngeframe. Toggle-nya ada di GUI (tab Anti-Detect).
    PerfState = PerfState or { SaveMode = true } -- default HEMAT: efek visual mati supaya ringan
    local decorTweens = {}
    local embers = {}

    -- Border jendela: diputar pakai Tween (dikerjakan engine), bukan Heartbeat manual
    local strokeRotTween = TweenService:Create(
        strokeGrad,
        TweenInfo.new(8, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1, false),
        { Rotation = 360 }
    )
    table.insert(decorTweens, strokeRotTween)

    -- Judul & banner: goyangan halus lewat Tween yoyo, bukan dihitung tiap frame
    TitleGrad.Offset = Vector2.new(-0.55, 0)
    local titleTween = TweenService:Create(
        TitleGrad,
        TweenInfo.new(2.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Offset = Vector2.new(0.55, 0) }
    )
    table.insert(decorTweens, titleTween)

    JJKBannerGrad.Offset = Vector2.new(-0.3, 0)
    local bannerTween = TweenService:Create(
        JJKBannerGrad,
        TweenInfo.new(3.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Offset = Vector2.new(0.3, 0) }
    )
    table.insert(decorTweens, bannerTween)

    -- Pulsa warna header/frame: Tween yoyo warna, menggantikan Lerp manual tiap frame
    local headerPulse = TweenService:Create(
        HeaderStroke,
        TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Color = Color3.fromRGB(255, 62, 165) }
    )
    table.insert(decorTweens, headerPulse)

    local gojoPulse = TweenService:Create(
        GojoFrameStroke,
        TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Color = Color3.fromRGB(255, 190, 70) }
    )
    table.insert(decorTweens, gojoPulse)

    -- Ember: tiap partikel digerakkan Tween sendiri (naik lalu reset), bukan loop Heartbeat
    -- Jumlahnya dikurangi dari 14 jadi 6 agar jumlah objek UI yang dirender lebih sedikit.
    local EMBER_COUNT = 0
    for i = 1, EMBER_COUNT do
        local sz = rng:NextInteger(2, 5)
        local f = Instance.new("Frame")
        f.Name = "Ember"
        f.Size = UDim2.fromOffset(sz, sz)
        f.BackgroundColor3 = (i % 3 == 0) and Color3.fromRGB(255, 200, 90) or Color3.fromRGB(0, 210, 200)
        f.BackgroundTransparency = 0.5 + rng:NextNumber() * 0.4
        f.BorderSizePixel = 0
        f.ZIndex = 1
        f.Parent = MainFrame
        Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)

        local x = rng:NextNumber()
        f.Position = UDim2.fromScale(x, 1.05)
        local dur = 9 + rng:NextNumber() * 6
        local tw = TweenService:Create(
            f,
            TweenInfo.new(dur, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1, false, rng:NextNumber() * dur),
            { Position = UDim2.fromScale(x, -0.05) }
        )
        embers[i] = { f = f, tw = tw }
        if PerfState.SaveMode then f.Visible = false end
        table.insert(decorTweens, tw)
    end

    -- Mainkan semua tween dekoratif sekaligus (skip total kalau Mode Hemat aktif)
    local function playDecor()
        if PerfState.SaveMode then return end
        for _, tw in ipairs(decorTweens) do tw:Play() end
    end
    local function pauseDecor()
        for _, tw in ipairs(decorTweens) do tw:Pause() end
    end

    IndoKostDecor = { play = playDecor, pause = pauseDecor, embers = embers, tweens = decorTweens }

    -- Jeda otomatis saat jendela disembunyikan, supaya tidak ada tween jalan percuma di latar
    MainFrame:GetPropertyChangedSignal("Visible"):Connect(function()
        if MainFrame.Visible then playDecor() else pauseDecor() end
    end)

    playDecor()
end


-- ========================================================
-- AUTO JAM AJAIB: modul target kosan level 10 dari script pengganti
-- ========================================================
local JamAjaibHub = (function()
    local Config = {
        TargetLv10      = true,   -- deteksi & tembak kosan level 10
        PrioritizeLongest = true, -- true = tembak dulu kosan yang sisa waktunya paling lama
        OwnKosanOnly    = true,   -- deteksi hanya ke kost milik kita sendiri
        AutoEquip       = true,   -- otomatis equip tool Jam Ajaib dari Backpack
        WaitTenant      = true,   -- deteksi jika tidak ada penyewa dan tunggu sampai ada penyewa
        Interval        = 1.0,    -- detik jeda antar siklus pengecekan
        ShootDelay      = 0.35,   -- detik jeda antar tembakan ke kosan berbeda
        ThrowDelay      = 0.50,   -- detik jeda sebelum lempar/tembak jam ajaib (setelah equip)
        CooldownPerRoom = 5.0,    -- detik jeda sebelum kosan yang sama ditembak lagi
        SkipEmpty       = true,   -- lewati kosan yang dibalas server {ok=false, alasan="kosong"}
        EmptyRetry      = 10.0,   -- detik sebelum kosan kosong dicoba ditembak lagi
    }

    -- ====================================================
    -- BLOKIR NOTIF "Bukan Rumah" & "Belum Ada Penyewa" (notif gagal Jam Ajaib)
    -- Handler notif asli dibungkus: notif lain tetap tampil normal.
    -- ====================================================
    do
        local BLOCKED_TITLES = {
            ["bukan rumah"] = true,
            ["belum ada penyewa"] = true, -- "Jam Ajaib cuma bekerja di rumah yang sedang disewa."
        }
        local BLOCKED_PHRASES = { "bukan rumah", "belum ada penyewa" }
        local function hasBlockedText(...)
            for i = 1, select("#", ...) do
                local v = select(i, ...)
                if type(v) == "string" then
                    local t = string.lower(v)
                    for _, phrase in ipairs(BLOCKED_PHRASES) do
                        if string.find(t, phrase, 1, true) then return true end
                    end
                end
            end
            return false
        end
        local function isBlockedTitle(title)
            if type(title) ~= "string" then return false end
            return BLOCKED_TITLES[string.lower((title:gsub("^%s+", ""):gsub("%s+$", "")))] == true
        end
        local genv = (typeof(getgenv) == "function" and getgenv()) or _G

        -- Pulihkan hasil eksekusi sebelumnya dulu (lepas pembungkus lama + aktifkan lagi handler asli),
        -- supaya eksekusi ulang tidak menumpuk pembungkus dan notif tidak muncul berkali-kali.
        if type(genv.__IndoKostNotifRestore) == "function" then
            pcall(genv.__IndoKostNotifRestore)
        end
        genv.__IndoKostNotifRestore = nil

        -- Executor tertentu (mis. Delta / Velocity) bisa tidak mendukung Disable/Enable pada koneksi.
        -- Mode PULIH: Disable + Enable tersedia -> pembungkus bisa dilepas dan handler asli dikembalikan.
        -- Mode SEKALI: hanya Disable -> pembungkus dipasang sekali per sesi game, tidak ditumpuk lagi.
        local okEv, NotifyEvent = pcall(function()
            return ReplicatedStorage.NKSystem.Packages.Knit.Services.MoneyService.RE.Notify
        end)
        if okEv and NotifyEvent and typeof(getconnections) == "function" then
            local okC, conns = pcall(getconnections, NotifyEvent.OnClientEvent)
            if okC and type(conns) == "table" then
                local first = conns[1]
                local canDisable = first ~= nil and pcall(function() return first.Disable end) and type(first.Disable) == "function"
                local canEnable  = first ~= nil and pcall(function() return first.Enable end) and type(first.Enable) == "function"

                if not canDisable then
                    warn("[Jam Ajaib] Executor tidak mendukung Disable koneksi, blokir notif tidak aktif")
                    conns = {}
                elseif not canEnable then
                    -- Mode SEKALI: lewati bila pembungkus sudah pernah dipasang di sesi ini
                    if genv.__IndoKostNotifOnce then
                        conns = {}
                    else
                        genv.__IndoKostNotifOnce = true
                    end
                end

                local wrappers, disabled = {}, {}
                -- Daftar fungsi pembungkus milik script ini (dilewati bila masih tersisa)
                genv.__IndoKostNotifWrapFns = genv.__IndoKostNotifWrapFns or setmetatable({}, { __mode = "k" })
                local wrapFns = genv.__IndoKostNotifWrapFns

                for _, c in ipairs(conns) do
                    local fn = c.Function
                    if type(fn) == "function" and not wrapFns[fn] then
                        local okDis = pcall(function() c:Disable() end)
                        if okDis then
                            table.insert(disabled, c)
                            local wrapper = function(...)
                                if hasBlockedText(...) then return end
                                return fn(...)
                            end
                            wrapFns[wrapper] = true
                            table.insert(wrappers, NotifyEvent.OnClientEvent:Connect(wrapper))
                        end
                    end
                end

                -- Dipanggil saat script ditutup / dieksekusi ulang (hanya mode PULIH)
                if canEnable then genv.__IndoKostNotifRestore = function()
                    for _, w in ipairs(wrappers) do
                        pcall(function() w:Disconnect() end)
                    end
                    for _, c in ipairs(disabled) do
                        pcall(function() c:Enable() end)
                    end
                    table.clear(wrappers)
                    table.clear(disabled)
                end end
            end
        else
            warn("[Jam Ajaib] Executor tidak mendukung getconnections, blokir notif tidak aktif")
        end

        -- Lapisan kedua: sembunyikan label notif yang berisi frasa diblokir (kalau notif tampil lewat UI lain)
        local function hideIfBlocked(obj)
            if not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return end
            if not hasBlockedText(obj.Text) then return end
            obj.Visible = false
            local p = obj.Parent
            if p and p:IsA("GuiObject") and #p:GetChildren() <= 4 then p.Visible = false end
        end
        local pgui = LocalPlayer:FindFirstChild("PlayerGui")
        if pgui then
            for _, d in ipairs(pgui:GetDescendants()) do hideIfBlocked(d) end
            pgui.DescendantAdded:Connect(function(d)
                hideIfBlocked(d)
                if d:IsA("TextLabel") or d:IsA("TextButton") then
                    d:GetPropertyChangedSignal("Text"):Connect(function() hideIfBlocked(d) end)
                end
            end)
        end
    end

    local State = {
        Running       = false,
        ShotCount     = 0,
        SuccessCount  = 0,
        DetectedLv10  = 0,
        WaitingTenant = false,
        LastTarget    = "-",
        LastResult    = "Idle",
        RecentShots   = {},      -- [kosanId / model] = os.clock()
        EmptyUntil    = {},      -- [kosanId / model] = os.clock() batas dilewati (kosan kosong)
        SkipCount     = 0,       -- jumlah kosan kosong yang dilewati
    }

    local cb = { update = function() end }
    local jamRF = nil
    local workerThread = nil

    local function getJamRemote()
        if jamRF and jamRF.Parent then return jamRF end
        pcall(function()
            jamRF = ReplicatedStorage
                :WaitForChild("NKSystem", 5)
                :WaitForChild("Packages", 5)
                :WaitForChild("Knit", 5)
                :WaitForChild("Services", 5)
                :WaitForChild("JamAjaibService", 5)
                :WaitForChild("RF", 5)
                :WaitForChild("Tembak", 5)
        end)
        return jamRF
    end

    -- Auto equip tool Jam Ajaib dari Backpack jika ada
    local function equipJamAjaib()
        if not Config.AutoEquip then return end
        local char = LocalPlayer.Character
        if not char then return end

        for _, item in ipairs(char:GetChildren()) do
            if item:IsA("Tool") and string.find(string.lower(item.Name), "jam", 1, true) then
                return item
            end
        end

        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp then
            for _, item in ipairs(bp:GetChildren()) do
                if item:IsA("Tool") and string.find(string.lower(item.Name), "jam", 1, true) then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if hum then
                        pcall(function() hum:EquipTool(item) end)
                        task.wait(0.1)
                    end
                    return item
                end
            end
        end
        return nil
    end

    -- Deteksi apakah kosan memiliki penyewa (kamar terisi vs kosong)
    local function hasTenantRaw(obj)
        if not obj then return false end

        -- 1. Cek Attributes pada model kosan
        local okAttr, attrs = pcall(function() return obj:GetAttributes() end)
        if okAttr and attrs then
            for k, v in pairs(attrs) do
                local lk = string.lower(tostring(k))
                if string.find(lk, "penyewa", 1, true) or string.find(lk, "tenant", 1, true) or string.find(lk, "occup", 1, true) or string.find(lk, "terisi", 1, true) then
                    if type(v) == "boolean" then
                        return v
                    elseif type(v) == "number" then
                        return v > 0
                    elseif type(v) == "string" then
                        local lv = string.lower(v)
                        if lv == "kosong" or lv == "empty" or lv == "" or lv == "none" or lv == "false" or lv == "0" then
                            return false
                        else
                            return true
                        end
                    end
                end
            end
        end

        -- 2. Cek ValueBase di dalam model kosan
        for _, child in ipairs(obj:GetChildren()) do
            if child:IsA("ValueBase") then
                local lc = string.lower(child.Name)
                if string.find(lc, "penyewa", 1, true) or string.find(lc, "tenant", 1, true) or string.find(lc, "terisi", 1, true) then
                    local val = child.Value
                    if type(val) == "boolean" then return val end
                    if type(val) == "number" then return val > 0 end
                    if type(val) == "string" then
                        local lv = string.lower(val)
                        if lv == "kosong" or lv == "empty" or lv == "" or lv == "none" then return false end
                        return true
                    end
                end
            end
        end

        -- 3. Cek TextLabel di dalam model kosan (pintu / papan kamar)
        local sawEmpty = false
        local sawOccupied = false
        for _, desc in ipairs(obj:GetDescendants()) do
            if desc:IsA("TextLabel") or desc:IsA("TextButton") then
                local txt = string.lower(desc.Text or "")
                if txt ~= "" then
                    if string.find(txt, "kosong", 1, true) or string.find(txt, "belum ada penyewa", 1, true) or string.find(txt, "tidak ada penyewa", 1, true) or string.find(txt, "vacant", 1, true) then
                        sawEmpty = true
                    end
                    if string.find(txt, "terisi", 1, true) or string.find(txt, "occupied", 1, true) or string.match(txt, "%d+:%d+") or string.find(txt, "sewa", 1, true) then
                        sawOccupied = true
                    end
                end
            end
        end

        if sawEmpty and not sawOccupied then
            return false
        end
        if sawOccupied then
            return true
        end

        -- 4. Pengecekan jumlah penyewa global pemain via readTenantCount()
        if typeof(readTenantCount) == "function" then
            local gCount = readTenantCount()
            if gCount ~= nil then
                return gCount > 0
            end
        end

        return true
    end

    local tenantCache = setmetatable({}, { __mode = "k" })
    local function hasTenant(obj)
        if not obj then return false end
        local c = tenantCache[obj]
        local now = os.clock()
        if c and now - c.t < 1.5 then return c.v end
        local v = hasTenantRaw(obj)
        tenantCache[obj] = { v = v, t = now }
        return v
    end

    -- Deteksi level kosan dari Attributes, Children Values, TextLabels, atau Nama
    local function detectLevelRaw(obj)
        if not obj then return nil end

        -- 1. Cek Attributes
        local okAttr, attrs = pcall(function() return obj:GetAttributes() end)
        if okAttr and attrs then
            for k, v in pairs(attrs) do
                local lk = string.lower(tostring(k))
                if string.find(lk, "level", 1, true) or lk == "lv" or lk == "lvl" or string.find(lk, "tingkat", 1, true) then
                    local num = tonumber(v) or tonumber(string.match(tostring(v), "%d+"))
                    if num then return num end
                end
            end
        end

        -- 2. Cek ValueBase
        for _, child in ipairs(obj:GetChildren()) do
            if child:IsA("ValueBase") then
                local lc = string.lower(child.Name)
                if string.find(lc, "level", 1, true) or lc == "lv" or lc == "lvl" then
                    local num = tonumber(child.Value) or tonumber(string.match(tostring(child.Value), "%d+"))
                    if num then return num end
                end
            end
        end

        -- 3. Cek TextLabel di BillboardGui / SurfaceGui
        for _, desc in ipairs(obj:GetDescendants()) do
            if desc:IsA("TextLabel") or desc:IsA("TextButton") then
                local txt = string.lower(desc.Text or "")
                if string.find(txt, "level", 1, true) or string.find(txt, "lv", 1, true) then
                    local num = string.match(txt, "level%s*(%d+)")
                        or string.match(txt, "lv%s*%.?%s*(%d+)")
                        or string.match(txt, "lvl%s*(%d+)")
                    if num then return tonumber(num) end
                end
            end
        end

        -- 4. Cek Nama Model
        local lname = string.lower(obj.Name)
        local num = string.match(lname, "level%s*(_?%d+)") or string.match(lname, "lv%s*(_?%d+)")
        if num then
            num = string.gsub(num, "_", "")
            return tonumber(num)
        end

        return nil
    end

    -- Level kosan jarang berubah: cache 3 detik per model (hindari scan GetDescendants tiap siklus)
    local levelCache = setmetatable({}, { __mode = "k" })
    local function detectLevel(obj)
        if not obj then return nil end
        local c = levelCache[obj]
        local now = os.clock()
        if c and now - c.t < 3 then return c.v end
        local v = detectLevelRaw(obj)
        levelCache[obj] = { v = v, t = now }
        return v
    end

    -- Ekstraksi KosanID (mis. "UserID_RoomID" atau ID numerik)
    local function extractKosanId(obj)
        if not obj then return "Unknown" end
        local okAttr, attrs = pcall(function() return obj:GetAttributes() end)
        if okAttr and attrs then
            local id = attrs.KosanID or attrs.kosanId or attrs.Id or attrs.ID or attrs.RoomId or attrs.RoomNumber
            if id then return tostring(id) end
        end

        if string.find(obj.Name, "^%d+_%d+$") then
            return obj.Name
        end

        return obj.Name
    end

    -- Dapatkan posisi Vector3 dari kosan
    local function getKosanPos(obj)
        if obj:IsA("Model") then
            local ok, cf = pcall(function() return obj:GetPivot() end)
            if ok and cf then return cf.Position end
        elseif obj:IsA("BasePart") then
            return obj.Position
        end
        return nil
    end

    -- Baca sisa waktu dari label di kosan: "mm:ss", "x menit", atau "x detik" (dalam detik). nil bila tidak ada
    local function parseRemainingSec(obj)
        for _, desc in ipairs(obj:GetDescendants()) do
            if desc:IsA("TextLabel") or desc:IsA("TextButton") then
                local t = string.lower(desc.Text or "")
                local m, sec = string.match(t, "(%d+):(%d%d)")
                if m then return tonumber(m) * 60 + tonumber(sec) end
                local mn = string.match(t, "(%d+)%s*menit")
                if mn then return tonumber(mn) * 60 end
                local dt = string.match(t, "(%d+)%s*detik")
                if dt then return tonumber(dt) end
            end
        end
        return nil
    end

    -- Pindai kosan target (Level 10), dengan filter kepemilikan sendiri
    local function scanKosan()
        local targets = {}
        local seen = {}
        local count10 = 0
        local tokens = (typeof(ownerTokens) == "function") and ownerTokens() or nil

        local function evaluate(obj)
            if not obj or seen[obj] then return end
            if not (obj:IsA("Model") or obj:IsA("Folder") or obj:IsA("BasePart")) then return end

            -- Filter: Hanya kosan milik kita sendiri bila OwnKosanOnly aktif
            if Config.OwnKosanOnly and tokens and typeof(isOwnedByMe) == "function" then
                if not isOwnedByMe(obj, tokens) then
                    return
                end
            end

            local lvl = detectLevel(obj)
            if lvl then
                local want = false
                if lvl == 10 and Config.TargetLv10 then want = true count10 += 1 end

                if want then
                    seen[obj] = true
                    local id = extractKosanId(obj)
                    local pos = getKosanPos(obj)
                    table.insert(targets, {
                        Model = obj,
                        Level = lvl,
                        Id = id,
                        Position = pos,
                        RemainSec = parseRemainingSec(obj),
                    })
                end
            end
        end

        -- 1. Cari di direct children / named folders
        for _, child in ipairs(Workspace:GetChildren()) do
            local lname = string.lower(child.Name)
            if string.find(lname, "kosan", 1, true) or string.find(lname, "kamar", 1, true) or string.find(lname, "room", 1, true) or string.find(lname, "plot", 1, true) then
                for _, sub in ipairs(child:GetChildren()) do
                    evaluate(sub)
                end
                evaluate(child)
            else
                evaluate(child)
            end
        end

        -- 2. Fallback scan Model di Workspace
        if #targets == 0 and os.clock() - (State._lastWsScan or -99) >= 8 then
            State._lastWsScan = os.clock()
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if obj:IsA("Model") then
                    local lname = string.lower(obj.Name)
                    if string.find(lname, "kosan", 1, true) or string.find(lname, "kamar", 1, true) or string.find(lname, "room", 1, true) then
                        evaluate(obj)
                    end
                end
            end
        end

        State.DetectedLv10 = count10
        if Config.PrioritizeLongest then
            table.sort(targets, function(a, b)
                local ra = a.RemainSec or -1
                local rb = b.RemainSec or -1
                return ra > rb
            end)
        end
        return targets
    end

    -- Balasan server untuk kosan tanpa penyewa: { ok = false, alasan = "kosong" }
    local function isEmptyResult(r)
        return type(r) == "table" and r.ok == false
            and string.lower(tostring(r.alasan or "")) == "kosong"
    end

    -- Coba format payload lain hanya bila gagal BUKAN karena kosan kosong
    local function needRetry(ok, r)
        if not ok then return true end
        if type(r) == "table" and r.ok == false and not isEmptyResult(r) then return true end
        return false
    end

    -- Eksekusi tembak ke 1 kosan target
    local function shootTarget(target)
        local rf = getJamRemote()
        if not rf then
            warn("[Jam Ajaib] Remote JamAjaibService.RF.Tembak tidak ditemukan!")
            State.LastResult = "Remote tidak ditemukan"
            cb.update()
            return false
        end

        -- Auto Equip tool
        equipJamAjaib()

        -- Delay lempar: tunggu sebentar tepat sebelum jam ajaib dilempar
        if Config.ThrowDelay and Config.ThrowDelay > 0 then
            State.LastResult = string.format("Menunggu delay lempar (%.2fs)...", Config.ThrowDelay)
            cb.update()
            local throwWait = (typeof(AntiDetect) ~= "nil" and AntiDetect.cfg.Enabled)
                and AntiDetect.jitterDelay(Config.ThrowDelay)
                or Config.ThrowDelay
            task.wait(throwWait)
            if not isScriptRunning then return false end
        end

        -- Menyiapkan payload multi-format
        local payloadTable = {
            KosanID = target.Id,
            Target = target.Model,
            Model = target.Model,
            Id = target.Id,
            Level = target.Level,
        }
        payloadTable[1] = target.Id
        payloadTable[2] = target.Model

        local ok, result = false, nil

        if typeof(AntiDetect) ~= "nil" and AntiDetect.cfg.Enabled then
            ok, result = AntiDetect.safeInvoke(rf, target.Id or target.Model)
            if needRetry(ok, result) then
                ok, result = AntiDetect.safeInvoke(rf, payloadTable)
            end
            if needRetry(ok, result) then
                ok, result = AntiDetect.safeInvoke(rf, { target.Id })
            end
            if needRetry(ok, result) then
                ok, result = AntiDetect.safeInvoke(rf, target.Model)
            end
        else
            ok, result = pcall(function() return rf:InvokeServer(target.Id or target.Model) end)
            if needRetry(ok, result) then
                ok, result = pcall(function() return rf:InvokeServer(payloadTable) end)
            end
            if needRetry(ok, result) then
                ok, result = pcall(function() return rf:InvokeServer({ target.Id }) end)
            end
            if needRetry(ok, result) then
                ok, result = pcall(function() return rf:InvokeServer(target.Model) end)
            end
        end

        -- Kosan kosong: tandai & lewati sementara (tidak dihitung sebagai tembakan)
        if Config.SkipEmpty and isEmptyResult(result) then
            State.EmptyUntil[target.Id or target.Model] = os.clock() + Config.EmptyRetry
            State.SkipCount += 1
            State.LastTarget = string.format("%s (Lv %d)", tostring(target.Id), target.Level)
            State.LastResult = "Kosong - dilewati: " .. tostring(target.Id)
            print(string.format("[Jam Ajaib] Kosan %s kosong, dilewati", tostring(target.Id)))
            cb.update()
            return false
        end

        State.ShotCount += 1
        State.LastTarget = string.format("%s (Lv %d)", tostring(target.Id), target.Level)
        State.RecentShots[target.Id or target.Model] = os.clock()

        local isSuccess = ok and result ~= false and not (type(result) == "table" and result.ok == false)
        if isSuccess then
            State.SuccessCount += 1
            State.LastResult = "OK - Berhasil tembak!"
            print(string.format("[Jam Ajaib] SUKSES Tembak Kosan: %s (Lv %d)", tostring(target.Id), target.Level))
        else
            State.LastResult = "Ditolak / Gagal: " .. tostring(result)
            warn(string.format("[Jam Ajaib] Gagal tembak kosan %s: %s", tostring(target.Id), tostring(result)))
        end

        cb.update()
        return isSuccess
    end

    local function startWorker()
        if workerThread then return end
        workerThread = task.spawn(function()
            while State.Running and isScriptRunning do
                local targets = scanKosan()
                cb.update()

                -- Cek jumlah penyewa global jika fitur WaitTenant aktif
                if Config.WaitTenant and typeof(readTenantCount) == "function" then
                    local gCount = readTenantCount()
                    if gCount ~= nil and gCount <= 0 then
                        State.WaitingTenant = true
                        State.LastResult = "Menunggu penyewa... (0 Penyewa)"
                        cb.update()
                        local waitTime = (typeof(AntiDetect) ~= "nil" and AntiDetect.cfg.Enabled)
                            and AntiDetect.jitterDelay(Config.Interval or 1.5)
                            or (Config.Interval or 1.5)
                        task.wait(waitTime)
                    end
                end

                local now = os.clock()
                local activeTargetCount = 0

                for _, t in ipairs(targets) do
                    if not State.Running or not isScriptRunning then break end

                    -- Cek apakah kosan memiliki penyewa jika WaitTenant aktif
                    local allowShoot = true
                    if Config.WaitTenant then
                        allowShoot = hasTenant(t.Model)
                    end

                    local key = t.Id or t.Model
                    if allowShoot and Config.SkipEmpty then
                        local emptyUntil = State.EmptyUntil[key]
                        if emptyUntil and os.clock() < emptyUntil then
                            allowShoot = false -- server bilang kosong, lewati dulu
                        end
                    end

                    if allowShoot then
                        activeTargetCount += 1
                        State.WaitingTenant = false
                        local lastShot = State.RecentShots[key]
                        if not lastShot or (now - lastShot >= Config.CooldownPerRoom) then
                            -- Tembak jam ajaib ke kosan ini. shootTarget() bersifat SEKUENSIAL:
                            -- equip -> (opsional) TP -> delay lempar -> InvokeServer (menunggu
                            -- balasan server) baru fungsi ini lanjut, jadi kosan berikutnya
                            -- pasti menunggu kosan sebelumnya selesai ditembak lebih dulu.
                            shootTarget(t)

                            -- Jeda tambahan SETELAH jam ajaib 1 selesai ditembak, sebelum
                            -- lanjut menembak jam ajaib berikutnya.
                            local delayTime = (typeof(AntiDetect) ~= "nil" and AntiDetect.cfg.Enabled)
                                and AntiDetect.jitterDelay(Config.ShootDelay)
                                or Config.ShootDelay
                            if delayTime and delayTime > 0 then
                                State.LastResult = string.format("Jeda %.2fs sebelum kosan berikutnya...", delayTime)
                                cb.update()
                                task.wait(delayTime)
                                if not State.Running or not isScriptRunning then break end
                            end
                        end
                    end
                end

                if Config.WaitTenant and activeTargetCount == 0 and #targets > 0 then
                    State.WaitingTenant = true
                    State.LastResult = "Semua kamar kosong. Menunggu penyewa..."
                    cb.update()
                end

                local waitTime = (typeof(AntiDetect) ~= "nil" and AntiDetect.cfg.Enabled)
                    and AntiDetect.jitterDelay(Config.Interval)
                    or Config.Interval
                task.wait(waitTime)
            end
            workerThread = nil
        end)
    end

    local function stopWorker()
        State.Running = false
        State.WaitingTenant = false
        if workerThread then
            task.cancel(workerThread)
            workerThread = nil
        end
        State.LastResult = "Stopped"
        cb.update()
    end

    return {
        Config = Config,
        State = State,
        cb = cb,
        hasTenant = hasTenant,
        scanKosan = scanKosan,
        shootTarget = shootTarget,
        startWorker = startWorker,
        stopWorker = stopWorker,
        stopAll = stopWorker,
    }
end)()

-- Bagian UI di bawah dibungkus satu fungsi agar variabelnya tidak menumpuk di fungsi utama
-- (batas Lua/Luau: 200 variabel local per fungsi, dan sebagian executor menambah local sendiri).
local _ = (function()
local SIDEBAR_WIDTH = 114
local TAB_ACTIVE_BG   = Color3.fromRGB(255, 62, 165)
local TAB_INACTIVE_BG = Color3.fromRGB(24, 8, 38)
local TAB_ACTIVE_TXT  = Color3.fromRGB(255, 245, 245)
local TAB_INACTIVE_TXT = Color3.fromRGB(150, 220, 220)

-- Left Vertical Sidebar Navigation
local TabBar = Instance.new("ScrollingFrame")
TabBar.Name = "TabBar"
TabBar.Size = UDim2.new(0, SIDEBAR_WIDTH, 1, -(MINI_HEIGHT + 34))
TabBar.Position = UDim2.new(0, 8, 0, MINI_HEIGHT + 8)
TabBar.BackgroundColor3 = Color3.fromRGB(18, 6, 30)
TabBar.BorderSizePixel = 0
TabBar.ScrollBarThickness = 2
TabBar.ScrollBarImageColor3 = Color3.fromRGB(90, 15, 28)
TabBar.CanvasSize = UDim2.new(0, 0, 0, 9 * 36 + 10)
TabBar.Parent = MainFrame
Instance.new("UICorner", TabBar).CornerRadius = UDim.new(0, 10)

local tabStroke = Instance.new("UIStroke", TabBar)
tabStroke.Color = Color3.fromRGB(120, 15, 30)
tabStroke.Thickness = 1.2

local TabPad = Instance.new("UIPadding", TabBar)
TabPad.PaddingTop = UDim.new(0, 6)
TabPad.PaddingBottom = UDim.new(0, 6)
TabPad.PaddingLeft = UDim.new(0, 5)
TabPad.PaddingRight = UDim.new(0, 5)

local TabListLayout = Instance.new("UIListLayout", TabBar)
TabListLayout.FillDirection = Enum.FillDirection.Vertical
TabListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
TabListLayout.VerticalAlignment = Enum.VerticalAlignment.Top
TabListLayout.Padding = UDim.new(0, 4)

local function createTabPill(title)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = TAB_INACTIVE_BG
    btn.BorderSizePixel = 0
    btn.Font = Enum.Font.GothamBold
    btn.Text = title
    btn.TextColor3 = TAB_INACTIVE_TXT
    btn.TextSize = 10
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.AutoButtonColor = false
    btn.Parent = TabBar

    local pad = Instance.new("UIPadding", btn)
    pad.PaddingLeft = UDim.new(0, 8)

    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local st = Instance.new("UIStroke", btn)
    st.Color = Color3.fromRGB(55, 12, 24)
    st.Thickness = 1

    -- Gradasi halus agar tombol terlihat bervolume
    local pillGrad = Instance.new("UIGradient", btn)
    pillGrad.Rotation = 0
    pillGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 175, 205))
    })

    -- Aksen emas di sisi kiri (muncul saat tab aktif)
    local accent = Instance.new("Frame")
    accent.Name = "Accent"
    accent.AnchorPoint = Vector2.new(0, 0.5)
    accent.Size = UDim2.new(0, 3, 0.55, 0)
    accent.Position = UDim2.new(0, -6, 0.5, 0)
    accent.BackgroundColor3 = Color3.fromRGB(255, 200, 90)
    accent.BackgroundTransparency = 1
    accent.BorderSizePixel = 0
    accent.Parent = btn
    Instance.new("UICorner", accent).CornerRadius = UDim.new(1, 0)

    btn.MouseEnter:Connect(function()
        if btn.BackgroundColor3 ~= TAB_ACTIVE_BG then
            TweenService:Create(btn, TWEEN_FAST, {
                BackgroundColor3 = Color3.fromRGB(28, 10, 30),
                TextColor3 = Color3.fromRGB(230, 180, 200)
            }):Play()
        end
    end)
    btn.MouseLeave:Connect(function()
        if btn.BackgroundColor3 ~= TAB_ACTIVE_BG then
            TweenService:Create(btn, TWEEN_FAST, {
                BackgroundColor3 = TAB_INACTIVE_BG,
                TextColor3 = TAB_INACTIVE_TXT
            }):Play()
        end
    end)

    return btn
end

local TabPlantBtn = createTabPill("🌱  PLANT")
local TabCleanBtn = createTabPill("🧹  CLEAN")
local TabTenantBtn = createTabPill("🏠  AUTO PENYEWA")
local TabAfkBtn   = createTabPill("🛡️  AFK")
local TabJamBtn   = createTabPill("⏱️  JAM AJAIB")
local TabTernakBtn = createTabPill("🐑  TERNAK")

-- ========================================================
-- CONTENT CONTAINER (RIGHT SIDE)
-- ========================================================
local ContentFrame = Instance.new("Frame")
ContentFrame.Name = "ContentFrame"
ContentFrame.Size = UDim2.new(1, -(SIDEBAR_WIDTH + 20), 1, -(MINI_HEIGHT + 34))
ContentFrame.Position = UDim2.new(0, SIDEBAR_WIDTH + 14, 0, MINI_HEIGHT + 8)
ContentFrame.BackgroundTransparency = 1
ContentFrame.Parent = MainFrame

local function createModernCard(parent, height, posY)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, 0, 0, height)
    card.Position = UDim2.new(0, 0, 0, posY)
    card.BackgroundColor3 = Color3.fromRGB(34, 12, 50)
    card.BorderSizePixel = 0
    card.Parent = parent
    _G.IK_GLASS = _G.IK_GLASS or {}
    table.insert(_G.IK_GLASS, card)
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = Color3.fromRGB(0, 210, 200)
    stroke.Thickness = 1
    stroke.Transparency = 0.15

    local cardGrad = Instance.new("UIGradient", card)
    cardGrad.Rotation = 90
    cardGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 125, 160))
    })
    return card
end

-- ========================================================
-- TAB 1: AUTO PLANT PAGE
-- ========================================================
local PlantPage = Instance.new("Frame")
PlantPage.Name = "PlantPage"
PlantPage.Size = UDim2.new(1, 0, 1, 0)
PlantPage.BackgroundTransparency = 1
PlantPage.Visible = true
PlantPage.Parent = ContentFrame

-- Card 1: Target Bibit & Live Status
local PlantStatusCard = createModernCard(PlantPage, 48, 0)

local PlantCardIcon = Instance.new("TextLabel")
PlantCardIcon.Size = UDim2.new(0, 24, 0, 24)
PlantCardIcon.Position = UDim2.new(0, 12, 0.5, -12)
PlantCardIcon.BackgroundTransparency = 1
PlantCardIcon.Font = Enum.Font.GothamBold
PlantCardIcon.Text = "🌶️"
PlantCardIcon.TextSize = 16
PlantCardIcon.Parent = PlantStatusCard

local PlantTargetLabel = Instance.new("TextLabel")
PlantTargetLabel.Size = UDim2.new(1, -120, 0, 16)
PlantTargetLabel.Position = UDim2.new(0, 42, 0, 8)
PlantTargetLabel.BackgroundTransparency = 1
PlantTargetLabel.Font = Enum.Font.GothamBold
PlantTargetLabel.Text = "Tanaman: " .. PlantConfig.CROP_NAME
PlantTargetLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
PlantTargetLabel.TextSize = 11
PlantTargetLabel.TextXAlignment = Enum.TextXAlignment.Left
PlantTargetLabel.Parent = PlantStatusCard

local PlantSubStatus = Instance.new("TextLabel")
PlantSubStatus.Size = UDim2.new(1, -120, 0, 14)
PlantSubStatus.Position = UDim2.new(0, 42, 0, 25)
PlantSubStatus.BackgroundTransparency = 1
PlantSubStatus.Font = Enum.Font.Gotham
PlantSubStatus.Text = "Status: Siap Beroperasi"
PlantSubStatus.TextColor3 = Color3.fromRGB(140, 145, 165)
PlantSubStatus.TextSize = 10
PlantSubStatus.TextXAlignment = Enum.TextXAlignment.Left
PlantSubStatus.Parent = PlantStatusCard

local PlantStatusBadge = Instance.new("Frame")
PlantStatusBadge.Size = UDim2.new(0, 68, 0, 22)
PlantStatusBadge.Position = UDim2.new(1, -78, 0.5, -11)
PlantStatusBadge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
PlantStatusBadge.BorderSizePixel = 0
PlantStatusBadge.Parent = PlantStatusCard
Instance.new("UICorner", PlantStatusBadge).CornerRadius = UDim.new(0, 6)

local PlantBadgeText = Instance.new("TextLabel")
PlantBadgeText.Size = UDim2.new(1, 0, 1, 0)
PlantBadgeText.BackgroundTransparency = 1
PlantBadgeText.Font = Enum.Font.GothamBold
PlantBadgeText.Text = "● IDLE"
PlantBadgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
PlantBadgeText.TextSize = 9
PlantBadgeText.Parent = PlantStatusBadge

-- Card 2: Lahan Selector (Interactive Stepper)
local LahanCard = createModernCard(PlantPage, 84, 54)

local LahanCardTitle = Instance.new("TextLabel")
LahanCardTitle.Size = UDim2.new(1, -24, 0, 16)
LahanCardTitle.Position = UDim2.new(0, 12, 0, 8)
LahanCardTitle.BackgroundTransparency = 1
LahanCardTitle.Font = Enum.Font.GothamBold
LahanCardTitle.Text = "LOKASI LAHAN AKTIF"
LahanCardTitle.TextColor3 = Color3.fromRGB(99, 102, 241)
LahanCardTitle.TextSize = 9
LahanCardTitle.TextXAlignment = Enum.TextXAlignment.Left
LahanCardTitle.Parent = LahanCard

local LahanStepperBox = Instance.new("Frame")
LahanStepperBox.Size = UDim2.new(1, -24, 0, 34)
LahanStepperBox.Position = UDim2.new(0, 12, 0, 26)
LahanStepperBox.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
LahanStepperBox.BorderSizePixel = 0
LahanStepperBox.Parent = LahanCard
Instance.new("UICorner", LahanStepperBox).CornerRadius = UDim.new(0, 6)
local stpStroke = Instance.new("UIStroke", LahanStepperBox)
stpStroke.Color = Color3.fromRGB(42, 46, 66)
stpStroke.Thickness = 1

local PrevLahanBtn = Instance.new("TextButton")
PrevLahanBtn.Size = UDim2.new(0, 32, 1, 0)
PrevLahanBtn.Position = UDim2.new(0, 0, 0, 0)
PrevLahanBtn.BackgroundTransparency = 1
PrevLahanBtn.Font = Enum.Font.GothamBold
PrevLahanBtn.Text = "◀"
PrevLahanBtn.TextColor3 = Color3.fromRGB(180, 185, 210)
PrevLahanBtn.TextSize = 11
PrevLahanBtn.AutoButtonColor = false
PrevLahanBtn.Parent = LahanStepperBox

local NextLahanBtn = Instance.new("TextButton")
NextLahanBtn.Size = UDim2.new(0, 32, 1, 0)
NextLahanBtn.Position = UDim2.new(1, -32, 0, 0)
NextLahanBtn.BackgroundTransparency = 1
NextLahanBtn.Font = Enum.Font.GothamBold
NextLahanBtn.Text = "▶"
NextLahanBtn.TextColor3 = Color3.fromRGB(180, 185, 210)
NextLahanBtn.TextSize = 11
NextLahanBtn.AutoButtonColor = false
NextLahanBtn.Parent = LahanStepperBox

local LahanDisplayBtn = Instance.new("TextButton")
LahanDisplayBtn.Size = UDim2.new(1, -64, 1, 0)
LahanDisplayBtn.Position = UDim2.new(0, 32, 0, 0)
LahanDisplayBtn.BackgroundTransparency = 1
LahanDisplayBtn.Font = Enum.Font.GothamBold
LahanDisplayBtn.Text = "📍 " .. LAHAN_CATEGORIES[currentLahanIndex] .. " (" .. #getActivePlots() .. " Plots)"
LahanDisplayBtn.TextColor3 = Color3.fromRGB(245, 245, 255)
LahanDisplayBtn.TextSize = 10
LahanDisplayBtn.AutoButtonColor = false
LahanDisplayBtn.Parent = LahanStepperBox

local LahanSubInfo = Instance.new("TextLabel")
LahanSubInfo.Size = UDim2.new(1, -24, 0, 14)
LahanSubInfo.Position = UDim2.new(0, 12, 0, 64)
LahanSubInfo.BackgroundTransparency = 1
LahanSubInfo.Font = Enum.Font.Gotham
LahanSubInfo.Text = "Tekan panah atau klik teks untuk mengganti lahan"
LahanSubInfo.TextColor3 = Color3.fromRGB(120, 125, 145)
LahanSubInfo.TextSize = 9
LahanSubInfo.TextXAlignment = Enum.TextXAlignment.Left
LahanSubInfo.Parent = LahanCard

-- Card 3: Setting Delay Auto Nanam & Delay TP (Auto Farm)
local PlantDelayCard = createModernCard(PlantPage, 64, 144)

-- Kolom Kiri: Delay Auto Nanam
local DelayPlantTitle = Instance.new("TextLabel")
DelayPlantTitle.Size = UDim2.new(0.5, -16, 0, 14)
DelayPlantTitle.Position = UDim2.new(0, 10, 0, 6)
DelayPlantTitle.BackgroundTransparency = 1
DelayPlantTitle.Font = Enum.Font.GothamBold
DelayPlantTitle.Text = "⏱️ DELAY NANAM (DTK):"
DelayPlantTitle.TextColor3 = Color3.fromRGB(99, 102, 241)
DelayPlantTitle.TextSize = 8.5
DelayPlantTitle.TextXAlignment = Enum.TextXAlignment.Left
DelayPlantTitle.Parent = PlantDelayCard

local PlantDelayBox = Instance.new("Frame")
PlantDelayBox.Size = UDim2.new(0.5, -16, 0, 28)
PlantDelayBox.Position = UDim2.new(0, 10, 0, 24)
PlantDelayBox.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
PlantDelayBox.BorderSizePixel = 0
PlantDelayBox.Parent = PlantDelayCard
Instance.new("UICorner", PlantDelayBox).CornerRadius = UDim.new(0, 6)
local pdbStroke = Instance.new("UIStroke", PlantDelayBox)
pdbStroke.Color = Color3.fromRGB(42, 46, 66)
pdbStroke.Thickness = 1

local MinusPlantBtn = Instance.new("TextButton")
MinusPlantBtn.Size = UDim2.new(0, 26, 1, 0)
MinusPlantBtn.Position = UDim2.new(0, 0, 0, 0)
MinusPlantBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 48)
MinusPlantBtn.BorderSizePixel = 0
MinusPlantBtn.Font = Enum.Font.GothamBold
MinusPlantBtn.Text = "−"
MinusPlantBtn.TextColor3 = Color3.fromRGB(200, 205, 230)
MinusPlantBtn.TextSize = 13
MinusPlantBtn.AutoButtonColor = false
MinusPlantBtn.Parent = PlantDelayBox
Instance.new("UICorner", MinusPlantBtn).CornerRadius = UDim.new(0, 5)

local PlusPlantBtn = Instance.new("TextButton")
PlusPlantBtn.Size = UDim2.new(0, 26, 1, 0)
PlusPlantBtn.Position = UDim2.new(1, -26, 0, 0)
PlusPlantBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 48)
PlusPlantBtn.BorderSizePixel = 0
PlusPlantBtn.Font = Enum.Font.GothamBold
PlusPlantBtn.Text = "+"
PlusPlantBtn.TextColor3 = Color3.fromRGB(200, 205, 230)
PlusPlantBtn.TextSize = 13
PlusPlantBtn.AutoButtonColor = false
PlusPlantBtn.Parent = PlantDelayBox
Instance.new("UICorner", PlusPlantBtn).CornerRadius = UDim.new(0, 5)

local PlantDelayInput = Instance.new("TextBox")
PlantDelayInput.Name = "PlantDelayInput"
PlantDelayInput.Size = UDim2.new(1, -56, 1, 0)
PlantDelayInput.Position = UDim2.new(0, 28, 0, 0)
PlantDelayInput.BackgroundTransparency = 1
PlantDelayInput.Font = Enum.Font.GothamBold
PlantDelayInput.Text = string.format("%.2f", PlantConfig.INTER_ACTION_DELAY)
PlantDelayInput.TextColor3 = Color3.fromRGB(245, 245, 255)
PlantDelayInput.PlaceholderText = "0.15"
PlantDelayInput.PlaceholderColor3 = Color3.fromRGB(100, 105, 125)
PlantDelayInput.TextSize = 10
PlantDelayInput.ClearTextOnFocus = false
PlantDelayInput.Parent = PlantDelayBox

-- Kolom Kanan: Delay TP ke Plot
local DelayTpTitle = Instance.new("TextLabel")
DelayTpTitle.Size = UDim2.new(0.5, -16, 0, 14)
DelayTpTitle.Position = UDim2.new(0.5, 6, 0, 6)
DelayTpTitle.BackgroundTransparency = 1
DelayTpTitle.Font = Enum.Font.GothamBold
DelayTpTitle.Text = "🚀 DELAY TP PLOT (DTK):"
DelayTpTitle.TextColor3 = Color3.fromRGB(99, 102, 241)
DelayTpTitle.TextSize = 8.5
DelayTpTitle.TextXAlignment = Enum.TextXAlignment.Left
DelayTpTitle.Parent = PlantDelayCard

local PlantTpDelayBox = Instance.new("Frame")
PlantTpDelayBox.Size = UDim2.new(0.5, -16, 0, 28)
PlantTpDelayBox.Position = UDim2.new(0.5, 6, 0, 24)
PlantTpDelayBox.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
PlantTpDelayBox.BorderSizePixel = 0
PlantTpDelayBox.Parent = PlantDelayCard
Instance.new("UICorner", PlantTpDelayBox).CornerRadius = UDim.new(0, 6)
local ptpbStroke = Instance.new("UIStroke", PlantTpDelayBox)
ptpbStroke.Color = Color3.fromRGB(42, 46, 66)
ptpbStroke.Thickness = 1

local MinusTpBtn = Instance.new("TextButton")
MinusTpBtn.Size = UDim2.new(0, 26, 1, 0)
MinusTpBtn.Position = UDim2.new(0, 0, 0, 0)
MinusTpBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 48)
MinusTpBtn.BorderSizePixel = 0
MinusTpBtn.Font = Enum.Font.GothamBold
MinusTpBtn.Text = "−"
MinusTpBtn.TextColor3 = Color3.fromRGB(200, 205, 230)
MinusTpBtn.TextSize = 13
MinusTpBtn.AutoButtonColor = false
MinusTpBtn.Parent = PlantTpDelayBox
Instance.new("UICorner", MinusTpBtn).CornerRadius = UDim.new(0, 5)

local PlusTpBtn = Instance.new("TextButton")
PlusTpBtn.Size = UDim2.new(0, 26, 1, 0)
PlusTpBtn.Position = UDim2.new(1, -26, 0, 0)
PlusTpBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 48)
PlusTpBtn.BorderSizePixel = 0
PlusTpBtn.Font = Enum.Font.GothamBold
PlusTpBtn.Text = "+"
PlusTpBtn.TextColor3 = Color3.fromRGB(200, 205, 230)
PlusTpBtn.TextSize = 13
PlusTpBtn.AutoButtonColor = false
PlusTpBtn.Parent = PlantTpDelayBox
Instance.new("UICorner", PlusTpBtn).CornerRadius = UDim.new(0, 5)

local PlantTpDelayInput = Instance.new("TextBox")
PlantTpDelayInput.Name = "PlantTpDelayInput"
PlantTpDelayInput.Size = UDim2.new(1, -56, 1, 0)
PlantTpDelayInput.Position = UDim2.new(0, 28, 0, 0)
PlantTpDelayInput.BackgroundTransparency = 1
PlantTpDelayInput.Font = Enum.Font.GothamBold
PlantTpDelayInput.Text = string.format("%.2f", PlantConfig.TP_SETTLE_DELAY)
PlantTpDelayInput.TextColor3 = Color3.fromRGB(245, 245, 255)
PlantTpDelayInput.PlaceholderText = "0.05"
PlantTpDelayInput.PlaceholderColor3 = Color3.fromRGB(100, 105, 125)
PlantTpDelayInput.TextSize = 10
PlantTpDelayInput.ClearTextOnFocus = false
PlantTpDelayInput.Parent = PlantTpDelayBox

-- Card 4: Toggle Auto TP (Plant)
local PlantTpCard = createModernCard(PlantPage, 40, 214)

local PlantTpLabel = Instance.new("TextLabel")
PlantTpLabel.Size = UDim2.new(1, -90, 1, 0)
PlantTpLabel.Position = UDim2.new(0, 12, 0, 0)
PlantTpLabel.BackgroundTransparency = 1
PlantTpLabel.Font = Enum.Font.GothamBold
PlantTpLabel.Text = "🚀 Auto TP ke Plot"
PlantTpLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
PlantTpLabel.TextSize = 10
PlantTpLabel.TextXAlignment = Enum.TextXAlignment.Left
PlantTpLabel.Parent = PlantTpCard

local TpPlantBtn = Instance.new("TextButton")
TpPlantBtn.Name = "TpPlantBtn"
TpPlantBtn.Size = UDim2.new(0, 60, 0, 24)
TpPlantBtn.Position = UDim2.new(1, -72, 0.5, -12)
TpPlantBtn.BackgroundColor3 = PlantConfig.USE_TELEPORT and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
TpPlantBtn.BorderSizePixel = 0
TpPlantBtn.Font = Enum.Font.GothamBold
TpPlantBtn.Text = PlantConfig.USE_TELEPORT and "ON" or "OFF"
TpPlantBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
TpPlantBtn.TextSize = 10
TpPlantBtn.AutoButtonColor = false
TpPlantBtn.Parent = PlantTpCard
Instance.new("UICorner", TpPlantBtn).CornerRadius = UDim.new(0, 6)

-- Toggle Auto Plant Hero Button [JJK]
local TogglePlantBtn = Instance.new("TextButton")
TogglePlantBtn.Name = "TogglePlantBtn"
TogglePlantBtn.Size = UDim2.new(1, 0, 0, 42)
TogglePlantBtn.Position = UDim2.new(0, 0, 1, -44)
TogglePlantBtn.BackgroundColor3 = Color3.fromRGB(190, 40, 150)
TogglePlantBtn.BorderSizePixel = 0
TogglePlantBtn.Font = Enum.Font.GothamBold
TogglePlantBtn.Text = "⚔  START AUTO PLANT"
TogglePlantBtn.TextColor3 = Color3.fromRGB(255, 230, 235)
TogglePlantBtn.TextSize = 11
TogglePlantBtn.AutoButtonColor = false
TogglePlantBtn.Parent = PlantPage
Instance.new("UICorner", TogglePlantBtn).CornerRadius = UDim.new(0, 10)

local PlantBtnGrad = Instance.new("UIGradient", TogglePlantBtn)
PlantBtnGrad.Rotation = 45
PlantBtnGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 62, 165)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 10, 30))
})

-- ========================================================
-- AUTO SIRAM (TanamService.RF.Siram) + DETEKSI ID OTOMATIS
-- ========================================================
local siramRF = nil
local SiramState = {
    Running = false, Thread = nil, Ids = {}, Fails = {},
    Ok = 0, Interval = 0.2, LastStatus = "IDLE", Pending = {}, Cool = {},
}
local BIBIT_TOOL_KEYWORD = "waterspray"

-- ID bibit dibaca dari nama objek Cabai_<id> / Bibit..._<id> (pola sama dengan Domba_<id>)
local function bibitIdFromName(name)
    local str = tostring(name)
    local lname = string.lower(str)
    if string.sub(lname, 1, 5) ~= "cabai" and string.sub(lname, 1, 5) ~= "bibit" then return nil end
    local id = string.match(str, "^[^_]+_(.+)$")
    if id and id ~= "" then return id end
    return nil
end

-- Kumpulkan ID bibit yang sudah ditanam di PLOT LAHAN sendiri (titik di LAHAN_LIST).
-- Bibit dikenali dari posisinya dekat titik plot (sumbu X/Z), bukan dari model kosan.
-- Bibit di tas / karakter tidak ikut.
local function detectBibitIds()
    local ids, seen = {}, {}
    local function add(id)
        if id and id ~= "" and not seen[id] then
            seen[id] = true
            table.insert(ids, id)
        end
    end

    -- Titik tanam (Vector3) dari LAHAN_LIST: hanya bibit di dekat titik ini yang disiram
    local plotPositions = {}
    for _, plots in pairs(LAHAN_LIST) do
        for _, p in ipairs(plots) do
            table.insert(plotPositions, p)
        end
    end
    if #plotPositions == 0 then return ids end

    local radius = PlantConfig.PLOT_DETECT_RADIUS or 8
    local r2 = radius * radius
    local function nearestPlot(pos)
        local bestI, bestD = nil, math.huge
        for i, p in ipairs(plotPositions) do
            local dx, dz = pos.X - p.X, pos.Z - p.Z
            local d = dx * dx + dz * dz
            if d < bestD then bestD, bestI = d, i end
        end
        if bestI and bestD <= r2 then return bestI, bestD end
        return nil, nil
    end

    -- satu titik tanam = satu bibit (model): simpan kandidat paling dekat per titik
    local best = {}
    local function consider(pi, pd, id)
        if not id or id == "" then return end
        local cur = best[pi]
        if not cur or pd < cur.d then best[pi] = { id = id, d = pd } end
    end

    local folder = workspace:FindFirstChild("TanamLokal")
    if not folder then
        SiramState.Diag = { cands = 0, plots = #plotPositions, minD = -1, folder = false }
        return ids
    end
    local source = folder:GetDescendants()
    local char = LocalPlayer.Character
    local n = 0
    local candCount, minD, minName = 0, math.huge, nil
    for _, obj in ipairs(source) do
        n += 1
        if n % 2000 == 0 then task.wait() end
        local isCand
        if folder then
            isCand = obj:IsA("Model") and string.sub(string.lower(obj.Name), 1, 5) == "cabai"
        else
            isCand = obj:IsA("BasePart") or obj:IsA("Model")
        end
        if isCand and not (char and obj:IsDescendantOf(char)) then
            local pos = obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
            candCount += 1
            for _, p in ipairs(plotPositions) do
                local dd = (pos.X - p.X) ^ 2 + (pos.Z - p.Z) ^ 2
                if dd < minD then minD, minName = dd, obj.Name end
            end
            local pi, pd = nearestPlot(pos)
            if pi then
                consider(pi, pd, obj)
            end
        end
    end

    for _, c in pairs(best) do add(c.id) end
    SiramState.Diag = { cands = candCount, plots = #plotPositions, minD = math.sqrt(minD), name = minName, folder = folder ~= nil }
    return ids
end

-- Auto equip Waterspray dari Backpack via Humanoid:EquipTool (skip bila sudah dipegang)
local function equipWaterspray()
    local char = LocalPlayer.Character
    if not char then return false end
    local function isWaterspray(item)
        return item:IsA("Tool") and string.find(string.lower(item.Name), BIBIT_TOOL_KEYWORD, 1, true) ~= nil
    end
    for _, item in ipairs(char:GetChildren()) do
        if isWaterspray(item) then return true end
    end
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if bp and hum then
        for _, item in ipairs(bp:GetChildren()) do
            if isWaterspray(item) then
                pcall(function() hum:EquipTool(item) end)
                task.wait(0.05)
                return true
            end
        end
    end
    return false
end

-- Siram: pegang Waterspray dulu, lalu TanamService.RF.Siram(ID_BIBIT)
-- Ringkas isi respon server untuk ditampilkan / dicatat
local function summarizeResp(v)
    if type(v) ~= "table" then return tostring(v) end
    local parts, n = {}, 0
    for k, x in pairs(v) do
        n += 1
        if n > 5 then break end
        table.insert(parts, tostring(k) .. "=" .. tostring(x))
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

local function siramInvoke(id)
    if not equipWaterspray() then return false, "Waterspray tidak ada di tas" end
    siramRF = siramRF or resolvePlantRemote("Siram")
    if not siramRF then return false, "remote Siram tidak ditemukan" end
    local ok, res = pcall(function() return siramRF:InvokeServer(id) end)
    if not ok then return false, tostring(res) end

    -- normalisasi bentuk respon: true, {ok=true}, {success=true}, atau {{ok=true}}
    local data = res
    if type(data) == "table" and data.ok == nil and data.success == nil and type(data[1]) == "table" then
        data = data[1]
    end
    local success = (data == true)
        or (type(data) == "table" and (data.ok == true or data.success == true))
    if success then
        return true, (type(data) == "table" and data.tumbuh == true)
    end

    -- gagal: catat respon asli sekali untuk diagnosis, lalu kembalikan pesannya
    if not SiramState.LoggedResp and not (type(data) == "table" and data.ok == false) then
        SiramState.LoggedResp = true
        warn("[Siram] respon server tidak dikenali: " .. summarizeResp(res) .. " | id=" .. tostring(id))
    end
    local msg = (type(data) == "table" and (data.message or data.msg or data.reason)) or summarizeResp(data)
    return false, "respon: " .. tostring(msg)
end

-- Siram satu bibit: ID pendek dulu, kalau ditolak coba UUID penuh sekali
-- Dekatkan karakter ke bibit sebelum siram (server bisa mengecek jarak), lalu kirim instance bibit
local function trySiram(id)
    if (SiramState.Cool[id] or 0) > os.clock() then
        return false, "jeda setelah ditolak"
    end
    local ok, info = siramInvoke(id)
    if not ok then SiramState.Cool[id] = os.clock() + 10 end
    -- log 10 percobaan pertama: hasil server dan tool yang sedang dipegang (untuk dibandingkan dengan siram manual)
    SiramState.DebugCount = (SiramState.DebugCount or 0) + 1
    if SiramState.DebugCount <= 10 then
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        print(string.format("[Siram] #%d %s -> ok=%s info=%s | tool=%s",
            SiramState.DebugCount,
            typeof(id) == "Instance" and id.Name or tostring(id),
            tostring(ok), tostring(info),
            tool and tool.Name or "tidak ada"))
    end
    return ok, info
end

-- Card Auto Siram
local SiramCard = createModernCard(PlantPage, 40, 262)

local SiramLabel = Instance.new("TextLabel")
SiramLabel.Size = UDim2.new(1, -90, 1, 0)
SiramLabel.Position = UDim2.new(0, 12, 0, 0)
SiramLabel.BackgroundTransparency = 1
SiramLabel.Font = Enum.Font.GothamBold
SiramLabel.Text = "🚿 Auto Siram  |  IDLE"
SiramLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
SiramLabel.TextSize = 10
SiramLabel.TextTruncate = Enum.TextTruncate.AtEnd
SiramLabel.TextXAlignment = Enum.TextXAlignment.Left
SiramLabel.Parent = SiramCard

local SiramBtn = Instance.new("TextButton")
SiramBtn.Name = "SiramBtn"
SiramBtn.Size = UDim2.new(0, 60, 0, 24)
SiramBtn.Position = UDim2.new(1, -72, 0.5, -12)
SiramBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
SiramBtn.BorderSizePixel = 0
SiramBtn.Font = Enum.Font.GothamBold
SiramBtn.Text = "OFF"
SiramBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SiramBtn.TextSize = 10
SiramBtn.AutoButtonColor = false
SiramBtn.Parent = SiramCard
Instance.new("UICorner", SiramBtn).CornerRadius = UDim.new(0, 6)

local function setSiramLabel(text)
    SiramState.LastStatus = text
    SiramLabel.Text = "🚿 Auto Siram  |  " .. text
end

local function stopSiram()
    SiramState.Running = false
    if SiramState.Thread then
        task.cancel(SiramState.Thread)
        SiramState.Thread = nil
    end
    SiramBtn.Text = "OFF"
    SiramBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
    setSiramLabel("IDLE")
end

local function startSiram()
    SiramState.Running = true
    SiramBtn.Text = "ON"
    SiramBtn.BackgroundColor3 = Color3.fromRGB(16, 185, 129)
    SiramState.Thread = task.spawn(function()
        local lastDetect = -999
        local lastDiag = -999
        while SiramState.Running and isScriptRunning do
            -- tambahkan bibit baru (tanaman yang baru ditanam) maksimal tiap 30 detik
            -- baca ulang bibit yang ada sekarang (dibatasi 2 detik agar tidak membebani game)
            if os.clock() - lastDetect >= 2 then
                lastDetect = os.clock()
                SiramState.Ids = detectBibitIds()
            end

            if #SiramState.Ids == 0 then
                if os.clock() - lastDiag >= 10 then
                    lastDiag = os.clock()
                    local d = SiramState.Diag or {}
                    if d.folder == false then
                        print("[Siram] folder workspace.TanamLokal tidak ditemukan")
                    else
                        print(string.format("[Siram] 0 bibit dalam radius %d studs dari %d titik tanam. Model Cabai di TanamLokal: %d, jarak terdekat: %.1f studs (%s)",
                            PlantConfig.PLOT_DETECT_RADIUS or 8, d.plots or 0, d.cands or 0, d.minD or -1, tostring(d.name or "-")))
                    end
                end
                if #SiramState.Pending > 0 then
                    -- ID muncul setelah disiram: coba siram TitikTanam langsung, lalu scan ulang
                    equipWaterspray()
                    for _, inst in ipairs(SiramState.Pending) do
                        if not (SiramState.Running and isScriptRunning) then break end
                        if inst.Parent then
                            siramInvoke(inst)
                        end
                        task.wait(0.05)
                    end
                    lastDetect = -999
                    setSiramLabel(string.format("🌱 %d TitikTanam menunggu ID setelah disiram", #SiramState.Pending))
                end
                task.wait(1)
            else
                local lastErr, okCount = nil, 0
                -- siram SEMUA bibit, bergiliran
                for _, id in ipairs(SiramState.Ids) do
                    if not (SiramState.Running and isScriptRunning) then break end
                    local ok, info = trySiram(id)
                    if ok then
                        SiramState.Ok += 1
                        okCount += 1
                        SiramState.Fails[id] = 0
                    else
                        SiramState.Fails[id] = (SiramState.Fails[id] or 0) + 1
                        lastErr = info
                    end
                    task.wait(0.05)
                end

                -- buang bibit yang gagal 2x berturut-turut (akan dicek ulang saat scan berikutnya)
                local kept = {}
                for _, id in ipairs(SiramState.Ids) do
                    if (SiramState.Fails[id] or 0) < 2 then table.insert(kept, id) end
                end
                SiramState.Ids = kept

                if okCount == 0 and lastErr then
                    setSiramLabel("⚠ " .. tostring(lastErr))
                else
                    setSiramLabel(string.format("✅ %d bibit | sukses %d", #kept, SiramState.Ok))
                end

                local wait = SiramState.Interval
                if AntiDetect and AntiDetect.cfg.Enabled then wait = AntiDetect.jitterDelay(wait) end
                task.wait(wait)
            end
        end
    end)
end

-- Auto Siram sekarang ikut toggle Auto Plant (lihat TogglePlantBtn), tidak punya toggle sendiri
SiramBtn.Active = false
SiramBtn.AutoButtonColor = false

-- ========================================================
-- TAB 2: AUTO CLEAN PAGE
-- ========================================================
local CleanPage = Instance.new("ScrollingFrame")
CleanPage.Name = "CleanPage"
CleanPage.Size = UDim2.new(1, 0, 1, 0)
CleanPage.BackgroundTransparency = 1
CleanPage.Visible = false
CleanPage.ScrollBarThickness = 3
CleanPage.ScrollBarImageColor3 = Color3.fromRGB(80, 85, 110)
CleanPage.CanvasSize = UDim2.new(0, 0, 0, 548)
CleanPage.BorderSizePixel = 0
CleanPage.Parent = ContentFrame

-- Card 1: Clean Status & Room
local CleanStatusCard = createModernCard(CleanPage, 48, 52)

local CleanCardIcon = Instance.new("TextLabel")
CleanCardIcon.Size = UDim2.new(0, 24, 0, 24)
CleanCardIcon.Position = UDim2.new(0, 12, 0.5, -12)
CleanCardIcon.BackgroundTransparency = 1
CleanCardIcon.Font = Enum.Font.GothamBold
CleanCardIcon.Text = "🧹"
CleanCardIcon.TextSize = 16
CleanCardIcon.Parent = CleanStatusCard

local CleanOwnerLabel = Instance.new("TextLabel")
CleanOwnerLabel.Size = UDim2.new(1, -120, 0, 16)
CleanOwnerLabel.Position = UDim2.new(0, 42, 0, 8)
CleanOwnerLabel.BackgroundTransparency = 1
CleanOwnerLabel.Font = Enum.Font.GothamBold
CleanOwnerLabel.Text = string.format("Owner: %s | Room: %s", CleanState.KosanOwner, CleanState.RoomNumber)
CleanOwnerLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
CleanOwnerLabel.TextSize = 11
CleanOwnerLabel.TextXAlignment = Enum.TextXAlignment.Left
CleanOwnerLabel.Parent = CleanStatusCard

local CleanSubStatus = Instance.new("TextLabel")
CleanSubStatus.Size = UDim2.new(1, -120, 0, 14)
CleanSubStatus.Position = UDim2.new(0, 42, 0, 25)
CleanSubStatus.BackgroundTransparency = 1
CleanSubStatus.Font = Enum.Font.Gotham
CleanSubStatus.Text = "Target: Objek Kotoran (Plastic)"
CleanSubStatus.TextColor3 = Color3.fromRGB(140, 145, 165)
CleanSubStatus.TextSize = 10
CleanSubStatus.TextXAlignment = Enum.TextXAlignment.Left
CleanSubStatus.Parent = CleanStatusCard

local CleanStatusBadge = Instance.new("Frame")
CleanStatusBadge.Size = UDim2.new(0, 68, 0, 22)
CleanStatusBadge.Position = UDim2.new(1, -78, 0.5, -11)
CleanStatusBadge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
CleanStatusBadge.BorderSizePixel = 0
CleanStatusBadge.Parent = CleanStatusCard
Instance.new("UICorner", CleanStatusBadge).CornerRadius = UDim.new(0, 6)

local CleanBadgeText = Instance.new("TextLabel")
CleanBadgeText.Size = UDim2.new(1, 0, 1, 0)
CleanBadgeText.BackgroundTransparency = 1
CleanBadgeText.Font = Enum.Font.GothamBold
CleanBadgeText.Text = "● IDLE"
CleanBadgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
CleanBadgeText.TextSize = 9
CleanBadgeText.Parent = CleanStatusBadge

-- Card 2: Toggle Jarak Jauh (Auto TP Kotoran)
local CleanTpCard = createModernCard(CleanPage, 40, 106)

local CleanTpLabel = Instance.new("TextLabel")
CleanTpLabel.Size = UDim2.new(1, -90, 1, 0)
CleanTpLabel.Position = UDim2.new(0, 12, 0, 0)
CleanTpLabel.BackgroundTransparency = 1
CleanTpLabel.Font = Enum.Font.GothamBold
CleanTpLabel.Text = "🚀 Mode Jarak Jauh (Auto TP)"
CleanTpLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
CleanTpLabel.TextSize = 10
CleanTpLabel.TextXAlignment = Enum.TextXAlignment.Left
CleanTpLabel.Parent = CleanTpCard

local TpCleanBtn = Instance.new("TextButton")
TpCleanBtn.Name = "TpCleanBtn"
TpCleanBtn.Size = UDim2.new(0, 60, 0, 24)
TpCleanBtn.Position = UDim2.new(1, -72, 0.5, -12)
TpCleanBtn.BackgroundColor3 = CleanState.USE_TELEPORT and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
TpCleanBtn.BorderSizePixel = 0
TpCleanBtn.Font = Enum.Font.GothamBold
TpCleanBtn.Text = CleanState.USE_TELEPORT and "ON" or "OFF"
TpCleanBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
TpCleanBtn.TextSize = 10
TpCleanBtn.AutoButtonColor = false
TpCleanBtn.Parent = CleanTpCard
Instance.new("UICorner", TpCleanBtn).CornerRadius = UDim.new(0, 6)

-- Card 3: Modern Inputs Container
local InputsCard = createModernCard(CleanPage, 126, 152)

local function createCyberInput(name, placeholder, defaultValue, labelText, posY)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -24, 0, 12)
    lbl.Position = UDim2.new(0, 12, 0, posY)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = labelText
    lbl.TextColor3 = Color3.fromRGB(99, 102, 241)
    lbl.TextSize = 8
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = InputsCard

    local box = Instance.new("TextBox")
    box.Name = name
    box.Size = UDim2.new(1, -24, 0, 24)
    box.Position = UDim2.new(0, 12, 0, posY + 14)
    box.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
    box.BorderSizePixel = 0
    box.TextColor3 = Color3.fromRGB(240, 240, 250)
    box.Text = tostring(defaultValue)
    box.PlaceholderText = placeholder
    box.PlaceholderColor3 = Color3.fromRGB(100, 105, 125)
    box.Font = Enum.Font.Gotham
    box.TextSize = 10
    box.ClearTextOnFocus = false
    box.Parent = InputsCard
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)
    local bStroke = Instance.new("UIStroke", box)
    bStroke.Color = Color3.fromRGB(42, 46, 66)
    bStroke.Thickness = 1

    box.Focused:Connect(function()
        TweenService:Create(bStroke, TWEEN_FAST, { Color = Color3.fromRGB(99, 102, 241) }):Play()
    end)
    box.FocusLost:Connect(function()
        TweenService:Create(bStroke, TWEEN_FAST, { Color = Color3.fromRGB(42, 46, 66) }):Play()
    end)

    return box
end

local IdInput     = createCyberInput("IdInput", "Contoh: UserID_RoomID", CleanState.CurrentKosanID, "ID KOSAN (USERID_ROOMID):", 6)
local RadiusInput = createCyberInput("RadiusInput", "Jarak deteksi studs", CleanState.Radius, "RADIUS DETEKSI (STUDS):", 46)
local LoopInput   = createCyberInput("LoopInput", "Delay loop detik", CleanState.LoopInterval, "LOOP INTERVAL (DETIK):", 86)

-- Sisakan ruang di kotak ID Kosan untuk tombol Deteksi Otomatis di sisi kanan
IdInput.Size = UDim2.new(1, -108, 0, 24)

local DetectKosanBtn = Instance.new("TextButton")
DetectKosanBtn.Name = "DetectKosanBtn"
DetectKosanBtn.Size = UDim2.new(0, 80, 0, 24)
DetectKosanBtn.Position = UDim2.new(1, -92, 0, 20)
DetectKosanBtn.BackgroundColor3 = Color3.fromRGB(99, 102, 241)
DetectKosanBtn.BorderSizePixel = 0
DetectKosanBtn.Font = Enum.Font.GothamBold
DetectKosanBtn.Text = "🔍 Deteksi"
DetectKosanBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
DetectKosanBtn.TextSize = 9
DetectKosanBtn.AutoButtonColor = false
DetectKosanBtn.Parent = InputsCard
Instance.new("UICorner", DetectKosanBtn).CornerRadius = UDim.new(0, 5)

-- Card: Sampah Otomatis (Ambil + Buang) setelah rumah bersih
do
    local trashCard = createModernCard(CleanPage, 36, 284)

    local trashLabel = Instance.new("TextLabel")
    trashLabel.Size = UDim2.new(1, -90, 1, 0)
    trashLabel.Position = UDim2.new(0, 12, 0, 0)
    trashLabel.BackgroundTransparency = 1
    trashLabel.Font = Enum.Font.GothamBold
    trashLabel.Text = "🗑️ Sampah: Tunggu > Ambil > Buang"
    trashLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
    trashLabel.TextSize = 10
    trashLabel.TextXAlignment = Enum.TextXAlignment.Left
    trashLabel.Parent = trashCard

    local trashBtn = Instance.new("TextButton")
    trashBtn.Name = "TrashToggleBtn"
    trashBtn.Size = UDim2.new(0, 60, 0, 22)
    trashBtn.Position = UDim2.new(1, -72, 0.5, -11)
    trashBtn.BackgroundColor3 = TrashState.Enabled and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
    trashBtn.BorderSizePixel = 0
    trashBtn.Font = Enum.Font.GothamBold
    trashBtn.Text = TrashState.Enabled and "ON" or "OFF"
    trashBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    trashBtn.TextSize = 10
    trashBtn.AutoButtonColor = false
    trashBtn.Parent = trashCard
    Instance.new("UICorner", trashBtn).CornerRadius = UDim.new(0, 6)

    local PHASE_LABELS = {
        BERSIH = "BERSIHKAN",
        TUNGGU = "TUNGGU SAMPAH",
        AMBIL  = "AMBIL SAMPAH",
        BUANG  = "BUANG SAMPAH"
    }

    onTrashUpdate = function()
        if not isCleanRunning then
            CleanSubStatus.Text = "Target: Objek Kotoran (Plastic)"
            return
        end
        if not TrashState.Enabled then
            CleanSubStatus.Text = "Fase: BERSIHKAN (sampah OFF)"
            return
        end
        local label = PHASE_LABELS[TrashState.Phase] or TrashState.Phase
        if TrashState.Phase == "BERSIH" and TrashState.CleanPercent then
            label = string.format("%s %d%%", label, math.floor(TrashState.CleanPercent))
        end
        CleanSubStatus.Text = string.format("Fase: %s | Bawa: %d/%d", label, getCarriedTrash(), TrashConfig.MaxCarry)
    end

    table.insert(Connections, trashBtn.Activated:Connect(function()
        TrashState.Enabled = not TrashState.Enabled
        local col = TrashState.Enabled and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
        TweenService:Create(trashBtn, TWEEN_FAST, { BackgroundColor3 = col }):Play()
        trashBtn.Text = TrashState.Enabled and "ON" or "OFF"
        onTrashUpdate()
    end))
end

-- Card: Auto Deteksi Kosan Kita (ID kosan otomatis + hanya bersihkan kotoran di kosan sendiri)
do
    local kosanCard = createModernCard(CleanPage, 42, 326)

    local kosanLabel = Instance.new("TextLabel")
    kosanLabel.Size = UDim2.new(1, -90, 0, 16)
    kosanLabel.Position = UDim2.new(0, 12, 0, 5)
    kosanLabel.BackgroundTransparency = 1
    kosanLabel.Font = Enum.Font.GothamBold
    kosanLabel.Text = "🏠 Auto Deteksi Kosan Kita"
    kosanLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
    kosanLabel.TextSize = 10
    kosanLabel.TextXAlignment = Enum.TextXAlignment.Left
    kosanLabel.Parent = kosanCard

    local kosanStatus = Instance.new("TextLabel")
    kosanStatus.Size = UDim2.new(1, -90, 0, 14)
    kosanStatus.Position = UDim2.new(0, 12, 0, 23)
    kosanStatus.BackgroundTransparency = 1
    kosanStatus.Font = Enum.Font.Gotham
    kosanStatus.Text = ""
    kosanStatus.TextSize = 9
    kosanStatus.TextTruncate = Enum.TextTruncate.AtEnd
    kosanStatus.TextXAlignment = Enum.TextXAlignment.Left
    kosanStatus.Parent = kosanCard

    local kosanBtn = Instance.new("TextButton")
    kosanBtn.Name = "AutoKosanBtn"
    kosanBtn.Size = UDim2.new(0, 60, 0, 22)
    kosanBtn.Position = UDim2.new(1, -72, 0.5, -11)
    kosanBtn.BorderSizePixel = 0
    kosanBtn.Font = Enum.Font.GothamBold
    kosanBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    kosanBtn.TextSize = 10
    kosanBtn.AutoButtonColor = false
    kosanBtn.Parent = kosanCard
    Instance.new("UICorner", kosanBtn).CornerRadius = UDim.new(0, 6)

    local function refresh()
        local on = CleanState.AutoKosan
        kosanBtn.Text = on and "ON" or "OFF"
        TweenService:Create(kosanBtn, TWEEN_FAST, {
            BackgroundColor3 = on and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
        }):Play()

        if not on then
            kosanStatus.Text = "Manual: ID dari kotak, kotoran terdekat"
            kosanStatus.TextColor3 = Color3.fromRGB(140, 145, 165)
        elseif CleanState.KosanDetected then
            kosanStatus.Text = "✅ " .. tostring(CleanState.CurrentKosanID) .. " (hanya kosan ini)"
            kosanStatus.TextColor3 = Color3.fromRGB(110, 235, 160)
        else
            kosanStatus.Text = "🔎 Belum ketemu (pakai ID kotak) - cek F9"
            kosanStatus.TextColor3 = Color3.fromRGB(255, 190, 70)
        end
    end

    -- Deteksi sekarang lalu sinkronkan kotak ID + label owner
    CleanState.DetectNow = function(showLog)
        local ok = applyDetectedKosan(showLog)
        if ok then
            IdInput.Text = CleanState.CurrentKosanID
            CleanOwnerLabel.Text = string.format("Owner: %s | Room: %s", CleanState.KosanOwner, CleanState.RoomNumber)
        end
        refresh()
        return ok
    end

    -- Dipanggil kalau ID diketik manual: matikan auto supaya tidak ditimpa
    CleanState.SetAuto = function(on)
        CleanState.AutoKosan = on and true or false
        refresh()
    end

    table.insert(Connections, kosanBtn.Activated:Connect(function()
        CleanState.AutoKosan = not CleanState.AutoKosan
        if CleanState.AutoKosan then
            CleanState.DetectNow(true)
        end
        refresh()
    end))

    refresh()
end

-- Auto Acc Penyewa dipindah ke tab AUTO PENYEWA sendiri

-- Card: Delay Auto Buang Sampah & Tunggu Setelah Buang (di tab CLEAN)
do
    local delayCard = createModernCard(CleanPage, 84, 328)

    local function makeDelayRow(posY, labelText, getValue, setValue)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -24, 0, 12)
        lbl.Position = UDim2.new(0, 12, 0, posY)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = labelText
        lbl.TextColor3 = Color3.fromRGB(99, 102, 241)
        lbl.TextSize = 8
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = delayCard

        local box = Instance.new("TextBox")
        box.Size = UDim2.new(1, -24, 0, 22)
        box.Position = UDim2.new(0, 12, 0, posY + 14)
        box.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
        box.BorderSizePixel = 0
        box.TextColor3 = Color3.fromRGB(240, 240, 250)
        box.Font = Enum.Font.Gotham
        box.TextSize = 10
        box.ClearTextOnFocus = false
        box.Text = tostring(getValue())
        box.Parent = delayCard
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)

        table.insert(Connections, box.FocusLost:Connect(function()
            local n = tonumber(box.Text)
            if n then setValue(math.clamp(n, 0, 30)) end
            box.Text = tostring(getValue())
        end))
    end

    makeDelayRow(6, "DELAY AUTO BUANG (DETIK, SEBELUM MULAI BUANG):",
        function() return TrashConfig.DisposeStartDelay end,
        function(v) TrashConfig.DisposeStartDelay = v end)
    makeDelayRow(42, "TUNGGU SETELAH BUANG (DETIK, SEBELUM PINDAH):",
        function() return TrashConfig.DisposeAfterDelay end,
        function(v) TrashConfig.DisposeAfterDelay = v end)
end

-- Toggle Auto Clean Hero Button
local ToggleCleanBtn = Instance.new("TextButton")
ToggleCleanBtn.Name = "ToggleCleanBtn"
ToggleCleanBtn.Size = UDim2.new(1, 0, 0, 42)
ToggleCleanBtn.Position = UDim2.new(0, 0, 0, 0)
ToggleCleanBtn.BackgroundColor3 = Color3.fromRGB(190, 40, 150)
ToggleCleanBtn.BorderSizePixel = 0
ToggleCleanBtn.Font = Enum.Font.GothamBold
ToggleCleanBtn.Text = "⚔  START AUTO CLEAN"
ToggleCleanBtn.TextColor3 = Color3.fromRGB(255, 230, 235)
ToggleCleanBtn.TextSize = 11
ToggleCleanBtn.AutoButtonColor = false
ToggleCleanBtn.Parent = CleanPage
Instance.new("UICorner", ToggleCleanBtn).CornerRadius = UDim.new(0, 10)

local CleanBtnGrad = Instance.new("UIGradient", ToggleCleanBtn)
CleanBtnGrad.Rotation = 45
CleanBtnGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 62, 165)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 10, 30))
})

-- ========================================================
-- TAB 3: ANTI-AFK PAGE (TERPISAH)
-- ========================================================
local AfkPage = Instance.new("Frame")
AfkPage.Name = "AfkPage"
AfkPage.Size = UDim2.new(1, 0, 1, 0)
AfkPage.BackgroundTransparency = 1
AfkPage.Visible = false
AfkPage.Parent = ContentFrame

-- Card 1: Status Anti-AFK
local AfkStatusCard = createModernCard(AfkPage, 48, 0)

local AfkCardIcon = Instance.new("TextLabel")
AfkCardIcon.Size = UDim2.new(0, 24, 0, 24)
AfkCardIcon.Position = UDim2.new(0, 12, 0.5, -12)
AfkCardIcon.BackgroundTransparency = 1
AfkCardIcon.Font = Enum.Font.GothamBold
AfkCardIcon.Text = "🛡️"
AfkCardIcon.TextSize = 16
AfkCardIcon.Parent = AfkStatusCard

local AfkTitleLabel = Instance.new("TextLabel")
AfkTitleLabel.Size = UDim2.new(1, -120, 0, 16)
AfkTitleLabel.Position = UDim2.new(0, 42, 0, 8)
AfkTitleLabel.BackgroundTransparency = 1
AfkTitleLabel.Font = Enum.Font.GothamBold
AfkTitleLabel.Text = "Anti-AFK"
AfkTitleLabel.TextColor3 = Color3.fromRGB(240, 240, 250)
AfkTitleLabel.TextSize = 11
AfkTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
AfkTitleLabel.Parent = AfkStatusCard

local AfkSubStatus = Instance.new("TextLabel")
AfkSubStatus.Size = UDim2.new(1, -120, 0, 14)
AfkSubStatus.Position = UDim2.new(0, 42, 0, 25)
AfkSubStatus.BackgroundTransparency = 1
AfkSubStatus.Font = Enum.Font.Gotham
AfkSubStatus.Text = "Cegah kick idle 20 menit"
AfkSubStatus.TextColor3 = Color3.fromRGB(140, 145, 165)
AfkSubStatus.TextSize = 10
AfkSubStatus.TextXAlignment = Enum.TextXAlignment.Left
AfkSubStatus.Parent = AfkStatusCard

local AfkStatusBadge = Instance.new("Frame")
AfkStatusBadge.Size = UDim2.new(0, 68, 0, 22)
AfkStatusBadge.Position = UDim2.new(1, -78, 0.5, -11)
AfkStatusBadge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
AfkStatusBadge.BorderSizePixel = 0
AfkStatusBadge.Parent = AfkStatusCard
Instance.new("UICorner", AfkStatusBadge).CornerRadius = UDim.new(0, 6)

local AfkBadgeText = Instance.new("TextLabel")
AfkBadgeText.Size = UDim2.new(1, 0, 1, 0)
AfkBadgeText.BackgroundTransparency = 1
AfkBadgeText.Font = Enum.Font.GothamBold
AfkBadgeText.Text = "● OFF"
AfkBadgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
AfkBadgeText.TextSize = 9
AfkBadgeText.Parent = AfkStatusBadge

-- Card 2: Info
local AfkInfoCard = createModernCard(AfkPage, 48, 54)

local AfkInfoLabel = Instance.new("TextLabel")
AfkInfoLabel.Size = UDim2.new(1, -24, 1, 0)
AfkInfoLabel.Position = UDim2.new(0, 12, 0, 0)
AfkInfoLabel.BackgroundTransparency = 1
AfkInfoLabel.Font = Enum.Font.GothamMedium
AfkInfoLabel.Text = "Berjalan terpisah dari Auto Plant & Auto Clean. Bisa dinyalakan sendiri."
AfkInfoLabel.TextColor3 = Color3.fromRGB(150, 155, 175)
AfkInfoLabel.TextSize = 9
AfkInfoLabel.TextWrapped = true
AfkInfoLabel.TextXAlignment = Enum.TextXAlignment.Center
AfkInfoLabel.Parent = AfkInfoCard

-- Toggle Anti-AFK Hero Button
local ToggleAfkBtn = Instance.new("TextButton")
ToggleAfkBtn.Name = "ToggleAfkBtn"
ToggleAfkBtn.Size = UDim2.new(1, 0, 0, 42)
ToggleAfkBtn.Position = UDim2.new(0, 0, 1, -44)
ToggleAfkBtn.BackgroundColor3 = Color3.fromRGB(190, 40, 150)
ToggleAfkBtn.BorderSizePixel = 0
ToggleAfkBtn.Font = Enum.Font.GothamBold
ToggleAfkBtn.Text = "⚔  START ANTI AFK"
ToggleAfkBtn.TextColor3 = Color3.fromRGB(255, 230, 235)
ToggleAfkBtn.TextSize = 11
ToggleAfkBtn.AutoButtonColor = false
ToggleAfkBtn.Parent = AfkPage
Instance.new("UICorner", ToggleAfkBtn).CornerRadius = UDim.new(0, 10)

local AfkBtnGrad = Instance.new("UIGradient", ToggleAfkBtn)
AfkBtnGrad.Rotation = 45
AfkBtnGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
})


-- ========================================================
-- TAB: AUTO LEMPAR JAM AJAIB
-- ========================================================
local JamPage = Instance.new("Frame")
JamPage.Name = "JamPage"
JamPage.Size = UDim2.new(1, 0, 1, 0)
JamPage.BackgroundTransparency = 1
JamPage.Visible = false
JamPage.Parent = ContentFrame

local JamStatusCard = createModernCard(JamPage, 58, 0)
local JamIcon = Instance.new("TextLabel")
JamIcon.Size = UDim2.new(0, 26, 0, 26)
JamIcon.Position = UDim2.new(0, 12, 0.5, -13)
JamIcon.BackgroundTransparency = 1
JamIcon.Font = Enum.Font.GothamBold
JamIcon.Text = "⏱️"
JamIcon.TextSize = 17
JamIcon.Parent = JamStatusCard

local JamTitle = Instance.new("TextLabel")
JamTitle.Size = UDim2.new(1, -125, 0, 17)
JamTitle.Position = UDim2.new(0, 44, 0, 8)
JamTitle.BackgroundTransparency = 1
JamTitle.Font = Enum.Font.GothamBold
JamTitle.Text = "Auto Lempar Jam Ajaib"
JamTitle.TextColor3 = Color3.fromRGB(240, 240, 250)
JamTitle.TextSize = 11
JamTitle.TextXAlignment = Enum.TextXAlignment.Left
JamTitle.Parent = JamStatusCard

local JamSubStatus = Instance.new("TextLabel")
JamSubStatus.Name = "JamSubStatus"
JamSubStatus.Size = UDim2.new(1, -125, 0, 25)
JamSubStatus.Position = UDim2.new(0, 44, 0, 26)
JamSubStatus.BackgroundTransparency = 1
JamSubStatus.Font = Enum.Font.Gotham
JamSubStatus.Text = JamAjaibHub.State.LastResult
JamSubStatus.TextColor3 = Color3.fromRGB(150, 155, 175)
JamSubStatus.TextSize = 9
JamSubStatus.TextWrapped = true
JamSubStatus.TextXAlignment = Enum.TextXAlignment.Left
JamSubStatus.Parent = JamStatusCard

local JamBadge = Instance.new("Frame")
JamBadge.Size = UDim2.new(0, 68, 0, 22)
JamBadge.Position = UDim2.new(1, -78, 0.5, -11)
JamBadge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
JamBadge.BorderSizePixel = 0
JamBadge.Parent = JamStatusCard
Instance.new("UICorner", JamBadge).CornerRadius = UDim.new(0, 6)

local JamBadgeText = Instance.new("TextLabel")
JamBadgeText.Size = UDim2.new(1, 0, 1, 0)
JamBadgeText.BackgroundTransparency = 1
JamBadgeText.Font = Enum.Font.GothamBold
JamBadgeText.Text = "● ACTIVE"
JamBadgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
JamBadgeText.TextSize = 9
JamBadgeText.Parent = JamBadge

local JamInfoCard = createModernCard(JamPage, 52, 66)
local JamInfoText = Instance.new("TextLabel")
JamInfoText.Size = UDim2.new(1, -20, 1, -8)
JamInfoText.Position = UDim2.new(0, 10, 0, 4)
JamInfoText.BackgroundTransparency = 1
JamInfoText.Font = Enum.Font.Gotham
JamInfoText.Text = "Target kosan Level 10 milik sendiri. Auto equip tanpa teleport, deteksi penyewa, cooldown, dan lewati kamar kosong."
JamInfoText.TextColor3 = Color3.fromRGB(150, 155, 175)
JamInfoText.TextSize = 9
JamInfoText.TextWrapped = true
JamInfoText.Parent = JamInfoCard

local JamDelayCard = createModernCard(JamPage, 54, 126)
local JamDelayLabel = Instance.new("TextLabel")
JamDelayLabel.Size = UDim2.new(0.55, -12, 0, 18)
JamDelayLabel.Position = UDim2.new(0, 12, 0, 7)
JamDelayLabel.BackgroundTransparency = 1
JamDelayLabel.Font = Enum.Font.GothamBold
JamDelayLabel.Text = "Jeda lempar (detik)"
JamDelayLabel.TextColor3 = Color3.fromRGB(225, 220, 235)
JamDelayLabel.TextSize = 10
JamDelayLabel.TextXAlignment = Enum.TextXAlignment.Left
JamDelayLabel.Parent = JamDelayCard

local JamDelayInput = Instance.new("TextBox")
JamDelayInput.Size = UDim2.new(0, 88, 0, 30)
JamDelayInput.Position = UDim2.new(1, -100, 0.5, -15)
JamDelayInput.BackgroundColor3 = Color3.fromRGB(12, 6, 20)
JamDelayInput.BorderSizePixel = 0
JamDelayInput.Font = Enum.Font.GothamBold
JamDelayInput.Text = tostring(JamDelay)
JamDelayInput.TextColor3 = Color3.fromRGB(255, 230, 235)
JamDelayInput.TextSize = 11
JamDelayInput.ClearTextOnFocus = false
JamDelayInput.Parent = JamDelayCard
Instance.new("UICorner", JamDelayInput).CornerRadius = UDim.new(0, 6)

local ToggleJamBtn = Instance.new("TextButton")
ToggleJamBtn.Name = "ToggleJamBtn"
ToggleJamBtn.Size = UDim2.new(1, 0, 0, 42)
ToggleJamBtn.Position = UDim2.new(0, 0, 1, -44)
ToggleJamBtn.BackgroundColor3 = Color3.fromRGB(20, 120, 80)
ToggleJamBtn.BorderSizePixel = 0
ToggleJamBtn.Font = Enum.Font.GothamBold
ToggleJamBtn.Text = "■  STOP AUTO LEMPAR JAM"
ToggleJamBtn.TextColor3 = Color3.fromRGB(235, 255, 245)
ToggleJamBtn.TextSize = 11
ToggleJamBtn.AutoButtonColor = false
ToggleJamBtn.Parent = JamPage
Instance.new("UICorner", ToggleJamBtn).CornerRadius = UDim.new(0, 10)

local JamBtnGrad = Instance.new("UIGradient", ToggleJamBtn)
JamBtnGrad.Rotation = 45
JamBtnGrad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 135, 95))
})

-- Helper tombol START/STOP besar (dipakai tab Penyewa)
local function createHeroToggle(parent, name, text, posY)
    local btn = Instance.new("TextButton")
    btn.Name = name
    btn.Size = UDim2.new(1, 0, 0, 42)
    btn.Position = UDim2.new(0, 0, 1, posY)
    btn.BackgroundColor3 = Color3.fromRGB(225, 29, 72)
    btn.BorderSizePixel = 0
    btn.Font = Enum.Font.GothamBold
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.TextSize = 11
    btn.AutoButtonColor = false
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

    local grad = Instance.new("UIGradient", btn)
    grad.Rotation = 45
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
    })

    -- Efek neon: garis tepi menyala saat hover, mengecil sedikit saat ditekan
    local glow = Instance.new("UIStroke", btn)
    glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    glow.Color = Color3.fromRGB(255, 190, 200)
    glow.Thickness = 1.5
    glow.Transparency = 0.6
    local pressScale = Instance.new("UIScale", btn)

    btn.MouseEnter:Connect(function()
        TweenService:Create(glow, TWEEN_FAST, { Transparency = 0, Thickness = 2.4 }):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(glow, TWEEN_FAST, { Transparency = 0.6, Thickness = 1.5 }):Play()
        TweenService:Create(pressScale, TWEEN_FAST, { Scale = 1 }):Play()
    end)
    btn.MouseButton1Down:Connect(function()
        TweenService:Create(pressScale, TWEEN_FAST, { Scale = 0.965 }):Play()
    end)
    btn.MouseButton1Up:Connect(function()
        TweenService:Create(pressScale, TWEEN_FAST, { Scale = 1 }):Play()
    end)
    return btn, grad
end


-- ========================================================
-- TAB: AUTO ACC PENYEWA (TOMBOL TERPISAH)
-- ========================================================
local TenantPage = Instance.new("Frame")
TenantPage.Name = "TenantPage"
TenantPage.Size = UDim2.new(1, 0, 1, 0)
TenantPage.BackgroundTransparency = 1
TenantPage.Visible = false
TenantPage.Parent = ContentFrame

do
    local statusCard = createModernCard(TenantPage, 48, 0)

    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.new(0, 24, 0, 24)
    icon.Position = UDim2.new(0, 12, 0.5, -12)
    icon.BackgroundTransparency = 1
    icon.Font = Enum.Font.GothamBold
    icon.Text = "🏠"
    icon.TextSize = 16
    icon.Parent = statusCard

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -120, 0, 16)
    title.Position = UDim2.new(0, 42, 0, 8)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.Text = "Auto Acc Penyewa"
    title.TextColor3 = Color3.fromRGB(240, 240, 250)
    title.TextSize = 11
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = statusCard

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -120, 0, 14)
    sub.Position = UDim2.new(0, 42, 0, 25)
    sub.BackgroundTransparency = 1
    sub.Font = Enum.Font.Gotham
    sub.Text = "Diterima: 0 | Req: 0 | Spin: 0"
    sub.TextColor3 = Color3.fromRGB(140, 145, 165)
    sub.TextSize = 10
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = statusCard

    local badge = Instance.new("Frame")
    badge.Size = UDim2.new(0, 68, 0, 22)
    badge.Position = UDim2.new(1, -78, 0.5, -11)
    badge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
    badge.BorderSizePixel = 0
    badge.Parent = statusCard
    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 6)

    local badgeText = Instance.new("TextLabel")
    badgeText.Size = UDim2.new(1, 0, 1, 0)
    badgeText.BackgroundTransparency = 1
    badgeText.Font = Enum.Font.GothamBold
    badgeText.Text = "● OFF"
    badgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
    badgeText.TextSize = 9
    badgeText.Parent = badge

    local infoCard = createModernCard(TenantPage, 48, 54)
    local info = Instance.new("TextLabel")
    info.Size = UDim2.new(1, -24, 1, 0)
    info.Position = UDim2.new(0, 12, 0, 0)
    info.BackgroundTransparency = 1
    info.Font = Enum.Font.GothamMedium
    info.Text = "Penyewa: belum terdeteksi\nSpin otomatis saat penyewa sudah 10"
    info.TextColor3 = Color3.fromRGB(150, 155, 175)
    info.TextSize = 9
    info.TextWrapped = true
    info.Parent = infoCard

    -- Card: Filter Harga (ON/OFF + status)
    local filterCard = createModernCard(TenantPage, 42, 108)
    local filterLabel = Instance.new("TextLabel")
    filterLabel.Size = UDim2.new(1, -90, 0, 16)
    filterLabel.Position = UDim2.new(0, 12, 0, 5)
    filterLabel.BackgroundTransparency = 1
    filterLabel.Font = Enum.Font.GothamBold
    filterLabel.Text = "💰 Filter Harga Sewa"
    filterLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
    filterLabel.TextSize = 10
    filterLabel.TextXAlignment = Enum.TextXAlignment.Left
    filterLabel.Parent = filterCard

    local priceStatus = Instance.new("TextLabel")
    priceStatus.Size = UDim2.new(1, -90, 0, 14)
    priceStatus.Position = UDim2.new(0, 12, 0, 23)
    priceStatus.BackgroundTransparency = 1
    priceStatus.Font = Enum.Font.Gotham
    priceStatus.Text = TenantState.PriceStatus
    priceStatus.TextColor3 = Color3.fromRGB(140, 145, 165)
    priceStatus.TextSize = 9
    priceStatus.TextTruncate = Enum.TextTruncate.AtEnd
    priceStatus.TextXAlignment = Enum.TextXAlignment.Left
    priceStatus.Parent = filterCard

    local function makeOnOff(parent, yScale)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 60, 0, 22)
        b.Position = UDim2.new(1, -72, 0.5, -11)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamBold
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.TextSize = 10
        b.AutoButtonColor = false
        b.Parent = parent
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end
    local function paintOnOff(b, on)
        b.Text = on and "ON" or "OFF"
        TweenService:Create(b, TWEEN_FAST, {
            BackgroundColor3 = on and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
        }):Play()
    end

    local filterBtn = makeOnOff(filterCard)
    paintOnOff(filterBtn, TenantConfig.PriceFilter)
    table.insert(Connections, filterBtn.Activated:Connect(function()
        TenantConfig.PriceFilter = not TenantConfig.PriceFilter
        paintOnOff(filterBtn, TenantConfig.PriceFilter)
        TenantState.PriceStatus = TenantConfig.PriceFilter and "Filter harga aktif" or "Filter mati: semua penyewa diterima"
        onTenantUpdate()
    end))

    -- Card: input Min / Max (satuan juta)
    local rangeCard = createModernCard(TenantPage, 52, 156)
    local function makeRangeBox(posX, widthScale, labelText, defaultJuta)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0.5, -18, 0, 12)
        lbl.Position = UDim2.new(posX, posX == 0 and 12 or 6, 0, 5)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = labelText
        lbl.TextColor3 = Color3.fromRGB(99, 102, 241)
        lbl.TextSize = 8
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = rangeCard

        local box = Instance.new("TextBox")
        box.Size = UDim2.new(0.5, -18, 0, 24)
        box.Position = UDim2.new(posX, posX == 0 and 12 or 6, 0, 20)
        box.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
        box.BorderSizePixel = 0
        box.TextColor3 = Color3.fromRGB(240, 240, 250)
        box.Text = tostring(defaultJuta)
        box.PlaceholderText = "juta"
        box.PlaceholderColor3 = Color3.fromRGB(100, 105, 125)
        box.Font = Enum.Font.Gotham
        box.TextSize = 10
        box.ClearTextOnFocus = false
        box.Parent = rangeCard
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)
        local st = Instance.new("UIStroke", box)
        st.Color = Color3.fromRGB(42, 46, 66)
        st.Thickness = 1
        table.insert(Connections, box.Focused:Connect(function()
            TweenService:Create(st, TWEEN_FAST, { Color = Color3.fromRGB(99, 102, 241) }):Play()
        end))
        table.insert(Connections, box.FocusLost:Connect(function()
            TweenService:Create(st, TWEEN_FAST, { Color = Color3.fromRGB(42, 46, 66) }):Play()
        end))
        return box
    end
    local minBox = makeRangeBox(0, 0.5, "HARGA MIN (JUTA):", TenantConfig.MinPrice / 1000000)
    local maxBox = makeRangeBox(0.5, 0.5, "HARGA MAX (JUTA):", TenantConfig.MaxPrice / 1000000)

    maxBox.PlaceholderText = "kosong = tanpa batas"

    local function refreshRange()
        minBox.Text = tostring(TenantConfig.MinPrice / 1000000)
        maxBox.Text = TenantConfig.MaxPrice == math.huge and "" or tostring(TenantConfig.MaxPrice / 1000000)
        TenantState.PriceStatus = string.format("Rentang: %s - %s", TenantPrice.fmt(TenantConfig.MinPrice), TenantPrice.fmt(TenantConfig.MaxPrice))
        onTenantUpdate()
    end

    -- Min/Max dari kotak (satuan juta). Max kosong atau 0 = tanpa batas atas.
    local function applyRange()
        local lo = tonumber((string.gsub(string.lower(minBox.Text), "[^%d%.]", "")))
        local hiText = string.gsub(string.lower(maxBox.Text), "[^%d%.]", "")
        local hi = tonumber(hiText)
        if lo then TenantConfig.MinPrice = math.max(0, lo) * 1000000 end
        if hiText == "" or (hi and hi <= 0) then
            TenantConfig.MaxPrice = math.huge
        elseif hi then
            TenantConfig.MaxPrice = hi * 1000000
        end
        if TenantConfig.MinPrice > TenantConfig.MaxPrice then
            TenantConfig.MinPrice, TenantConfig.MaxPrice = TenantConfig.MaxPrice, TenantConfig.MinPrice
        end
        refreshRange()
    end
    table.insert(Connections, minBox.FocusLost:Connect(applyRange))
    table.insert(Connections, maxBox.FocusLost:Connect(applyRange))

    -- Card: tolak yang di luar rentang
    local rejectCard = createModernCard(TenantPage, 36, 214)
    local rejectLabel = Instance.new("TextLabel")
    rejectLabel.Size = UDim2.new(1, -90, 1, 0)
    rejectLabel.Position = UDim2.new(0, 12, 0, 0)
    rejectLabel.BackgroundTransparency = 1
    rejectLabel.Font = Enum.Font.GothamBold
    rejectLabel.Text = "❌ Tolak yang di luar rentang"
    rejectLabel.TextColor3 = Color3.fromRGB(230, 230, 245)
    rejectLabel.TextSize = 10
    rejectLabel.TextXAlignment = Enum.TextXAlignment.Left
    rejectLabel.Parent = rejectCard
    local rejectBtn = makeOnOff(rejectCard)
    paintOnOff(rejectBtn, TenantConfig.RejectOutOfRange)
    table.insert(Connections, rejectBtn.Activated:Connect(function()
        TenantConfig.RejectOutOfRange = not TenantConfig.RejectOutOfRange
        paintOnOff(rejectBtn, TenantConfig.RejectOutOfRange)
    end))

    -- Card: preset rentang cepat (juta)
    local presetCard = createModernCard(TenantPage, 38, 256)
    local presets = {
        { "20-40", 20, 40 }, { "40-70", 40, 70 }, { "60-80", 60, 80 }, { "80+", 80, nil },
    }
    for i, pr in ipairs(presets) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.25, -9, 0, 24)
        b.Position = UDim2.new((i - 1) * 0.25, 6 + (i == 1 and 0 or 0), 0.5, -12)
        b.BackgroundColor3 = Color3.fromRGB(38, 42, 62)
        b.BorderSizePixel = 0
        b.Font = Enum.Font.GothamBold
        b.Text = pr[1] .. " jt"
        b.TextColor3 = Color3.fromRGB(220, 224, 245)
        b.TextSize = 9
        b.AutoButtonColor = false
        b.Parent = presetCard
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        table.insert(Connections, b.Activated:Connect(function()
            TenantConfig.MinPrice = pr[2] * 1000000
            TenantConfig.MaxPrice = pr[3] and pr[3] * 1000000 or math.huge
            refreshRange()
        end))
    end

    local toggleBtn, toggleGrad = createHeroToggle(TenantPage, "ToggleTenantBtn", "▶  START AUTO ACC PENYEWA", -92)
    local spinBtn, spinGrad = createHeroToggle(TenantPage, "ToggleSpinBtn", "▶  START AUTO SPIN (SAAT 10 PENYEWA)", -44)

    onTenantUpdate = function()
        sub.Text = string.format("Diterima: %d | Req: %d | Spin: %d", TenantState.AcceptCount, TenantState.CallCount, TenantState.SpinCount)
        priceStatus.Text = TenantState.PriceStatus
        if TenantState.DetectedTenants ~= nil then
            info.Text = string.format("Penyewa: %d/%d (%s)\nSpin otomatis saat penyewa sudah %d",
                TenantState.DetectedTenants, TenantConfig.SpinAt, TenantState.DetectSource, TenantConfig.SpinAt)
        else
            info.Text = string.format("Penyewa: belum terdeteksi (hitung dari diterima)\nSpin otomatis tiap %d penyewa", TenantConfig.SpinAt)
        end
    end

    local function toggleTenantAcc()
        TenantState.Running = not TenantState.Running

        if TenantState.Running then
            toggleGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
            })
            toggleBtn.Text = "■  STOP AUTO ACC PENYEWA (RUNNING)"
            badgeText.Text = "● ACTIVE"
            badgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
            badge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
            startTenantWorker()
        else
            toggleGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
            })
            toggleBtn.Text = "▶  START AUTO ACC PENYEWA"
            badgeText.Text = "● OFF"
            badgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
            badge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
            stopTenantWorker()
        end
    end
    table.insert(Connections, toggleBtn.Activated:Connect(toggleTenantAcc))

    local function toggleAutoSpin()
        TenantState.SpinEnabled = not TenantState.SpinEnabled

        if TenantState.SpinEnabled then
            spinGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
            })
            spinBtn.Text = "■  STOP AUTO SPIN (RUNNING)"
            TenantState.SpinArmed = true
            startSpinWatcher()
        else
            spinGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
            })
            spinBtn.Text = "▶  START AUTO SPIN (SAAT 10 PENYEWA)"
            stopSpinWatcher()
        end
    end
    table.insert(Connections, spinBtn.Activated:Connect(toggleAutoSpin))

    -- Nyala otomatis saat skrip dimuat: Auto Acc Penyewa + Auto Spin gratis (x10)
    toggleTenantAcc()
    toggleAutoSpin()
    onTenantUpdate()
end

-- ========================================================
-- AUTO TAKE KOTORAN KAMBING (ProximityPrompt / tombol E)
-- Target: BasePart "Kotoran_Kambing__Kotoran" dengan parent "KotoranKristal"
-- ========================================================
local GoatDungAuto = (function()
    local State = { Running = false, Taken = 0, LastStatus = "OFF" }
    local TARGET_NAME = "Kotoran_Kambing__Kotoran"
    local PARENT_NAME = "KotoranKristal"
    local SCAN_INTERVAL = 0.08
    local RESCAN_EVERY = 1.0      -- scan penuh Workspace tiap 1 detik, di antaranya pakai cache
    local cache, lastScan = {}, 0
    local worker = nil
    local busy = false

    local function refreshCache()
        local now = os.clock()
        local stale = false
        for _, obj in ipairs(cache) do
            if not obj.Parent then stale = true break end
        end
        if (now - lastScan) < RESCAN_EVERY and not stale and #cache > 0 then return end
        if (now - lastScan) < 0.25 then return end
        lastScan = now
        cache = {}
        for _, obj in ipairs(getWorldDescendants()) do
            if obj:IsA("BasePart") and obj.Name == TARGET_NAME
                and obj.Parent and obj.Parent.Name == PARENT_NAME then
                table.insert(cache, obj)
            end
        end
    end

    local function findPrompt()
        local best, bestDistance = nil, math.huge
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root then return nil end

        refreshCache()
        for _, obj in ipairs(cache) do
            if obj.Parent then
                local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                if prompt and prompt.Enabled then
                    local distance = (obj.Position - root.Position).Magnitude
                    if distance < bestDistance then
                        best, bestDistance = prompt, distance
                    end
                end
            end
        end
        return best
    end

    local function stop()
        State.Running = false
        if worker then
            task.cancel(worker)
            worker = nil
        end
        busy = false
        State.LastStatus = "OFF"
    end

    local function start()
        if worker then return end
        State.Running = true
        State.LastStatus = "Mencari kotoran kambing..."
        worker = task.spawn(function()
            while State.Running and isScriptRunning do
                if not busy then
                    local prompt = findPrompt()
                    if prompt and prompt.Parent and prompt.Enabled then
                        busy = true
                        State.LastStatus = "Mengambil..."
                        local ok = pcall(function()
                            if not prompt.Parent then error("Prompt sudah hilang") end
                            firePrompt(prompt)
                        end)
                        if ok then
                            State.Taken += 1
                            State.LastStatus = "Diambil: " .. tostring(State.Taken)
                        else
                            State.LastStatus = "Gagal mengambil"
                        end
                        task.wait(0.10)
                        busy = false
                    end
                end
                task.wait(SCAN_INTERVAL)
            end
            worker = nil
        end)
    end

    return { State = State, start = start, stop = stop }
end)()

-- TERNAK PAGE (TRAKTOR, KOTORAN, KAMBING)
-- ========================================================
local TernakPage = Instance.new("ScrollingFrame")
TernakPage.Name = "TernakPage"
TernakPage.Size = UDim2.new(1, 0, 1, 0)
TernakPage.BackgroundTransparency = 1
TernakPage.Visible = false
TernakPage.ScrollBarThickness = 3
TernakPage.ScrollBarImageColor3 = Color3.fromRGB(80, 85, 110)
TernakPage.CanvasSize = UDim2.new(0, 0, 0, 290)
TernakPage.BorderSizePixel = 0
TernakPage.Parent = ContentFrame

local function buildTernakPage()
    local H = TernakHub
    local TraktorState = H.TraktorState
    local MasukkanConfig, MasukkanState = H.MasukkanConfig, H.MasukkanState
    local startMasukkanWorker, stopMasukkanWorker = H.startMasukkanWorker, H.stopMasukkanWorker
    local startTraktorSpawnWorker, stopTraktorSpawnWorker = H.startTraktorSpawnWorker, H.stopTraktorSpawnWorker
    local startTraktorDriveWorker, stopTraktorDriveWorker = H.startTraktorDriveWorker, H.stopTraktorDriveWorker
    local DungState, startDungWorker, stopDungWorker = H.DungState, H.startDungWorker, H.stopDungWorker

    -- Card: tombol terpisah Auto Spawn Traktor & Auto Mengemudi
    local traktorCard = createModernCard(TernakPage, 76, 0)

    -- Grid 2 kolom x 2 baris: tiap fitur punya tombol ON/OFF sendiri
    local function makeSwitchRow(col, row, labelText)
        local posY = 4 + row * 24

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0.5, -60, 0, 20)
        lbl.Position = UDim2.new(col * 0.5, 8, 0, posY)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = labelText
        lbl.TextColor3 = Color3.fromRGB(230, 230, 245)
        lbl.TextSize = 9
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = traktorCard

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 44, 0, 20)
        btn.Position = UDim2.new(col * 0.5 + 0.5, -52, 0, posY)
        btn.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
        btn.BorderSizePixel = 0
        btn.Font = Enum.Font.GothamBold
        btn.Text = "OFF"
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.TextSize = 9
        btn.AutoButtonColor = false
        btn.Parent = traktorCard
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        return lbl, btn
    end

    local function paintSwitch(btn, on)
        local col = on and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
        TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = col }):Play()
        btn.Text = on and "ON" or "OFF"
    end

    local spawnLbl, spawnBtn = makeSwitchRow(0, 0, "🚜 Spawn Traktor")
    local driveLbl, driveBtn = makeSwitchRow(1, 0, "🚗 TP & Naik")
    local dungLbl, dungBtn = makeSwitchRow(1, 1, "🔍 Deteksi Kotoran")

    H.cb.traktor = function()
        spawnLbl.Text = string.format("🚜 Spawn Traktor (%dx)", TraktorState.SpawnCount)
        driveLbl.Text = string.format("🚗 TP & Naik (%dx)", TraktorState.DriveCount)
    end

    H.cb.dung = function()
        dungLbl.Text = string.format("🔍 Kotoran (%d | %dx)", DungState.Detected, DungState.Collected)
    end

    table.insert(Connections, dungBtn.Activated:Connect(function()
        DungState.Running = not DungState.Running
        paintSwitch(dungBtn, DungState.Running)
        if DungState.Running then
            startDungWorker()
        else
            stopDungWorker()
        end
    end))

    table.insert(Connections, spawnBtn.Activated:Connect(function()
        TraktorState.SpawnRunning = not TraktorState.SpawnRunning
        paintSwitch(spawnBtn, TraktorState.SpawnRunning)
        if TraktorState.SpawnRunning then
            startTraktorSpawnWorker()
        else
            stopTraktorSpawnWorker()
        end
    end))

    table.insert(Connections, driveBtn.Activated:Connect(function()
        TraktorState.DriveRunning = not TraktorState.DriveRunning
        paintSwitch(driveBtn, TraktorState.DriveRunning)
        if TraktorState.DriveRunning then
            startTraktorDriveWorker()
        else
            stopTraktorDriveWorker()
        end
    end))

    -- Card: Auto Masukin Kotoran Domba ke Mesin Convert + Auto TP ke Mesin
    local masukkanCard = createModernCard(TernakPage, 126, 82)

    local masukkanLbl = Instance.new("TextLabel")
    masukkanLbl.Size = UDim2.new(1, -70, 0, 20)
    masukkanLbl.Position = UDim2.new(0, 8, 0, 6)
    masukkanLbl.BackgroundTransparency = 1
    masukkanLbl.Font = Enum.Font.GothamBold
    masukkanLbl.Text = "🐑 Masukin Kotoran (tangki ? | 0 ok | 0 gagal)"
    masukkanLbl.TextColor3 = Color3.fromRGB(230, 230, 245)
    masukkanLbl.TextSize = 9
    masukkanLbl.TextTruncate = Enum.TextTruncate.AtEnd
    masukkanLbl.TextXAlignment = Enum.TextXAlignment.Left
    masukkanLbl.Parent = masukkanCard

    local masukkanBtn = Instance.new("TextButton")
    masukkanBtn.Size = UDim2.new(0, 44, 0, 20)
    masukkanBtn.Position = UDim2.new(1, -52, 0, 6)
    masukkanBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
    masukkanBtn.BorderSizePixel = 0
    masukkanBtn.Font = Enum.Font.GothamBold
    masukkanBtn.Text = "OFF"
    masukkanBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    masukkanBtn.TextSize = 9
    masukkanBtn.AutoButtonColor = false
    masukkanBtn.Parent = masukkanCard
    Instance.new("UICorner", masukkanBtn).CornerRadius = UDim.new(0, 6)

    -- Baris 2: Auto TP Convert & Set Posisi Convert
    local tpConvertLbl = Instance.new("TextLabel")
    tpConvertLbl.Size = UDim2.new(0.5, -45, 0, 20)
    tpConvertLbl.Position = UDim2.new(0, 8, 0, 32)
    tpConvertLbl.BackgroundTransparency = 1
    tpConvertLbl.Font = Enum.Font.GothamBold
    tpConvertLbl.Text = "⚡ Auto TP Convert"
    tpConvertLbl.TextColor3 = Color3.fromRGB(200, 205, 225)
    tpConvertLbl.TextSize = 9
    tpConvertLbl.TextTruncate = Enum.TextTruncate.AtEnd
    tpConvertLbl.TextXAlignment = Enum.TextXAlignment.Left
    tpConvertLbl.Parent = masukkanCard

    local tpConvertBtn = Instance.new("TextButton")
    tpConvertBtn.Size = UDim2.new(0, 38, 0, 20)
    tpConvertBtn.Position = UDim2.new(0.5, -38, 0, 32)
    tpConvertBtn.BackgroundColor3 = MasukkanConfig.AutoTeleport and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
    tpConvertBtn.BorderSizePixel = 0
    tpConvertBtn.Font = Enum.Font.GothamBold
    tpConvertBtn.Text = MasukkanConfig.AutoTeleport and "ON" or "OFF"
    tpConvertBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    tpConvertBtn.TextSize = 9
    tpConvertBtn.AutoButtonColor = false
    tpConvertBtn.Parent = masukkanCard
    Instance.new("UICorner", tpConvertBtn).CornerRadius = UDim.new(0, 6)

    table.insert(Connections, tpConvertBtn.Activated:Connect(function()
        MasukkanConfig.AutoTeleport = not MasukkanConfig.AutoTeleport
        paintSwitch(tpConvertBtn, MasukkanConfig.AutoTeleport)
    end))

    local setPosBtn = Instance.new("TextButton")
    setPosBtn.Size = UDim2.new(0.5, -16, 0, 20)
    setPosBtn.Position = UDim2.new(0.5, 6, 0, 32)
    setPosBtn.BackgroundColor3 = Color3.fromRGB(35, 38, 55)
    setPosBtn.BorderSizePixel = 0
    setPosBtn.Font = Enum.Font.GothamBold
    setPosBtn.Text = "📍 Set Pos Convert"
    setPosBtn.TextColor3 = Color3.fromRGB(130, 210, 255)
    setPosBtn.TextSize = 8.5
    setPosBtn.AutoButtonColor = false
    setPosBtn.Parent = masukkanCard
    Instance.new("UICorner", setPosBtn).CornerRadius = UDim.new(0, 6)

    table.insert(Connections, setPosBtn.Activated:Connect(function()
        local traktor = H.findDriveTraktor and H.findDriveTraktor()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local pos = (traktor and traktor:GetPivot().Position) or (hrp and hrp.Position)
        if pos then
            MasukkanConfig.ConvertPos = pos
            MasukkanState.SavedConvertPos = pos
            setPosBtn.Text = "✅ Pos Disimpan!"
            setPosBtn.TextColor3 = Color3.fromRGB(52, 211, 153)
            print(string.format("[Masukkan Kotoran] Posisi mesin convert diset manual ke (%.1f, %.1f, %.1f)", pos.X, pos.Y, pos.Z))
            task.delay(2.5, function()
                if setPosBtn and setPosBtn.Parent then
                    setPosBtn.Text = "📍 Set Pos Convert"
                    setPosBtn.TextColor3 = Color3.fromRGB(130, 210, 255)
                end
            end)
        else
            warn("[Masukkan Kotoran] Gagal membaca posisi karakter / traktor")
        end
    end))

    -- Baris 3 & 4: Setting Target Isi Tangki Convert (300, 500, 1000, 2000, 3000, 4000, 5000, Custom)
    local targetLbl = Instance.new("TextLabel")
    targetLbl.Size = UDim2.new(1, -16, 0, 14)
    targetLbl.Position = UDim2.new(0, 8, 0, 56)
    targetLbl.BackgroundTransparency = 1
    targetLbl.Font = Enum.Font.GothamBold
    targetLbl.Text = "🎯 TARGET ISI TANGKI CONVERT:"
    targetLbl.TextColor3 = Color3.fromRGB(99, 102, 241)
    targetLbl.TextSize = 8.5
    targetLbl.TextXAlignment = Enum.TextXAlignment.Left
    targetLbl.Parent = masukkanCard

    local THRESHOLD_LIST = { 300, 500, 1000, 2000, 3000, 4000, 5000 }
    local threshBtns = {}

    local function refreshThreshButtons()
        for val, btn in pairs(threshBtns) do
            local isSel = (MasukkanConfig.TankThreshold == val)
            btn.BackgroundColor3 = isSel and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(35, 38, 55)
            btn.TextColor3 = isSel and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(180, 185, 205)
        end
        H.cb.masukkan()
    end

    for i, val in ipairs(THRESHOLD_LIST) do
        local col = (i - 1) % 4
        local row = math.floor((i - 1) / 4)

        local tBtn = Instance.new("TextButton")
        tBtn.Size = UDim2.new(0.25, -6, 0, 20)
        tBtn.Position = UDim2.new(col * 0.25, 4, 0, 74 + row * 24)
        tBtn.BackgroundColor3 = (MasukkanConfig.TankThreshold == val) and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(35, 38, 55)
        tBtn.BorderSizePixel = 0
        tBtn.Font = Enum.Font.GothamBold
        tBtn.Text = tostring(val)
        tBtn.TextColor3 = (MasukkanConfig.TankThreshold == val) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(180, 185, 205)
        tBtn.TextSize = 9
        tBtn.AutoButtonColor = false
        tBtn.Parent = masukkanCard
        Instance.new("UICorner", tBtn).CornerRadius = UDim.new(0, 5)

        threshBtns[val] = tBtn

        table.insert(Connections, tBtn.Activated:Connect(function()
            MasukkanConfig.TankThreshold = val
            refreshThreshButtons()
            print(string.format("[Masukkan Kotoran] Target isi tangki diubah ke %d", val))
        end))
    end

    -- Slot ke-8: Custom TextBox
    local customInput = Instance.new("TextBox")
    customInput.Size = UDim2.new(0.25, -6, 0, 20)
    customInput.Position = UDim2.new(3 * 0.25, 4, 0, 74 + 1 * 24)
    customInput.BackgroundColor3 = Color3.fromRGB(28, 30, 44)
    customInput.BorderSizePixel = 0
    customInput.Font = Enum.Font.GothamMedium
    customInput.PlaceholderText = "Custom..."
    customInput.PlaceholderColor3 = Color3.fromRGB(110, 115, 135)
    customInput.Text = ""
    customInput.TextColor3 = Color3.fromRGB(130, 210, 255)
    customInput.TextSize = 8.5
    customInput.ClearTextOnFocus = false
    customInput.Parent = masukkanCard
    Instance.new("UICorner", customInput).CornerRadius = UDim.new(0, 5)

    table.insert(Connections, customInput.FocusLost:Connect(function()
        local num = tonumber(customInput.Text)
        if num and num > 0 then
            MasukkanConfig.TankThreshold = math.floor(num)
            refreshThreshButtons()
            print(string.format("[Masukkan Kotoran] Target isi tangki diubah ke %d (Custom)", MasukkanConfig.TankThreshold))
        end
    end))

    H.cb.masukkan = function()
        local tankVal = MasukkanState.Tank
        if tankVal == nil and H.readTraktorTank then
            tankVal = H.readTraktorTank()
            if tankVal ~= nil then MasukkanState.Tank = tankVal end
        end
        local tankTxt = tankVal and string.format("%d/%d", tankVal, MasukkanConfig.TankThreshold) or string.format("?/%d", MasukkanConfig.TankThreshold)
        masukkanLbl.Text = string.format("🐑 Masukin Kotoran (tangki %s | %d ok | %d gagal)", tankTxt, MasukkanState.Count, MasukkanState.Fail)
    end

    -- Pembaruan berkala tampilan tangki traktor di GUI
    task.spawn(function()
        while isScriptRunning do
            -- scan UI/Traktor itu mahal: hanya dijalankan saat fitur Masukkan Kotoran aktif
            if MasukkanState.Running and H.readTraktorTank then
                local liveTank = H.readTraktorTank()
                if liveTank ~= nil and liveTank ~= MasukkanState.Tank then
                    MasukkanState.Tank = liveTank
                    H.cb.masukkan()
                end
            end
            task.wait(3)
        end
    end)

    table.insert(Connections, masukkanBtn.Activated:Connect(function()
        MasukkanState.Running = not MasukkanState.Running
        paintSwitch(masukkanBtn, MasukkanState.Running)
        if MasukkanState.Running then
            startMasukkanWorker()
        else
            stopMasukkanWorker()
        end
    end))

    -- Card: Auto Take Kotoran Kambing (tekan E otomatis)
    local goatCard = createModernCard(TernakPage, 62, 216)

    local goatLbl = Instance.new("TextLabel")
    goatLbl.Size = UDim2.new(1, -76, 0, 20)
    goatLbl.Position = UDim2.new(0, 10, 0, 6)
    goatLbl.BackgroundTransparency = 1
    goatLbl.Font = Enum.Font.GothamBold
    goatLbl.Text = "🐐 Auto Take Kotoran Kambing"
    goatLbl.TextColor3 = Color3.fromRGB(230, 230, 245)
    goatLbl.TextSize = 9
    goatLbl.TextXAlignment = Enum.TextXAlignment.Left
    goatLbl.Parent = goatCard

    local goatBtn = Instance.new("TextButton")
    goatBtn.Size = UDim2.new(0, 48, 0, 22)
    goatBtn.Position = UDim2.new(1, -58, 0, 5)
    goatBtn.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
    goatBtn.BorderSizePixel = 0
    goatBtn.Font = Enum.Font.GothamBold
    goatBtn.Text = "OFF"
    goatBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    goatBtn.TextSize = 9
    goatBtn.AutoButtonColor = false
    goatBtn.Parent = goatCard
    Instance.new("UICorner", goatBtn).CornerRadius = UDim.new(0, 6)

    local goatStatus = Instance.new("TextLabel")
    goatStatus.Size = UDim2.new(1, -20, 0, 18)
    goatStatus.Position = UDim2.new(0, 10, 0, 32)
    goatStatus.BackgroundTransparency = 1
    goatStatus.Font = Enum.Font.Gotham
    goatStatus.Text = "Target: Kotoran_Kambing__Kotoran / KotoranKristal"
    goatStatus.TextColor3 = Color3.fromRGB(160, 165, 185)
    goatStatus.TextSize = 8
    goatStatus.TextXAlignment = Enum.TextXAlignment.Left
    goatStatus.TextTruncate = Enum.TextTruncate.AtEnd
    goatStatus.Parent = goatCard

    table.insert(Connections, goatBtn.Activated:Connect(function()
        local state = GoatDungAuto.State
        if state.Running then
            GoatDungAuto.stop()
            paintSwitch(goatBtn, false)
        else
            GoatDungAuto.start()
            paintSwitch(goatBtn, true)
        end
    end))

    task.spawn(function()
        while TernakPage.Parent and ScreenGui.Parent do
            if TernakPage.Visible then
                local state = GoatDungAuto.State
                goatStatus.Text = string.format("%s | Total: %d", state.LastStatus, state.Taken)
                if not state.Running and goatBtn.Parent then
                    paintSwitch(goatBtn, false)
                end
            end
            task.wait(0.8)
        end
    end)

end
buildTernakPage()

-- ========================================================
-- TAB TERPISAH: AUTO DOMBA (SLOT 1 CABAI, SLOT 2 DOMBA NATAL & DETEKSI PAKAN)
-- ========================================================
local DombaPage = (function()
    local page = Instance.new("ScrollingFrame")
    page.Name = "DombaPage"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Visible = false
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = Color3.fromRGB(80, 85, 110)
    page.CanvasSize = UDim2.new(0, 0, 0, 346)
    page.BorderSizePixel = 0
    page.Parent = ContentFrame

    local SheepConfig = {
        Slot1Tool         = "Cabai",
        Slot2Tool         = "Domba Natal",
        Slot2Tools        = { "Domba Natal", "Domba" },  -- Natal diutamakan, lalu domba biasa
        PlaceDelay        = 0.50,
        CarryDelay        = 0.20,
        FeedDelay         = 0.15,
        PlaceToCarryDelay = 0.20,   -- tunggu setelah taruh sebelum mulai gendong
        CarryGap          = 0.05,   -- jeda antar domba saat gendong 1 per 1
        PairDelay         = 0.10,   -- jeda antar putaran Taruh>Gendong
        CarryAppearWait   = 2.00,   -- batas tunggu domba muncul bila belum ada setelah jeda
        EquipSettleDelay  = 0.05,
        FeedProbeCooldown = 1.5,
        FeedSlots         = { 1, 2 },
    }

    local SheepState = {
        PlaceRunning  = false,
        CarryRunning  = false,
        FeedRunning   = false,
        PairRunning   = false,
        PairStep      = nil,
        PairCount     = 0,
        Busy          = false,
        LastId        = nil,
        SelectedSlot  = nil,
        PlaceCount    = 0,
        CarryCount    = 0,
        FeedFill      = 0,
        FeedSkip      = 0,
        PalungStatus  = {},
        LastFeedProbe = {},
    }

    local function paintSwitch(btn, on)
        local col = on and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
        TweenService:Create(btn, TWEEN_FAST, { BackgroundColor3 = col }):Play()
        btn.Text = on and "ON" or "OFF"
    end

    local ternakRFCache = {}
    local function getTernakRF(name)
        local cachedRF = ternakRFCache[name]
        if cachedRF and cachedRF.Parent then return cachedRF end
        local ok, remote = pcall(function()
            return ReplicatedStorage
                :WaitForChild("NKSystem", 5)
                :WaitForChild("Packages", 5)
                :WaitForChild("Knit", 5)
                :WaitForChild("Services", 5)
                :WaitForChild("TernakService", 5)
                :WaitForChild("RF", 5)
                :WaitForChild(name, 5)
        end)
        if ok and remote and remote:IsA("RemoteFunction") then
            ternakRFCache[name] = remote
            return remote
        end
        return nil
    end

    local function getLocalSheepId()
        local folder = Workspace:FindFirstChild("TernakLokal")
        if not folder then return nil, nil end

        for _, model in ipairs(folder:GetChildren()) do
            if model:IsA("Model") then
                local id = string.match(model.Name, "^Domba[^_]*_(.+)$")
                if id and id ~= "" then
                    return id, model
                end
            end
        end
        return nil, nil
    end

    -- Ambil SEMUA domba di Workspace.TernakLokal (nama model: Domba_<id>)
    local function getAllLocalSheep()
        local list = {}
        local folder = Workspace:FindFirstChild("TernakLokal")
        if not folder then return list end
        for _, model in ipairs(folder:GetChildren()) do
            if model:IsA("Model") then
                local id = string.match(model.Name, "^Domba[^_]*_(.+)$")
                if id and id ~= "" then
                    table.insert(list, { id = id, model = model })
                end
            end
        end
        return list
    end

    -- Deteksi domba cepat: sinyal langsung saat model Domba_<id> muncul di Workspace.TernakLokal
    -- (tanpa menunggu putaran polling). Daftar domba tetap dibaca langsung dari folder agar selalu akurat.
    local sheepSignal = Instance.new("BindableEvent")
    local sheepHooked = {}
    local function hookSheepFolder(folder)
        if sheepHooked[folder] then return end
        sheepHooked[folder] = true
        table.insert(Connections, folder.ChildAdded:Connect(function(child)
            sheepSignal:Fire()
            -- nama model bisa diisi setelah masuk folder: sinyal lagi saat nama berubah
            table.insert(Connections, child:GetPropertyChangedSignal("Name"):Connect(function()
                sheepSignal:Fire()
            end))
        end))
    end
    task.spawn(function()
        local folder = Workspace:FindFirstChild("TernakLokal")
        if folder then
            hookSheepFolder(folder)
        end
        -- folder bisa dibuat ulang (respawn / ganti plot): pasang lagi otomatis
        table.insert(Connections, Workspace.ChildAdded:Connect(function(child)
            if child.Name == "TernakLokal" then
                hookSheepFolder(child)
                sheepSignal:Fire()
            end
        end))
    end)

    -- Tunggu domba muncul; langsung lanjut begitu ada (atau habis waktu). Return: ada domba?
    local function waitForSheep(timeout, stillActive)
        if #getAllLocalSheep() > 0 then return true end
        local deadline = os.clock() + timeout
        local woke = false
        local conn = sheepSignal.Event:Connect(function() woke = true end)
        while os.clock() < deadline and (not stillActive or stillActive()) do
            if woke then
                woke = false -- ada model baru / nama berubah: cek ulang, lanjut menunggu bila belum cocok
                if #getAllLocalSheep() > 0 then break end
            end
            task.wait()
        end
        conn:Disconnect()
        return #getAllLocalSheep() > 0
    end

    local function invokeSheepRemote(remoteName, ...)
        local remote = getTernakRF(remoteName)
        if not remote then
            warn("[Auto Domba] RemoteFunction " .. remoteName .. " tidak ditemukan")
            return false, nil
        end

        local args = table.pack(...)
        local okCall, result = pcall(function()
            return remote:InvokeServer(table.unpack(args, 1, args.n))
        end)

        if not okCall then
            warn("[Auto Domba] " .. remoteName .. " error: " .. tostring(result))
            return false, nil
        end

        if type(result) == "table" and result.ok == true then
            return true, result
        end

        return false, result
    end

    local function normalizeText(str)
        return (string.lower(tostring(str or "")):gsub("[%s_%-]", ""))
    end

    local function matchesToolKeyword(item, keyword)
        if not item:IsA("Tool") then return false end
        local target = normalizeText(keyword)
        local lname = normalizeText(item.Name)
        if lname == target or string.find(lname, target, 1, true) then
            return true
        end
        local okAttr, attrs = pcall(function() return item:GetAttributes() end)
        if okAttr and attrs then
            for _, v in pairs(attrs) do
                local sv = normalizeText(v)
                if sv == target or string.find(sv, target, 1, true) then
                    return true
                end
            end
        end
        return false
    end

    -- Deteksi apakah Tool dengan kata kunci tertentu sedang di-equip (dipegang di Character)
    local function isToolEquipped(keyword)
        local character = LocalPlayer.Character
        if not character then return false end
        for _, item in ipairs(character:GetChildren()) do
            if matchesToolKeyword(item, keyword) then
                return true
            end
        end
        return false
    end

    -- Auto equip Tool dari Backpack via Humanoid:EquipTool (deteksi dulu, skip bila sudah dipegang).
    -- Tidak membuka tas / klik hotbar / tekan tombol angka.
    -- Return: berhasil (boolean), baruGantiTool (boolean)
    local function equipSlotTool(slotIndex, keyword)
        if isToolEquipped(keyword) then
            SheepState.SelectedSlot = slotIndex
            return true, false
        end

        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if backpack and humanoid then
            for _, item in ipairs(backpack:GetChildren()) do
                if matchesToolKeyword(item, keyword) then
                    local okEquip = pcall(function()
                        humanoid:EquipTool(item)
                    end)
                    if okEquip then
                        SheepState.SelectedSlot = slotIndex
                        return true, true
                    end
                    break
                end
            end
        end

        return false, false
    end

    -- Equip domba untuk ditaruh: Domba Natal diutamakan, lalu domba biasa ("Domba").
    -- Return: berhasil (boolean), baruGantiTool (boolean)
    local function equipSheepTool()
        -- Urut sesuai Slot2Tools: Domba Natal dulu; baru domba biasa bila Natal sudah habis/tidak ada.
        -- equipSlotTool sudah mengecek "sudah terpegang" dulu, jadi tidak ada ganti tool yang sia-sia.
        for _, keyword in ipairs(SheepConfig.Slot2Tools) do
            local ok, switched = equipSlotTool(2, keyword)
            if ok then return true, switched end
        end
        return false, false
    end

    -- Deteksi apakah palung pakan habis ("empty")
    local function isFeedEmpty(slot)
        local name = "palung_" .. tostring(slot)
        local obj = TernakHub.findPalungObject and TernakHub.findPalungObject(name)
        local status = "unknown"
        if obj and TernakHub.readPalungState then
            status = TernakHub.readPalungState(obj)
        end
        SheepState.PalungStatus[slot] = status

        if status == "empty" then
            return true
        end
        if status == "filled" then
            return false
        end

        -- Jika status tidak terbaca di UI/Attribute, coba cek berkala sesuai FeedProbeCooldown
        local now = os.clock()
        local last = SheepState.LastFeedProbe[slot]
        if not last or (now - last) >= SheepConfig.FeedProbeCooldown then
            SheepState.LastFeedProbe[slot] = now
            return true
        end
        return false
    end

    local statusCard = createModernCard(page, 52, 0)

    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.new(0, 24, 0, 24)
    icon.Position = UDim2.new(0, 10, 0.5, -12)
    icon.BackgroundTransparency = 1
    icon.Font = Enum.Font.GothamBold
    icon.Text = "🐑"
    icon.TextSize = 16
    icon.Parent = statusCard

    local titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -46, 0, 16)
    titleLbl.Position = UDim2.new(0, 40, 0, 7)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.Text = "AUTO DOMBA (S1: CABAI | S2: DOMBA NATAL)"
    titleLbl.TextColor3 = Color3.fromRGB(240, 240, 250)
    titleLbl.TextSize = 10
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = statusCard

    local statusLbl = Instance.new("TextLabel")
    statusLbl.Size = UDim2.new(1, -46, 0, 16)
    statusLbl.Position = UDim2.new(0, 40, 0, 26)
    statusLbl.BackgroundTransparency = 1
    statusLbl.Font = Enum.Font.Gotham
    statusLbl.Text = "ID: menunggu TernakLokal"
    statusLbl.TextColor3 = Color3.fromRGB(160, 190, 220)
    statusLbl.TextSize = 8.5
    statusLbl.TextXAlignment = Enum.TextXAlignment.Left
    statusLbl.TextTruncate = Enum.TextTruncate.AtEnd
    statusLbl.Parent = statusCard

    local toggleCard = createModernCard(page, 122, 58)

    local card2Title = Instance.new("TextLabel")
    card2Title.Size = UDim2.new(1, -16, 0, 14)
    card2Title.Position = UDim2.new(0, 10, 0, 6)
    card2Title.BackgroundTransparency = 1
    card2Title.Font = Enum.Font.GothamBold
    card2Title.Text = "⚙️ KONTROL AUTO DOMBA"
    card2Title.TextColor3 = Color3.fromRGB(99, 102, 241)
    card2Title.TextSize = 8.5
    card2Title.TextXAlignment = Enum.TextXAlignment.Left
    card2Title.Parent = toggleCard

    local function makeToggleRow(textLabel, yPos)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -76, 0, 20)
        lbl.Position = UDim2.new(0, 10, 0, yPos)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = textLabel
        lbl.TextColor3 = Color3.fromRGB(230, 230, 245)
        lbl.TextSize = 9
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextTruncate = Enum.TextTruncate.AtEnd
        lbl.Parent = toggleCard

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 48, 0, 20)
        btn.Position = UDim2.new(1, -58, 0, yPos)
        btn.BackgroundColor3 = Color3.fromRGB(45, 48, 65)
        btn.BorderSizePixel = 0
        btn.Font = Enum.Font.GothamBold
        btn.Text = "OFF"
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.TextSize = 9
        btn.AutoButtonColor = false
        btn.Parent = toggleCard
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
        return lbl, btn
    end

    local placeLbl, placeBtn = makeToggleRow("📥 Auto Taruh Domba (Natal & Biasa)", 24)
    local carryLbl, carryBtn = makeToggleRow("🐑 Auto Gendong Domba", 48)
    local feedLbl, feedBtn   = makeToggleRow("🌾 Auto Pakan (Auto Equip Cabai)", 72)
    local pairLbl, pairBtn   = makeToggleRow("📥🐑 Taruh > Tunggu > Gendong 1x1", 96)

    local delayCard = createModernCard(page, 148, 186)

    local delayTitle = Instance.new("TextLabel")
    delayTitle.Size = UDim2.new(1, -16, 0, 14)
    delayTitle.Position = UDim2.new(0, 10, 0, 6)
    delayTitle.BackgroundTransparency = 1
    delayTitle.Font = Enum.Font.GothamBold
    delayTitle.Text = "⏱️ SETTING DELAY DOMBA (DETIK)"
    delayTitle.TextColor3 = Color3.fromRGB(99, 102, 241)
    delayTitle.TextSize = 8.5
    delayTitle.TextXAlignment = Enum.TextXAlignment.Left
    delayTitle.Parent = delayCard

    local function makeDelayControl(labelText, yPos, configKey, minVal, maxVal, stepVal)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -124, 0, 24)
        lbl.Position = UDim2.new(0, 10, 0, yPos)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = labelText
        lbl.TextColor3 = Color3.fromRGB(225, 230, 245)
        lbl.TextSize = 8.5
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = delayCard

        local box = Instance.new("Frame")
        box.Size = UDim2.new(0, 104, 0, 24)
        box.Position = UDim2.new(1, -114, 0, yPos)
        box.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
        box.BorderSizePixel = 0
        box.Parent = delayCard
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
        local st = Instance.new("UIStroke", box)
        st.Color = Color3.fromRGB(42, 46, 66)
        st.Thickness = 1

        local minusBtn = Instance.new("TextButton")
        minusBtn.Size = UDim2.new(0, 24, 1, 0)
        minusBtn.Position = UDim2.new(0, 0, 0, 0)
        minusBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 48)
        minusBtn.BorderSizePixel = 0
        minusBtn.Font = Enum.Font.GothamBold
        minusBtn.Text = "−"
        minusBtn.TextColor3 = Color3.fromRGB(200, 205, 230)
        minusBtn.TextSize = 12
        minusBtn.AutoButtonColor = false
        minusBtn.Parent = box
        Instance.new("UICorner", minusBtn).CornerRadius = UDim.new(0, 5)

        local plusBtn = Instance.new("TextButton")
        plusBtn.Size = UDim2.new(0, 24, 1, 0)
        plusBtn.Position = UDim2.new(1, -24, 0, 0)
        plusBtn.BackgroundColor3 = Color3.fromRGB(30, 33, 48)
        plusBtn.BorderSizePixel = 0
        plusBtn.Font = Enum.Font.GothamBold
        plusBtn.Text = "+"
        plusBtn.TextColor3 = Color3.fromRGB(200, 205, 230)
        plusBtn.TextSize = 12
        plusBtn.AutoButtonColor = false
        plusBtn.Parent = box
        Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(0, 5)

        local input = Instance.new("TextBox")
        input.Size = UDim2.new(1, -52, 1, 0)
        input.Position = UDim2.new(0, 26, 0, 0)
        input.BackgroundTransparency = 1
        input.Font = Enum.Font.GothamBold
        input.Text = string.format("%.2f", SheepConfig[configKey])
        input.TextColor3 = Color3.fromRGB(245, 245, 255)
        input.TextSize = 9.5
        input.ClearTextOnFocus = false
        input.Parent = box

        local function setVal(v)
            v = math.clamp(math.round(v * 100) / 100, minVal, maxVal)
            SheepConfig[configKey] = v
            input.Text = string.format("%.2f", v)
        end

        table.insert(Connections, minusBtn.Activated:Connect(function()
            setVal(SheepConfig[configKey] - stepVal)
        end))
        table.insert(Connections, plusBtn.Activated:Connect(function()
            setVal(SheepConfig[configKey] + stepVal)
        end))
        table.insert(Connections, input.FocusLost:Connect(function()
            local n = tonumber(input.Text)
            if n then setVal(n) else input.Text = string.format("%.2f", SheepConfig[configKey]) end
        end))
    end

    makeDelayControl("📥 Delay Taruh Domba:", 24, "PlaceDelay", 0.10, 60.0, 0.10)
    makeDelayControl("🐑 Delay Gendong Domba:", 54, "CarryDelay", 0.10, 60.0, 0.10)
    makeDelayControl("🌾 Delay Kasih Pakan:", 84, "FeedDelay", 0.10, 60.0, 0.10)
    makeDelayControl("⏱ Tunggu Taruh>Gendong:", 114, "PlaceToCarryDelay", 0.10, 60.0, 0.10)

    local function stopDombaWorkers()
        SheepState.PlaceRunning = false
        SheepState.CarryRunning = false
        SheepState.FeedRunning  = false
        SheepState.PairRunning  = false
    end

    local function palungWord(s)
        if s == "empty" then return "habis" elseif s == "filled" then return "ada" end
        return "?"
    end

    -- ====== TARUH > TUNGGU 1 DETIK > GENDONG 1 PER 1 (berulang) ======
    local function pairActive()
        return SheepState.PairRunning and isScriptRunning
    end

    local function pairWaitIdle()
        while SheepState.Busy and pairActive() do
            task.wait(0.05)
        end
        return pairActive()
    end

    local function pairWait(seconds)
        local deadline = os.clock() + seconds
        while pairActive() and os.clock() < deadline do
            task.wait(math.min(0.05, math.max(0, deadline - os.clock())))
        end
        return pairActive()
    end

    table.insert(Connections, pairBtn.Activated:Connect(function()
        SheepState.PairRunning = not SheepState.PairRunning
        paintSwitch(pairBtn, SheepState.PairRunning)
        if SheepState.PairRunning then
            -- menggantikan toggle terpisah agar tidak saling rebutan tool/Busy
            SheepState.PlaceRunning = false
            SheepState.CarryRunning = false
            paintSwitch(placeBtn, false)
            paintSwitch(carryBtn, false)
            task.spawn(function()
                while pairActive() do
                    -- 1) Taruh domba (Natal dulu, lalu biasa)
                    SheepState.PairStep = "Taruh"
                    if not pairWaitIdle() then break end
                    SheepState.Busy = true
                    local equipped, switched = equipSheepTool()
                    if switched then task.wait(SheepConfig.EquipSettleDelay) end
                    local placed = false
                    if equipped then
                        placed = invokeSheepRemote("TaruhDomba") and true or false
                        if placed then SheepState.PlaceCount += 1 end
                    end
                    SheepState.Busy = false

                    -- 2) Tunggu (default 1 detik)
                    SheepState.PairStep = "Tunggu"
                    if not pairWait(SheepConfig.PlaceToCarryDelay) then break end

                    -- 3) Gendong 1 per 1, langsung tanpa delay putaran
                    SheepState.PairStep = "Gendong"
                    if placed then
                        waitForSheep(SheepConfig.CarryAppearWait, pairActive)
                    end
                    for _, sheep in ipairs(getAllLocalSheep()) do
                        if not pairWaitIdle() then break end
                        if sheep.model.Parent then
                            SheepState.Busy = true
                            SheepState.LastId = sheep.id
                            local ok = invokeSheepRemote("GendongDomba", sheep.id)
                            if not ok then
                                ok = invokeSheepRemote("GendongDomba", sheep.model)
                            end
                            if ok then SheepState.CarryCount += 1 end
                            SheepState.Busy = false
                            task.wait(SheepConfig.CarryGap)
                        end
                    end

                    if not pairActive() then break end
                    SheepState.PairCount += 1
                    task.wait(SheepConfig.PairDelay)
                end
                SheepState.PairStep = nil
                SheepState.Busy = false
            end)
        end
    end))

    table.insert(Connections, placeBtn.Activated:Connect(function()
        SheepState.PlaceRunning = not SheepState.PlaceRunning
        paintSwitch(placeBtn, SheepState.PlaceRunning)
        if SheepState.PlaceRunning and SheepState.PairRunning then
            SheepState.PairRunning = false
            paintSwitch(pairBtn, false)
        end
        if SheepState.PlaceRunning then
            task.spawn(function()
                while SheepState.PlaceRunning and isScriptRunning do
                    if not SheepState.Busy then
                        SheepState.Busy = true
                        local equipped, switched = equipSheepTool()
                        if switched then task.wait(SheepConfig.EquipSettleDelay) end
                        if equipped then
                            local ok = invokeSheepRemote("TaruhDomba")
                            if ok then SheepState.PlaceCount += 1 end
                        end
                        SheepState.Busy = false
                    end
                    task.wait(SheepConfig.PlaceDelay)
                end
            end)
        end
    end))

    table.insert(Connections, carryBtn.Activated:Connect(function()
        SheepState.CarryRunning = not SheepState.CarryRunning
        paintSwitch(carryBtn, SheepState.CarryRunning)
        if SheepState.CarryRunning and SheepState.PairRunning then
            SheepState.PairRunning = false
            paintSwitch(pairBtn, false)
        end
        if SheepState.CarryRunning then
            task.spawn(function()
                while SheepState.CarryRunning and isScriptRunning do
                    if not SheepState.Busy then
                        for _, sheep in ipairs(getAllLocalSheep()) do
                            if not (SheepState.CarryRunning and isScriptRunning) then break end
                            if sheep.model.Parent then
                                SheepState.LastId = sheep.id
                                SheepState.Busy = true
                                -- ID diambil dari nama Workspace.TernakLokal.Domba_<id>
                                local ok = invokeSheepRemote("GendongDomba", sheep.id)
                                if not ok then
                                    -- Cadangan: kirim objek modelnya
                                    ok = invokeSheepRemote("GendongDomba", sheep.model)
                                end
                                if ok then SheepState.CarryCount += 1 end
                                SheepState.Busy = false
                                task.wait(0.15)
                            end
                        end
                    end
                    if #getAllLocalSheep() == 0 then
                        waitForSheep(SheepConfig.CarryDelay, function() return SheepState.CarryRunning and isScriptRunning end)
                    else
                        task.wait(SheepConfig.CarryDelay)
                    end
                end
            end)
        end
    end))

    table.insert(Connections, feedBtn.Activated:Connect(function()
        SheepState.FeedRunning = not SheepState.FeedRunning
        paintSwitch(feedBtn, SheepState.FeedRunning)
        if SheepState.FeedRunning then
            task.spawn(function()
                while SheepState.FeedRunning and isScriptRunning do
                    local fedAny = false
                    for _, slot in ipairs(SheepConfig.FeedSlots) do
                        if not (SheepState.FeedRunning and isScriptRunning) then break end
                        if isFeedEmpty(slot) then
                            while SheepState.Busy and SheepState.FeedRunning and isScriptRunning do
                                task.wait(0.05)
                            end
                            if not (SheepState.FeedRunning and isScriptRunning) then break end

                            SheepState.Busy = true
                            local equipped, switched = equipSlotTool(1, SheepConfig.Slot1Tool)
                            if switched then task.wait(SheepConfig.EquipSettleDelay) end

                            local ok = equipped and invokeSheepRemote("IsiPakan", slot)
                            if ok then
                                SheepState.FeedFill += 1
                                fedAny = true
                            else
                                SheepState.FeedSkip += 1
                            end
                            SheepState.Busy = false
                            task.wait(SheepConfig.FeedDelay)
                        end
                    end

                    -- Jika Auto Taruh Domba aktif, kembali equip Domba Natal setelah kasih pakan
                    if fedAny and SheepState.PlaceRunning and not SheepState.Busy then
                        SheepState.Busy = true
                        equipSheepTool()
                        SheepState.Busy = false
                    end

                    feedLbl.Text = string.format("🌾 Pakan (P1:%s P2:%s | %d ok)",
                        palungWord(SheepState.PalungStatus[1]),
                        palungWord(SheepState.PalungStatus[2]),
                        SheepState.FeedFill)
                    task.wait(0.3)
                end
            end)
        end
    end))

    task.spawn(function()
        while page.Parent and ScreenGui.Parent do
            if page.Visible then
                local id = getLocalSheepId()
                statusLbl.Text = id
                    and string.format("ID: %s | Taruh: %d | Gendong: %d | Pakan: %d", id, SheepState.PlaceCount, SheepState.CarryCount, SheepState.FeedFill)
                    or string.format("ID: menunggu Domba_<ID> | Taruh: %d | Gendong: %d", SheepState.PlaceCount, SheepState.CarryCount)
                if not SheepState.PlaceRunning then paintSwitch(placeBtn, false) end
                if not SheepState.CarryRunning then paintSwitch(carryBtn, false) end
                if not SheepState.FeedRunning then paintSwitch(feedBtn, false) end
                if not SheepState.PairRunning then paintSwitch(pairBtn, false) end
                pairLbl.Text = (SheepState.PairRunning and SheepState.PairStep)
                    and string.format("📥🐑 Putaran #%d (%s)", SheepState.PairCount + 1, SheepState.PairStep)
                    or "📥🐑 Taruh > Tunggu > Gendong 1x1"
            end
            task.wait(0.8)
        end
        stopDombaWorkers()
    end)

    return page
end)()

-- ========================================================
-- BLINDBOX PAGE (AUTO GACHA PAKAI UANG + BUKA 10 BOX)
-- ========================================================
local BlindboxPage = (function()
    local B = BlindboxHub
    local GachaConfig, GachaState = B.GachaConfig, B.GachaState

    local page = Instance.new("Frame")
    page.Name = "BlindboxPage"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Visible = false
    page.Parent = ContentFrame

    local statusCard = createModernCard(page, 48, 0)

    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.new(0, 24, 0, 24)
    icon.Position = UDim2.new(0, 12, 0.5, -12)
    icon.BackgroundTransparency = 1
    icon.Font = Enum.Font.GothamBold
    icon.Text = "🎁"
    icon.TextSize = 16
    icon.Parent = statusCard

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -120, 0, 16)
    title.Position = UDim2.new(0, 42, 0, 8)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.Text = "Auto Gacha Blindbox (Pakai Uang)"
    title.TextColor3 = Color3.fromRGB(240, 240, 250)
    title.TextSize = 11
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = statusCard

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -120, 0, 14)
    sub.Position = UDim2.new(0, 42, 0, 25)
    sub.BackgroundTransparency = 1
    sub.Font = Enum.Font.Gotham
    sub.Text = "Putaran 0 | Box 0/10 | Total 0"
    sub.TextColor3 = Color3.fromRGB(140, 145, 165)
    sub.TextSize = 10
    sub.TextTruncate = Enum.TextTruncate.AtEnd
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = statusCard

    local badge = Instance.new("Frame")
    badge.Size = UDim2.new(0, 68, 0, 22)
    badge.Position = UDim2.new(1, -78, 0.5, -11)
    badge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
    badge.BorderSizePixel = 0
    badge.Parent = statusCard
    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 6)

    local badgeText = Instance.new("TextLabel")
    badgeText.Size = UDim2.new(1, 0, 1, 0)
    badgeText.BackgroundTransparency = 1
    badgeText.Font = Enum.Font.GothamBold
    badgeText.Text = "● OFF"
    badgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
    badgeText.TextSize = 9
    badgeText.Parent = badge

    -- Card hasil / riwayat terakhir
    local resultCard = createModernCard(page, 62, 54)

    local resultLbl = Instance.new("TextLabel")
    resultLbl.Size = UDim2.new(1, -20, 1, -10)
    resultLbl.Position = UDim2.new(0, 10, 0, 5)
    resultLbl.BackgroundTransparency = 1
    resultLbl.Font = Enum.Font.Gotham
    resultLbl.Text = "[IDLE] " .. GachaState.LastResultText
    resultLbl.TextColor3 = Color3.fromRGB(190, 195, 215)
    resultLbl.TextSize = 10
    resultLbl.TextWrapped = true
    resultLbl.TextXAlignment = Enum.TextXAlignment.Left
    resultLbl.TextYAlignment = Enum.TextYAlignment.Top
    resultLbl.Parent = resultCard

    -- Card input: jeda
    local inputsCard = createModernCard(page, 90, 122)

    local function makeInput(name, placeholder, defaultValue, labelText, posY)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -24, 0, 12)
        lbl.Position = UDim2.new(0, 12, 0, posY)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = labelText
        lbl.TextColor3 = Color3.fromRGB(99, 102, 241)
        lbl.TextSize = 8
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = inputsCard

        local box = Instance.new("TextBox")
        box.Name = name
        box.Size = UDim2.new(1, -24, 0, 24)
        box.Position = UDim2.new(0, 12, 0, posY + 14)
        box.BackgroundColor3 = Color3.fromRGB(15, 16, 24)
        box.BorderSizePixel = 0
        box.TextColor3 = Color3.fromRGB(240, 240, 250)
        box.Text = tostring(defaultValue)
        box.PlaceholderText = placeholder
        box.PlaceholderColor3 = Color3.fromRGB(100, 105, 125)
        box.Font = Enum.Font.Gotham
        box.TextSize = 10
        box.ClearTextOnFocus = false
        box.Parent = inputsCard
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)
        local bStroke = Instance.new("UIStroke", box)
        bStroke.Color = Color3.fromRGB(42, 46, 66)
        bStroke.Thickness = 1

        table.insert(Connections, box.Focused:Connect(function()
            TweenService:Create(bStroke, TWEEN_FAST, { Color = Color3.fromRGB(99, 102, 241) }):Play()
        end))
        table.insert(Connections, box.FocusLost:Connect(function()
            TweenService:Create(bStroke, TWEEN_FAST, { Color = Color3.fromRGB(42, 46, 66) }):Play()
        end))
        return box
    end

    local CooldownInput = makeInput("GachaCooldownInput", "Detik antar putaran 10x", GachaConfig.CycleCooldown, "JEDA ANTAR PUTARAN (DETIK):", 4)
    local ClaimInput = makeInput("GachaClaimDelayInput", "0 = instan (10 box sekaligus)", GachaConfig.ClaimDelay, "JEDA BUKA TIAP BOX (0 = INSTAN):", 46)

    table.insert(Connections, CooldownInput.FocusLost:Connect(function()
        local n = tonumber(CooldownInput.Text)
        if n then
            GachaConfig.CycleCooldown = math.clamp(n, 0, 600)
        end
        CooldownInput.Text = tostring(GachaConfig.CycleCooldown)
    end))

    table.insert(Connections, ClaimInput.FocusLost:Connect(function()
        local n = tonumber(ClaimInput.Text)
        if n then
            GachaConfig.ClaimDelay = math.clamp(n, 0, 10)
        end
        ClaimInput.Text = tostring(GachaConfig.ClaimDelay)
    end))

    -- Card pilihan mode spin: Uang (SpinX10WithMoney) vs Gold/Natal (SpinX10Natal)
    local modeCard = createModernCard(page, 40, 218)
    local modeLbl = Instance.new("TextLabel")
    modeLbl.Size = UDim2.new(1, -130, 1, 0)
    modeLbl.Position = UDim2.new(0, 12, 0, 0)
    modeLbl.BackgroundTransparency = 1
    modeLbl.Font = Enum.Font.GothamBold
    modeLbl.Text = "🎰 Mode Spin x10:"
    modeLbl.TextColor3 = Color3.fromRGB(230, 230, 245)
    modeLbl.TextSize = 10
    modeLbl.TextXAlignment = Enum.TextXAlignment.Left
    modeLbl.Parent = modeCard

    local modeBtn = Instance.new("TextButton")
    modeBtn.Name = "SpinModeBtn"
    modeBtn.Size = UDim2.new(0, 114, 0, 24)
    modeBtn.Position = UDim2.new(1, -124, 0.5, -12)
    modeBtn.BackgroundColor3 = Color3.fromRGB(16, 185, 129)
    modeBtn.BorderSizePixel = 0
    modeBtn.Font = Enum.Font.GothamBold
    modeBtn.Text = "💰 UANG"
    modeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    modeBtn.TextSize = 9.5
    modeBtn.AutoButtonColor = false
    modeBtn.Parent = modeCard
    Instance.new("UICorner", modeBtn).CornerRadius = UDim.new(0, 6)

    local toggleBtn, toggleGrad = createHeroToggle(page, "ToggleBlindboxBtn", "▶  START AUTO GACHA (PAKAI UANG)", -44)

    local function repaint()
        local isGold = (GachaConfig.SpinMode == "GOLD")
        title.Text = isGold and "Auto Gacha Blindbox (x10 Gold)" or "Auto Gacha Blindbox (Pakai Uang)"
        modeBtn.Text = isGold and "🌟 GOLD (NATAL)" or "💰 UANG"
        modeBtn.BackgroundColor3 = isGold and Color3.fromRGB(217, 119, 6) or Color3.fromRGB(16, 185, 129)

        if GachaState.Running then
            toggleGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
            })
            toggleBtn.Text = isGold and "■  STOP AUTO SPIN x10 GOLD" or "■  STOP AUTO GACHA (RUNNING)"
            badgeText.Text = "● ACTIVE"
            badgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
            badge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        else
            toggleGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
            })
            toggleBtn.Text = isGold and "▶  START AUTO SPIN x10 GOLD" or "▶  START AUTO GACHA (PAKAI UANG)"
            badgeText.Text = "● OFF"
            badgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
            badge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
        end
    end

    table.insert(Connections, modeBtn.Activated:Connect(function()
        GachaConfig.SpinMode = (GachaConfig.SpinMode == "MONEY") and "GOLD" or "MONEY"
        repaint()
    end))

    B.cb.blindbox = function()
        sub.Text = string.format("Putaran %d | Box %d/10 | Total %d",
            GachaState.CycleCount, GachaState.BoxesOpened, GachaState.TotalOpened)
        resultLbl.Text = string.format("[%s] %s", GachaState.Phase, GachaState.LastResultText)
        repaint()
    end

    table.insert(Connections, toggleBtn.Activated:Connect(function()
        GachaState.Running = not GachaState.Running
        if GachaState.Running then
            B.startGachaWorker()
        else
            B.stopGachaWorker()
        end
        repaint()
    end))

    return page
end)()

-- ========================================================
-- TAB: ANTI-DETECT PAGE
-- ========================================================
local DetectPage = (function()
    local page = Instance.new("Frame")
    page.Name = "DetectPage"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Visible = false
    page.Parent = ContentFrame

    local statusCard = createModernCard(page, 48, 0)
    local ico = Instance.new("TextLabel")
    ico.Size = UDim2.new(0, 24, 0, 24)
    ico.Position = UDim2.new(0, 12, 0.5, -12)
    ico.BackgroundTransparency = 1
    ico.Font = Enum.Font.GothamBold
    ico.Text = "🛡️"
    ico.TextSize = 16
    ico.Parent = statusCard

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -120, 0, 16)
    title.Position = UDim2.new(0, 42, 0, 8)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.Text = "Anti-Detect System"
    title.TextColor3 = Color3.fromRGB(240, 240, 250)
    title.TextSize = 11
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = statusCard

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -120, 0, 14)
    sub.Position = UDim2.new(0, 42, 0, 25)
    sub.BackgroundTransparency = 1
    sub.Font = Enum.Font.Gotham
    sub.Text = "Jitter: 0 | Rate-Limited: 0"
    sub.TextColor3 = Color3.fromRGB(140, 145, 165)
    sub.TextSize = 10
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = statusCard

    local badge = Instance.new("Frame")
    badge.Size = UDim2.new(0, 68, 0, 22)
    badge.Position = UDim2.new(1, -78, 0.5, -11)
    badge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
    badge.BorderSizePixel = 0
    badge.Parent = statusCard
    Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 6)

    local badgeText = Instance.new("TextLabel")
    badgeText.Size = UDim2.new(1, 0, 1, 0)
    badgeText.BackgroundTransparency = 1
    badgeText.Font = Enum.Font.GothamBold
    badgeText.Text = "● ACTIVE"
    badgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
    badgeText.TextSize = 9
    badgeText.Parent = badge

    local function makeToggleCard(posY, labelTxt, defaultVal, onToggle)
        local card = createModernCard(page, 40, posY)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -90, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.Text = labelTxt
        lbl.TextColor3 = Color3.fromRGB(230, 230, 245)
        lbl.TextSize = 10
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = card

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 60, 0, 24)
        btn.Position = UDim2.new(1, -72, 0.5, -12)
        btn.BackgroundColor3 = defaultVal and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
        btn.BorderSizePixel = 0
        btn.Font = Enum.Font.GothamBold
        btn.Text = defaultVal and "ON" or "OFF"
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.TextSize = 10
        btn.AutoButtonColor = false
        btn.Parent = card
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        table.insert(Connections, btn.Activated:Connect(function()
            local newVal = onToggle()
            btn.Text = newVal and "ON" or "OFF"
            btn.BackgroundColor3 = newVal and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
        end))
        return card, btn
    end

    makeToggleCard(54, "🎲 Jitter Posisi Teleport (±0.6s)", AntiDetect.cfg.TpJitter, function()
        AntiDetect.cfg.TpJitter = not AntiDetect.cfg.TpJitter
        return AntiDetect.cfg.TpJitter
    end)

    makeToggleCard(100, "⏱️ Randomisasi Delay (20-80ms)", AntiDetect.cfg.DelayJitter, function()
        AntiDetect.cfg.DelayJitter = not AntiDetect.cfg.DelayJitter
        return AntiDetect.cfg.DelayJitter
    end)

    makeToggleCard(146, "🔁 Rate Limit Request Server (80ms)", AntiDetect.cfg.RateLimit, function()
        AntiDetect.cfg.RateLimit = not AntiDetect.cfg.RateLimit
        return AntiDetect.cfg.RateLimit
    end)

    local infoCard = createModernCard(page, 58, 192)
    local infoTitle = Instance.new("TextLabel")
    infoTitle.Size = UDim2.new(1, -24, 0, 14)
    infoTitle.Position = UDim2.new(0, 12, 0, 6)
    infoTitle.BackgroundTransparency = 1
    infoTitle.Font = Enum.Font.GothamBold
    infoTitle.Text = "STATUS KEAMANAN"
    infoTitle.TextColor3 = Color3.fromRGB(99, 102, 241)
    infoTitle.TextSize = 9
    infoTitle.TextXAlignment = Enum.TextXAlignment.Left
    infoTitle.Parent = infoCard

    local infoDesc = Instance.new("TextLabel")
    infoDesc.Size = UDim2.new(1, -24, 0, 32)
    infoDesc.Position = UDim2.new(0, 12, 0, 22)
    infoDesc.BackgroundTransparency = 1
    infoDesc.Font = Enum.Font.Gotham
    infoDesc.Text = "Anti-Detect aktif melindungi bot dari deteksi server: TP Jitter mengacak koordinat, delay diacak, dan spam request dibatasi."
    infoDesc.TextColor3 = Color3.fromRGB(160, 165, 185)
    infoDesc.TextSize = 8.5
    infoDesc.TextWrapped = true
    infoDesc.TextXAlignment = Enum.TextXAlignment.Left
    infoDesc.Parent = infoCard

    -- Mode Hemat: matikan total efek visual dekoratif (border berputar, ember, pulsa warna)
    -- supaya HP/perangkat yang kurang kuat tidak ngeframe. Tidak memengaruhi fitur auto apa pun.
    makeToggleCard(254, "⚡ Mode Hemat (Matikan Efek Visual)", PerfState.SaveMode, function()
        PerfState.SaveMode = not PerfState.SaveMode
        if IndoKostDecor then
            if PerfState.SaveMode then
                IndoKostDecor.pause()
                for _, e in ipairs(IndoKostDecor.embers) do
                    e.f.Visible = false
                end
            else
                for _, e in ipairs(IndoKostDecor.embers) do
                    e.f.Visible = true
                end
                IndoKostDecor.play()
            end
        end
        return PerfState.SaveMode
    end)

    local toggleBtn, toggleGrad = createHeroToggle(page, "ToggleDetectBtn", "■  ANTI-DETECT (AKTIF)", -44)
    toggleGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
    })

    table.insert(Connections, toggleBtn.Activated:Connect(function()
        AntiDetect.cfg.Enabled = not AntiDetect.cfg.Enabled
        local ok = AntiDetect.cfg.Enabled
        if ok then
            toggleGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
            })
            toggleBtn.Text = "■  ANTI-DETECT (AKTIF)"
            badgeText.Text = "● ACTIVE"
            badgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
            badge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        else
            toggleGrad.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
            })
            toggleBtn.Text = "▶  START ANTI-DETECT"
            badgeText.Text = "● OFF"
            badgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
            badge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
        end
    end))

    task.spawn(function()
        while isScriptRunning do
            if page.Visible then
                sub.Text = string.format("Jitter: %d | Rate-Limited: %d", AntiDetect.state.JitterCount, AntiDetect.state.BlockCount)
            end
            task.wait(2)
        end
    end)

    return page
end)()

-- ========================================================
-- FOOTER BAR [JJK THEME]
-- ========================================================
local Footer = Instance.new("Frame")
Footer.Name = "Footer"
Footer.Size = UDim2.new(1, 0, 0, 22)
Footer.Position = UDim2.new(0, 0, 1, -22)
Footer.BackgroundColor3 = Color3.fromRGB(18, 6, 30)
Footer.BorderSizePixel = 0
Footer.Parent = MainFrame

local FooterStroke = Instance.new("UIStroke", Footer)
FooterStroke.Color = Color3.fromRGB(0, 210, 200)
FooterStroke.Thickness = 1

local FooterLabel = Instance.new("TextLabel")
FooterLabel.Size = UDim2.new(1, -120, 1, 0)
FooterLabel.BackgroundTransparency = 1
FooterLabel.Font = Enum.Font.GothamBold
FooterLabel.Text = "SMITH GANTENG"
FooterLabel.TextColor3 = Color3.fromRGB(0, 230, 220)
FooterLabel.TextSize = 10
FooterLabel.Parent = Footer

-- Indikator FPS & ping (live)
local StatsLabel = Instance.new("TextLabel")
StatsLabel.Name = "StatsLabel"
StatsLabel.Size = UDim2.new(0, 112, 1, 0)
StatsLabel.Position = UDim2.new(1, -118, 0, 0)
StatsLabel.BackgroundTransparency = 1
StatsLabel.Font = Enum.Font.GothamBold
StatsLabel.Text = "● -- FPS  •  -- ms"
StatsLabel.TextColor3 = Color3.fromRGB(220, 160, 50)
StatsLabel.TextSize = 9
StatsLabel.TextXAlignment = Enum.TextXAlignment.Right
StatsLabel.Parent = Footer

do
    local RunService = game:GetService("RunService")
    local frames, lastTick = 0, os.clock()
    table.insert(Connections, RunService.Heartbeat:Connect(function()
        if not MainFrame.Visible then
            frames, lastTick = 0, os.clock()
            return
        end
        frames += 1
        local now = os.clock()
        if now - lastTick < 0.5 then return end
        local fps = math.floor(frames / (now - lastTick) + 0.5)
        frames, lastTick = 0, now

        local ping = "--"
        pcall(function()
            ping = tostring(math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5))
        end)

        local good = fps >= 45
        StatsLabel.TextColor3 = good and Color3.fromRGB(110, 230, 160) or Color3.fromRGB(255, 190, 70)
        StatsLabel.Text = string.format("● %d FPS  •  %s ms", fps, ping)
    end))
end

-- -- ========================================================
-- TAB SWITCHING ANIMATION
-- ========================================================
-- ========================================================
-- TAB: HISTORY PENYEWA (penyewa yang DITERIMA + tombol CLEAR)
-- ========================================================
local HistoryPage = (function()
    local page = Instance.new("Frame")
    page.Name = "HistoryPage"
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.Visible = false
    page.Parent = ContentFrame

    local headCard = createModernCard(page, 48, 0)

    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.new(0, 24, 0, 24)
    icon.Position = UDim2.new(0, 12, 0.5, -12)
    icon.BackgroundTransparency = 1
    icon.Font = Enum.Font.GothamBold
    icon.Text = "📜"
    icon.TextSize = 16
    icon.Parent = headCard

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -150, 0, 16)
    title.Position = UDim2.new(0, 42, 0, 8)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.Text = "Riwayat Penyewa Diterima"
    title.TextColor3 = Color3.fromRGB(240, 240, 250)
    title.TextSize = 11
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = headCard

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -150, 0, 14)
    sub.Position = UDim2.new(0, 42, 0, 25)
    sub.BackgroundTransparency = 1
    sub.Font = Enum.Font.Gotham
    sub.Text = "Total 0 penyewa"
    sub.TextColor3 = Color3.fromRGB(140, 145, 165)
    sub.TextSize = 10
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = headCard

    local clearBtn = Instance.new("TextButton")
    clearBtn.Name = "ClearTenantHistoryBtn"
    clearBtn.Size = UDim2.new(0, 96, 0, 26)
    clearBtn.Position = UDim2.new(1, -106, 0.5, -13)
    clearBtn.BackgroundColor3 = Color3.fromRGB(225, 29, 72)
    clearBtn.BorderSizePixel = 0
    clearBtn.Font = Enum.Font.GothamBold
    clearBtn.Text = "🗑 CLEAR"
    clearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    clearBtn.TextSize = 9.5
    clearBtn.AutoButtonColor = false
    clearBtn.Parent = headCard
    Instance.new("UICorner", clearBtn).CornerRadius = UDim.new(0, 6)

    local listCard = createModernCard(page, 326, 54)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "TenantHistoryList"
    scroll.Size = UDim2.new(1, -16, 1, -12)
    scroll.Position = UDim2.new(0, 8, 0, 6)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = listCard

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 4)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll

    local function makeRow(text, order, color)
        local row = Instance.new("TextLabel")
        row.Size = UDim2.new(1, -6, 0, 22)
        row.LayoutOrder = order
        row.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
        row.BorderSizePixel = 0
        row.Font = Enum.Font.Gotham
        row.Text = "  " .. text
        row.TextColor3 = color
        row.TextSize = 10
        row.TextXAlignment = Enum.TextXAlignment.Left
        row.Parent = scroll
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)
    end

    local function renderHistory()
        for _, c in ipairs(scroll:GetChildren()) do
            if c:IsA("TextLabel") then c:Destroy() end
        end
        sub.Text = string.format("Total %d penyewa", #TenantHistory)
        if #TenantHistory == 0 then
            makeRow("Belum ada penyewa yang diterima", 1, Color3.fromRGB(140, 145, 165))
            return
        end
        -- terbaru di atas
        for i = #TenantHistory, 1, -1 do
            local h = TenantHistory[i]
            local priceText = h.price and TenantPrice.fmt(h.price) or "harga tidak terbaca"
            makeRow(string.format("#%d   %s   •   %s", i, h.time, priceText),
                #TenantHistory - i + 1, Color3.fromRGB(52, 211, 153))
        end
    end

    table.insert(Connections, clearBtn.Activated:Connect(function()
        clearTenantHistory()
    end))

    onTenantHistoryChange = renderHistory
    renderHistory()

    return page
end)()

local TAB_MAP = {
    Plant = { page = PlantPage, btn = TabPlantBtn },
    Clean = { page = CleanPage, btn = TabCleanBtn },
    Tenant = { page = TenantPage, btn = TabTenantBtn },
    Afk   = { page = AfkPage,   btn = TabAfkBtn },
    Ternak = { page = TernakPage, btn = TabTernakBtn },
    Domba = { page = DombaPage, btn = createTabPill("🐑  DOMBA") },
    Blindbox = { page = BlindboxPage, btn = createTabPill("🎁  BLINDBOX") },
    History  = { page = HistoryPage,  btn = createTabPill("📜  HISTORY") },
    Detect   = { page = DetectPage,   btn = createTabPill("🛡️  DETECT") },
    Jam      = { page = JamPage,      btn = TabJamBtn },
}

-- Tab SEWA, AFK & DETECT disembunyikan dari UI (tombol toggle-nya dihapus).
-- Fiturnya tetap AUTO ON saat skrip dijalankan:
--   * SEWA   : Auto Acc Penyewa + Auto Spin dinyalakan di blok TenantPage
--   * AFK    : toggleAntiAfk() dipanggil otomatis saat load
--   * DETECT : AntiDetect.cfg (Enabled/TpJitter/DelayJitter/RateLimit) default true
for _, key in ipairs({ "Afk", "Detect" }) do
    TAB_MAP[key].btn.Visible = false
end
TabBar.CanvasSize = UDim2.new(0, 0, 0, 6 * 36 + 10) -- 6 tab terlihat

local function switchTab(tab)
    for name, entry in pairs(TAB_MAP) do
        local active = (name == tab)

        -- Halaman yang baru aktif meluncur masuk dari kanan
        if active and not entry.page.Visible then
            entry.page.Position = UDim2.new(0, 18, 0, 0)
            TweenService:Create(entry.page, TWEEN_SMOOTH, { Position = UDim2.new(0, 0, 0, 0) }):Play()
        end
        entry.page.Visible = active

        TweenService:Create(entry.btn, TWEEN_SMOOTH, {
            BackgroundColor3 = active and TAB_ACTIVE_BG or TAB_INACTIVE_BG,
            TextColor3 = active and TAB_ACTIVE_TXT or TAB_INACTIVE_TXT
        }):Play()

        local accent = entry.btn:FindFirstChild("Accent")
        if accent then
            TweenService:Create(accent, TWEEN_SMOOTH, { BackgroundTransparency = active and 0 or 1 }):Play()
        end
    end
end

-- Default active tab
switchTab("Plant")

table.insert(Connections, TabPlantBtn.Activated:Connect(function() switchTab("Plant") end))
table.insert(Connections, TabCleanBtn.Activated:Connect(function() switchTab("Clean") end))
table.insert(Connections, TabTenantBtn.Activated:Connect(function() switchTab("Tenant") end))
table.insert(Connections, TabAfkBtn.Activated:Connect(function() switchTab("Afk") end))
table.insert(Connections, TabTernakBtn.Activated:Connect(function() switchTab("Ternak") end))
table.insert(Connections, TAB_MAP.Domba.btn.Activated:Connect(function() switchTab("Domba") end))
table.insert(Connections, TAB_MAP.Blindbox.btn.Activated:Connect(function() switchTab("Blindbox") end))
table.insert(Connections, TAB_MAP.History.btn.Activated:Connect(function() switchTab("History") end))
table.insert(Connections, TAB_MAP.Detect.btn.Activated:Connect(function() switchTab("Detect") end))
table.insert(Connections, TabJamBtn.Activated:Connect(function() switchTab("Jam") end))

-- ========================================================
-- LOGIC HANDLERS & ANIMATIONS
-- ========================================================

-- Update Lahan Stepper UI
local function updateLahanDisplay()
    local name = LAHAN_CATEGORIES[currentLahanIndex]
    local plots = LAHAN_PRESETS[name] or {}
    LahanDisplayBtn.Text = "📍 " .. name .. " (" .. #plots .. " Plots)"
    PlantSubStatus.Text = string.format("Plot Terpilih: %d Titik Koordinat", #plots)
end

table.insert(Connections, PrevLahanBtn.Activated:Connect(function()
    currentLahanIndex = currentLahanIndex - 1
    if currentLahanIndex < 1 then currentLahanIndex = #LAHAN_CATEGORIES end
    updateLahanDisplay()
end))

table.insert(Connections, NextLahanBtn.Activated:Connect(function()
    currentLahanIndex = currentLahanIndex + 1
    if currentLahanIndex > #LAHAN_CATEGORIES then currentLahanIndex = 1 end
    updateLahanDisplay()
end))

-- Daftar pilihan lahan: tekan tombol untuk membuka/menutup, pilih item untuk mengganti lahan
local LahanMenu = Instance.new("Frame")
LahanMenu.Name = "LahanMenu"
LahanMenu.Size = UDim2.new(1, 0, 0, #LAHAN_CATEGORIES * 24 + 8)
LahanMenu.Position = UDim2.new(0, 0, 0, 0)
LahanMenu.BackgroundColor3 = Color3.fromRGB(6, 2, 12)
LahanMenu.BackgroundTransparency = 0.05
LahanMenu.BorderSizePixel = 0
LahanMenu.ZIndex = 200
LahanMenu.Visible = false
-- ditaruh di ScreenGui agar tidak tertutup elemen lain (bukan di dalam panel)
LahanMenu.Parent = LahanDisplayBtn:FindFirstAncestorOfClass("ScreenGui") or LahanDisplayBtn.Parent
LahanMenu.ClipsDescendants = false
Instance.new("UICorner", LahanMenu).CornerRadius = UDim.new(0, 6)
local LahanMenuStroke = Instance.new("UIStroke", LahanMenu)
LahanMenuStroke.Color = Color3.fromRGB(255, 62, 165)
LahanMenuStroke.Thickness = 1

local LahanMenuLayout = Instance.new("UIListLayout")
LahanMenuLayout.Padding = UDim.new(0, 2)
LahanMenuLayout.SortOrder = Enum.SortOrder.LayoutOrder
LahanMenuLayout.Parent = LahanMenu

for idx, lname in ipairs(LAHAN_CATEGORIES) do
    local item = Instance.new("TextButton")
    item.Size = UDim2.new(1, -8, 0, 22)
    item.LayoutOrder = idx
    item.BackgroundColor3 = Color3.fromRGB(14, 5, 22)
    item.BorderSizePixel = 0
    item.Font = Enum.Font.GothamBold
    item.Text = lname .. " (" .. #(LAHAN_PRESETS[lname] or {}) .. " Plots)"
    item.TextColor3 = Color3.fromRGB(230, 240, 240)
    item.TextSize = 10
    item.AutoButtonColor = false
    item.ZIndex = 201
    item.Parent = LahanMenu
    table.insert(Connections, item.Activated:Connect(function()
        currentLahanIndex = idx
        LahanMenu.Visible = false
        updateLahanDisplay()
    end))
end

table.insert(Connections, LahanDisplayBtn.Activated:Connect(function()
    if not LahanMenu.Visible then
        -- posisikan daftar tepat di bawah tombol pilihan lahan
        local ap, asz = LahanDisplayBtn.AbsolutePosition, LahanDisplayBtn.AbsoluteSize
        LahanMenu.Position = UDim2.fromOffset(ap.X, ap.Y + asz.Y + 4)
        LahanMenu.Size = UDim2.fromOffset(asz.X, #LAHAN_CATEGORIES * 24 + 8)
    end
    LahanMenu.Visible = not LahanMenu.Visible
end))

-- Toggle Auto TP Button (Plant)
table.insert(Connections, TpPlantBtn.Activated:Connect(function()
    PlantConfig.USE_TELEPORT = not PlantConfig.USE_TELEPORT
    local col = PlantConfig.USE_TELEPORT and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
    TweenService:Create(TpPlantBtn, TWEEN_FAST, { BackgroundColor3 = col }):Play()
    TpPlantBtn.Text = PlantConfig.USE_TELEPORT and "ON" or "OFF"
end))

-- Setting Delay Auto Nanam Listeners
table.insert(Connections, MinusPlantBtn.Activated:Connect(function()
    PlantConfig.INTER_ACTION_DELAY = math.max(0.01, math.round((PlantConfig.INTER_ACTION_DELAY - 0.05) * 100) / 100)
    PlantDelayInput.Text = string.format("%.2f", PlantConfig.INTER_ACTION_DELAY)
    print(string.format("[AutoFarm] Delay nanam diset ke %.2fs", PlantConfig.INTER_ACTION_DELAY))
end))

table.insert(Connections, PlusPlantBtn.Activated:Connect(function()
    PlantConfig.INTER_ACTION_DELAY = math.round((PlantConfig.INTER_ACTION_DELAY + 0.05) * 100) / 100
    PlantDelayInput.Text = string.format("%.2f", PlantConfig.INTER_ACTION_DELAY)
    print(string.format("[AutoFarm] Delay nanam diset ke %.2fs", PlantConfig.INTER_ACTION_DELAY))
end))

table.insert(Connections, PlantDelayInput.FocusLost:Connect(function()
    local val = tonumber(PlantDelayInput.Text)
    if val and val >= 0 then
        PlantConfig.INTER_ACTION_DELAY = val
        PlantDelayInput.Text = tostring(val)
        print(string.format("[AutoFarm] Delay nanam diset ke %.3fs", val))
    else
        PlantDelayInput.Text = tostring(PlantConfig.INTER_ACTION_DELAY)
    end
end))

-- Setting Delay TP Plot Listeners
table.insert(Connections, MinusTpBtn.Activated:Connect(function()
    PlantConfig.TP_SETTLE_DELAY = math.max(0, math.round((PlantConfig.TP_SETTLE_DELAY - 0.01) * 100) / 100)
    PlantTpDelayInput.Text = string.format("%.2f", PlantConfig.TP_SETTLE_DELAY)
    print(string.format("[AutoFarm] Delay TP plot diset ke %.2fs", PlantConfig.TP_SETTLE_DELAY))
end))

table.insert(Connections, PlusTpBtn.Activated:Connect(function()
    PlantConfig.TP_SETTLE_DELAY = math.round((PlantConfig.TP_SETTLE_DELAY + 0.01) * 100) / 100
    PlantTpDelayInput.Text = string.format("%.2f", PlantConfig.TP_SETTLE_DELAY)
    print(string.format("[AutoFarm] Delay TP plot diset ke %.2fs", PlantConfig.TP_SETTLE_DELAY))
end))

table.insert(Connections, PlantTpDelayInput.FocusLost:Connect(function()
    local val = tonumber(PlantTpDelayInput.Text)
    if val and val >= 0 then
        PlantConfig.TP_SETTLE_DELAY = val
        PlantTpDelayInput.Text = tostring(val)
        print(string.format("[AutoFarm] Delay TP plot diset ke %.3fs", val))
    else
        PlantTpDelayInput.Text = tostring(PlantConfig.TP_SETTLE_DELAY)
    end
end))

-- Toggle Jarak Jauh Button (Clean)
table.insert(Connections, TpCleanBtn.Activated:Connect(function()
    CleanState.USE_TELEPORT = not CleanState.USE_TELEPORT
    local col = CleanState.USE_TELEPORT and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(45, 48, 65)
    TweenService:Create(TpCleanBtn, TWEEN_FAST, { BackgroundColor3 = col }):Play()
    TpCleanBtn.Text = CleanState.USE_TELEPORT and "ON" or "OFF"
end))

-- Input Listeners for Clean
table.insert(Connections, IdInput.FocusLost:Connect(function()
    if IdInput.Text ~= CleanState.CurrentKosanID then
        CleanState.KosanDetected = false
        if CleanState.SetAuto then CleanState.SetAuto(false) end
    end
    CleanState.CurrentKosanID = IdInput.Text
    local o, r = parseKosanID(IdInput.Text)
    CleanState.KosanOwner, CleanState.RoomNumber = o, r
    CleanOwnerLabel.Text = string.format("Owner: %s | Room: %s", o, r)
end))

-- Tombol Deteksi Otomatis: cari kosan sendiri berdasarkan UserId, isi ID Kosan otomatis
table.insert(Connections, DetectKosanBtn.Activated:Connect(function()
    DetectKosanBtn.Text = "..."
    local ok, id = applyDetectedKosan(true)
    if ok then
        IdInput.Text = id
        CleanOwnerLabel.Text = string.format("Owner: %s | Room: %s", CleanState.KosanOwner, CleanState.RoomNumber)
        DetectKosanBtn.Text = "✅ Ketemu"
        TweenService:Create(DetectKosanBtn, TWEEN_FAST, { BackgroundColor3 = Color3.fromRGB(16, 185, 129) }):Play()
    else
        DetectKosanBtn.Text = "❌ Gagal"
        TweenService:Create(DetectKosanBtn, TWEEN_FAST, { BackgroundColor3 = Color3.fromRGB(239, 68, 68) }):Play()
    end
    task.wait(1.4)
    DetectKosanBtn.Text = "🔍 Deteksi"
    TweenService:Create(DetectKosanBtn, TWEEN_FAST, { BackgroundColor3 = Color3.fromRGB(99, 102, 241) }):Play()
end))

table.insert(Connections, RadiusInput.FocusLost:Connect(function()
    local val = tonumber(RadiusInput.Text)
    CleanState.Radius = (val and val > 0) and val or CleanConfig.DefaultRadius
    RadiusInput.Text = tostring(CleanState.Radius)
end))

table.insert(Connections, LoopInput.FocusLost:Connect(function()
    local val = tonumber(LoopInput.Text)
    CleanState.LoopInterval = (val and val >= CleanConfig.MinLoopInterval) and val or CleanConfig.DefaultLoop
    LoopInput.Text = tostring(CleanState.LoopInterval)
end))

-- Toggle Plant Button Logic
table.insert(Connections, TogglePlantBtn.Activated:Connect(function()
    isPlantRunning = not isPlantRunning

    if isPlantRunning then
        PlantBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
        })
        TogglePlantBtn.Text = "■  STOP AUTO PLANT (RUNNING)"
        PlantBadgeText.Text = "● ACTIVE"
        PlantBadgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
        PlantStatusBadge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        startPlantingLoop()
        if not SiramState.Running then startSiram() end
    else
        PlantBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
        })
        TogglePlantBtn.Text = "▶  START AUTO PLANT"
        PlantBadgeText.Text = "● IDLE"
        PlantBadgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
        PlantStatusBadge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
        stopPlantingLoop()
        if SiramState.Running then stopSiram() end
    end
end))

-- Toggle Clean Button Logic
table.insert(Connections, ToggleCleanBtn.Activated:Connect(function()
    isCleanRunning = not isCleanRunning

    if isCleanRunning then
        CleanBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
        })
        ToggleCleanBtn.Text = "■  STOP AUTO CLEAN (RUNNING)"
        CleanBadgeText.Text = "● ACTIVE"
        CleanBadgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
        CleanStatusBadge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        if CleanState.AutoKosan and CleanState.DetectNow then
            CleanState.LastDetect = os.clock()
            pcall(CleanState.DetectNow, true)
        end
        startCleaningLoop()
    else
        CleanBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
        })
        ToggleCleanBtn.Text = "▶  START AUTO CLEAN"
        CleanBadgeText.Text = "● IDLE"
        CleanBadgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
        CleanStatusBadge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
        stopCleaningLoop()
    end
end))

-- Toggle Anti-AFK Button Logic
local function toggleAntiAfk()
    isAntiAfkRunning = not isAntiAfkRunning

    if isAntiAfkRunning then
        AfkBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 185, 129))
        })
        ToggleAfkBtn.Text = "■  STOP ANTI AFK (RUNNING)"
        AfkBadgeText.Text = "● ACTIVE"
        AfkBadgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
        AfkStatusBadge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        startAntiAfk()
    else
        AfkBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(225, 29, 72))
        })
        ToggleAfkBtn.Text = "▶  START ANTI AFK"
        AfkBadgeText.Text = "● OFF"
        AfkBadgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
        AfkStatusBadge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
        stopAntiAfk()
    end
end
table.insert(Connections, ToggleAfkBtn.Activated:Connect(toggleAntiAfk))

-- Nyala otomatis saat skrip dimuat
toggleAntiAfk()


-- AUTO LEMPAR JAM: input jeda dan tombol START/STOP
table.insert(Connections, JamDelayInput.FocusLost:Connect(function()
    local value = tonumber(JamDelayInput.Text)
    JamAjaibHub.Config.ThrowDelay = (value and value >= 0 and value <= 30) and value or 0.5
    JamDelayInput.Text = tostring(JamAjaibHub.Config.ThrowDelay)
end))

local function updateJamUI()
    local running = JamAjaibHub.State.Running
    if running then
        ToggleJamBtn.Text = "■  STOP AUTO LEMPAR JAM"
        JamBadgeText.Text = "● ACTIVE"
        JamBadgeText.TextColor3 = Color3.fromRGB(52, 211, 153)
        JamBadge.BackgroundColor3 = Color3.fromRGB(20, 45, 35)
        JamBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 135, 95))
        })
    else
        ToggleJamBtn.Text = "▶  START AUTO LEMPAR JAM"
        JamBadgeText.Text = "● OFF"
        JamBadgeText.TextColor3 = Color3.fromRGB(160, 165, 185)
        JamBadge.BackgroundColor3 = Color3.fromRGB(30, 33, 46)
        JamBtnGrad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 63, 94)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 40, 150))
        })
    end
end

JamAjaibHub.cb.update = function()
    if JamSubStatus and JamSubStatus.Parent then
        local st = JamAjaibHub.State
        JamSubStatus.Text = string.format(
            "%s | Lv10: %d | Tembak: %d | Sukses: %d | Dilewati: %d",
            tostring(st.LastResult),
            st.DetectedLv10,
            st.ShotCount,
            st.SuccessCount,
            st.SkipCount
        )
    end
    if ToggleJamBtn and ToggleJamBtn.Parent then
        updateJamUI()
    end
end

table.insert(Connections, ToggleJamBtn.Activated:Connect(function()
    if JamAjaibHub.State.Running then
        JamAjaibHub.stopWorker()
    else
        JamAjaibHub.State.Running = true
        JamAjaibHub.startWorker()
    end
    updateJamUI()
end))

task.spawn(function()
    while isScriptRunning and JamSubStatus.Parent do
        JamAjaibHub.cb.update()
        task.wait(1)
    end
end)

-- Auto Lempar Jam Ajaib NONAKTIF saat script pertama kali dijalankan.
-- Fitur hanya berjalan setelah tombol ON ditekan oleh pengguna.
JamAjaibHub.State.Running = false
JamAjaibHub.stopWorker()
updateJamUI()

-- ========================================================
-- TRANSPARANSI TETAP 30% (tanpa tombol pengaturan)
-- ========================================================
do
    local GLASS_LEVEL = 0.3

    for _, card in ipairs(_G.IK_GLASS or {}) do
        if card and card.Parent then card.BackgroundTransparency = GLASS_LEVEL end
    end
    MainFrame.BackgroundTransparency = GLASS_LEVEL
    Header.BackgroundTransparency = GLASS_LEVEL
    TabBar.BackgroundTransparency = GLASS_LEVEL
    Footer.BackgroundTransparency = GLASS_LEVEL
    SunsetBg.BackgroundTransparency = GLASS_LEVEL
    BgOverlay.BackgroundTransparency = 0.45 + GLASS_LEVEL * 0.3
end

-- Minimize & Restore Window Animation
local isMinimized = false
table.insert(Connections, MiniBtn.Activated:Connect(function()
    isMinimized = not isMinimized
    local targetHeight = isMinimized and MINI_HEIGHT or WIN_HEIGHT

    TabBar.Visible = not isMinimized
    ContentFrame.Visible = not isMinimized
    Footer.Visible = not isMinimized
    MiniBtn.Text = isMinimized and "+" or "—"

    TweenService:Create(MainFrame, TWEEN_SMOOTH, {
        Size = UDim2.new(0, WIN_WIDTH, 0, targetHeight)
    }):Play()
end))

-- Drag window manual (support mouse & touch di semua executor)
end)()
do
    local dragging = false
    local dragInput, dragStart, startPos

    table.insert(Connections, Header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position

            local endConn
            endConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if endConn then endConn:Disconnect() end
                end
            end)
        end
    end))

    table.insert(Connections, Header.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))

    table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput and dragStart then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))
end

-- Close & Complete Cleanup (robust: GUI langsung ditutup, cleanup aman per fitur)
local shuttingDown = false
local function shutdown()
    if shuttingDown then return end
    shuttingDown = true
    isScriptRunning = false

    -- Tutup GUI segera agar tombol X selalu memberi respons meski ada worker yang macet.
    pcall(function()
        ScreenGui.Enabled = false
        ScreenGui:Destroy()
    end)

    local function safeStop(fn)
        if type(fn) == "function" then
            pcall(fn)
        end
    end

    safeStop(stopPlantingLoop)
    safeStop(stopCleaningLoop)
    safeStop(stopTenantWorker)
    safeStop(stopSpinWatcher)
    safeStop(stopAntiAfk)
    safeStop(JamAjaibHub.stopAll)
    safeStop(function() if GoatDungAuto and GoatDungAuto.stop then GoatDungAuto.stop() end end)
    safeStop(function() if TernakHub and TernakHub.stopAll then TernakHub.stopAll() end end)
    safeStop(function() if BlindboxHub and BlindboxHub.stopAll then BlindboxHub.stopAll() end end)
    safeStop(function() if stopSiram then stopSiram() end end)

    for _, conn in ipairs(Connections) do
        if conn and conn.Disconnect then
            pcall(function() conn:Disconnect() end)
        end
    end
    table.clear(Connections)
end

-- MouseButton1Click + Activated untuk kompatibilitas mouse, touch, dan executor.
CloseBtn.MouseButton1Click:Connect(shutdown)
CloseBtn.Activated:Connect(shutdown)

do
    local genv = (typeof(getgenv) == "function" and getgenv()) or _G
    genv.__IndoKostShutdown = shutdown
end
