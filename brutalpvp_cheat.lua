-- Some executors sandbox getgenv/loadstring. If either is missing the script
-- used to die on line one ("nothing happens" on inject). Provide harmless
-- fallbacks so startup can continue.
if type(getgenv) ~= "function" then
    pcall(function() getgenv = function() return _G end end)
end
if type(loadstring) ~= "function" and type(load) == "function" then
    pcall(function() loadstring = load end)
end

local resolvedCaches = { texture = {}, aura = {}, hitfx = {}, killaura = {} }

-- Safe environment accessor. If the executor exposes a broken/absent getgenv,
-- fall back to _G so startup never dies on the very first line.
resolvedCaches.getenv = function()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then return env end
    end
    return _G
end

-- Verbose startup console. Every stage prints as it completes so a failed
-- load is obvious instead of showing one generic marker.
resolvedCaches.loadStep = 0
function resolvedCaches.loadLog(message)
    resolvedCaches.loadStep = resolvedCaches.loadStep + 1
end

-- Executors and games expose very different HTTP helpers, and some games block
-- game:HttpGet outright. When that happened the library fetch returned nil and
-- the script died before building the menu ("nothing happens"). Probe every
-- common entry point, cache the first that works, and return a string or nil.
resolvedCaches.httpGet = (function()
    local cached
    local function bodyOf(resp)
        if type(resp) == "string" then return resp end
        if type(resp) == "table" then
            return resp.Body or resp.body or resp.data
        end
        return nil
    end
    local function viaGame(method)
        return function(url)
            local fn = game[method]
            if type(fn) ~= "function" then return nil end
            -- Different executors implement this as a method (self=game) or a
            -- plain function (url only). Try both before giving up.
            local ok, res = pcall(fn, game, url)
            if ok then
                local body = bodyOf(res)
                if body then return body end
            end
            local ok2, res2 = pcall(fn, url)
            if ok2 then return bodyOf(res2) end
            return nil
        end
    end
    local candidates = {
        viaGame("HttpGet"),
        viaGame("HttpGetAsync"),
        function(url)
            if type(request) ~= "function" then return nil end
            local ok, res = pcall(request, { Url = url, Method = "GET" })
            if ok then return bodyOf(res) end
            return nil
        end,
        function(url)
            if type(http_request) ~= "function" then return nil end
            local ok, res = pcall(http_request, { Url = url, Method = "GET" })
            if ok then return bodyOf(res) end
            return nil
        end,
        function(url)
            local req = (syn and syn.request) or (fluxus and fluxus.request)
                or (http and http.request) or (krnl and krnl.request)
            if type(req) ~= "function" then return nil end
            local ok, res = pcall(req, { Url = url, Method = "GET" })
            if ok then return bodyOf(res) end
            return nil
        end,
        function(url)
            if http and type(http.get) == "function" then
                local ok, res = pcall(http.get, url)
                if ok then return bodyOf(res) end
            end
            return nil
        end,
    }
    return function(url)
        if cached then
            local ok, res = pcall(cached, url)
            if ok and type(res) == "string" and #res > 0 then return res end
        end
        for _, fn in ipairs(candidates) do
            local ok, res = pcall(fn, url)
            if ok and type(res) == "string" and #res > 0 then
                cached = fn
                return res
            end
        end
        return nil
    end
end)()

-- Cache fetched library sources in the executor workspace. If a game blocks
-- HTTP, a source that loaded successfully before can still be reused instead
-- of losing the menu. Re-fetched sources overwrite the cache.
resolvedCaches.fetchSource = function(cacheName, url)
    local cachePath = "scammerhook_" .. tostring(cacheName) .. ".lua"
    local function compiles(s)
        if type(loadstring) ~= "function" then return true end
        local ok, chunk = pcall(loadstring, s)
        return ok and chunk ~= nil
    end
    if type(isfile) == "function" and type(readfile) == "function" then
        local ok, cached = pcall(function()
            if isfile(cachePath) then return readfile(cachePath) end
        end)
        if ok and type(cached) == "string" and #cached > 100 and compiles(cached) then
            return cached
        elseif ok and type(cached) == "string" and #cached > 100 then
            -- Corrupt or decoy cache (HTML error page): drop it and re-fetch.
            if type(delfile) == "function" then pcall(delfile, cachePath) end
        end
    end
    local src = resolvedCaches.httpGet(url)
    if type(src) == "string" and #src > 100 and compiles(src) then
        if type(writefile) == "function" then
            pcall(writefile, cachePath, src)
        end
        return src
    end
    return nil
end

-- If both menu libraries fail to load there is nothing to build the menu with.
-- Show a small on-screen notice (PlayerGui, which is always writable) instead
-- of failing completely silently.
resolvedCaches.showFatal = function(message)
    pcall(function()
        local plr = game:GetService("Players").LocalPlayer
        local parent = plr and plr:FindFirstChildOfClass("PlayerGui")
        if not parent then return end
        local gui = Instance.new("ScreenGui")
        gui.Name = "scammerhook_error"
        gui.ResetOnSpawn = false
        gui.DisplayOrder = 1000
        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromOffset(460, 76)
        label.Position = UDim2.fromOffset(20, 20)
        label.BackgroundColor3 = Color3.fromRGB(30, 0, 0)
        label.BackgroundTransparency = 0.1
        label.BorderSizePixel = 0
        label.TextColor3 = Color3.fromRGB(255, 90, 90)
        label.TextWrapped = true
        label.Font = Enum.Font.Code
        label.TextSize = 14
        label.Text = "scammerhook: " .. tostring(message)
        label.Parent = gui
        gui.Parent = parent
    end)
end

resolvedCaches.loadLog("unloading previous instance (if any)")

if resolvedCaches.getenv().BrutalPvP_Unload then
    pcall(resolvedCaches.getenv().BrutalPvP_Unload)
end

-- Detect touch devices before Linoria loads so the library source can be
-- patched for touch input. Small touchscreen hybrids are treated as mobile too.
resolvedCaches.isMobile = false
pcall(function()
    local uis = game:GetService("UserInputService")
    local vp = workspace.CurrentCamera.ViewportSize
    resolvedCaches.isMobile = uis.TouchEnabled
        and (not uis.MouseEnabled or vp.X < 900)
end)
resolvedCaches.loadLog("input mode: " .. (resolvedCaches.isMobile and "touch/mobile" or "mouse/keyboard"))

-- Linoria only listens for MouseButton1 and Mouse.X/Y. On Android/iOS that
-- means every tap is ignored. Rewrite those checks in the fetched source
-- before loadstring, then inject touch-state helpers at the top of the chunk.
resolvedCaches.loadLibrarySource = function()
    local src = resolvedCaches.fetchSource("linoria", "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/Library.lua")
    if type(src) ~= "string" then return src end

    -- Linoria's AbsoluteContentSize handlers set the very size that fires the
    -- signal. On some executors that recurses immediately and produces
    -- "C stack overflow" during startup. Plain-string replacement avoids Lua
    -- pattern escaping, and the weak-key table never touches Instance fields.
    local function replaceOnce(text, old, new)
        local a, b = string.find(text, old, 1, true)
        if not a then return text end
        return string.sub(text, 1, a - 1) .. new .. string.sub(text, b + 1)
    end

    src = replaceOnce(src, "local Library = {",
        "local TND_LayoutBusy = setmetatable({}, { __mode = 'k' })\nlocal Library = {")

    -- The same function is also called directly via task.spawn, so guard the
    -- body itself; otherwise that entry path bypasses the signal guard below.
    src = replaceOnce(src,
        [[local function updateMenuSize()
                local menuWidth = 60
                for i, label in next, ContextMenu.Inner:GetChildren() do
                    if label:IsA('TextLabel') then
                        menuWidth = math.max(menuWidth, label.TextBounds.X)
                    end
                end

                ContextMenu.Container.Size = UDim2.fromOffset(
                    menuWidth + 8,
                    ContextMenu.Inner.Layout.AbsoluteContentSize.Y + 4
                )
            end]],
        [[local function updateMenuSize()
                if TND_LayoutBusy.ContextMenuUpdate then return end
                TND_LayoutBusy.ContextMenuUpdate = true
                local menuWidth = 60
                for i, label in next, ContextMenu.Inner:GetChildren() do
                    if label:IsA('TextLabel') then
                        menuWidth = math.max(menuWidth, label.TextBounds.X)
                    end
                end

                ContextMenu.Container.Size = UDim2.fromOffset(
                    menuWidth + 8,
                    ContextMenu.Inner.Layout.AbsoluteContentSize.Y + 4
                )
                TND_LayoutBusy.ContextMenuUpdate = false
            end]])

    src = replaceOnce(src,
        "ContextMenu.Inner.Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(updateMenuSize)",
        [[ContextMenu.Inner.Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
                if TND_LayoutBusy[ContextMenu] then return end
                TND_LayoutBusy[ContextMenu] = true
                updateMenuSize()
                TND_LayoutBusy[ContextMenu] = false
            end)]])

    src = replaceOnce(src,
        [[Side:WaitForChild('UIListLayout'):GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
                Side.CanvasSize = UDim2.fromOffset(0, Side.UIListLayout.AbsoluteContentSize.Y);
            end);]],
        [[Side:WaitForChild('UIListLayout'):GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
                if TND_LayoutBusy[Side] then return end
                TND_LayoutBusy[Side] = true
                Side.CanvasSize = UDim2.fromOffset(0, Side.UIListLayout.AbsoluteContentSize.Y)
                TND_LayoutBusy[Side] = false
            end);]])

    -- Expose Linoria's private toggle state so combat features can stand down
    -- while the menu is open. Window.Holder.Visible lags during the fade-out.
    src = replaceOnce(src, "    local Toggled = false;",
        "    local Toggled = false;\n    Library.IsOpen = function() return Toggled end;")

    -- Some games protect CoreGui, so the unguarded `ScreenGui.Parent = CoreGui`
    -- throws and the fallback menu never injects. Prefer the executor's hidden
    -- UI, then CoreGui, then PlayerGui.
    src = replaceOnce(src, "ProtectGui(ScreenGui);", "pcall(ProtectGui, ScreenGui);")
    src = replaceOnce(src, "ScreenGui.Parent = CoreGui;", [[do
        local __tnd_parent = nil
        pcall(function()
            if type(gethui) == "function" then __tnd_parent = gethui() end
        end)
        if not __tnd_parent then
            local okCg, cg = pcall(function() return CoreGui end)
            if okCg then __tnd_parent = cg end
        end
        local __tnd_ok = false
        if __tnd_parent then
            __tnd_ok = pcall(function() ScreenGui.Parent = __tnd_parent end)
        end
        if not __tnd_ok then
            pcall(function()
                ScreenGui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
            end)
        end
    end;]])

    if not resolvedCaches.isMobile then return src end

    src = string.gsub(src, "Input%.UserInputType == Enum%.UserInputType%.MouseButton1", "isClickInput(Input)")
    src = string.gsub(src, "Input%.UserInputType ~= Enum%.UserInputType%.MouseButton1", "not isClickInput(Input)")
    src = string.gsub(src, "InputService:IsMouseButtonPressed%(Enum%.UserInputType%.MouseButton1%)", "isClickHeld()")
    src = string.gsub(src, "Mouse%.X", "pointerPos().X")
    src = string.gsub(src, "Mouse%.Y", "pointerPos().Y")
    -- Linoria draws a fake triangle cursor while the menu is open. On touch
    -- devices that triangle just sits on the screen, so replace it with a
    -- no-op drawing object and stop hiding the system cursor.
    src = string.gsub(src, "Drawing%.new%('Triangle'%)", "fakeDrawing()")
    src = string.gsub(src, "InputService%.MouseIconEnabled = false;", "-- touch UI: leave cursor state alone")

    -- Dropdowns were closing instantly on touch: the global "clicked outside"
    -- handler treated the same tap that opened the list as an outside click.
    src = string.gsub(src,
        "local AbsPos, AbsSize = ListOuter%.AbsolutePosition, ListOuter%.AbsoluteSize;",
        "if Input.UserInputType == Enum.UserInputType.Touch then return end;\n                local AbsPos, AbsSize = ListOuter.AbsolutePosition, ListOuter.AbsoluteSize;", 1)

    -- Use real absolute size so dropdown lists line up with the scaled menu.
    src = string.gsub(src,
        "DropdownOuter%.AbsolutePosition%.Y %+ DropdownOuter%.Size%.Y%.Offset %+ 1",
        "DropdownOuter.AbsolutePosition.Y + DropdownOuter.AbsoluteSize.Y + 1", 1)

    -- Make dropdown option labels receive touch input directly.
    src = string.gsub(src,
        "local ButtonLabel = Library:CreateLabel%(%{%s*Active = false;%s*Size = UDim2%.new%(1, %-6, 1, 0%);%s*Position = UDim2%.new%(0, 6, 0, 0%);%s*TextSize = 14;%s*Text = Value;",
        "local ButtonLabel = Library:CreateLabel({\n                    Active = true;\n                    Size = UDim2.new(1, -6, 1, 0);\n                    Position = UDim2.new(0, 6, 0, 0);\n                    TextSize = 14;\n                    Text = Value;", 1)

    -- Register every Linoria ScrollingFrame with the global touch-scroll
    -- manager injected below. Per-frame InputBegan is unreliable on mobile
    -- because a finger usually lands on an Active child button/label.
    local scrollPatch = [[
    if _Instance:IsA('ScrollingFrame') then
        _Instance.Active = true;
        -- Native Roblox scrolling works on touch and is far more reliable than
        -- rewriting CanvasPosition ourselves. The custom handler below is now
        -- only for dragging the visible thumb along the right edge.
        _Instance.ScrollingEnabled = true;
        local parent = _Instance.Parent;
        if parent then
            local bar = Instance.new('Frame');
            bar.Name = 'TNDScrollBar';
            bar.BackgroundColor3 = Library.AccentColor or Color3.fromRGB(0, 85, 255);
            bar.BorderSizePixel = 0;
            bar.ZIndex = (_Instance.ZIndex or 1) + 1;
            bar.Active = false;
            bar.Selectable = false;
            bar.Visible = false;
            bar.Parent = parent;
            if Library.AddToRegistry then
                pcall(function() Library:AddToRegistry(bar, { BackgroundColor3 = 'AccentColor' }) end);
            end;
            local p, s = _Instance.Position, _Instance.Size;
            if attachScrollBar then
                attachScrollBar(_Instance, bar, UDim2.new(
                    p.X.Scale + s.X.Scale, p.X.Offset + s.X.Offset - 6,
                    p.Y.Scale, p.Y.Offset + 2
                ));
            end;
        end;
        if registerTouchScroll then registerTouchScroll(_Instance) end;
    end;
]]
    src = string.gsub(src,
        "    return _Instance;\nend;\n\nfunction Library:ApplyTextStroke",
        scrollPatch .. "    return _Instance;\nend;\n\nfunction Library:ApplyTextStroke", 1)

    -- Linoria's MakeDraggable is mouse-only. Replace it before CreateWindow is
    -- called with a version that handles Touch as well as MouseButton1 and
    -- divides finger movement by the mobile UIScale.
    local dragPatch = [[
function Library:MakeDraggable(Instance, Cutoff)
    Instance.Active = true

    Instance.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 then
            local ObjPos = Vector2.new(
                Mouse.X - Instance.AbsolutePosition.X,
                Mouse.Y - Instance.AbsolutePosition.Y
            )

            if ObjPos.Y > (Cutoff or 40) then
                return
            end

            while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
                Instance.Position = UDim2.new(
                    0,
                    Mouse.X - ObjPos.X + (Instance.Size.X.Offset * Instance.AnchorPoint.X),
                    0,
                    Mouse.Y - ObjPos.Y + (Instance.Size.Y.Offset * Instance.AnchorPoint.Y)
                )

                RenderStepped:Wait()
            end
        elseif Input.UserInputType == Enum.UserInputType.Touch then
            local pointer = Input.Position or Vector2.new(0, 0)

            local scale = 1
            pcall(function()
                local s = Instance:FindFirstChildOfClass("UIScale")
                if s then scale = s.Scale or 1 end
            end)
            if scale <= 0 then scale = 1 end

            -- Cutoff is in unscaled menu units; convert to screen pixels and
            -- give fingers a bigger target than a mouse cursor.
            local cutoff = (Cutoff or 25) * scale * 1.8
            if pointer.Y - Instance.AbsolutePosition.Y > cutoff then
                return
            end

            local dragStart = Vector2.new(pointer.X, pointer.Y)
            local startPos = Instance.Position
            local activeInput = Input

            local function apply(newPos)
                local dx = (newPos.X - dragStart.X) / scale
                local dy = (newPos.Y - dragStart.Y) / scale
                Instance.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + dx,
                    startPos.Y.Scale, startPos.Y.Offset + dy
                )
            end

            local changedConn, endedConn
            pcall(function()
                changedConn = Input.Changed:Connect(function(prop)
                    if prop == "Position" then apply(Input.Position) end
                end)
                endedConn = Input.Ended:Connect(function() activeInput = nil end)
            end)

            while activeInput and Input.UserInputState ~= Enum.UserInputState.End do
                RenderStepped:Wait()
                if activeInput then apply(Input.Position) end
            end

            pcall(function() if changedConn then changedConn:Disconnect() end end)
            pcall(function() if endedConn then endedConn:Disconnect() end end)
        end
    end)
end

]]
    src = string.gsub(src, "function Library:CreateWindow", dragPatch .. "\nfunction Library:CreateWindow", 1)

    local patch = [[
    local touchHeld = false
    local touchInput = nil
    local touchPoint = Vector2.new(0, 0)
    InputService.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.Touch then
            touchHeld = true
            touchInput = Input
            touchPoint = Vector2.new(Input.Position.X, Input.Position.Y)
        end
    end)
    InputService.InputChanged:Connect(function(Input)
        if touchHeld and Input == touchInput and Input.UserInputType == Enum.UserInputType.Touch then
            touchPoint = Vector2.new(Input.Position.X, Input.Position.Y)
        end
    end)
    InputService.InputEnded:Connect(function(Input)
        if Input == touchInput then
            touchHeld = false
            touchInput = nil
        end
    end)
    InputService.TouchEnded:Connect(function()
        touchHeld = false
        touchInput = nil
    end)
    -- TouchMoved is the reliable way to follow a finger while dragging.
    -- InputChanged sometimes hands back a different InputObject each frame.
    InputService.TouchMoved:Connect(function(touch)
        if touchHeld then
            touchPoint = Vector2.new(touch.Position.X, touch.Position.Y)
        end
    end)
    -- No-op object used in place of Linoria's Drawing cursor on mobile.
    local function fakeDrawing()
        return setmetatable({}, { __index = function() return function() end end })
    end
    local function isClickInput(Input)
        if Input.UserInputType == Enum.UserInputType.Touch then return true end
        return Input.UserInputType == Enum.UserInputType.MouseButton1 and not touchHeld
    end
    local function isClickHeld()
        return touchHeld or InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
    end
    local function pointerPos()
        if touchHeld then return touchPoint end
        local ok, pos = pcall(function() return InputService:GetMouseLocation() end)
        if ok and pos then return pos end
        return Vector2.new(Mouse.X, Mouse.Y)
    end

    -- Global touch scroll manager. Linoria's scrolling frames contain Active
    -- child controls, so per-frame InputBegan often never fires. Hit-test the
    -- touch point against registered frames and drive CanvasPosition directly.
    local touchScrolls = {}
    local scrollBars = setmetatable({}, { __mode = 'k' })
    local activeScroll = nil

    -- Each ScrollingFrame gets a thin visual thumb parented beside it. The
    -- thumb is kept out of the ScrollingFrame itself so Linoria's UIListLayout
    -- and dropdown rebuilds never treat it as a content item.
    local function attachScrollBar(inst, bar, base)
        scrollBars[inst] = { bar = bar, base = base }
    end

    local function getScrollScale(inst)
        local node = inst
        while node do
            local s = node:FindFirstChildOfClass('UIScale')
            if s then return s.Scale or 1 end
            node = node.Parent
        end
        return 1
    end

    local function scrollVisible(inst)
        local node = inst
        while node and node ~= game do
            if node.Visible == false then return false end
            node = node.Parent
        end
        return true
    end

    local function scrollDepth(inst)
        local d = 0
        local node = inst.Parent
        while node do
            d = d + 1
            node = node.Parent
        end
        return d
    end

    local function scrollContains(inst, pt)
        local ok, inside = pcall(function()
            local ap = inst.AbsolutePosition
            local as = inst.AbsoluteSize
            return pt.X >= ap.X and pt.X <= ap.X + as.X
                and pt.Y >= ap.Y and pt.Y <= ap.Y + as.Y
        end)
        return ok and inside == true
    end

    local function scrollMaxY(inst)
        local sc = getScrollScale(inst)
        if sc <= 0 then sc = 1 end
        local visible = inst.AbsoluteSize.Y / sc
        local canvasY = inst.CanvasSize.Y.Offset
        if inst.CanvasSize.Y.Scale ~= 0 then
            local parent = inst.Parent
            local parentH = parent and parent.AbsoluteSize.Y or inst.AbsoluteSize.Y
            canvasY = canvasY + (inst.CanvasSize.Y.Scale * parentH)
        end
        return math.max(0, canvasY - visible)
    end

    local function updateScrollBars()
        for frame, data in next, scrollBars do
            local bar = data.bar
            if not frame or not frame.Parent or not bar or not bar.Parent then
                if bar then pcall(function() bar:Destroy() end) end
                scrollBars[frame] = nil
            else
                local maxY = scrollMaxY(frame)
                local sc = getScrollScale(frame)
                if sc <= 0 then sc = 1 end
                local localH = frame.AbsoluteSize.Y / sc
                if not scrollVisible(frame) or maxY <= 1 or localH <= 1 then
                    bar.Visible = false
                else
                    local canvasY = maxY + localH
                    local thumbH = math.clamp((localH * localH) / canvasY, 18, localH)
                    local travel = math.max(0, localH - thumbH)
                    local progress = math.clamp(frame.CanvasPosition.Y / maxY, 0, 1)
                    local y = progress * travel
                    local base = data.base
                    bar.Size = UDim2.new(0, 4, 0, thumbH)
                    bar.Position = UDim2.new(
                        base.X.Scale, base.X.Offset,
                        base.Y.Scale, base.Y.Offset + y
                    )
                    bar.Visible = true
                end
            end
        end
    end

    local function registerTouchScroll(inst)
        for _, old in ipairs(touchScrolls) do
            if old == inst then return end
        end
        table.insert(touchScrolls, inst)
    end

    -- Native scrolling now handles swipes anywhere in the frame. This handler
    -- only starts when the finger lands on the right-edge track, so the visible
    -- thumb can also be dragged directly without double-scrolling the content.
    local function beginTouchScroll(pt, input)
        local best, bestData, bestDepth = nil, nil, -1
        for frame, data in next, scrollBars do
            if frame.Parent and scrollVisible(frame) and scrollMaxY(frame) > 1 then
                local ok, onTrack = pcall(function()
                    local ap = frame.AbsolutePosition
                    local as = frame.AbsoluteSize
                    return pt.X >= ap.X + as.X - 20 and pt.X <= ap.X + as.X + 4
                        and pt.Y >= ap.Y and pt.Y <= ap.Y + as.Y
                end)
                if ok and onTrack then
                    local d = scrollDepth(frame)
                    if d > bestDepth then
                        best, bestData, bestDepth = frame, data, d
                    end
                end
            end
        end
        if not best then return end
        local sc = getScrollScale(best)
        if sc <= 0 then sc = 1 end
        activeScroll = {
            input = input,
            frame = best,
            data = bestData,
            start = pt,
            scale = sc,
        }
    end

    local function moveTouchScroll(pt, input)
        if not activeScroll then return end
        local frame = activeScroll.frame
        if not frame or not frame.Parent then
            activeScroll = nil
            return
        end
        local maxY = scrollMaxY(frame)
        if maxY <= 1 then
            activeScroll = nil
            return
        end
        local bar = activeScroll.data and activeScroll.data.bar
        local trackY = frame.AbsolutePosition.Y
        local trackH = frame.AbsoluteSize.Y
        local thumbH = (bar and bar.Visible and bar.AbsoluteSize.Y) or 18
        local usable = math.max(1, trackH - thumbH)
        local progress = math.clamp((pt.Y - trackY - thumbH * 0.5) / usable, 0, 1)
        frame.CanvasPosition = Vector2.new(frame.CanvasPosition.X, progress * maxY)
    end

    local function endTouchScroll(input)
        if not activeScroll then return end
        if input and activeScroll.input and input ~= activeScroll.input then return end
        activeScroll = nil
    end

    InputService.InputBegan:Connect(function(Input)
        if Input.UserInputType ~= Enum.UserInputType.Touch then return end
        beginTouchScroll(Vector2.new(Input.Position.X, Input.Position.Y), Input)
    end)
    InputService.TouchMoved:Connect(function(touch)
        moveTouchScroll(Vector2.new(touch.Position.X, touch.Position.Y), touch)
    end)
    InputService.InputChanged:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.Touch then
            moveTouchScroll(Vector2.new(Input.Position.X, Input.Position.Y), Input)
        end
    end)
    InputService.InputEnded:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.Touch then endTouchScroll(Input) end
    end)
    InputService.TouchEnded:Connect(function()
        activeScroll = nil
    end)
    local RunServiceForScroll = game:GetService('RunService')
    -- AbsoluteSize/Visible reads force UI layout flushes. Refresh the thumb
    -- at ~12 Hz and only while the menu is open instead of every frame.
    local lastScrollRefresh = 0
    RunServiceForScroll.RenderStepped:Connect(function()
        if Library.IsOpen and not Library.IsOpen() then return end
        local now = tick()
        if now - lastScrollRefresh < 0.08 then return end
        lastScrollRefresh = now
        updateScrollBars()
    end)
]]
    local marker = "local InputService = game:GetService('UserInputService');"
    local idx = string.find(src, marker, 1, true)
    if idx then
        src = string.sub(src, 1, idx + #marker - 1) .. "\n" .. patch .. string.sub(src, idx + #marker)
    end
    return src
end

-- ============================================================
-- Menu backend: Kiwisense ("scammerhook.lmao") with Linoria fallback
-- ============================================================
resolvedCaches.usingKiwisense = false

resolvedCaches.buildKiwisenseAdapter = function(K)
    local A = {}
    local ready = {}
    local windowRef = nil

    -- Kiwisense defaults every tab/section to the same icon asset, which made
    -- the whole menu look like a wall of identical squares. These are verified
    -- Creator Store image assets from Kiwisense's own example; tabs get a
    -- deliberate icon and sections get a stable per-name icon from the pool.
    local ICONS = {
        "111178525804834", "115907015044719", "136623465713368",
        "109463522861706", "137300573942266", "111386589037485",
        "126028986879491", "103174889897193", "135799335731002",
        "96491224522405", "103863157706913", "137623872962804",
        "116339777575852", "97118059177470", "93007870315593",
        "130045183204879",
    }
    local TAB_ICONS = {
        Visuals   = "115907015044719",
        Effects   = "135799335731002",
        Cosmetics = "103863157706913",
        Combat    = "111386589037485",
        Movement  = "109463522861706",
        Misc      = "136623465713368",
        World     = "137623872962804",
        NPC       = "130045183204879",
        Config    = "137300573942266",
    }
    local function iconForName(name)
        if TAB_ICONS[name] then return TAB_ICONS[name] end
        local sum = #tostring(name or "?")
        for i = 1, #tostring(name or "?") do
            sum = sum + string.byte(tostring(name), i)
        end
        return ICONS[(sum % #ICONS) + 1]
    end

    local function optTable()
        local env = resolvedCaches.getenv()
        env.Options = env.Options or {}
        return env.Options
    end

    local function gate(flag, cb)
        return function(...)
            if not ready[flag] then return end
            if cb then cb(...) end
        end
    end

    local function finish(flag)
        -- The script reads `Options[flag]`, which Kiwisense points at the inner
        -- component. Add the Linoria-style aliases there too.
        local opt = optTable()[flag]
        if opt then
            if type(opt.SetVisibility) == "function" and type(opt.SetVisible) ~= "function" then
                opt.SetVisible = function(self, v) pcall(function() self:SetVisibility(v) end) end
            end
            if type(opt.Set) == "function" and type(opt.SetValue) ~= "function" then
                opt.SetValue = function(self, v) pcall(function() self:Set(v) end) end
            end
            if type(opt.AddOption) == "function" and type(opt.SetValues) ~= "function" then
                opt.SetValues = function(self, list)
                    local names = {}
                    for name in pairs(self.Options or {}) do names[#names + 1] = name end
                    for _, name in ipairs(names) do pcall(function() self:RemoveOption(name) end) end
                    for _, name in ipairs(list or {}) do pcall(function() self:AddOption(name) end) end
                end
            end
        end
        ready[flag] = true
    end

    local function keyNameFrom(value)
        if type(value) ~= "string" then return nil end
        local s = value
        s = string.gsub(s, "^Enum%.KeyCode%.", "")
        s = string.gsub(s, "^Enum%.UserInputType%.", "")
        if s == "MouseButton1" then return "MB1" end
        if s == "MouseButton2" then return "MB2" end
        if s == "Backspace" or s == "" then return "None" end
        return s
    end

    local function toEnum(value)
        if typeof and typeof(value) == "EnumItem" then return value end
        if value == "MB1" then return Enum.UserInputType.MouseButton1 end
        if value == "MB2" then return Enum.UserInputType.MouseButton2 end
        if value == nil or value == "None" then return Enum.KeyCode.Backspace end
        local ok, item = pcall(function() return Enum.KeyCode[value] end)
        if ok and item then return item end
        return Enum.KeyCode.RightShift
    end

    A.keyName = function(_, el) return el and keyNameFrom(el.Key) end

    -- ------------------------------------------------------------
    -- Linoria-compatibility layer for the custom HUD panels.
    -- The Target Info / Fake Lag cards were written against Linoria's
    -- instance helpers, but Kiwisense has no equivalent. These wrappers
    -- create real instances and register them with the Kiwisense theme
    -- so K:ChangeTheme updates them live.
    -- ------------------------------------------------------------
    local THEME_ALIASES = {
        BackgroundColor = "Background",
        MainColor       = "Inline",
        OutlineColor    = "Border",
        AccentColor     = "Accent",
        FontColor       = "Text",
        ImageColor      = "Image",
        ElementColor    = "Element",
    }
    local registry, registryMap = {}, {}
    A.Registry = registry
    A.RegistryMap = registryMap

    local hudGui = nil
    local function ensureHudGui()
        if hudGui and hudGui.Parent then return hudGui end
        local gui = Instance.new("ScreenGui")
        gui.Name = "scammerhook_hud"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        -- Below the menu (DisplayOrder 2), so the menu always draws on top.
        gui.DisplayOrder = 1
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
        local function tryParent(parent)
            if not parent then return false end
            local ok = pcall(function() gui.Parent = parent end)
            return ok and gui.Parent == parent
        end
        local attached = false
        -- Match the menu's own container first. Kiwisense puts its holder in
        -- CoreGui, which is also the most reliable place for the HUD.
        pcall(function()
            local holder = K.Holder and K.Holder.Instance
            if holder and holder.Parent then attached = tryParent(holder.Parent) end
        end)
        if not attached then
            pcall(function() if gethui then attached = tryParent(gethui()) end end)
        end
        if not attached then
            pcall(function() attached = tryParent(game:GetService("CoreGui")) end)
        end
        if not attached then
            pcall(function()
                local plr = game:GetService("Players").LocalPlayer
                if plr then attached = tryParent(plr:FindFirstChildOfClass("PlayerGui")) end
            end)
        end
        hudGui = gui
        resolvedCaches.hudScreenGui = gui
        return gui
    end

    function A:Create(Class, Properties)
        local inst = Class
        if type(Class) == "string" then inst = Instance.new(Class) end
        if not inst then return nil end
        for Property, Value in pairs(Properties or {}) do
            pcall(function() inst[Property] = Value end)
        end
        return inst
    end

    local function applyThemeProperty(instance, property, colorKey)
        if type(colorKey) == "function" then
            pcall(function() instance[property] = colorKey() end)
            return colorKey
        end
        local themeKey = THEME_ALIASES[colorKey] or colorKey
        local color = K.Theme and K.Theme[themeKey]
        if color then pcall(function() instance[property] = color end) end
        return themeKey
    end

    function A:AddToRegistry(Instance, Properties, IsHud)
        if not Instance then return end
        local themeProps = {}
        for Property, ColorKey in pairs(Properties or {}) do
            themeProps[Property] = applyThemeProperty(Instance, Property, ColorKey)
        end
        local Data = {
            Instance = Instance,
            Properties = themeProps,
            IsHud = IsHud and true or false,
        }
        registry[#registry + 1] = Data
        registryMap[Instance] = Data
        if next(themeProps) and type(K.AddToTheme) == "function" then
            -- Kiwisense unwraps `.Instance`, so hand it a wrapper rather than
            -- the raw Instance (indexing unknown properties on an Instance
            -- raises in Roblox).
            pcall(function() K:AddToTheme({ Instance = Instance }, themeProps) end)
        end
        return Data
    end

    function A:RemoveFromRegistry(Instance)
        local Data = registryMap[Instance]
        if not Data then return end
        for i = #registry, 1, -1 do
            if registry[i] == Data then table.remove(registry, i) end
        end
        registryMap[Instance] = nil
        if K.ThemeItems then
            for i = #K.ThemeItems, 1, -1 do
                local item = K.ThemeItems[i]
                if item.Item == Instance then table.remove(K.ThemeItems, i) end
            end
        end
        if K.ThemeMap then K.ThemeMap[Instance] = nil end
    end

    function A:ChangeItemTheme(Instance, Properties)
        if not Instance then return end
        local themeProps = {}
        for Property, ColorKey in pairs(Properties or {}) do
            themeProps[Property] = applyThemeProperty(Instance, Property, ColorKey)
        end
        local Data = registryMap[Instance]
        if Data then Data.Properties = themeProps end
        if not (K.ThemeMap and K.ThemeMap[Instance]) then
            if type(K.AddToTheme) == "function" then
                pcall(function() K:AddToTheme({ Instance = Instance }, themeProps) end)
            end
        elseif type(K.ChangeItemTheme) == "function" then
            pcall(function() K:ChangeItemTheme({ Instance = Instance }, themeProps) end)
        end
    end

    function A:CreateLabel(Properties, IsHud)
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        if K.Font then
            pcall(function() label.FontFace = K.Font end)
        else
            pcall(function() label.Font = Enum.Font.Gotham end)
        end
        label.TextColor3 = (K.Theme and K.Theme.Text) or Color3.new(1, 1, 1)
        label.TextSize = 16
        label.TextStrokeTransparency = 0
        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.new(0, 0, 0)
        stroke.Thickness = 1
        stroke.LineJoinMode = Enum.LineJoinMode.Miter
        stroke.Parent = label
        for Property, Value in pairs(Properties or {}) do
            pcall(function() label[Property] = Value end)
        end
        self:AddToRegistry(label, { TextColor3 = "FontColor" }, IsHud)
        return label
    end

    function A:Notify(text, duration)
        pcall(function()
            K:Notification({
                Name = "scammerhook.lmao",
                Description = tostring(text),
                Duration = duration or 3,
            })
        end)
    end

    function A:IsOpen()
        return (windowRef and windowRef.IsOpen) and true or false
    end

    function A:Toggle()
        if windowRef then
            pcall(function() windowRef:SetOpen(not windowRef.IsOpen) end)
        end
    end
    A.ToggleUI = A.Toggle

    function A:SetWatermarkVisibility(Visible)
        if resolvedCaches.applyWatermarkVisibility then
            resolvedCaches.applyWatermarkVisibility(Visible)
        end
    end

    function A:Unload()
        pcall(function() K:Unload() end)
    end

    function A:GetConfig() return K:GetConfig() end
    function A:LoadConfig(config) return K:LoadConfig(config) end

    local function makeSection(page, name, side)
        local sec = page:Section({ Name = name, Side = side, Icon = iconForName(name) })
        local gb = { _sec = sec }

        function gb:AddToggle(flag, o)
            o = o or {}
            local el = sec:Toggle({
                Name = o.Text or o.Name or flag,
                Default = o.Default and true or false,
                Flag = flag,
                Callback = gate(flag, o.Callback),
            })
            el.SetVisible = function(self, v) pcall(function() self:SetVisibility(v) end) end
            el.GetValue = function(self) return self:Get() end
            finish(flag)
            return el
        end

        function gb:AddSlider(flag, o)
            o = o or {}
            -- Linoria's `Rounding` is the number of decimal places, while
            -- Kiwisense's `Decimals` is the size of one step. Passing 0 straight
            -- through made Library:Round divide by zero (NaN), which froze
            -- every integer slider at zero. Convert here and never pass 0.
            local places = tonumber(o.Rounding) or 0
            local step = 1
            if places >= 1 then step = 10 ^ -places end
            local el = sec:Slider({
                Name = o.Text or o.Name or flag,
                Min = o.Min or 0,
                Max = o.Max or 100,
                Default = o.Default or 0,
                Decimals = step,
                Suffix = o.Suffix or "",
                Flag = flag,
                Callback = gate(flag, o.Callback),
            })
            el.SetVisible = function(self, v) pcall(function() self:SetVisibility(v) end) end
            el.SetValue = function(self, v) pcall(function() self:Set(v) end) end
            finish(flag)
            return el
        end

        function gb:AddDropdown(flag, o)
            o = o or {}
            local items = o.Values or {}
            local default = o.Default
            if type(default) == "number" then default = items[default] end
            if default == nil then default = items[1] end
            local el = sec:Dropdown({
                Name = o.Text or o.Name or flag,
                Items = items,
                Default = default,
                Multi = o.Multi and true or false,
                MaxSize = o.MaxSize or (o.Compact and 80 or 150),
                Flag = flag,
                Callback = gate(flag, o.Callback),
            })
            el.SetVisible = function(self, v) pcall(function() self:SetVisibility(v) end) end
            el.SetValue = function(self, v) pcall(function() self:Set(v) end) end
            el.SetValues = function(self, list)
                local names = {}
                for key in pairs(self.Options or {}) do names[#names + 1] = key end
                for _, key in ipairs(names) do pcall(function() self:RemoveOption(key) end) end
                for _, key in ipairs(list or {}) do pcall(function() self:AddOption(key) end) end
            end
            finish(flag)
            return el
        end

        function gb:AddInput(flag, o)
            o = o or {}
            local el = sec:Textbox({
                Name = o.Text or o.Name or flag,
                Default = tostring(o.Default or ""),
                Placeholder = o.Placeholder or "",
                Flag = flag,
                Callback = gate(flag, o.Callback),
            })
            el.SetVisible = function(self, v) pcall(function() self:SetVisibility(v) end) end
            el.SetValue = function(self, v) pcall(function() self:Set(tostring(v)) end) end
            finish(flag)
            return el
        end

        function gb:AddButton(o)
            o = o or {}
            return sec:Button({ Name = o.Text or o.Name or "Button", Callback = o.Func })
        end

        function gb:AddLabel(text)
            local el = sec:Label(text)
            el.SetVisible = function(self, v) pcall(function() self:SetVisibility(v) end) end
            -- Capture the rendered TextLabel so status labels can update.
            local content = sec.Items and sec.Items["Content"] and sec.Items["Content"].Instance
            local target = nil
            if content then
                local kids = content:GetChildren()
                for i = #kids, 1, -1 do
                    local child = kids[i]
                    if child:IsA("Frame") then
                        local tl = child:FindFirstChildWhichIsA("TextLabel", true)
                        if tl then target = tl break end
                    end
                end
            end
            el.SetText = function(self, value)
                if target and target.Parent then target.Text = tostring(value) end
            end
            function el:AddColorPicker(flag, o)
                o = o or {}
                local cp = self:Colorpicker({
                    Name = o.Title or o.Text or flag,
                    Default = o.Default or Color3.new(1, 1, 1),
                    Alpha = o.Alpha or (o.Transparency and (1 - o.Transparency)) or 0,
                    Flag = flag,
                    Callback = gate(flag, o.Callback),
                })
                finish(flag)
                return cp
            end
            function el:AddKeyPicker(flag, o)
                o = o or {}
                local mode = tostring(o.Mode or "Hold"):lower()
                if mode ~= "hold" and mode ~= "toggle" and mode ~= "always" then mode = "hold" end
                local keyCb = function()
                    if not ready[flag] then return end
                    local opt = optTable()[flag]
                    if o.Callback then
                        o.Callback(keyNameFrom(opt and opt.Key) or keyNameFrom(o.Default) or "None")
                    end
                end
                local kb = self:Keybind({
                    Name = o.Text or o.Title or flag,
                    Default = toEnum(o.Default),
                    Mode = mode,
                    Flag = flag,
                    Callback = keyCb,
                })
                kb.GetState = function(self) return self.Toggled end
                kb.SetVisible = function(self, v) pcall(function() self:SetVisibility(v) end) end
                kb.ScriptKey = keyNameFrom(kb.Key) or keyNameFrom(o.Default) or "None"
                finish(flag)
                return kb
            end
            return el
        end

        return gb
    end

    function A:CreateWindow(options)
        options = options or {}
        local win = K:Window({
            Name = options.Title or "scammerhook.lmao",
            Logo = "135215559087473",
            Version = "v1.0",
            FadeSpeed = options.MenuFadeTime or 0.2,
        })
        windowRef = win
        local facade = { _win = win }
        facade.Holder = win.Items and win.Items["MainFrame"] and win.Items["MainFrame"].Instance or nil
        function facade:AddTab(tabName)
            local page = win:Page({ Name = tabName, Icon = iconForName(tabName), Columns = 2 })
            local tab = { _page = page }
            function tab:AddLeftGroupbox(name) return makeSection(page, name, 1) end
            function tab:AddRightGroupbox(name) return makeSection(page, name, 2) end
            return tab
        end
        return facade
    end

    -- `Library.ToggleKeybind = Options.X` should drive Kiwisense's menu bind.
    -- `__index` exposes Linoria's colour fields from the live Kiwisense theme,
    -- so panels created after a theme change pick up the current colours.
    setmetatable(A, {
        __index = function(t, key)
            if key == "ScreenGui" then
                return ensureHudGui()
            end
            local themeKey = THEME_ALIASES[key]
            if themeKey then
                return K.Theme and K.Theme[themeKey]
            end
            if key == "AccentColorDark" then
                local accent = K.Theme and K.Theme.Accent
                if accent and type(K.GetDarkerColor) == "function" then
                    local ok, dark = pcall(function() return K:GetDarkerColor(accent) end)
                    if ok and dark then return dark end
                end
                return accent
            end
            return nil
        end,
        __newindex = function(t, key, value)
            rawset(t, key, value)
            if key == "ToggleKeybind" then
                local name = keyNameFrom(value and value.Key)
                if name == "MB1" then
                    K.MenuKeybind = "Enum.UserInputType.MouseButton1"
                elseif name == "MB2" then
                    K.MenuKeybind = "Enum.UserInputType.MouseButton2"
                elseif name and name ~= "None" then
                    K.MenuKeybind = "Enum.KeyCode." .. name
                end
            end
        end,
    })
    return A
end

local function fetchKiwisense()
    local url = "https://raw.githubusercontent.com/cloudsense-pub/sametlibs/refs/heads/main/Kiwisense/Library.lua"
    local source = resolvedCaches.fetchSource("kiwisense", url)
    if type(source) ~= "string" or #source < 1000 then return nil end
    -- Expose Label:SetText so the script's status labels can update.
    source = string.gsub(source,
        "function Label:SetVisibility%(Bool%)\n",
        "function Label:SetText(Text) Items[\"Text\"].Instance.Text = tostring(Text) end\nfunction Label:SetVisibility(Bool)\n",
        1)
    -- Kiwisense's keybind input check was written as
    --   A == Key or B == Key and not Value == "None"
    -- Lua binds `and` tighter than `or`, so the "None" guard only applied to
    -- the second half and `not Value` is always false. Mouse-button binds
    -- (the default Aimbot/Silent keys) therefore never toggled state. Replace
    -- both copies with a correctly grouped check.
    local keyCond = 'tostring%(Input%.KeyCode%)%s*==%s*Keybind%.Key%s*or%s*tostring%(Input%.UserInputType%)%s*==%s*Keybind%.Key%s*and%s*not%s*Keybind%.Value%s*==%s*"None"'
    source = string.gsub(source, keyCond,
        '(Keybind.Value ~= "None") and (tostring(Input.KeyCode) == Keybind.Key or tostring(Input.UserInputType) == Keybind.Key)')

    -- Some games mark the menu key as "game processed" (chat/camera/ability
    -- bindings claim it first), so Kiwisense's early return meant the menu
    -- could never open. Drop that guard for the menu handler only; the toggle
    -- still compares against Library.MenuKeybind, so other keys are untouched.
    local menuGuard = 'function%(Input, GameProcessedEvent%)\n%s*if GameProcessedEvent then%s*\n%s*return%s*\n%s*end%s*\n%s*if tostring%(Input%.KeyCode%) == Library%.MenuKeybind'
    source = string.gsub(source, menuGuard,
        'function(Input, GameProcessedEvent)\n                local __tndFocusOk, __tndFocus = pcall(function() return UserInputService:GetFocusedTextBox() end)\n                if __tndFocusOk and __tndFocus then return end\n                if tostring(Input.KeyCode) == Library.MenuKeybind', 1)

    -- Some games protect CoreGui and some executors do not expose gethui().
    -- Kiwisense calls gethui() at module scope before its own CoreGui fallback
    -- exists, so either case made the whole chunk error and the menu never
    -- inject. Shadow gethui inside this chunk with a cached, always-writable
    -- parent (executor hidden UI, else CoreGui if writable, else PlayerGui).
    source = [[
local __tnd_orig_gethui = gethui
local gethui = (function()
    local cached
    return function()
        if cached then return cached end
        if type(__tnd_orig_gethui) == "function" then
            local ok, hui = pcall(__tnd_orig_gethui)
            if ok and hui then cached = hui return cached end
        end
        local okCg, cg = pcall(function()
            if type(cloneref) == "function" then
                return cloneref(game:GetService("CoreGui"))
            end
            return game:GetService("CoreGui")
        end)
        if okCg and cg then
            local okChild = pcall(function()
                local probe = Instance.new("Folder")
                probe.Parent = cg
                probe:Destroy()
            end)
            if okChild then cached = cg return cached end
        end
        local plr = game:GetService("Players").LocalPlayer
        local pg = plr and plr:FindFirstChildOfClass("PlayerGui")
        cached = pg or cg
        return cached
    end
end)()
]] .. source

    -- The menu holder was hard-wired to CoreGui. Route it through the safe
    -- gethui() above so protected games still get a visible menu.
    source = string.gsub(source, 'Parent%s*=%s*game:GetService%("CoreGui"%),', 'Parent = gethui(),', 1)

    local chunk = loadstring(source)
    if not chunk then return nil end
    local ok, library = pcall(chunk)
    if ok and type(library) == "table" then return library end
    return nil
end

local kiwisenseLibrary = nil
local kiwisenseError = nil
do
    local ok, result = pcall(fetchKiwisense)
    if ok then
        kiwisenseLibrary = result
    else
        kiwisenseError = tostring(result)
    end
end
if not kiwisenseLibrary then
    pcall(function()
        resolvedCaches.loadLog("Kiwisense load failed"
            .. (kiwisenseError and (": " .. kiwisenseError) or " (returned nil)"))
    end)
end

local kiwisenseAdapter = nil
if kiwisenseLibrary then
    local okAdapter, adapter = pcall(resolvedCaches.buildKiwisenseAdapter, kiwisenseLibrary)
    if okAdapter and adapter then
        kiwisenseAdapter = adapter
    else
        pcall(function()
            resolvedCaches.loadLog("Kiwisense adapter failed: " .. tostring(adapter))
        end)
        kiwisenseLibrary = nil
    end
end

if kiwisenseLibrary and kiwisenseAdapter then
    resolvedCaches.usingKiwisense = true
    resolvedCaches.Kiwisense = kiwisenseLibrary
    resolvedCaches.Library = kiwisenseAdapter
    resolvedCaches.ThemeManager = nil
    resolvedCaches.SaveManager = nil
    resolvedCaches.loadLog("Kiwisense loaded")
else
    local linoriaSource = resolvedCaches.loadLibrarySource()
    local linoriaOk, linoriaLib = pcall(function()
        local chunk = loadstring(linoriaSource)
        if not chunk then error("loadstring returned nil") end
        return chunk()
    end)
    if not (linoriaOk and type(linoriaLib) == "table") then
        pcall(function()
            resolvedCaches.loadLog("Linoria fallback failed: " .. tostring(linoriaLib))
        end)
        print("[scammerhook] Menu library could not load here. HTTP or loadstring may be blocked in this game/executor.")
        pcall(function()
            resolvedCaches.showFatal("menu library could not load here (HTTP/loadstring blocked by the game or executor)")
        end)
        return
    end

    resolvedCaches.Library = linoriaLib
    resolvedCaches.loadLog("Linoria fallback loaded")

    local function loadAddon(cacheName, url)
        local src = resolvedCaches.fetchSource(cacheName, url)
        if type(src) ~= "string" then return nil end
        local ok, addon = pcall(function()
            local chunk = loadstring(src)
            if not chunk then return nil end
            return chunk()
        end)
        return ok and addon or nil
    end

    resolvedCaches.ThemeManager = loadAddon("linoria_thememanager", "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/addons/ThemeManager.lua")
    resolvedCaches.SaveManager = loadAddon("linoria_savemanager", "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/addons/SaveManager.lua")
end

resolvedCaches.Players= game:GetService("Players")
resolvedCaches.RunService= game:GetService("RunService")
resolvedCaches.UserInputService= game:GetService("UserInputService")
resolvedCaches.TweenService= game:GetService("TweenService")
resolvedCaches.Camera= workspace.CurrentCamera
-- If the script is injected before the local character spawns, CurrentCamera
-- can still be nil. Wait briefly (instead of erroring later and showing no
-- menu), then cache whatever is available.
if not resolvedCaches.Camera then
    local waited = 0
    while not workspace.CurrentCamera and waited < 10 and not resolvedCaches._unloaded do
        task.wait(0.1)
        waited = waited + 0.1
    end
    resolvedCaches.Camera = workspace.CurrentCamera
end

-- Normalise a keypicker value to the "MB1"/"MB2"/key-name strings the combat
-- code compares against. Works for both Linoria and Kiwisense keypickers.
resolvedCaches.keyNameOf = function(opt)
    if not opt then return nil end
    local raw = opt.Key or opt.Value
    if type(raw) ~= "string" then return nil end
    local s = string.gsub(raw, "^Enum%.KeyCode%.", "")
    s = string.gsub(s, "^Enum%.UserInputType%.", "")
    if s == "MouseButton1" then return "MB1" end
    if s == "MouseButton2" then return "MB2" end
    if s == "Backspace" then return "None" end
    return s
end

resolvedCaches.cachedPlayers = resolvedCaches.Players:GetPlayers()
resolvedCaches.playerNameCache = {}
for _, p in ipairs(resolvedCaches.cachedPlayers) do
    resolvedCaches.playerNameCache[p.Name] = p
end
resolvedCaches.LocalPlayer= resolvedCaches.Players.LocalPlayer
-- Same early-inject problem as CurrentCamera: LocalPlayer can be nil for a
-- moment during join. Wait for it before any .Character / .Name access.
if not resolvedCaches.LocalPlayer then
    local waited = 0
    while not resolvedCaches.Players.LocalPlayer and waited < 15 and not resolvedCaches._unloaded do
        task.wait(0.1)
        waited = waited + 0.1
    end
    resolvedCaches.LocalPlayer = resolvedCaches.Players.LocalPlayer
end
if not resolvedCaches.LocalPlayer then
    print("[scammerhook] LocalPlayer never became available.")
    pcall(function()
        resolvedCaches.showFatal("local player never loaded; wait until you spawn, then inject again")
    end)
    return
end
resolvedCaches.loadLog("Roblox services + LocalPlayer ready (" .. tostring(resolvedCaches.LocalPlayer and resolvedCaches.LocalPlayer.Name) .. ")")

-- Background FPS unlocker. This is intentionally not a menu toggle: it keeps
-- the executor's frame cap off for the whole session, re-applying in case the
-- game or executor resets it. Different executors expose different helpers.
task.spawn(function()
    local function applyFPSUnlock()
        pcall(function()
            if type(setfpscap) == "function" then setfpscap(9999) end
            if type(set_fps_cap) == "function" then set_fps_cap(9999) end
            if type(settings) == "function" then
                local rendering = settings().Rendering
                if rendering then
                    pcall(function() rendering.FramerateCap = 9999 end)
                    pcall(function() rendering.TargetFrameRate = 9999 end)
                end
            end
        end)
    end
    applyFPSUnlock()
    -- Stop when this instance is unloaded so reloads do not stack threads.
    while not resolvedCaches._unloaded do
        task.wait(5)
        if resolvedCaches._unloaded then break end
        applyFPSUnlock()
    end
end)
resolvedCaches.loadLog("background FPS unlocker armed")

-- resolvedCaches.charCache: captures character references via CharacterAdded before PeerBodies strips plr.Character
resolvedCaches.charCache = {}
local function _watchCharForPlr(plr)
    if plr == resolvedCaches.LocalPlayer then return end
    local function onChar(char) resolvedCaches.charCache[plr] = char end
    if plr.Character then
        onChar(plr.Character)
    else
        -- PeerBodies already stripped .Character ï¿½ search workspace recursively
        local model = workspace:FindFirstChild(plr.Name, true)
        if model and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid", true) then
            onChar(model)
        end
    end
    plr.CharacterAdded:Connect(onChar)
end
for _, plr in ipairs(resolvedCaches.cachedPlayers) do task.spawn(_watchCharForPlr, plr) end
resolvedCaches.Players.PlayerAdded:Connect(function(plr)
    resolvedCaches.playerNameCache[plr.Name] = plr
    _watchCharForPlr(plr)
end)
resolvedCaches.Players.PlayerRemoving:Connect(function(plr)
    resolvedCaches.playerNameCache[plr.Name] = nil
    resolvedCaches.charCache[plr] = nil
end)

-- Background scanner: fills resolvedCaches.charCache for games that hide
-- plr.Character or use folders. Search by player name instead of walking every
-- workspace child: heavy games can add thousands of props every second and
-- that scan was making the menu stutter.
task.spawn(function()
    while task.wait(1) do
        for name, p in pairs(resolvedCaches.playerNameCache) do
            if p ~= resolvedCaches.LocalPlayer and p.Parent then
                local current = resolvedCaches.charCache[p]
                if not (current and current.Parent) then
                    local model = workspace:FindFirstChild(name, true)
                    if model and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid", true) then
                        resolvedCaches.charCache[p] = model
                    end
                end
            end
        end
    end
end)

-- Event-driven: catch characters appearing at any workspace depth. Most
-- descendants in heavy games are FX props, so reject them before deferring.
workspace.DescendantAdded:Connect(function(desc)
    if not desc:IsA("Model") then return end
    local namedPlayer = resolvedCaches.playerNameCache[desc.Name]
    if not namedPlayer and not desc:FindFirstChildOfClass("Humanoid") then return end
    task.defer(function()
        if not desc.Parent then return end
        local ok, owner = pcall(function() return resolvedCaches.Players:GetPlayerFromCharacter(desc) end)
        if ok and owner and owner ~= resolvedCaches.LocalPlayer and owner.Parent then
            resolvedCaches.charCache[owner] = desc
            return
        end
        namedPlayer = resolvedCaches.playerNameCache[desc.Name]
        if not namedPlayer or namedPlayer == resolvedCaches.LocalPlayer or not namedPlayer.Parent then return end
        local current = resolvedCaches.charCache[namedPlayer]
        if current and current.Parent then return end
        if desc:FindFirstChildOfClass("Humanoid", true) then
            resolvedCaches.charCache[namedPlayer] = desc
        end
    end)
end)

-- One-time name-driven scan for players already in-game before this script
-- loaded. Avoids walking every workspace descendant in map-heavy games.
task.delay(0.3, function()
    for name, p in pairs(resolvedCaches.playerNameCache) do
        if p ~= resolvedCaches.LocalPlayer and p.Parent and not resolvedCaches.charCache[p] then
            local model = workspace:FindFirstChild(name, true)
            if model and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid", true) then
                resolvedCaches.charCache[p] = model
            end
        end
    end
end)
resolvedCaches.loadLog("character cache + workspace scanners started")

resolvedCaches.LocalMouse = resolvedCaches.LocalPlayer:GetMouse()
-- Keep the early detection; only fill it here if the first probe was skipped.
if resolvedCaches.isMobile == nil then
    resolvedCaches.isMobile = resolvedCaches.UserInputService.TouchEnabled and not resolvedCaches.UserInputService.MouseEnabled
end

resolvedCaches.Config= {
    ESP = {
        Enabled      = true,
        BoxStyle     = "2D",
        Skeleton     = false,
        -- Murder Mystery 2 style role ESP: Murderer / Sheriff / Innocent.
        Role         = false,
        RoleMurdererColor = Color3.fromRGB(255, 50, 50),
        RoleSheriffColor  = Color3.fromRGB(60, 150, 255),
        RoleInnocentColor = Color3.fromRGB(120, 255, 120),
        ChinaHat     = false,
        Tracers      = false,
        TracerPosition = "Mouse",
        Name         = true,
        Health       = true,
        HealthBar    = true,
        Distance     = true,
        TeamCheck    = false,
        MaxDistance  = 1200,
        BoxColor         = Color3.fromRGB(255, 255, 255),
        SkeletonColor    = Color3.fromRGB(255, 255, 255),
        ChinaHatColor    = Color3.fromRGB(255, 255, 0),
        TracerColor      = Color3.fromRGB(255, 255, 255),

        HitConfirmWindow = 1.0,
        HitSoundEnabled  = false,
        HitSoundName     = "Default",
        HitSoundVolume   = 0.8,

        HitNotifyEnabled  = false,
        KillNotifyEnabled = false,
        HitNumbersEnabled = false,
        HitNumberColor    = Color3.fromRGB(255, 50, 50),

        HitFXEnabled     = false,
        HitFXPreset      = "Custom",
        HitFXCustomId    = "",
        HitFXDuration    = 2,
        HitFXEmitCount   = 20,
        HitFXCooldown    = 0.1,

        HitChamsEnabled          = false,
        HitChamsColor            = Color3.fromRGB(0, 255, 255),
        HitChamsOutlineColor     = Color3.fromRGB(255, 255, 255),
        HitChamsFillTransparency = 0.3,
        HitChamsDuration         = 1.5,
        HitChamsCooldown         = 0.15,

        KillAuraEnabled   = false,
        KillAuraPreset    = "Custom",
        KillAuraCustomId  = "",
        KillAuraDuration  = 2.5,
        KillAuraEmitCount = 30,
        NameColor    = Color3.fromRGB(255, 255, 255),
        HealthColor  = Color3.fromRGB(0, 255, 0),
    },
    Aimbot = {
        Enabled       = false,
        AlwaysOn      = false,

        CenterScreenAim = false,
        FOV           = 120,
        Smoothness    = 0,
        TargetPart    = "Head",
        UseClosestPart = false,
        ShowFOVCircle = true,
        CircleColor   = Color3.fromRGB(255, 255, 255),

        FillFOV           = false,
        FillGradient      = true,
        FillRainbow       = false,
        RainbowSpeed      = 0.25,
        FillTransparency  = 0.85,
        FillColor         = Color3.fromRGB(255, 255, 255),
        FillGradientColor = Color3.fromRGB(0, 85, 255),

        StickyAim     = false,
        VisibleCheck  = false,
        LookAtTarget  = false,
        TeamCheck     = false,
    },
    SilentAim = {

        Enabled      = false,
        AlwaysOn     = false,
        TargetPart   = "Head",
        StickyAim    = false,
        VisibleCheck = false,
        FOV           = 400,
        Range         = 1000,

        Method        = "All",
        HitChance     = 100,
        Prediction    = 0,
        Smoothness    = 0,
        ShowFOVCircle = false,
        CircleColor   = Color3.fromRGB(255, 0, 0),

        FillFOV           = false,
        FillGradient      = true,
        FillRainbow       = false,
        RainbowSpeed      = 0.25,
        FillTransparency  = 0.82,
        FillColor         = Color3.fromRGB(255, 0, 0),
        FillGradientColor = Color3.fromRGB(255, 255, 255),

        LookAtTarget      = false,

        StealthMode       = false,
        UseClosestPart    = false,
        Wallbang          = false,
    },
    Combat = {
        ShootWhileSprinting = true,
    },
    Flick = {
        Enabled     = false,
        Key         = "F",
        FOV         = 160,
        Range       = 600,
        TargetPart  = "Head",
        Hold        = 0.12,
    },
    TriggerBot = {
        Enabled       = false,
        Delay         = 0.12,
        FOV           = 24,
        VisibleCheck  = true,
    },
    SilentTriggerBot = {
        Enabled       = false,
        Delay         = 0.12,
        VisibleCheck  = true,
    },
    Chams = {
        Enabled            = true,
        ThroughWalls       = true,
        FillColor          = Color3.fromRGB(255, 0, 0),
        FillTransparency   = 0.5,
        OutlineColor       = Color3.fromRGB(255, 255, 255),
        OutlineTransparency = 0,
        -- Outline shown while DepthMode is AlwaysOnTop (through walls).
        WallColor          = Color3.fromRGB(255, 60, 255),
        WallOutlineTransparency = 0,

        Style              = "Material",
        MaterialName       = "Neon",

        TextureId           = "",

        TexturePreset       = "Custom",

        SelfEnabled             = false,
        SelfColor               = Color3.fromRGB(0, 170, 255),
        SelfFillTransparency    = 0.5,
        SelfOutlineColor        = Color3.fromRGB(255, 255, 255),
        SelfOutlineTransparency = 0,

        GunEnabled          = false,
        GunColor            = Color3.fromRGB(255, 170, 0),
        GunFillTransparency = 0.3,
        GunOutlineColor     = Color3.fromRGB(255, 255, 255),
        GunMaterialEnabled  = false,
    },
    Camera = {
        FOVEnabled         = false,
        FOV                = 70,
        ForceThirdPerson   = false,
        ThirdPersonDistance= 3.5,
        HideViewmodel      = true,
        ShiftLock          = true,
    },
    Crosshair = {
        Enabled      = false,
        Length       = 10,
        Thickness    = 2,
        Gap          = 4,
        Color        = Color3.fromRGB(255, 255, 255),
        ShowLabel    = false,
        FollowMouse  = true,
        LockOnTarget = false,
        LockRadius   = 250,
        LockTargetPart = "Head",
        SpinEnabled  = false,
        SpinSpeed    = 90,
        spinAngle    = 0,
    },
    FakeLag = {
        Enabled        = false,
        Method         = "Server Desync",
        Intensity      = 8,
        ReleaseFrames  = 3,
        DesyncWallbang = true,
        ShowStatus     = true,
    },

    NPC = {
        Enabled     = false,   -- add non-player Humanoids to combat targeting
        ESP         = false,   -- draw ESP on NPCs
        MaxDistance = 1200,
        Color       = Color3.fromRGB(255, 170, 60),
    },
    CameraStretch = {
        Enabled = false,
        X = 1.0,
        Y = 1.0,
    },
    AntiAim = {
        Enabled = false,
        Mode    = "Spin",
        Speed   = 20,
        angle   = 0,
        flip    = false,

        DesyncRange    = 60,
        DesyncInterval = 0.15,
        HeadDownAngle  = 80,

        PositionJitterEnabled  = true,
        PositionJitterStrength = 2,
        PositionJitterInterval = 0.05,
        lastJitterPick = 0,
        jitterOffset = nil,
    },
    Aura = {
        Enabled  = false,
        Preset   = "Custom",
        CustomId = "",
        SubPart  = "",
        Scale    = 1,
    },
    World = {
        Fullbright       = false,
        NoFog            = false,
        ClockTime        = 14,
        AtmosphereEnabled = false,
        AtmosphereDensity = 0.3,
        AtmosphereHaze    = 0,
        AtmosphereGlare   = 0,
        AtmosphereColor   = Color3.fromRGB(199, 199, 199),
        NoAtmosphere      = false,

        FogEnabled = false,
        FogColor   = Color3.fromRGB(192, 192, 192),
        FogStart   = 0,
        FogEnd     = 1000,

        SkyEnabled  = false,
        SkyPreset   = "Custom",
        SkyCustomId = "",

        GlobalShadowsOff      = false,
        RemoveDecals          = false,
        BrightnessEnabled     = false,
        BrightnessValue       = 2,
        AmbientEnabled        = false,
        AmbientColor          = Color3.fromRGB(128, 128, 128),
        GravityEnabled        = false,
        GravityValue          = 100,
    },
    Movement = {
        SpeedEnabled     = false,
        Speed            = 50,
        FlightEnabled    = false,
        FlightSpeed      = 80,
        JumpBoostEnabled = false,
        JumpHeight       = 50,
        NoclipEnabled    = false,
        MoveSploitEnabled = false,
        MoveSploitReturn = false,
    },
    Emote = {
        Enabled = false,
        Id      = "",

        Loop  = true,
        Speed = 1,
    },
    Settings = {

        AutoLoadEnabled   = false,
        AutoLoadInstant   = true,
        AutoLoadPath      = "brutalpvp_cheat.lua",
        MenuToggleKey     = "RightControl",
        ShowKeybindList   = true,
        ShowWatermark     = true,
    },
    TargetInfo = {
        Enabled        = false,
        UseCombatTarget= true,
        ShowDistance   = true,
        ShowSource     = true,
        ShowTracer     = true,
        TracerRadius   = 400,
        TracerColor    = Color3.fromRGB(255, 0, 0),
    },
    Visuals = {

        HeadlessEnabled = false,
        KorbloxEnabled  = false,
        TrailEnabled       = false,
        TrailColor         = Color3.fromRGB(0, 170, 255),
        TrailLifetime      = 1,
        TrailWidth         = 1,
        FootTrailsEnabled  = false,
        FootTrailColor     = Color3.fromRGB(255, 255, 255),
        FootTrailLifetime  = 0.8,
        FootTrailWidth     = 1,
        OrbitTextEnabled    = false,
        OrbitTextColor      = Color3.fromRGB(255, 255, 255),
        OrbitTextBrightness = 0.55,
        OrbitTextCount      = 1,
        OrbitTextRadius     = 4,
        OrbitTextSpeed      = 90,
        OrbitTextHeight     = 3,

        ModelEnabled     = false,
        ModelPreset      = "None",
        ModelCustomId    = "",
        ModelScale       = 1,
        ModelHideAvatar  = false,
    },
    Bypass = {
        AntiKick       = false,
        AdonisBlock    = false,
        NamecallDetect = false,
        IndexDetect    = false,
    },
}
resolvedCaches.loadLog("default config loaded")

resolvedCaches._adonisPassthrough= false
resolvedCaches.adonisBlockedRemote= nil

resolvedCaches.espCache = {}
resolvedCaches.espFrameCounter= 0

resolvedCaches.HIT_SOUNDS= {
    Default   = "rbxassetid://1347140027",
    Bell      = "rbxassetid://6534947240",
    Bubble    = "rbxassetid://6534947588",
    Pop       = "rbxassetid://198598793",
    Fatality  = "rbxassetid://6534947869",
    Bonk      = "rbxassetid://5766898159",
    Minecraft = "rbxassetid://4018616850",
    MarioCoin = "rbxassetid://142376088",
    CSGO      = "rbxassetid://7148814759",
    TF2Crit   = "rbxassetid://3813384897",
    Cod       = "rbxassetid://2544079044",
    Lazer     = "rbxassetid://3843228767",
    Neverlose = "rbxassetid://6534948092",
}

-- Pooled hit sounds: a single Sound cuts itself off when two hits land close
-- together, which is why the hit sound sometimes went missing. Eight voices
-- also survive a slow asset load because only the idle voice is reused.
resolvedCaches.hitSoundPool= {}
resolvedCaches.hitSoundIndex= 0
do
    local soundService = game:GetService("SoundService")
    for i = 1, 8 do
        local sound = Instance.new("Sound")
        sound.Name = "scammerhook_HitSound" .. i
        sound.SoundId = resolvedCaches.HIT_SOUNDS.Default
        sound.Volume = 0.8
        sound.Parent = soundService
        resolvedCaches.hitSoundPool[i] = sound
    end
    -- Preload in the background so the first hit does not wait on the asset.
    task.spawn(function()
        pcall(function() soundService:PreloadAsync(resolvedCaches.hitSoundPool) end)
    end)
end
resolvedCaches.hitSound= resolvedCaches.hitSoundPool[1]
resolvedCaches.aimHeld= false
resolvedCaches.fireHeld= false
resolvedCaches._normalTriggerFiring= false
resolvedCaches.triggerLastFire= 0
resolvedCaches.silentTriggerLastFire= 0
resolvedCaches._triggerMouseCenter= nil
resolvedCaches._sprintBypassCount= 0
resolvedCaches._sprintBypassState= nil
resolvedCaches.fovCircle= nil
resolvedCaches.aimStickyState= { target = nil }
resolvedCaches.silentStickyState= { target = nil }
-- Separate buckets let the HUD/tracer prefer Silent Aim, then Aimbot,
-- instead of re-scanning and showing whoever happens to be under the view.
resolvedCaches.aimbotTarget = { plr = nil, pos = nil, part = nil }
resolvedCaches.silentTarget = { plr = nil, pos = nil, part = nil }
resolvedCaches.silentLockPos, resolvedCaches.silentLockPart = nil, nil
resolvedCaches._internalRay = false
resolvedCaches._internalMouseHit = false
resolvedCaches.champCache= {}
resolvedCaches.originalFOV= resolvedCaches.Camera and resolvedCaches.Camera.FieldOfView or 70
resolvedCaches.detectedGame= "Unknown"
resolvedCaches.rayCastOriginTol= 20
resolvedCaches.framebreakAim= nil

-- Jailbird uses its own shooting pipeline. The Da Hood MainEvent path must
-- never run there: sending the wrong packets, or skipping the real FireServer
-- during saFiring, is what makes a locked target unable to fire. Detection is
-- ID-first so the fix is active immediately, even before the profile retry.
resolvedCaches.jbDetect = {
    placeIds = { [14772802900] = true, [6055959032] = true },
    gameIds  = { [5091490171] = true, [2194874153] = true },
    detected = false,
    armed    = false,
}

resolvedCaches.armJailbirdFix = function()
    if resolvedCaches.jbDetect.armed then return end
    resolvedCaches.jbDetect.armed = true
    resolvedCaches.rayCastOriginTol = math.max(resolvedCaches.rayCastOriginTol, 5000)
    resolvedCaches.loadLog("Jailbird detected - silent aim fire compatibility enabled")
end

resolvedCaches.isJailbird = function()
    if resolvedCaches.jbDetect.detected then return true end
    local pid, gid = game.PlaceId, game.GameId
    if resolvedCaches.jbDetect.placeIds[pid] or resolvedCaches.jbDetect.gameIds[gid] then
        resolvedCaches.jbDetect.detected = true
        if resolvedCaches.detectedGame == "Unknown" then
            resolvedCaches.detectedGame = "Jailbird"
            resolvedCaches.detectedGameSource = "PlaceId/GameId"
        end
        resolvedCaches.armJailbirdFix()
        return true
    end
    local name = string.lower(tostring(resolvedCaches.detectedGame or ""))
    if name ~= "" and string.find(name, "jailbird", 1, true) then
        resolvedCaches.jbDetect.detected = true
        resolvedCaches.armJailbirdFix()
        return true
    end
    return false
end

-- Jailbird must never rewrite the game's own spawn/setup raycasts. Redirects
-- are only legal while the local player is alive in match with a real enemy
-- lock, and the individual ray must look like a shot from the camera/weapon.
resolvedCaches.jbFireWindowUntil = 0
resolvedCaches.jbCharReady = function()
    local char = resolvedCaches.LocalPlayer.Character
    if not (char and char.Parent) then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    local ok, alive = pcall(function() return hum.Health > 0 end)
    return ok and alive == true
end
resolvedCaches.jbLockReady = function()
    local pos, part = resolvedCaches.silentLockPos, resolvedCaches.silentLockPart
    return pos ~= nil and typeof(pos) == "Vector3"
        and part ~= nil and typeof(part) == "Instance" and part.Parent ~= nil
end
resolvedCaches.jbShotActive = function()
    return resolvedCaches.isJailbird()
        and resolvedCaches.jbCharReady()
        and resolvedCaches.jbLockReady()
        and tick() < resolvedCaches.jbFireWindowUntil
end
resolvedCaches.jbRayOriginAllowed = function(origin)
    if typeof(origin) ~= "Vector3" then return false end
    local cam = resolvedCaches.Camera
    if not cam then return false end
    local camCF = cam.CFrame
    if not resolvedCaches.isJailbird() then
        return (origin - camCF.Position).Magnitude <= resolvedCaches.rayCastOriginTol
    end
    if (origin - camCF.Position).Magnitude <= 25 then return true end
    local char = resolvedCaches.LocalPlayer.Character
    if not char then return false end
    local ok, parts = pcall(function() return char:GetDescendants() end)
    if not ok or not parts then return false end
    for _, inst in ipairs(parts) do
        if inst:IsA("BasePart") and (origin - inst.Position).Magnitude <= 15 then
            return true
        end
    end
    return false
end
resolvedCaches.jbRayDirectionAllowed = function(direction, origin)
    if typeof(direction) ~= "Vector3" then return false end
    if not resolvedCaches.isJailbird() then return true end
    local cam = resolvedCaches.Camera
    if not cam then return false end
    local d = direction.Unit
    local camLook = cam.CFrame.LookVector
    if d:Dot(camLook) > 0.35 then return true end
    local pos = resolvedCaches.silentLockPos
    if typeof(pos) == "Vector3" then
        local towardTarget = pos - origin
        if towardTarget.Magnitude > 0 and d:Dot(towardTarget.Unit) > 0.55 then
            return true
        end
    end
    return false
end

resolvedCaches.loadLog("combat/shared target state ready")
resolvedCaches.isJailbird()

resolvedCaches.Lighting= game:GetService("Lighting")
resolvedCaches.originalLighting= {
    Brightness     = resolvedCaches.Lighting.Brightness,
    ClockTime      = resolvedCaches.Lighting.ClockTime,
    FogStart       = resolvedCaches.Lighting.FogStart,
    FogEnd         = resolvedCaches.Lighting.FogEnd,
    FogColor       = resolvedCaches.Lighting.FogColor,
    GlobalShadows  = resolvedCaches.Lighting.GlobalShadows,
    Ambient        = resolvedCaches.Lighting.Ambient,
    OutdoorAmbient = resolvedCaches.Lighting.OutdoorAmbient,
}
resolvedCaches.originalGravity= workspace.Gravity
resolvedCaches.removedAtmosphere= nil
resolvedCaches.removedDecals= {}
resolvedCaches.decalAddedConn= nil

local function removeDecals()
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("Decal") or v:IsA("Texture") then
            if not resolvedCaches.removedDecals[v] then
                resolvedCaches.removedDecals[v] = v.Transparency
                v.Transparency = 1
            end
        end
    end
    if not resolvedCaches.decalAddedConn then
        resolvedCaches.decalAddedConn = workspace.DescendantAdded:Connect(function(v)
            if resolvedCaches.Config.World.RemoveDecals and (v:IsA("Decal") or v:IsA("Texture")) then
                resolvedCaches.removedDecals[v] = v.Transparency
                v.Transparency = 1
            end
        end)
    end
end

local function restoreDecals()
    for v, orig in pairs(resolvedCaches.removedDecals) do
        pcall(function() v.Transparency = orig end)
    end
    resolvedCaches.removedDecals = {}
    if resolvedCaches.decalAddedConn then
        resolvedCaches.decalAddedConn:Disconnect()
        resolvedCaches.decalAddedConn = nil
    end
end
resolvedCaches.existingAtmosphere= resolvedCaches.Lighting:FindFirstChildOfClass("Atmosphere")
resolvedCaches.originalAtmosphereProps= resolvedCaches.existingAtmosphere and {
    Density = resolvedCaches.existingAtmosphere.Density,
    Haze    = resolvedCaches.existingAtmosphere.Haze,
    Glare   = resolvedCaches.existingAtmosphere.Glare,
    Color   = resolvedCaches.existingAtmosphere.Color,
    Decay   = resolvedCaches.existingAtmosphere.Decay,
} or nil

resolvedCaches.chamsFolder= Instance.new("Folder")
resolvedCaches.chamsFolder.Name = "BrutalPvP_Chams"
resolvedCaches.chamsFolder.Parent = workspace

-- Some games wipe workspace children on round changes. Recreate the holder
-- instead of parenting new Highlights to a destroyed instance.
resolvedCaches.ensureChamsFolder= function()
    local folder = resolvedCaches.chamsFolder
    if folder and folder.Parent then return folder end
    folder = Instance.new("Folder")
    folder.Name = "BrutalPvP_Chams"
    folder.Parent = workspace
    resolvedCaches.chamsFolder = folder
    return folder
end

resolvedCaches.MATERIAL_ENUM_MAP= {
    Neon          = Enum.Material.Neon,
    Glass         = Enum.Material.Glass,
    Foil          = Enum.Material.Foil,
    Metal         = Enum.Material.Metal,
    SmoothPlastic = Enum.Material.SmoothPlastic,
    Ice           = Enum.Material.Ice,
    ForceField    = Enum.Material.ForceField,
    Marble        = Enum.Material.Marble,
    Granite       = Enum.Material.Granite,
    DiamondPlate  = Enum.Material.DiamondPlate,
    CorrodedMetal = Enum.Material.CorrodedMetal,
}

resolvedCaches.TEXTURE_PRESETS= {
    Chrome      = "16444709646",
    Hologram    = "98918805295980",
    CarbonFiber = "10224226658",
    WoodTexture = "9453042",
}

resolvedCaches.InsertService= game:GetService("InsertService")


local function loadAssetModel(numId)
    local ok, model = pcall(function() return resolvedCaches.InsertService:LoadAsset(numId) end)
    if ok and model then return model end

    local ok2, objects = pcall(function() return game:GetObjects("rbxassetid://" .. numId) end)
    if ok2 and objects and objects[1] then return objects[1] end

    return nil
end

local function extractImageFrom(root)
    if root:IsA("Decal") or root:IsA("Texture") then return root.Texture end
    if root:IsA("MeshPart") and root.TextureID ~= "" then return root.TextureID end
    if root:IsA("SurfaceAppearance") and root.ColorMap ~= "" then return root.ColorMap end
    for _, inst in ipairs(root:GetDescendants()) do
        if inst:IsA("Decal") or inst:IsA("Texture") then
            return inst.Texture
        elseif inst:IsA("MeshPart") and inst.TextureID ~= "" then
            return inst.TextureID
        elseif inst:IsA("SurfaceAppearance") and inst.ColorMap ~= "" then
            return inst.ColorMap
        end
    end
    return nil
end

local function resolveTextureAsset(assetId)
    local numId = tonumber(assetId)
    if not numId then return nil, "not a number" end

    local model = loadAssetModel(numId)
    if not model then
        return nil, "neither InsertService:LoadAsset nor game:GetObjects worked on this executor"
    end

    local found = extractImageFrom(model)
    model:Destroy()
    if not found then
        return nil, "loaded fine, but no Decal/Texture/MeshPart/SurfaceAppearance image inside it"
    end
    return found
end

local function getResolvedTexture(assetId)
    if assetId == "" then return nil end
    if resolvedCaches.texture[assetId] ~= nil then
        return resolvedCaches.texture[assetId] or nil
    end

    local resolved, failReason = resolveTextureAsset(assetId)
    resolvedCaches.texture[assetId] = resolved or false
    if not resolved then
    end
    return resolved
end

resolvedCaches.AURA_PRESETS= {
    VFXAuras     = "14628750884",
    DarknestAura = "80145706481445",
    WingsAura    = "90816193741219",
    TheAura      = "80960525975597",

    SungJinwooAura = "132742091119279",
    BlueFireVFX    = "125271789159415",
    RedAuraVFX     = "100673717160490",
    FourAurasPack  = "86060093923306",

    AuraVFX       = "10555730900",
    SaiyanAura    = "492701407",
    LightningAura = "258273428",
    AuraRNG       = "16667258916",
    MultiAuraPack = "712348549",
}
resolvedCaches.activeAura= { holder = nil }
resolvedCaches.auraLoadGen= 0

local function resolveAuraTemplate(assetId)
    local numId = tonumber(assetId)
    if not numId then return nil end
    return loadAssetModel(numId)
end

resolvedCaches.HITFX_PRESETS= {
    Burst  = "580177403",
    Sparks = "1869447175",
    Gun    = "4474917276",
    Glitch = "8135625021",
}

local function getCharacterOf(plr)
    -- NPC targets are Models, not Players; the Model is its own character.
    if typeof(plr) == "Instance" and plr:IsA("Model") then
        return plr
    end
    -- 1. Standard property (works on most games)
    local char = plr.Character
    if char then return char end
    -- 2. CharacterAdded cache (bypasses PeerBodies which strips plr.Character after firing)
    char = resolvedCaches.charCache[plr]
    if char and char.Parent then return char end
    -- 3. Workspace recursive name search
    local model = workspace:FindFirstChild(plr.Name, true)
    if model and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid", true) then
        resolvedCaches.charCache[plr] = model
        return model
    end
    return nil
end

local function isAlive(plr)
    local char = getCharacterOf(plr)
    if not (char and char.Parent) then return false end
    local hum = char:FindFirstChildOfClass("Humanoid", true)
    if not hum then return false end
    -- A bad/destroyed Humanoid must not make an otherwise valid target vanish.
    local ok, alive = pcall(function()
        return hum.Health > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead
    end)
    return ok and alive == true
end

function resolvedCaches.setCombatTarget(bucket, plr, pos, part)
    bucket.plr, bucket.pos, bucket.part = plr, pos, part
end

-- Shared target source for the HUD and tracer. Silent Aim wins when it has a
-- live lock; otherwise Aimbot's current target is used.
function resolvedCaches.getCombatTarget()
    local s = resolvedCaches.silentTarget
    if resolvedCaches.Config.SilentAim.Enabled and s.plr and s.pos and s.plr.Parent
        and isAlive(s.plr) and not sameTeamCombat(s.plr) then
        return s, "Silent Aim"
    end
    local a = resolvedCaches.aimbotTarget
    if resolvedCaches.Config.Aimbot.Enabled and a.plr and a.pos and a.plr.Parent
        and isAlive(a.plr) and not sameTeamCombat(a.plr) then
        return a, "Aimbot"
    end
    return nil, "None"
end

-- Team checks are inlined (no extra top-level local) to stay under Luau's
-- 200-local limit. Games without a real Team match are treated as enemies.
local function sameTeam(plr)
    if not resolvedCaches.Config.ESP.TeamCheck then return false end
    local myTeam, theirTeam = resolvedCaches.LocalPlayer.Team, plr.Team
    return (myTeam and theirTeam and myTeam == theirTeam) or false
end

-- Combat honours either the ESP or the Aimbot "skip teammates" switch.
local function sameTeamCombat(plr)
    if not (resolvedCaches.Config.ESP.TeamCheck or resolvedCaches.Config.Aimbot.TeamCheck) then return false end
    local myTeam, theirTeam = resolvedCaches.LocalPlayer.Team, plr.Team
    return (myTeam and theirTeam and myTeam == theirTeam) or false
end

local function getPart(char, name)
    -- Cached on an existing table to avoid adding another top-level local
    -- (Luau limits the main chunk to 200 locals).
    local synonyms = resolvedCaches.partSynonyms
    if not synonyms then
        synonyms = {
            Torso = { "Torso", "UpperTorso" },
            Head  = { "HitboxHead", "Head", "HBox", "Hitbox", "HeadHitbox" },
        }
        resolvedCaches.partSynonyms = synonyms
    end
    for _, candidate in ipairs(synonyms[name] or { name }) do
        local part = char:FindFirstChild(candidate)
            or char:FindFirstChild(candidate, true)
        if part and part:IsA("BasePart") then return part end
    end
    return char:FindFirstChild("HumanoidRootPart", true)
end

local function screenDistance(p1, p2)
    return (Vector2.new(p1.X, p1.Y) - Vector2.new(p2.X, p2.Y)).Magnitude
end

-- NPC cache ------------------------------------------------------------------
-- Non-player Humanoid models in workspace. Rebuilt a few times a second while
-- NPC targeting or NPC ESP is on; never includes players, the local character,
-- or models nested inside another Humanoid model (avoids duplicate rigs).
resolvedCaches.npcCache = {}
resolvedCaches._npcCacheAt = 0

function resolvedCaches.refreshNpcCache(force)
    local cfg = resolvedCaches.Config.NPC
    local need = cfg and (cfg.Enabled or cfg.ESP)
    if not need then
        if #resolvedCaches.npcCache > 0 then resolvedCaches.npcCache = {} end
        return
    end
    local now = tick()
    if not force and (now - resolvedCaches._npcCacheAt) < 0.5 then return end
    resolvedCaches._npcCacheAt = now

    local localChar = resolvedCaches.LocalPlayer.Character
    local list = {}
    local seen = {}
    -- Some games strip Player.Character or break GetPlayerFromCharacter; keep a
    -- direct set of every known player character so those never become NPCs.
    local playerChars = {}
    for _, p in ipairs(resolvedCaches.Players:GetPlayers()) do
        local pc = p.Character
        if pc then playerChars[pc] = true end
    end
    for _, c in pairs(resolvedCaches.charCache or {}) do
        if typeof(c) == "Instance" then playerChars[c] = true end
    end

    local ok, descendants = pcall(function() return workspace:GetDescendants() end)
    if not ok or not descendants then return end

    for _, obj in ipairs(descendants) do
        if obj:IsA("Model")
            and obj ~= localChar
            and not playerChars[obj]
            and not (localChar and obj:IsDescendantOf(localChar))
            and obj:FindFirstChildOfClass("Humanoid")
        then
            -- Skip nested rigs (a Model inside another Humanoid model) and
            -- anything parented under the camera (viewmodels).
            local skip = false
            local anc = obj.Parent
            while anc and anc ~= workspace do
                if (anc:IsA("Model") and anc:FindFirstChildOfClass("Humanoid"))
                    or anc:IsA("Camera") then
                    skip = true
                    break
                end
                anc = anc.Parent
            end

            if not skip then
                local okOwner, owner = pcall(function()
                    return resolvedCaches.Players:GetPlayerFromCharacter(obj)
                end)
                if not (okOwner and owner) and not seen[obj] then
                    seen[obj] = true
                    list[#list + 1] = obj
                end
            end
        end
    end
    resolvedCaches.npcCache = list
end

-- Mouse.Hit/X can lag behind the real cursor, especially with a custom
-- camera. GetMouseLocation is the live screen position used by Drawing.
function resolvedCaches.getMousePos()
    local ok, pos = pcall(function() return resolvedCaches.UserInputService:GetMouseLocation() end)
    if ok and pos then return Vector2.new(pos.X, pos.Y) end
    return Vector2.new(resolvedCaches.LocalMouse.X, resolvedCaches.LocalMouse.Y)
end

-- Combat features must stand down while the Linoria menu is open; otherwise a
-- click on a toggle/dropdown is also read as a shot or a new aim target.
-- Cache the answer for a few frames: this is checked several times per frame
-- and the fallback frame walk was adding layout reads while the menu was open.
resolvedCaches._menuStateAt = 0
resolvedCaches._menuState = false
function resolvedCaches.menuIsOpen()
    local now = tick()
    if now - resolvedCaches._menuStateAt < 0.05 then
        return resolvedCaches._menuState
    end
    resolvedCaches._menuStateAt = now

    local isOpen = false
    local lib = resolvedCaches.Library
    if lib then
        if type(lib.IsOpen) == "function" then
            local ok, openNow = pcall(lib.IsOpen)
            if ok and openNow then isOpen = true end
        end
        local holder = resolvedCaches.Window and resolvedCaches.Window.Holder
        if not isOpen and holder then
            local ok, visible = pcall(function() return holder.Visible end)
            if ok and visible then isOpen = true end
        end
        if not isOpen then
            for frame in next, lib.OpenedFrames or {} do
                local ok, visible = pcall(function() return frame.Visible end)
                if ok and visible then isOpen = true break end
            end
        end
    end

    resolvedCaches._menuState = isOpen
    return isOpen
end

-- Keep the OS cursor visible and unlocked while the menu is open. Locked-
-- crosshair FPS games re-assert MouseBehavior = LockCenter every frame, so the
-- menu opens but cannot be clicked. Re-assert an unlocked cursor at the end of
-- the frame and restore the game's own state once the menu closes.
resolvedCaches._cursorSaved = nil
resolvedCaches._cursorWasOpen = false
function resolvedCaches.updateMenuCursor()
    if resolvedCaches.isMobile then return end
    local uis = resolvedCaches.UserInputService
    if not uis then return end

    if resolvedCaches.menuIsOpen() then
        if not resolvedCaches._cursorSaved then
            local okB, b = pcall(function() return uis.MouseBehavior end)
            local okI, i = pcall(function() return uis.MouseIconEnabled end)
            resolvedCaches._cursorSaved = {
                behavior = okB and b or nil,
                icon = okI and i or nil,
            }
        end
        pcall(function() uis.MouseBehavior = Enum.MouseBehavior.Default end)
        pcall(function() uis.MouseIconEnabled = true end)
        resolvedCaches._cursorWasOpen = true
        return
    end

    if resolvedCaches._cursorWasOpen then
        resolvedCaches._cursorWasOpen = false
        local saved = resolvedCaches._cursorSaved
        resolvedCaches._cursorSaved = nil
        if saved then
            if saved.behavior ~= nil then
                pcall(function() uis.MouseBehavior = saved.behavior end)
            end
            if saved.icon ~= nil then
                pcall(function() uis.MouseIconEnabled = saved.icon end)
            end
        end
    end
end

-- Bind immediately (not after all the UI is built) so the cursor unlocks even
-- if a later setup step errors. Runs last in the frame to beat shift-lock.
pcall(function()
    resolvedCaches.CURSOR_STEP_NAME = "BrutalPvP_MenuCursor"
    resolvedCaches.RunService:BindToRenderStep(
        resolvedCaches.CURSOR_STEP_NAME,
        Enum.RenderPriority.Last.Value + 5,
        function() pcall(resolvedCaches.updateMenuCursor) end
    )
end)

resolvedCaches.mouseLockedToCenter = function()
    -- Jailbird is a locked-crosshair FPS. Its camera script does not always
    -- report MouseBehavior = LockCenter, so treat the viewport center as the
    -- real aim point there regardless of the OS cursor position.
    if resolvedCaches.isJailbird() then return true end
    local ok, behavior = pcall(function() return resolvedCaches.UserInputService.MouseBehavior end)
    if not ok or not behavior then return false end
    return behavior == Enum.MouseBehavior.LockCenter
        or behavior == Enum.MouseBehavior.LockCurrentPosition
end

local function getAimCenter()
    -- FPS games such as Jailbird lock the pointer to the crosshair. In that
    -- state GetMouseLocation is not where the gun is pointing, so every combat
    -- scan and the Target HUD must use the viewport center instead.
    if resolvedCaches.Config.Aimbot.CenterScreenAim or resolvedCaches.mouseLockedToCenter() then
        local vp = resolvedCaches.Camera.ViewportSize
        return Vector2.new(vp.X / 2, vp.Y / 2)
    end
    return resolvedCaches.getMousePos()
end

-- The camera aimbot always scans (and draws its FOV) from the crosshair, not
-- the OS cursor. GetMouseLocation can sit on a stale/inset-shifted point in
-- locked-crosshair games, which made the aimbot snap to whoever was closest to
-- the cursor instead of the player actually inside the FOV circle. ViewportSize
-- and WorldToViewportPoint share the same coordinate space, so this centre is
-- exactly where the crosshair and the target projection line up.
local function getAimbotCenter()
    local vp = resolvedCaches.Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

function resolvedCaches.getSilentAimCenter()
    if resolvedCaches.Config.Aimbot.CenterScreenAim or resolvedCaches.mouseLockedToCenter() then
        local vp = resolvedCaches.Camera.ViewportSize
        return Vector2.new(vp.X / 2, vp.Y / 2)
    end
    return resolvedCaches.getMousePos()
end

local function getTracerOrigin()
    local pos = resolvedCaches.Config.ESP.TracerPosition
    if pos == "Mouse" then return resolvedCaches.getMousePos() end
    local vp = resolvedCaches.Camera.ViewportSize
    if pos == "Top" then
        return Vector2.new(vp.X / 2, 0)
    elseif pos == "Middle" then
        return Vector2.new(vp.X / 2, vp.Y / 2)
    end
    return Vector2.new(vp.X / 2, vp.Y)
end

local function w2vp(worldPos)
    local sp, vis = resolvedCaches.Camera:WorldToViewportPoint(worldPos)
    return sp, vis
end

resolvedCaches.SKEL_BONES= {
    R15 = {
        {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
        {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},
        {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},
        {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},
        {"LeftLowerLeg","LeftFoot"},
        {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},
        {"RightLowerLeg","RightFoot"},
    },
    R6 = {
        {"Head","Torso"},
        {"Torso","Left Arm"},
        {"Torso","Right Arm"},
        {"Torso","Left Leg"},
        {"Torso","Right Leg"},
    },
}

-- Bone names differ across rigs (R6 "Left Arm", R15 "LeftUpperArm", custom
-- game rigs "LeftArm"/"HitboxHead"). Normalise away spaces, underscores and
-- dashes, then look the bone up recursively once per second per character.
resolvedCaches.boneCache= {}
local function normalizeBoneName(name)
    return (string.gsub(string.lower(tostring(name or "")), "[%s_%-]", ""))
end

local BONE_LOOKUP_ALIASES = {
    Head          = { "head", "hitboxhead" },
    UpperTorso    = { "uppertorso", "torso" },
    LowerTorso    = { "lowertorso", "torso" },
    LeftUpperArm  = { "leftupperarm", "leftarm" },
    LeftLowerArm  = { "leftlowerarm", "leftarm" },
    RightUpperArm = { "rightupperarm", "rightarm" },
    RightLowerArm = { "rightlowerarm", "rightarm" },
    LeftUpperLeg  = { "leftupperleg", "leftleg" },
    LeftLowerLeg  = { "leftlowerleg", "leftleg" },
    LeftFoot      = { "leftfoot" },
    RightUpperLeg = { "rightupperleg", "rightleg" },
    RightLowerLeg = { "rightlowerleg", "rightleg" },
    RightFoot     = { "rightfoot" },
}

local function getBoneMap(char)
    local cached = resolvedCaches.boneCache[char]
    local now = tick()
    if cached and now - cached.at < 1 then return cached.map end
    local map = {}
    for _, inst in ipairs(char:GetDescendants()) do
        if inst:IsA("BasePart") then
            local key = normalizeBoneName(inst.Name)
            if map[key] == nil then map[key] = inst end
        end
    end
    resolvedCaches.boneCache[char] = { at = now, map = map }
    return map
end

local function findBone(map, canonical)
    local aliases = BONE_LOOKUP_ALIASES[canonical]
    if aliases then
        for i = 1, #aliases do
            local bone = map[aliases[i]]
            if bone then return bone end
        end
    end
    return map[normalizeBoneName(canonical)]
end

local function getSkeletonBones(char, map)
    map = map or getBoneMap(char)
    if map["uppertorso"] or map["lowertorso"]
        or map["leftupperarm"] or map["rightupperleg"] then
        return resolvedCaches.SKEL_BONES.R15
    end
    return resolvedCaches.SKEL_BONES.R6
end

local function getHeadAndFeet(char, hum)
    local hrp = char:FindFirstChild("HumanoidRootPart", true)
    if not (hrp and hum) then return nil end
    local head = char:FindFirstChild("HitboxHead")
        or char:FindFirstChild("Head")
        or char:FindFirstChild("HitboxHead", true)
        or char:FindFirstChild("Head", true)
    local top
    if head and head:IsA("BasePart") then
        top = head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.1, 0)
    else
        top = hrp.Position + Vector3.new(0, hum.HipHeight + 1.6, 0)
    end
    local bottom = hrp.Position - Vector3.new(0, hum.HipHeight, 0)
    return top, bottom
end

resolvedCaches.BOX3D= {
    CORNERS = {
        {-1,-1,-1},{1,-1,-1},{1,-1,1},{-1,-1,1},
        {-1,1,-1},{1,1,-1},{1,1,1},{-1,1,1},
    },
    EDGES = {
        {1,2},{2,3},{3,4},{4,1},
        {5,6},{6,7},{7,8},{8,5},
        {1,5},{2,6},{3,7},{4,8},
    },
}

resolvedCaches.CHINAHAT= { SIDES = 8, BASE_RADIUS = 1.6, BASE_HEIGHT = 0.65, CONE_HEIGHT = 0.4, BASE_OFFSETS = {} }
for i = 1, resolvedCaches.CHINAHAT.SIDES do
    local angle = (i - 1) / resolvedCaches.CHINAHAT.SIDES * (2 * math.pi)
    resolvedCaches.CHINAHAT.BASE_OFFSETS[i] = Vector3.new(math.cos(angle), 0, math.sin(angle))
end

resolvedCaches.ESP_FONT= (Drawing.Fonts and Drawing.Fonts.Plex) or 2

-- Drawing text only exposes Roblox's four built-in fonts, so the ESP name,
-- health and distance labels are real TextLabels instead. That lets us use the
-- Gotham family (SemiBold) and a gradient health bar. The box, tracer and
-- skeleton stay as Drawing objects.
local function espGothamFont()
    local ok, font = pcall(function()
        return Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
    end)
    if ok and font then return font end
    return nil
end
resolvedCaches.ESP_GOTHAM= espGothamFont()

local function espScreenGui()
    local gui = resolvedCaches.espScreenGui
    if gui and gui.Parent then return gui end
    gui = Instance.new("ScreenGui")
    gui.Name = "scammerhook_esp"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 2
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local parent
    pcall(function()
        if gethui then parent = gethui() end
    end)
    if not parent then
        parent = resolvedCaches.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    end
    if not parent then
        pcall(function() parent = game:GetService("CoreGui") end)
    end
    gui.Parent = parent
    resolvedCaches.espScreenGui = gui
    return gui
end

local function espTextLabel(parent, size, anchorY)
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Active = false
    label.AnchorPoint = Vector2.new(0.5, anchorY)
    label.AutomaticSize = Enum.AutomaticSize.XY
    label.Size = UDim2.fromOffset(0, 0)
    label.Font = Enum.Font.Gotham
    if resolvedCaches.ESP_GOTHAM then label.FontFace = resolvedCaches.ESP_GOTHAM end
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.TextStrokeTransparency = 0.25
    label.TextSize = size
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.ZIndex = 2
    label.Visible = false
    label.Parent = parent
    return label
end

local function newDrawingSet()
    local box = Drawing.new("Square")
    box.Thickness = 1
    box.Filled = false
    box.Visible = false

    local container = Instance.new("Frame")
    container.Name = "esp"
    container.BackgroundTransparency = 1
    container.BorderSizePixel = 0
    container.Active = false
    container.Size = UDim2.fromScale(1, 1)
    container.Position = UDim2.fromOffset(0, 0)
    -- The container stays visible (it is fully transparent); the individual
    -- labels/bar are toggled per frame. A false container would hide its
    -- children even after updateESPFor marks them visible.
    container.Visible = true
    container.Parent = espScreenGui()

    local name = espTextLabel(container, 14, 1)
    local hp = espTextLabel(container, 13, 0)
    local dist = espTextLabel(container, 13, 0)

    local hpBarBg = Instance.new("Frame")
    hpBarBg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    hpBarBg.BackgroundTransparency = 0.55
    hpBarBg.BorderSizePixel = 0
    hpBarBg.Active = false
    hpBarBg.Visible = false
    hpBarBg.ZIndex = 1
    hpBarBg.Parent = container
    local bgCorner = Instance.new("UICorner")
    bgCorner.CornerRadius = UDim.new(1, 0)
    bgCorner.Parent = hpBarBg

    local hpBar = Instance.new("Frame")
    hpBar.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
    hpBar.BorderSizePixel = 0
    hpBar.Active = false
    hpBar.Visible = false
    hpBar.ZIndex = 2
    hpBar.Parent = container
    local fillCorner = Instance.new("UICorner")
    fillCorner.CornerRadius = UDim.new(1, 0)
    fillCorner.Parent = hpBar
    local hpGradient = Instance.new("UIGradient")
    hpGradient.Rotation = 90
    hpGradient.Color = ColorSequence.new(Color3.fromRGB(140, 255, 140), Color3.fromRGB(0, 170, 0))
    hpGradient.Parent = hpBar

    return {
        box = box, name = name, hp = hp, dist = dist,
        hpBarBg = hpBarBg, hpBar = hpBar, hpGradient = hpGradient,
        container = container,
    }
end

resolvedCaches.destroyDrawingSet, resolvedCaches.hideSet = nil, nil
do
    local DRAWING_KEYS = { box = true, name = true, hp = true, dist = true, tracer = true, hpBarBg = true, hpBar = true, headCircle = true }
    local LINE_ARRAY_KEYS = { box3d = true, skel = true, skelOutline = true, chinaHat = true }
    -- These are GuiObjects now (Gotham text + gradient bar). They live under the
    -- per-player container, so destroying the container removes all of them.
    local UI_KEYS = { name = true, hp = true, dist = true, hpBarBg = true, hpBar = true }
    resolvedCaches.destroyDrawingSet = function(set)
        for key, d in pairs(set) do
            if key == "container" then
                pcall(function() d:Destroy() end)
            elseif LINE_ARRAY_KEYS[key] then
                for _, line in ipairs(d) do pcall(function() line:Remove() end) end
            elseif UI_KEYS[key] or key == "hpGradient" then
                -- Removed with the container.
            elseif DRAWING_KEYS[key] then
                pcall(function() d:Remove() end)
            end
        end
    end
    resolvedCaches.hideSet = function(set)
        for key, d in pairs(set) do
            if LINE_ARRAY_KEYS[key] then
                for _, line in ipairs(d) do line.Visible = false end
            elseif DRAWING_KEYS[key] then
                d.Visible = false
            end
        end
    end
end

local function ensureBox3D(set)
    if not set.box3d then
        local lines = {}
        for i = 1, #resolvedCaches.BOX3D.EDGES do
            local l = Drawing.new("Line")
            l.Thickness = 1
            l.Visible = false
            lines[i] = l
        end
        set.box3d = lines
    end
    return set.box3d
end

local function ensureSkel(set)
    if not set.skel then
        local count = #resolvedCaches.SKEL_BONES.R15
        local outlines, lines = {}, {}
        -- Dark, slightly thicker line behind each bone acts as an outline so
        -- the skeleton stays readable on bright maps.
        for i = 1, count do
            local outline = Drawing.new("Line")
            outline.Thickness = 3
            outline.Color = Color3.fromRGB(0, 0, 0)
            outline.Visible = false
            outlines[i] = outline

            local line = Drawing.new("Line")
            line.Thickness = 1
            line.Visible = false
            lines[i] = line
        end
        set.skelOutline = outlines
        set.skel = lines

        local headCircle = Drawing.new("Circle")
        headCircle.Thickness = 1
        headCircle.Filled = false
        headCircle.NumSides = 16
        headCircle.Visible = false
        set.headCircle = headCircle
    end
    return set.skel
end

local function ensureChinaHat(set)
    if not set.chinaHat then
        local lines = {}
        for i = 1, resolvedCaches.CHINAHAT.SIDES * 2 do
            local l = Drawing.new("Line")
            l.Thickness = 1
            l.Visible = false
            lines[i] = l
        end
        set.chinaHat = lines
    end
    return set.chinaHat
end

local function playHitSound()
    local now = tick()
    -- Small debounce only stops true duplicates; the pool handles overlap.
    if now - resolvedCaches._hitSoundLastAt < 0.03 then return end
    resolvedCaches._hitSoundLastAt = now

    local pool = resolvedCaches.hitSoundPool
    if not pool or #pool == 0 then return end

    local sound = nil
    for i = 1, #pool do
        local candidate = pool[i]
        if candidate and candidate.Parent and not candidate.Playing then
            sound = candidate
            break
        end
    end
    if not sound then
        resolvedCaches.hitSoundIndex = (resolvedCaches.hitSoundIndex % #pool) + 1
        sound = pool[resolvedCaches.hitSoundIndex]
        pcall(function() sound:Stop() end)
    end
    if not sound then return end

    local id = resolvedCaches.HIT_SOUNDS[resolvedCaches.Config.ESP.HitSoundName] or resolvedCaches.HIT_SOUNDS.Default
    if sound.SoundId ~= id then sound.SoundId = id end
    sound.Volume = resolvedCaches.Config.ESP.HitSoundVolume
    pcall(function() sound:Play() end)
end

resolvedCaches.lastHitFXTime= 0

local function spawnHitFX(worldPos)
    if not (resolvedCaches.Config.ESP.HitFXEnabled and resolvedCaches.Config.ESP.HitFXCustomId ~= "") then return end

    local now = tick()
    if now - resolvedCaches.lastHitFXTime < resolvedCaches.Config.ESP.HitFXCooldown then return end
    resolvedCaches.lastHitFXTime = now

    local assetId = resolvedCaches.Config.ESP.HitFXCustomId
    local template = resolvedCaches.hitfx[assetId]
    if template == nil then
        template = resolveAuraTemplate(assetId) or false
        resolvedCaches.hitfx[assetId] = template
        if not template then
        end
    end
    if not template then return end

    local clone = template:Clone()
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then
            inst:Destroy()
        end
    end

    local hasPart = clone:IsA("BasePart") or clone:FindFirstChildWhichIsA("BasePart", true)
    if not hasPart then
        clone:Destroy()
        return
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("BasePart") then
            inst.Anchored = true
            inst.CanCollide = false
            inst.CanQuery = false
            inst.CanTouch = false
        end
    end
    if clone:IsA("BasePart") then
        clone.Anchored = true
        clone.CanCollide = false
        clone.CanQuery = false
        clone.CanTouch = false
    end

    clone.Parent = resolvedCaches.chamsFolder
    if clone:IsA("Model") then
        clone:PivotTo(CFrame.new(worldPos))
    else
        clone.CFrame = CFrame.new(worldPos)
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("ParticleEmitter") then
            pcall(function() inst:Emit(resolvedCaches.Config.ESP.HitFXEmitCount) end)
        end
    end

    task.delay(resolvedCaches.Config.ESP.HitFXDuration, function()
        pcall(function() clone:Destroy() end)
    end)
end

resolvedCaches.hitNumberState= { pool = {}, active = {} }
resolvedCaches._hitSoundLastAt= 0
resolvedCaches._hitNotifyLastAt= 0
resolvedCaches._killNotifyLastAt= 0

local function spawnHitNumber(screenPos, amount)
    if not resolvedCaches.Config.ESP.HitNumbersEnabled then return end
    if #resolvedCaches.hitNumberState.active >= 8 then return end
    local label = table.remove(resolvedCaches.hitNumberState.pool) or Drawing.new("Text")
    label.Text = "-" .. tostring(math.floor(amount + 0.5))
    label.Size = 18
    label.Center = true
    label.Outline = true
    label.Font = resolvedCaches.ESP_FONT
    label.Color = resolvedCaches.Config.ESP.HitNumberColor
    label.Transparency = 0
    label.Position = screenPos
    label.Visible = true
    table.insert(resolvedCaches.hitNumberState.active, { label = label, born = tick(), origin = screenPos })
end

local function updateHitNumbers()
    local now = tick()
    local duration = 0.7
    for i = #resolvedCaches.hitNumberState.active, 1, -1 do
        local fx = resolvedCaches.hitNumberState.active[i]
        local age = now - fx.born
        if age >= duration then
            fx.label.Visible = false
            table.insert(resolvedCaches.hitNumberState.pool, fx.label)
            table.remove(resolvedCaches.hitNumberState.active, i)
        else
            local t = age / duration
            fx.label.Position = Vector2.new(fx.origin.X, fx.origin.Y - t * 30)
            fx.label.Transparency = t
        end
    end
end

local function spawnKillAura(worldPos)
    if not (resolvedCaches.Config.ESP.KillAuraEnabled and resolvedCaches.Config.ESP.KillAuraCustomId ~= "") then return end

    local assetId = resolvedCaches.Config.ESP.KillAuraCustomId
    local template = resolvedCaches.killaura[assetId]
    if template == nil then
        template = resolveAuraTemplate(assetId) or false
        resolvedCaches.killaura[assetId] = template
        if not template then
        end
    end
    if not template then return end

    local clone = template:Clone()
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then
            inst:Destroy()
        end
    end

    local subChildren = {}
    for _, child in ipairs(clone:GetChildren()) do
        if child:IsA("Model") or child:IsA("Folder") then
            table.insert(subChildren, child)
        end
    end
    if #subChildren > 1 then
        for i = 2, #subChildren do subChildren[i]:Destroy() end
    end

    local hasPart = clone:IsA("BasePart") or clone:FindFirstChildWhichIsA("BasePart", true)
    if not hasPart then
        clone:Destroy()
        return
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("BasePart") then
            inst.Anchored = true
            inst.CanCollide = false
            inst.CanQuery = false
            inst.CanTouch = false
            inst.Transparency = 1
        end
    end
    if clone:IsA("BasePart") then
        clone.Anchored = true
        clone.CanCollide = false
        clone.CanQuery = false
        clone.CanTouch = false
        clone.Transparency = 1
    end

    clone.Parent = resolvedCaches.chamsFolder
    if clone:IsA("Model") then
        clone:PivotTo(CFrame.new(worldPos))
    else
        clone.CFrame = CFrame.new(worldPos)
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("ParticleEmitter") then
            pcall(function() inst:Emit(resolvedCaches.Config.ESP.KillAuraEmitCount) end)
        end
    end

    task.delay(resolvedCaches.Config.ESP.KillAuraDuration, function()
        pcall(function() clone:Destroy() end)
    end)
end

resolvedCaches.lastHitChamsTime= 0

local function spawnHitChams(char)
    if not resolvedCaches.Config.ESP.HitChamsEnabled then return end
    if not (char and char.Parent) then return end

    local now = tick()
    if now - resolvedCaches.lastHitChamsTime < resolvedCaches.Config.ESP.HitChamsCooldown then return end
    resolvedCaches.lastHitChamsTime = now

    local holder = Instance.new("Model")
    local clonedAny = false
    for _, inst in ipairs(char:GetDescendants()) do
        if inst:IsA("BasePart") then
            local ok, partClone = pcall(function() return inst:Clone() end)
            if ok and partClone then
                partClone.Anchored = true
                partClone.CanCollide = false
                partClone.CanQuery = false
                partClone.CanTouch = false
                partClone.Massless = true
                partClone.Parent = holder
                clonedAny = true
            end
        end
    end
    if not clonedAny then
        holder:Destroy()
        return
    end

    holder.Parent = resolvedCaches.chamsFolder

    local highlight = Instance.new("Highlight")
    highlight.Adornee = holder
    highlight.FillColor = resolvedCaches.Config.ESP.HitChamsColor
    highlight.FillTransparency = resolvedCaches.Config.ESP.HitChamsFillTransparency
    highlight.OutlineColor = resolvedCaches.Config.ESP.HitChamsOutlineColor
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = resolvedCaches.chamsFolder

    local duration = resolvedCaches.Config.ESP.HitChamsDuration
    local holdTime = duration * 0.4
    local fadeOutTime = duration - holdTime

    task.delay(holdTime, function()
        pcall(function()
            resolvedCaches.TweenService:Create(highlight, TweenInfo.new(fadeOutTime, Enum.EasingStyle.Linear), {
                FillTransparency = 1,
                OutlineTransparency = 1,
            }):Play()
        end)
    end)

    task.delay(duration, function()
        pcall(function() highlight:Destroy() end)
        pcall(function() holder:Destroy() end)
    end)
end

resolvedCaches.hitConfirmHealth= {}
resolvedCaches.lastFireTime= 0

local function updateHitConfirm()
    if not (resolvedCaches.Config.ESP.HitSoundEnabled or resolvedCaches.Config.ESP.HitFXEnabled or resolvedCaches.Config.ESP.HitChamsEnabled
        or resolvedCaches.Config.ESP.HitNotifyEnabled or resolvedCaches.Config.ESP.KillNotifyEnabled or resolvedCaches.Config.ESP.HitNumbersEnabled
        or resolvedCaches.Config.ESP.KillAuraEnabled) then
        return
    end

    for _, plr in ipairs(resolvedCaches.cachedPlayers) do
        if plr ~= resolvedCaches.LocalPlayer and not sameTeam(plr) then
            local char = getCharacterOf(plr)
            local hum = char and char:FindFirstChildOfClass("Humanoid", true)
            if hum then
                local lastHealth = resolvedCaches.hitConfirmHealth[plr]

                if lastHealth and hum.Health < lastHealth then
                    local withinWindow = (tick() - resolvedCaches.lastFireTime) <= resolvedCaches.Config.ESP.HitConfirmWindow
                    local hitPart = getPart(char, resolvedCaches.Config.Aimbot.TargetPart)
                    local isKill = hum.Health <= 0

                    if resolvedCaches.Config.ESP.HitSoundEnabled then
                        playHitSound()
                    end

                    if withinWindow then
                        if resolvedCaches.Config.ESP.HitFXEnabled and hitPart then
                            spawnHitFX(hitPart.Position)
                        end
                        if resolvedCaches.Config.ESP.HitChamsEnabled then
                            spawnHitChams(char)
                        end
                        if resolvedCaches.Config.ESP.HitNumbersEnabled and hitPart then
                            local sp, vis = w2vp(hitPart.Position)
                            if vis then
                                spawnHitNumber(Vector2.new(sp.X, sp.Y), lastHealth - hum.Health)
                            end
                        end
                        if isKill and resolvedCaches.Config.ESP.KillNotifyEnabled then
                            local now = tick()
                            if now - resolvedCaches._killNotifyLastAt >= 0.5 then
                                resolvedCaches._killNotifyLastAt = now
                                pcall(function() resolvedCaches.Library:Notify(plr.Name .. " got tapped by scammerhook.lmao", 3) end)
                            end
                        elseif not isKill and resolvedCaches.Config.ESP.HitNotifyEnabled then
                            local now = tick()
                            if now - resolvedCaches._hitNotifyLastAt >= 0.3 then
                                resolvedCaches._hitNotifyLastAt = now
                                local tool = char:FindFirstChildOfClass("Tool")
                                pcall(function()
                                    resolvedCaches.Library:Notify(plr.Name .. " has been hit by " .. (tool and tool.Name or "something"), 2)
                                end)
                            end
                        end
                    end
                end

                if resolvedCaches.Config.ESP.KillAuraEnabled and lastHealth and lastHealth > 0 and hum.Health <= 0 then
                    local hrp = char:FindFirstChild("HumanoidRootPart", true)
                    if hrp then spawnKillAura(hrp.Position) end
                end

                resolvedCaches.hitConfirmHealth[plr] = hum.Health
            else
                resolvedCaches.hitConfirmHealth[plr] = nil
            end
        end
    end

    for plr in pairs(resolvedCaches.hitConfirmHealth) do
        if not plr.Parent then resolvedCaches.hitConfirmHealth[plr] = nil end
    end
end

-- Role ESP (Murder Mystery 2 and similar): the role is inferred from the tool
-- the player is carrying. Tools live in the character while equipped and in the
-- Backpack otherwise, so both containers are checked. Cached for one second.
resolvedCaches.roleCache = {}
local ROLE_HINTS = {
    Murderer = { "knife", "dagger", "murder" },
    Sheriff  = { "gun", "revolver", "pistol", "sheriff", "colt" },
}

local function roleFromContainer(container)
    if not container then return nil end
    for _, tool in ipairs(container:GetChildren()) do
        if tool:IsA("Tool") then
            local name = string.lower(tool.Name)
            for role, hints in pairs(ROLE_HINTS) do
                for i = 1, #hints do
                    if string.find(name, hints[i], 1, true) then return role end
                end
            end
        end
    end
    return nil
end

local function getPlayerRole(plr)
    local now = tick()
    local cached = resolvedCaches.roleCache[plr]
    if cached and now - cached.at < 1 then return cached.role end

    local role = roleFromContainer(getCharacterOf(plr))
        or roleFromContainer(plr:FindFirstChild("Backpack"))
        or "Innocent"

    resolvedCaches.roleCache[plr] = { at = now, role = role }
    return role
end

local function getRoleColor(role)
    if role == "Murderer" then return resolvedCaches.Config.ESP.RoleMurdererColor end
    if role == "Sheriff" then return resolvedCaches.Config.ESP.RoleSheriffColor end
    return resolvedCaches.Config.ESP.RoleInnocentColor
end

local function updateESPFor(plr, skelDue, myPos, maxDist, isNpc)
    local npcColor = (resolvedCaches.Config.NPC and resolvedCaches.Config.NPC.Color)
        or resolvedCaches.Config.ESP.BoxColor
    if plr == resolvedCaches.LocalPlayer then
        if resolvedCaches.espCache[plr] then resolvedCaches.destroyDrawingSet(resolvedCaches.espCache[plr]); resolvedCaches.espCache[plr] = nil end
        return
    end

    if not isAlive(plr) or sameTeam(plr) then
        local set = resolvedCaches.espCache[plr]
        if set then

            resolvedCaches.hideSet(set)
        end
        return
    end

    local char = getCharacterOf(plr)
    local root = char and char:FindFirstChild("HumanoidRootPart", true)
    local hum  = char and char:FindFirstChildOfClass("Humanoid", true)
    if not root or not hum then
        if resolvedCaches.espCache[plr] then resolvedCaches.hideSet(resolvedCaches.espCache[plr]) end
        return
    end

    local dist = (myPos - root.Position).Magnitude
    if dist > (maxDist or resolvedCaches.Config.ESP.MaxDistance) then
        if resolvedCaches.espCache[plr] then resolvedCaches.hideSet(resolvedCaches.espCache[plr]) end
        return
    end

    local headTop, feetBottom = getHeadAndFeet(char, hum)
    if not headTop then
        if resolvedCaches.espCache[plr] then resolvedCaches.hideSet(resolvedCaches.espCache[plr]) end
        return
    end

    local topSP, onScreenTop = w2vp(headTop)
    local botSP, onScreenBot = w2vp(feetBottom)
    if not (onScreenTop or onScreenBot) or topSP.Z < 0 then
        if resolvedCaches.espCache[plr] then resolvedCaches.hideSet(resolvedCaches.espCache[plr]) end
        return
    end

    local top, bottom = topSP, botSP
    if top.Y > bottom.Y then top, bottom = bottom, top end
    local height = bottom.Y - top.Y
    if height < 4 then
        if resolvedCaches.espCache[plr] then resolvedCaches.hideSet(resolvedCaches.espCache[plr]) end
        return
    end

    local bodyCenter = (headTop + feetBottom) / 2
    local halfHeight = (headTop - feetBottom).Magnitude / 2

    if not resolvedCaches.espCache[plr] then resolvedCaches.espCache[plr] = newDrawingSet() end
    local set = resolvedCaches.espCache[plr]

    local width = math.max(height * 0.45, 8)
    local cx = (top.X + bottom.X) / 2
    local cy = top.Y

    set.box.Color = isNpc and npcColor or resolvedCaches.Config.ESP.BoxColor
    set.name.TextColor3 = isNpc and npcColor or resolvedCaches.Config.ESP.NameColor
    set.hp.TextColor3 = resolvedCaches.Config.ESP.HealthColor
    set.dist.TextColor3 = isNpc and npcColor or resolvedCaches.Config.ESP.NameColor

    if resolvedCaches.Config.ESP.BoxStyle == "3D" then
        set.box.Visible = false

        local rawCFrame, rawSize = char:GetBoundingBox()
        local halfWidth, halfDepth = rawSize.X / 2, rawSize.Z / 2
        local boxCFrame = CFrame.new(bodyCenter) * (rawCFrame - rawCFrame.Position)
        local lines = ensureBox3D(set)
        local corners, anyVisible = {}, false
        for i, m in ipairs(resolvedCaches.BOX3D.CORNERS) do
            local worldCorner = (boxCFrame * CFrame.new(m[1] * halfWidth, m[2] * halfHeight, m[3] * halfDepth)).Position
            local sp, vis = w2vp(worldCorner)
            corners[i] = sp
            anyVisible = anyVisible or vis
        end
        for i, edge in ipairs(resolvedCaches.BOX3D.EDGES) do
            local a, b = corners[edge[1]], corners[edge[2]]
            local line = lines[i]
            if anyVisible then
                line.From = Vector2.new(a.X, a.Y)
                line.To = Vector2.new(b.X, b.Y)
                line.Color = isNpc and npcColor or resolvedCaches.Config.ESP.BoxColor
                line.Visible = true
            else
                line.Visible = false
            end
        end
    else
        if set.box3d then for _, l in ipairs(set.box3d) do l.Visible = false end end

        if resolvedCaches.Config.ESP.BoxStyle == "Filled" then
            set.box.Filled = true
            set.box.Transparency = 0.45
            set.box.Size = Vector2.new(width, height)
            set.box.Position = Vector2.new(cx - width / 2, cy)
            set.box.Visible = true
        elseif resolvedCaches.Config.ESP.BoxStyle == "2D" then
            set.box.Filled = false
            set.box.Size = Vector2.new(width, height)
            set.box.Position = Vector2.new(cx - width / 2, cy)
            set.box.Visible = true
        else
            set.box.Visible = false
        end
    end

    if resolvedCaches.Config.ESP.Skeleton then
        if skelDue or not set.skel then
            local lines = ensureSkel(set)
            local outlines = set.skelOutline or {}
            local map = getBoneMap(char)
            local bones = getSkeletonBones(char, map)
            local color = isNpc and npcColor or resolvedCaches.Config.ESP.SkeletonColor

            for i, pair in ipairs(bones) do
                local pa = findBone(map, pair[1])
                local pb = findBone(map, pair[2])
                local line, outline = lines[i], outlines[i]
                if pa and pb and line then
                    local spA, visA = w2vp(pa.Position)
                    local spB, visB = w2vp(pb.Position)
                    if visA or visB then
                        local a = Vector2.new(spA.X, spA.Y)
                        local b = Vector2.new(spB.X, spB.Y)
                        line.From, line.To = a, b
                        line.Color = color
                        line.Visible = true
                        if outline then
                            outline.From, outline.To = a, b
                            outline.Visible = true
                        end
                    else
                        line.Visible = false
                        if outline then outline.Visible = false end
                    end
                else
                    if line then line.Visible = false end
                    if outline then outline.Visible = false end
                end
            end
            for i = #bones + 1, #lines do
                lines[i].Visible = false
                if outlines[i] then outlines[i].Visible = false end
            end

            -- Head circle: quick "where is the head" read, sized from the real
            -- head part projected into screen space.
            local head = findBone(map, "Head")
            local circle = set.headCircle
            if head and circle then
                local headSP, headVis = w2vp(head.Position)
                local edgeSP = w2vp(head.Position + Vector3.new(head.Size.X * 0.5, 0, 0))
                local radius = math.max((Vector2.new(edgeSP.X, edgeSP.Y) - Vector2.new(headSP.X, headSP.Y)).Magnitude, 4)
                if headVis then
                    circle.Position = Vector2.new(headSP.X, headSP.Y)
                    circle.Radius = math.clamp(radius, 4, 60)
                    circle.Color = color
                    circle.Visible = true
                else
                    circle.Visible = false
                end
            elseif circle then
                circle.Visible = false
            end
        end
    else
        if set.skel then
            for _, l in ipairs(set.skel) do l.Visible = false end
        end
        if set.skelOutline then
            for _, l in ipairs(set.skelOutline) do l.Visible = false end
        end
        if set.headCircle then set.headCircle.Visible = false end
    end

    if resolvedCaches.Config.ESP.ChinaHat then

        local lines = ensureChinaHat(set)
        local headPart = char:FindFirstChild("Head")
        local headPos = headPart and headPart.Position or (bodyCenter + Vector3.new(0, halfHeight, 0))
        local baseCenter = headPos + Vector3.new(0, resolvedCaches.CHINAHAT.BASE_HEIGHT, 0)
        local apexWorld = headPos + Vector3.new(0, resolvedCaches.CHINAHAT.BASE_HEIGHT + resolvedCaches.CHINAHAT.CONE_HEIGHT, 0)
        local apexScreen, apexVis = w2vp(apexWorld)

        local baseScreens, anyBaseVisible = {}, false
        for i = 1, resolvedCaches.CHINAHAT.SIDES do
            local worldPt = baseCenter + resolvedCaches.CHINAHAT.BASE_OFFSETS[i] * resolvedCaches.CHINAHAT.BASE_RADIUS
            local sp, vis = w2vp(worldPt)
            baseScreens[i] = sp
            anyBaseVisible = anyBaseVisible or vis
        end

        if apexVis or anyBaseVisible then
            for i = 1, resolvedCaches.CHINAHAT.SIDES do
                local base = baseScreens[i]
                local nextBase = baseScreens[(i % resolvedCaches.CHINAHAT.SIDES) + 1]

                local rib = lines[i]
                rib.From = Vector2.new(base.X, base.Y)
                rib.To = Vector2.new(apexScreen.X, apexScreen.Y)
                rib.Color = resolvedCaches.Config.ESP.ChinaHatColor
                rib.Visible = true

                local edge = lines[resolvedCaches.CHINAHAT.SIDES + i]
                edge.From = Vector2.new(base.X, base.Y)
                edge.To = Vector2.new(nextBase.X, nextBase.Y)
                edge.Color = resolvedCaches.Config.ESP.ChinaHatColor
                edge.Visible = true
            end
        else
            for _, l in ipairs(lines) do l.Visible = false end
        end
    elseif set.chinaHat then
        for _, l in ipairs(set.chinaHat) do l.Visible = false end
    end

    if resolvedCaches.Config.ESP.Tracers then
        if not set.tracer then
            local line = Drawing.new("Line")
            line.Thickness = 1
            line.Visible = false
            set.tracer = line
        end
        set.tracer.From = getTracerOrigin()
        set.tracer.To = Vector2.new(cx, cy + height)
        set.tracer.Color = isNpc and npcColor or resolvedCaches.Config.ESP.TracerColor
        set.tracer.Visible = true
    elseif set.tracer then
        set.tracer.Visible = false
    end

    if resolvedCaches.Config.ESP.HealthBar then
        local hpPct  = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        -- Thin, rounded bar instead of the old chunky Drawing square.
        local barW   = math.clamp(math.floor(width * 0.05), 2, 4)
        local barX   = cx - width / 2 - barW - 2
        local barH   = height * hpPct
        local barY   = cy + (height - barH)
        -- Hue slides red -> yellow -> green with remaining health, and the
        -- UIGradient gives the fill a light-to-deep vertical gradient.
        local hue    = 0.33 * hpPct
        local topCol = Color3.fromHSV(hue, 0.72, 1)
        local botCol = Color3.fromHSV(hue, 1, 0.62)
        set.hpBarBg.Size     = UDim2.fromOffset(barW, height)
        set.hpBarBg.Position = UDim2.fromOffset(barX, cy)
        set.hpBarBg.Visible  = true
        set.hpBar.Size       = UDim2.fromOffset(barW, math.max(barH, 1))
        set.hpBar.Position   = UDim2.fromOffset(barX, barY)
        set.hpBar.Visible    = true
        if set.hpGradient then
            set.hpGradient.Color = ColorSequence.new(topCol, botCol)
        end
    else
        set.hpBarBg.Visible = false
        set.hpBar.Visible   = false
    end

    local textScale = math.clamp(height / 200, 0.05, 1.3)
    local gap       = 4 * textScale
    local nameSize  = math.max(13, math.floor(16 * textScale))
    local hpSize    = math.max(11, math.floor(13 * textScale))

    if resolvedCaches.Config.ESP.Name or resolvedCaches.Config.ESP.Role then
        local label = plr.Name
        local color = isNpc and npcColor or resolvedCaches.Config.ESP.NameColor
        if resolvedCaches.Config.ESP.Role and not isNpc then
            local role = getPlayerRole(plr)
            label = label .. " [" .. role .. "]"
            color = getRoleColor(role)
        end
        if isNpc then label = "[NPC] " .. label end
        set.name.Text = label
        set.name.TextColor3 = color
        set.name.TextSize = nameSize
        set.name.Position = UDim2.fromOffset(cx, cy - gap)
        set.name.Visible = true
    else
        set.name.Visible = false
    end

    if resolvedCaches.Config.ESP.Health then
        set.hp.Text = math.floor(hum.Health) .. " / " .. math.floor(hum.MaxHealth)
        set.hp.TextSize = hpSize
        set.hp.Position = UDim2.fromOffset(cx, cy + height + gap)
        set.hp.Visible = true
    else
        set.hp.Visible = false
    end

    if resolvedCaches.Config.ESP.Distance then
        set.dist.Text = math.floor(dist) .. "m"
        set.dist.TextSize = hpSize
        set.dist.Position = UDim2.fromOffset(cx, cy + height + gap + hpSize + gap)
        set.dist.Visible = true
    else
        set.dist.Visible = false
    end
end

local function updateESP()
    local espCfg = resolvedCaches.Config.ESP
    local npcCfg = resolvedCaches.Config.NPC
    local espOn = espCfg.Enabled
    local npcOn = npcCfg and npcCfg.ESP

    if not espOn and not npcOn then
        for _, set in pairs(resolvedCaches.espCache) do resolvedCaches.hideSet(set) end
        return
    end

    resolvedCaches.espFrameCounter = resolvedCaches.espFrameCounter + 1
    local skelDue = (resolvedCaches.espFrameCounter % 2 == 0)

    local myChar = resolvedCaches.LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart", true)
    local myPos = myRoot and myRoot.Position or resolvedCaches.Camera.CFrame.Position

    -- One pcall already wraps this whole step in the render loop; a pcall per
    -- player here only added overhead on every ESP tick.
    if espOn then
        for i = 1, #resolvedCaches.cachedPlayers do
            updateESPFor(resolvedCaches.cachedPlayers[i], skelDue, myPos)
        end
    end

    local npcCurrent = nil
    if npcOn then
        npcCurrent = {}
        local npcList = resolvedCaches.npcCache
        for i = 1, #npcList do
            local obj = npcList[i]
            npcCurrent[obj] = true
            updateESPFor(obj, skelDue, myPos, npcCfg.MaxDistance, true)
        end
    end

    for obj, set in pairs(resolvedCaches.espCache) do
        if not obj.Parent then
            resolvedCaches.destroyDrawingSet(set)
            resolvedCaches.espCache[obj] = nil
        elseif obj:IsA("Model") then
            -- Hide NPC sets when NPC ESP is off, or when the model dropped out
            -- of the NPC cache (died, despawned, or lost its Humanoid).
            if not npcOn or not (npcCurrent and npcCurrent[obj]) then
                resolvedCaches.hideSet(set)
            end
        elseif not espOn then
            -- Player ESP was turned off: hide its sets.
            resolvedCaches.hideSet(set)
        end
    end
end

local function clearChamsFor(plr)
    local entry = resolvedCaches.champCache[plr]
    if not entry then return end

    if entry.highlight then pcall(function() entry.highlight:Destroy() end) end
    if entry.gunHighlight then pcall(function() entry.gunHighlight:Destroy() end) end

    for part, mat in pairs(entry.originals) do
        if part.Parent then pcall(function() part.Material = mat end) end
    end

    for _, appearance in pairs(entry.decals) do
        pcall(function() appearance:Destroy() end)
    end

    for part, sa in pairs(entry.surfaceAppearances) do
        if sa and part.Parent then
            pcall(function() sa.Parent = part end)
        end
    end

    resolvedCaches.champCache[plr] = nil
end

local function stripSurfaceAppearance(part, entry)

    if entry.strippedParts[part] then return end
    entry.strippedParts[part] = true
    local sa = part:FindFirstChildOfClass("SurfaceAppearance")
    if sa then
        entry.surfaceAppearances[part] = sa
        sa.Parent = nil
    end
end

local function applyChamSkin(part, entry, resolvedMaterial)
    if resolvedCaches.Config.Chams.Style == "Material" then
        stripSurfaceAppearance(part, entry)
        if entry.originals[part] == nil then
            entry.originals[part] = part.Material
        end
        if resolvedMaterial then pcall(function() part.Material = resolvedMaterial end) end

    elseif resolvedCaches.Config.Chams.Style == "Texture" and resolvedCaches.Config.Chams.TextureId ~= "" then
        stripSurfaceAppearance(part, entry)
        if entry.originals[part] == nil then
            entry.originals[part] = part.Material
        end

        local texture = getResolvedTexture(resolvedCaches.Config.Chams.TextureId) or ("rbxassetid://" .. resolvedCaches.Config.Chams.TextureId)
        local appearance = entry.decals[part]
        if not appearance then
            appearance = Instance.new("SurfaceAppearance")
            appearance.Parent = part
            entry.decals[part] = appearance
        end
        appearance.ColorMap = texture
        appearance.AlphaMode = Enum.AlphaMode.Overlay
    end
end

-- Highlight.Adornee only accepts a Model or BasePart. A Tool is neither, so the
-- old `Adornee = tool` silently failed and gun chams never rendered. Use the
-- tool Handle (or its first BasePart) and recreate the Highlight if Roblox
-- drops it (the global 31-highlight budget is shared with every other script).
local function ensureGunHighlight(entry)
    local hl = entry.gunHighlight
    if hl and hl.Parent then return hl end
    entry.gunHighlight = nil
    local ok, created = pcall(function()
        local highlight = Instance.new("Highlight")
        highlight.Parent = resolvedCaches.ensureChamsFolder()
        return highlight
    end)
    if ok and created then
        entry.gunHighlight = created
        return created
    end
    return nil
end

local function updateGunChams(char, entry)
    if not resolvedCaches.Config.Chams.GunEnabled then
        if entry.gunHighlight then entry.gunHighlight.Enabled = false end
        if entry.gunOriginals then
            for part, mat in pairs(entry.gunOriginals) do
                if part.Parent then pcall(function() part.Material = mat end) end
            end
            entry.gunOriginals = {}
        end
        return
    end

    local tool = char:FindFirstChildOfClass("Tool")
    local adornee = nil
    if tool then
        adornee = tool:FindFirstChild("Handle")
        if not (adornee and adornee:IsA("BasePart")) then
            adornee = tool:FindFirstChildWhichIsA("BasePart", true)
        end
    end

    local hl = ensureGunHighlight(entry)
    if hl then
        hl.Adornee = adornee
        hl.Enabled = adornee ~= nil
        hl.FillColor = resolvedCaches.Config.Chams.GunColor
        hl.FillTransparency = resolvedCaches.Config.Chams.GunFillTransparency
        hl.OutlineColor = resolvedCaches.Config.Chams.GunOutlineColor
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    end

    if resolvedCaches.Config.Chams.GunMaterialEnabled and tool then
        entry.gunOriginals = entry.gunOriginals or {}
        local mat = resolvedCaches.MATERIAL_ENUM_MAP[resolvedCaches.Config.Chams.MaterialName]
        if mat then
            for _, part in ipairs(tool:GetDescendants()) do
                if part:IsA("BasePart") then
                    if not entry.gunOriginals[part] then
                        entry.gunOriginals[part] = part.Material
                    end
                    pcall(function() part.Material = mat end)
                end
            end
        end
    elseif entry.gunOriginals then
        for part, mat in pairs(entry.gunOriginals) do
            if part.Parent then pcall(function() part.Material = mat end) end
        end
        entry.gunOriginals = {}
    end
end

local function ensureBodyHighlight(entry)
    local hl = entry.highlight
    if hl and hl.Parent then return hl end
    entry.highlight = nil
    local ok, created = pcall(function()
        local highlight = Instance.new("Highlight")
        highlight.Parent = resolvedCaches.ensureChamsFolder()
        return highlight
    end)
    if ok and created then
        entry.highlight = created
        return created
    end
    return nil
end

local function applyChamsVisuals(char, entry, fillColor)
    if not (char and char.Parent) then return end
    local hl = ensureBodyHighlight(entry)
    if not hl then return end

    local throughWalls = resolvedCaches.Config.Chams.ThroughWalls
    hl.Adornee = char
    hl.FillColor = fillColor
    hl.FillTransparency = resolvedCaches.Config.Chams.FillTransparency
    hl.OutlineColor = throughWalls
        and resolvedCaches.Config.Chams.WallColor
        or resolvedCaches.Config.Chams.OutlineColor
    hl.OutlineTransparency = throughWalls
        and resolvedCaches.Config.Chams.WallOutlineTransparency
        or resolvedCaches.Config.Chams.OutlineTransparency
    hl.DepthMode = throughWalls
        and Enum.HighlightDepthMode.AlwaysOnTop
        or Enum.HighlightDepthMode.Occluded

    if resolvedCaches.Config.Chams.Style ~= "Material" and next(entry.originals) then
        for part, mat in pairs(entry.originals) do
            if part.Parent then pcall(function() part.Material = mat end) end
        end
        entry.originals = {}
    end
    if resolvedCaches.Config.Chams.Style ~= "Texture" and next(entry.decals) then
        for _, appearance in pairs(entry.decals) do
            pcall(function() appearance:Destroy() end)
        end
        entry.decals = {}
    end

    if resolvedCaches.Config.Chams.Style == "Color" and next(entry.surfaceAppearances) then
        for part, sa in pairs(entry.surfaceAppearances) do
            if sa and part.Parent then
                pcall(function() sa.Parent = part end)
            end
        end
        entry.surfaceAppearances = {}
        entry.strippedParts = {}
    else

        local now = tick()
        if not entry.parts or now - (entry.partsRefreshedAt or 0) >= 1 then
            entry.partsRefreshedAt = now
            local parts = {}
            for _, inst in ipairs(char:GetDescendants()) do
                if inst:IsA("BasePart") then table.insert(parts, inst) end
            end
            entry.parts = parts
        end

        local resolvedMaterial = nil
        if resolvedCaches.Config.Chams.Style == "Material" then
            resolvedMaterial = resolvedCaches.MATERIAL_ENUM_MAP[resolvedCaches.Config.Chams.MaterialName]
        end

        for _, part in ipairs(entry.parts) do
            if part.Parent then
                applyChamSkin(part, entry, resolvedMaterial)
            end
        end
    end

    updateGunChams(char, entry)
end

local function updateChamsFor(plr)
    if plr == resolvedCaches.LocalPlayer or not isAlive(plr) or sameTeam(plr) then
        clearChamsFor(plr)
        return
    end

    local char = getCharacterOf(plr)
    local entry = resolvedCaches.champCache[plr]
    if not entry then
        entry = { originals = {}, decals = {}, surfaceAppearances = {}, strippedParts = {} }
        resolvedCaches.champCache[plr] = entry
    end
    ensureBodyHighlight(entry)

    applyChamsVisuals(char, entry, resolvedCaches.Config.Chams.FillColor)
end

resolvedCaches.selfChamEntry= nil
local function clearSelfChams()
    local entry = resolvedCaches.selfChamEntry
    if not entry then return end
    resolvedCaches.selfChamEntry = nil

    if entry.highlight then pcall(function() entry.highlight:Destroy() end) end
    if entry.gunHighlight then pcall(function() entry.gunHighlight:Destroy() end) end
    for part, mat in pairs(entry.originals) do
        if part.Parent then pcall(function() part.Material = mat end) end
    end
    for _, appearance in pairs(entry.decals) do
        pcall(function() appearance:Destroy() end)
    end
    for part, sa in pairs(entry.surfaceAppearances) do
        if sa and part.Parent then
            pcall(function() sa.Parent = part end)
        end
    end
end

local function updateSelfChams()
    local char = resolvedCaches.Config.Chams.SelfEnabled and resolvedCaches.LocalPlayer.Character
    if not char then
        clearSelfChams()
        return
    end

    if not resolvedCaches.selfChamEntry then
        resolvedCaches.selfChamEntry = { originals = {}, decals = {}, surfaceAppearances = {}, strippedParts = {}, gunOriginals = {} }
    end
    ensureBodyHighlight(resolvedCaches.selfChamEntry)

    local entry = resolvedCaches.selfChamEntry
    local hl = ensureBodyHighlight(entry)
    if hl then
        local throughWalls = resolvedCaches.Config.Chams.ThroughWalls
        hl.Adornee = char
        hl.FillColor = resolvedCaches.Config.Chams.SelfColor
        hl.FillTransparency = resolvedCaches.Config.Chams.SelfFillTransparency
        hl.OutlineColor = throughWalls
            and resolvedCaches.Config.Chams.WallColor
            or resolvedCaches.Config.Chams.SelfOutlineColor
        hl.OutlineTransparency = throughWalls
            and resolvedCaches.Config.Chams.WallOutlineTransparency
            or resolvedCaches.Config.Chams.SelfOutlineTransparency
        hl.DepthMode = throughWalls
            and Enum.HighlightDepthMode.AlwaysOnTop
            or Enum.HighlightDepthMode.Occluded
    end
    if resolvedCaches.Config.Chams.Style ~= "Material" and next(entry.originals) then
        for part, mat in pairs(entry.originals) do
            if part.Parent then pcall(function() part.Material = mat end) end
        end
        entry.originals = {}
    end
    if resolvedCaches.Config.Chams.Style ~= "Texture" and next(entry.decals) then
        for _, appearance in pairs(entry.decals) do
            pcall(function() appearance:Destroy() end)
        end
        entry.decals = {}
    end

    if resolvedCaches.Config.Chams.Style == "Color" and next(entry.surfaceAppearances) then
        for part, sa in pairs(entry.surfaceAppearances) do
            if sa and part.Parent then pcall(function() sa.Parent = part end) end
        end
        entry.surfaceAppearances = {}
        entry.strippedParts = {}
    else
        local now = tick()
        if not entry.parts or now - (entry.partsRefreshedAt or 0) >= 1 then
            entry.partsRefreshedAt = now
            local parts = {}
            for _, inst in ipairs(char:GetDescendants()) do
                if inst:IsA("BasePart") then table.insert(parts, inst) end
            end
            entry.parts = parts
        end
        local resolvedMaterial = resolvedCaches.Config.Chams.Style == "Material" and resolvedCaches.MATERIAL_ENUM_MAP[resolvedCaches.Config.Chams.MaterialName] or nil
        for _, part in ipairs(entry.parts) do
            if part.Parent then applyChamSkin(part, entry, resolvedMaterial) end
        end
    end

    updateGunChams(char, entry)
end

local function updateChams()

    updateSelfChams()

    if not resolvedCaches.Config.Chams.Enabled then
        for plr in pairs(resolvedCaches.champCache) do clearChamsFor(plr) end
        return
    end

    for _, plr in ipairs(resolvedCaches.cachedPlayers) do
        updateChamsFor(plr)
    end

    for plr in pairs(resolvedCaches.champCache) do
        if not plr.Parent then clearChamsFor(plr) end
    end
end

resolvedCaches.chamsCharConns= {}
local function hookChamsCharacterReset(plr)
    if plr == resolvedCaches.LocalPlayer or resolvedCaches.chamsCharConns[plr] then return end
    resolvedCaches.chamsCharConns[plr] = plr.CharacterAdded:Connect(function(char)
        if resolvedCaches.champCache[plr] then clearChamsFor(plr) end

        task.spawn(function()
            local hum = char:WaitForChild("Humanoid", 5)
            if hum and char.Parent then
                hum.Died:Connect(function()
                    if sameTeam(plr) then return end
                    if resolvedCaches.Config.ESP.KillAuraEnabled then
                        local hrp = char:FindFirstChild("HumanoidRootPart", true)
                        if hrp then spawnKillAura(hrp.Position) end
                    end
                    if resolvedCaches.Config.ESP.KillNotifyEnabled then
                        local now = tick()
                        if now - resolvedCaches._killNotifyLastAt >= 0.5 then
                            resolvedCaches._killNotifyLastAt = now
                            pcall(function() resolvedCaches.Library:Notify(plr.Name .. " got tapped by scammerhook.lmao", 3) end)
                        end
                    end
                end)
            end
        end)
    end)
end

for _, plr in ipairs(resolvedCaches.Players:GetPlayers()) do
    hookChamsCharacterReset(plr)
end
resolvedCaches.chamsPlayerAddedConn= resolvedCaches.Players.PlayerAdded:Connect(hookChamsCharacterReset)

resolvedCaches.Players.PlayerAdded:Connect(function(plr)
    table.insert(resolvedCaches.cachedPlayers, plr)
end)
resolvedCaches.Players.PlayerRemoving:Connect(function(plr)
    for i = #resolvedCaches.cachedPlayers, 1, -1 do
        if resolvedCaches.cachedPlayers[i] == plr then table.remove(resolvedCaches.cachedPlayers, i) break end
    end
end)

if resolvedCaches.LocalPlayer then
    resolvedCaches.selfCharAddedConn= resolvedCaches.LocalPlayer.CharacterAdded:Connect(function()
        clearSelfChams()
    end)
end

resolvedCaches.visibilityRaycastParams= RaycastParams.new()
resolvedCaches.visibilityRaycastParams.FilterType = Enum.RaycastFilterType.Exclude

local function isTargetVisible(originPos, targetPos, targetChar, ignoreWallbang)
    -- Wallbang means line of sight is irrelevant for combat targeting, but the
    -- Target Info status still shows the real LOS when ignoreWallbang is true.
    if not ignoreWallbang and resolvedCaches.Config.SilentAim.Wallbang then return true end
    local myChar = resolvedCaches.LocalPlayer.Character
    resolvedCaches.visibilityRaycastParams.FilterDescendantsInstances = myChar and { myChar } or {}

    resolvedCaches._internalRay = true
    local okRay, result = pcall(function()
        return workspace:Raycast(originPos, targetPos - originPos, resolvedCaches.visibilityRaycastParams)
    end)
    resolvedCaches._internalRay = false
    if not okRay then return false end
    if not result then return true end
    return targetChar ~= nil and result.Instance:IsDescendantOf(targetChar)
end

-- Resolves the actual part a combat mode should use. "Closest" and the legacy
-- closest-part toggle both pick the body part nearest the same cursor/center
-- used by the FOV scan, so the HUD/tracer/crosshair agree with the shot.
function resolvedCaches.getTargetPartFor(char, partName, useClosestPart, center)
    if not char then return nil end
    if not (useClosestPart or partName == "Closest") then
        return getPart(char, partName)
    end

    local aimCenter = center or getAimCenter()
    local best, bestDist = nil, math.huge
    for _, inst in ipairs(char:GetDescendants()) do
        if inst:IsA("BasePart") then
            local ok, screenPos, onScreen = pcall(function() return w2vp(inst.Position) end)
            if ok and onScreen and screenPos.Z >= 0 then
                local d = screenDistance(Vector2.new(screenPos.X, screenPos.Y), aimCenter)
                if d < bestDist then best, bestDist = inst, d end
            end
        end
    end
    return best or getPart(char, "HumanoidRootPart")
end

local function getClosestTarget(fovLimit, partName, requireVisible, center, useClosestPart)
    local best, bestDist, bestPos, bestPart = nil, math.huge, nil, nil
    center = center or getAimCenter()
    local eyePos = resolvedCaches.Camera.CFrame.Position
    local partsToCheck = {}
    local closestPartMode = useClosestPart or partName == "Closest"

    -- Shared per-target scan, used for players and (when enabled) NPCs.
    local function considerTarget(targetObj, isNpc)
        if targetObj == resolvedCaches.LocalPlayer or not isAlive(targetObj)
            or sameTeamCombat(targetObj) then return end
        local charForTarget = getCharacterOf(targetObj)
        if not charForTarget then return end

        local npcMax = nil
        if isNpc then
            local npcCfg = resolvedCaches.Config.NPC
            npcMax = npcCfg and npcCfg.MaxDistance or nil
        end

        for i = #partsToCheck, 1, -1 do partsToCheck[i] = nil end
        if closestPartMode then
            for _, inst in ipairs(charForTarget:GetDescendants()) do
                if inst:IsA("BasePart") then table.insert(partsToCheck, inst) end
            end
        else
            local p = getPart(charForTarget, partName)
            if p then table.insert(partsToCheck, p) end
        end

        local foundForPlayer = false
        for _, part in ipairs(partsToCheck) do
            -- Cheap world-distance reject before the projection call for NPCs.
            local tooFar = npcMax ~= nil and (part.Position - eyePos).Magnitude > npcMax
            if not tooFar then
                local okProj, screenPos, onScreen = pcall(function() return w2vp(part.Position) end)
                if okProj and onScreen and screenPos.Z >= 0 then
                    local d = screenDistance(Vector2.new(screenPos.X, screenPos.Y), center)
                    if d <= fovLimit and d < bestDist then
                        if not requireVisible or isTargetVisible(eyePos, part.Position, charForTarget) then
                            best, bestDist, bestPos, bestPart = targetObj, d, part.Position, part
                            foundForPlayer = true
                        end
                    end
                end
            end
        end

        -- Fixed-part mode used to fail completely when Head/HRP was outside
        -- the FOV or named differently in the game. Fall back to the nearest
        -- real body part for that target so the lock/tracer still appear.
        if not foundForPlayer and not closestPartMode then
            local fallback = resolvedCaches.getTargetPartFor(charForTarget, "Closest", true, center)
            if fallback then
                local tooFar = npcMax ~= nil and (fallback.Position - eyePos).Magnitude > npcMax
                if not tooFar then
                    local okProj, screenPos, onScreen = pcall(function() return w2vp(fallback.Position) end)
                    if okProj and onScreen and screenPos.Z >= 0 then
                        local d = screenDistance(Vector2.new(screenPos.X, screenPos.Y), center)
                        if d <= fovLimit and d < bestDist then
                            if not requireVisible or isTargetVisible(eyePos, fallback.Position, charForTarget) then
                                best, bestDist, bestPos, bestPart = targetObj, d, fallback.Position, fallback
                            end
                        end
                    end
                end
            end
        end
    end

    for i = 1, #resolvedCaches.cachedPlayers do
        considerTarget(resolvedCaches.cachedPlayers[i], false)
    end

    local npcCfg = resolvedCaches.Config.NPC
    if npcCfg and npcCfg.Enabled then
        local npcList = resolvedCaches.npcCache
        for i = 1, #npcList do
            considerTarget(npcList[i], true)
        end
    end

    -- Fourth value is the numeric FOV distance (kept for callers/back-compat).
    return best, bestPos, bestPart, bestDist
end

local function pickOrKeepTarget(state, fovLimit, partName, stickyEnabled, requireVisible, center, useClosestPart)
    local aimCenter = center or getAimCenter()
    local best, bestPos, bestPart, bestDist =
        getClosestTarget(fovLimit, partName, requireVisible, aimCenter, useClosestPart)
    -- Defensive guard: if an older return order ever leaks through, bestDist
    -- can be a Vector3. Recover it from bestPos when possible, then force a
    -- numeric distance so the sticky margin can never throw.
    if bestPos ~= nil and type(bestDist) ~= "number" and type(bestPos) == "number" then
        bestDist, bestPos = bestPos, bestDist
    end
    if type(bestDist) ~= "number" then bestDist = math.huge end
    if bestPos ~= nil then
        local okPos, kind = pcall(function() return typeof(bestPos) end)
        if not okPos or kind ~= "Vector3" then
            best, bestPos, bestPart, bestDist = nil, nil, nil, math.huge
            state.target = nil
        end
    end

    if not stickyEnabled then
        state.target = nil
        return best, bestPos, bestPart
    end

    -- Sticky lock: once a player is acquired, stay on that exact player until
    -- the keybind is released or the player becomes invalid (dead / gone /
    -- teammate). No closer player, FOV drift or aim-point jump may steal the
    -- lock, which is what the "stay on that player no matter what" toggle now
    -- guarantees.
    if state.target then
        local plr = state.target
        local stillValid = plr.Parent and isAlive(plr) and not sameTeamCombat(plr)
        local stickyChar = stillValid and getCharacterOf(plr)
        local stickyHum = stickyChar and stickyChar:FindFirstChildOfClass("Humanoid", true)
        if stickyHum then
            local okHp, hp = pcall(function() return stickyHum.Health end)
            if okHp and type(hp) == "number" and hp <= 0 then stillValid = false end
        end
        local part = stickyChar and resolvedCaches.getTargetPartFor(stickyChar, partName, useClosestPart, aimCenter)

        if stillValid and part then
            local okProj, screenPos = pcall(function() return w2vp(part.Position) end)
            -- Only drop the lock if the body is actually behind the camera.
            -- Being off to the side, outside the FOV circle, or behind cover
            -- must not switch to another player while the key is held.
            if okProj and screenPos.Z >= 0 then
                return plr, part.Position, part
            end
        end
        state.target = nil
    end

    state.target = best
    return best, bestPos, bestPart
end

-- Flick bot: on each key press, snap the camera onto the player nearest the
-- mouse/crosshair inside the screen FOV, then short-hold it for a frame or two
-- before letting the normal camera take over again. It deliberately does not
-- fire or move the mouse. Selection is screen-space distance from the live
-- cursor (getAimCenter falls back to viewport centre in locked-crosshair games)
-- so the flick goes to whoever is closest to the mouse, not the nearest body in
-- 3D space or whoever sits inside a camera cone.
local function flickAtNearest()
    local cam = resolvedCaches.Camera
    if not cam then return false end
    local cfg = resolvedCaches.Config.Flick
    local camPos = cam.CFrame.Position
    local center = getAimCenter()
    local useCP = cfg.TargetPart == "Closest"
    local best, bestPos = getClosestTarget(
        cfg.FOV or 160, cfg.TargetPart or "Head", false, center, useCP
    )

    -- FOV is a screen radius; the world-space Range still applies afterwards so
    -- a far-away player that happens to line up with the cursor is ignored.
    if best and bestPos then
        local dist = (bestPos - camPos).Magnitude
        if dist <= 0.1 or dist > (cfg.Range or 600) then
            best, bestPos = nil, nil
        end
    end

    if not best or not bestPos then return false end
    resolvedCaches._flickCFrame = CFrame.lookAt(camPos, bestPos)
    resolvedCaches._flickUntil = tick() + (cfg.Hold or 0.12)
    resolvedCaches._flickTarget = best
    return true
end
resolvedCaches.flickAtNearest = flickAtNearest

local function updateFlickBot()
    local cfg = resolvedCaches.Config.Flick
    local keyOpt = Options and Options.FlickKey
    local held = keyOpt and keyOpt:GetState() or false
    if cfg.Enabled and held and not resolvedCaches._flickKeyWasHeld then
        flickAtNearest()
    end
    resolvedCaches._flickKeyWasHeld = held

    if resolvedCaches._flickUntil and tick() < resolvedCaches._flickUntil and resolvedCaches._flickCFrame then
        local cam = resolvedCaches.Camera
        if cam then cam.CFrame = resolvedCaches._flickCFrame end
    end
end
resolvedCaches.updateFlickBot = updateFlickBot

-- Shared source for the HUD, tracer and crosshair. It uses the same FOV,
-- target part, closest-part mode, visibility check and aim center as the
-- combat system that would actually fire, instead of unrelated radii.
-- Cached once per frame: the tracer and lock-on crosshair both ask for this,
-- and rescanning every player twice per frame is what froze the spin.
resolvedCaches.displayTargetCache = nil
function resolvedCaches.displayCombatTarget(useCombatLock)
    local lockFlag = useCombatLock ~= false
    local frame = resolvedCaches._renderFrame or 0
    local cache = resolvedCaches.displayTargetCache
    if cache and cache.frame == frame and cache.lock == lockFlag then
        return cache.plr, cache.pos, cache.part, cache.source
    end

    local function store(plr, pos, part, source)
        resolvedCaches.displayTargetCache = {
            frame = frame, lock = lockFlag,
            plr = plr, pos = pos, part = part, source = source,
        }
        return plr, pos, part, source
    end

    local silent = resolvedCaches.Config.SilentAim
    local aim = resolvedCaches.Config.Aimbot

    local function insideFov(pos, sourceName)
        if not pos then return false end
        local radius, center
        if sourceName == "Silent Aim" then
            radius, center = silent.FOV, resolvedCaches.getSilentAimCenter()
        else
            radius, center = aim.FOV, getAimCenter()
        end
        local ok, sp, onScreen = pcall(function() return w2vp(pos) end)
        return ok and onScreen and sp.Z >= 0
            and screenDistance(Vector2.new(sp.X, sp.Y), center) <= radius
    end

    if lockFlag then
        local bucket, sourceName = resolvedCaches.getCombatTarget()
        if bucket and bucket.plr and bucket.part then
            local pos = bucket.part.Parent and bucket.part.Position or bucket.pos
            if insideFov(pos, sourceName) then
                return store(bucket.plr, pos, bucket.part, sourceName .. " Lock")
            end
        end
    end

    if silent.Enabled then
        local useCP = silent.UseClosestPart
        local plr, pos, part = getClosestTarget(
            silent.FOV, silent.TargetPart, silent.VisibleCheck,
            resolvedCaches.getMousePos(), useCP
        )
        if plr then return store(plr, pos, part, "Silent Aim FOV") end
    end

    if aim.Enabled then
        local useCP = aim.UseClosestPart or aim.TargetPart == "Closest"
        local plr, pos, part = getClosestTarget(
            aim.FOV, aim.TargetPart, aim.VisibleCheck,
            getAimCenter(), useCP
        )
        if plr then return store(plr, pos, part, "Aimbot FOV") end
    end

    return store(nil, nil, nil, nil)
end

resolvedCaches.TI= {
    frame = nil, inner = nil, accent = nil, headerLabel = nil,
    imageFrame = nil, image = nil, nameLabel = nil, healthLabel = nil,
    healthNumberLabel = nil, distanceLabel = nil, visibleLabel = nil,
    sourceLabel = nil, statusDot = nil, healthBg = nil, healthFill = nil,
    cachedUserId = nil,
}

-- Mirrors Linoria's groupbox exactly: square inset frames, accent highlight,
-- plain themed labels. No custom rounded cards or translucent backdrops.
local function ensureTargetInfoPanel()
    local ti = resolvedCaches.TI
    local lib = resolvedCaches.Library
    if not lib then return end

    local complete = ti.frame and ti.frame.Parent and ti.inner and ti.accent
        and ti.headerLabel and ti.imageFrame and ti.image and ti.nameLabel
        and ti.healthLabel and ti.healthNumberLabel and ti.distanceLabel
        and ti.visibleLabel and ti.sourceLabel and ti.statusDot
        and ti.healthBg and ti.healthFill
    if complete then return end

    -- A partially created panel used to leave nil labels behind, which threw
    -- "attempt to call a nil value" on the next render update. Rebuild the
    -- whole card and drop the old Linoria registry entries with it.
    local oldParts = {
        ti.frame, ti.inner, ti.accent, ti.headerLabel,
        ti.imageFrame, ti.image, ti.nameLabel, ti.healthLabel,
        ti.healthNumberLabel, ti.distanceLabel, ti.visibleLabel,
        ti.sourceLabel, ti.statusDot, ti.healthBg, ti.healthFill,
    }
    for _, inst in ipairs(oldParts) do
        if inst then
            pcall(function()
                if lib.RemoveFromRegistry then lib:RemoveFromRegistry(inst) end
                inst:Destroy()
            end)
        end
    end
    ti.frame, ti.inner, ti.accent, ti.headerLabel = nil, nil, nil, nil
    ti.imageFrame, ti.image, ti.nameLabel, ti.healthLabel = nil, nil, nil, nil
    ti.healthNumberLabel, ti.distanceLabel, ti.visibleLabel = nil, nil, nil
    ti.sourceLabel, ti.statusDot, ti.healthBg, ti.healthFill = nil, nil, nil, nil
    ti.cachedUserId = nil

    local CARD_W, CARD_H = 300, 116
    local BAR_W = 220

    -- Outer BoxOuter / inner BoxInner, copied from Linoria's AddGroupbox.
    ti.frame = lib:Create('Frame', {
        Size = UDim2.fromOffset(CARD_W, CARD_H),
        Position = UDim2.new(0.5, -CARD_W / 2, 1, -136),
        BackgroundColor3 = lib.BackgroundColor,
        BorderColor3 = lib.OutlineColor,
        BorderMode = Enum.BorderMode.Inset,
        BorderSizePixel = 1,
        Visible = false,
        ZIndex = 90,
        Parent = lib.ScreenGui,
    })

    ti.inner = lib:Create('Frame', {
        Size = UDim2.new(1, -2, 1, -2),
        Position = UDim2.fromOffset(1, 1),
        BackgroundColor3 = lib.BackgroundColor,
        BorderColor3 = Color3.new(0, 0, 0),
        BorderSizePixel = 1,
        ZIndex = 91,
        Parent = ti.frame,
    })

    ti.accent = lib:Create('Frame', {
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = lib.AccentColor,
        BorderSizePixel = 0,
        ZIndex = 92,
        Parent = ti.inner,
    })

    ti.headerLabel = lib:CreateLabel({
        Size = UDim2.new(1, 0, 0, 18),
        Position = UDim2.fromOffset(4, 2),
        Text = "TARGET INFO",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 14,
        ZIndex = 92,
        Parent = ti.inner,
    }, true)

    local content = lib:Create('Frame', {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(4, 20),
        Size = UDim2.new(1, -4, 1, -20),
        ZIndex = 1,
        Parent = ti.inner,
    })

    ti.imageFrame = lib:Create('Frame', {
        Size = UDim2.fromOffset(64, 64),
        Position = UDim2.fromOffset(0, 0),
        BackgroundColor3 = lib.BackgroundColor,
        BorderColor3 = lib.OutlineColor,
        BorderMode = Enum.BorderMode.Inset,
        BorderSizePixel = 1,
        ZIndex = 92,
        Parent = content,
    })

    ti.image = lib:Create('ImageLabel', {
        Size = UDim2.new(1, -4, 1, -4),
        Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = lib.BackgroundColor,
        BorderSizePixel = 0,
        ScaleType = Enum.ScaleType.Crop,
        Image = "",
        ZIndex = 93,
        Parent = ti.imageFrame,
    })

    ti.nameLabel = lib:CreateLabel({
        Size = UDim2.fromOffset(224, 20),
        Position = UDim2.fromOffset(72, 0),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 14,
        ZIndex = 92,
        Parent = content,
    }, true)

    ti.sourceLabel = lib:CreateLabel({
        Size = UDim2.fromOffset(224, 15),
        Position = UDim2.fromOffset(72, 18),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 11,
        ZIndex = 92,
        Parent = content,
    }, true)
    pcall(function()
        if type(lib.ChangeItemTheme) == "function" then
            lib:ChangeItemTheme(ti.sourceLabel, { TextColor3 = 'AccentColor' })
        else
            local reg = lib.RegistryMap and lib.RegistryMap[ti.sourceLabel]
            if reg and reg.Properties then reg.Properties.TextColor3 = 'AccentColor' end
        end
    end)

    ti.healthLabel = lib:CreateLabel({
        Size = UDim2.fromOffset(224, 14),
        Position = UDim2.fromOffset(72, 38),
        Text = "HEALTH",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 11,
        ZIndex = 92,
        Parent = content,
    }, true)

    ti.healthBg = lib:Create('Frame', {
        Size = UDim2.fromOffset(BAR_W, 14),
        Position = UDim2.fromOffset(72, 52),
        BackgroundColor3 = lib.BackgroundColor,
        BackgroundTransparency = 0.2,
        BorderColor3 = lib.OutlineColor,
        BorderSizePixel = 1,
        ZIndex = 92,
        Parent = content,
    })

    ti.healthFill = lib:Create('Frame', {
        Size = UDim2.fromOffset(BAR_W, 14),
        Position = UDim2.fromOffset(72, 52),
        BackgroundColor3 = Color3.fromRGB(80, 220, 120),
        BorderSizePixel = 0,
        ZIndex = 93,
        Parent = content,
    })

    ti.healthNumberLabel = lib:CreateLabel({
        Size = UDim2.fromOffset(BAR_W, 14),
        Position = UDim2.fromOffset(72, 52),
        Text = "100 / 100",
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextSize = 11,
        TextStrokeTransparency = 0.35,
        BackgroundTransparency = 1,
        ZIndex = 94,
        Parent = content,
    }, true)

    ti.distanceLabel = lib:CreateLabel({
        Size = UDim2.fromOffset(110, 15),
        Position = UDim2.fromOffset(0, 76),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 11,
        ZIndex = 92,
        Parent = content,
    }, true)

    ti.statusDot = lib:Create('Frame', {
        Size = UDim2.fromOffset(6, 6),
        Position = UDim2.fromOffset(114, 79),
        BackgroundColor3 = Color3.fromRGB(80, 220, 120),
        BorderSizePixel = 0,
        ZIndex = 93,
        Parent = content,
    })

    ti.visibleLabel = lib:CreateLabel({
        Size = UDim2.fromOffset(100, 15),
        Position = UDim2.fromOffset(124, 76),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 11,
        ZIndex = 92,
        Parent = content,
    }, true)
    -- Status color is driven by line of sight, so it must not be overwritten
    -- by a theme refresh.
    pcall(function() if lib.RemoveFromRegistry then lib:RemoveFromRegistry(ti.visibleLabel) end end)

    pcall(function() lib:AddToRegistry(ti.frame, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' }, true) end)
    pcall(function() lib:AddToRegistry(ti.inner, { BackgroundColor3 = 'BackgroundColor' }, true) end)
    pcall(function() lib:AddToRegistry(ti.accent, { BackgroundColor3 = 'AccentColor' }, true) end)
    pcall(function() lib:AddToRegistry(ti.imageFrame, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' }, true) end)
    pcall(function() lib:AddToRegistry(ti.image, { BackgroundColor3 = 'BackgroundColor' }, true) end)
    pcall(function() lib:AddToRegistry(ti.healthBg, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' }, true) end)
end

local function hideTargetInfoPanel()
    local ti = resolvedCaches.TI
    if ti.frame then ti.frame.Visible = false end
    ti.cachedUserId = nil
end

local function updateTargetInfoPanel()
    local cfg = resolvedCaches.Config.TargetInfo
    if not cfg.Enabled then
        hideTargetInfoPanel()
        return
    end

    local aim = resolvedCaches.Config.Aimbot
    local fov = aim.FOV
    if type(fov) ~= "number" then fov = 180 end
    local plr, pos, part, sourceName

    -- Prefer the real Silent Aim / Aimbot lock, then scan with the same FOV and
    -- target part those systems use. This keeps the panel correct even before
    -- a key is held.
    if cfg.UseCombatTarget then
        plr, pos, part, sourceName = resolvedCaches.displayCombatTarget(true)
    end

    if not (plr and pos) then
        plr, pos, part = getClosestTarget(
            fov, aim.TargetPart or "Head", false, getAimCenter(),
            aim.UseClosestPart or aim.TargetPart == "Closest"
        )
        sourceName = "Look"
    end

    -- Last resort: use the Target Info radius so the card still appears in
    -- games where the combat FOV is tiny or completely off-screen.
    local tracerFov = cfg.TracerRadius
    if type(tracerFov) ~= "number" then tracerFov = 400 end
    if not (plr and pos) and tracerFov > fov then
        plr, pos, part = getClosestTarget(tracerFov, "Closest", false, getAimCenter(), true)
        sourceName = "Nearby"
    end

    if not (plr and pos) then
        hideTargetInfoPanel()
        return
    end

    ensureTargetInfoPanel()
    local ti = resolvedCaches.TI
    if not (ti.frame and ti.image and ti.nameLabel and ti.healthLabel
        and ti.healthNumberLabel and ti.distanceLabel and ti.visibleLabel
        and ti.sourceLabel and ti.statusDot and ti.healthFill) then
        return
    end
    ti.frame.Visible = true

    local char = getCharacterOf(plr)
    local hum = char and char:FindFirstChildOfClass("Humanoid", true)
    local maxHp = hum and hum.MaxHealth or 100
    if type(maxHp) ~= "number" or maxHp <= 0 then maxHp = 100 end
    local hp = hum and type(hum.Health) == "number" and math.clamp(hum.Health, 0, maxHp) or 0
    local ratio = math.clamp(hp / maxHp, 0, 1)

    local hpText = hum and (math.floor(hp + 0.5) .. " / " .. math.floor(maxHp + 0.5)) or "? / ?"
    ti.nameLabel.Text = plr.Name
    ti.healthLabel.Text = "HEALTH"
    ti.healthNumberLabel.Text = hpText

    ti.healthFill.Size = UDim2.fromOffset(math.max(1, 220 * ratio), 14)
    ti.healthFill.BackgroundColor3 = ratio > 0.6
        and Color3.fromRGB(80, 220, 120)
        or (ratio > 0.3 and Color3.fromRGB(245, 190, 70) or Color3.fromRGB(235, 75, 75))

    if cfg.ShowDistance then
        local okDist, dist = pcall(function()
            return (pos - resolvedCaches.Camera.CFrame.Position).Magnitude
        end)
        ti.distanceLabel.Text = (okDist and type(dist) == "number")
            and (math.floor(dist + 0.5) .. "m") or ""
    else
        ti.distanceLabel.Text = ""
    end

    if cfg.ShowSource then
        local src = tostring(sourceName or "Look")
        local partName = part and part.Name or ""
        ti.sourceLabel.Text = partName ~= "" and (src .. "  |  " .. partName) or src
        ti.sourceLabel.Visible = true
    else
        ti.sourceLabel.Text = ""
        ti.sourceLabel.Visible = false
    end

    local okVisible, visible = pcall(function()
        return isTargetVisible(resolvedCaches.Camera.CFrame.Position, pos, char, true)
    end)
    local inSight = okVisible and visible == true
    local statusColor = inSight
        and Color3.fromRGB(80, 220, 120)
        or Color3.fromRGB(235, 90, 90)
    ti.visibleLabel.Text = inSight and "Visible" or "No LOS"
    ti.visibleLabel.TextColor3 = statusColor
    ti.statusDot.BackgroundColor3 = statusColor

    local userId = (typeof(plr) == "Instance" and plr:IsA("Player")) and plr.UserId or nil
    if userId then
        if ti.cachedUserId ~= userId then
            ti.cachedUserId = userId
            ti.image.Image = ""
            local imageAtRequest = ti.image
            task.spawn(function()
                local ok, content = pcall(function()
                    return resolvedCaches.Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
                end)
                if ok and content and ti.cachedUserId == userId
                    and ti.image == imageAtRequest and imageAtRequest.Parent then
                    imageAtRequest.Image = content
                end
            end)
        end
    elseif ti.cachedUserId ~= nil then
        -- NPC target: no avatar, just clear whatever player image was showing.
        ti.cachedUserId = nil
        ti.image.Image = ""
    end
end

local function registerShotAttempt()
    resolvedCaches.lastFireTime = tick()
end

-- Some FPS games block firing while their local sprint flag/key is active.
-- Release the sprint keys and clear common sprint attributes just around the
-- shot, then restore them so the player keeps sprinting normally.
resolvedCaches.SPRINT_KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }
resolvedCaches.SPRINT_NAMES = {
    "Sprinting", "IsSprinting", "Sprint", "isSprinting", "sprinting", "sprint",
}

function resolvedCaches.beginSprintBypass()
    if not resolvedCaches.Config.Combat.ShootWhileSprinting then return end
    resolvedCaches._sprintBypassCount = resolvedCaches._sprintBypassCount + 1
    if resolvedCaches._sprintBypassCount > 1 then return end

    local state = { keys = {}, attrs = {}, bools = {} }
    local vim = game:GetService("VirtualInputManager")
    for _, key in ipairs(resolvedCaches.SPRINT_KEYS) do
        local ok, down = pcall(function() return resolvedCaches.UserInputService:IsKeyDown(key) end)
        if ok and down then table.insert(state.keys, key) end
        pcall(function() vim:SendKeyEvent(key, false, false, game) end)
    end

    local char = resolvedCaches.LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart", true)
    for _, inst in ipairs({ char, hum, hrp }) do
        if inst then
            for _, name in ipairs(resolvedCaches.SPRINT_NAMES) do
                local ok, value = pcall(function() return inst:GetAttribute(name) end)
                if ok and value == true then
                    pcall(function() inst:SetAttribute(name, false) end)
                    table.insert(state.attrs, { inst, name })
                end
            end
        end
    end

    if char then
        pcall(function()
            for _, obj in ipairs(char:GetDescendants()) do
                local name = string.lower(obj.Name)
                if obj:IsA("BoolValue")
                    and (name == "sprinting" or name == "issprinting" or name == "sprint")
                    and obj.Value then
                    pcall(function() obj.Value = false end)
                    table.insert(state.bools, obj)
                end
            end
        end)
    end
    resolvedCaches._sprintBypassState = state
end

function resolvedCaches.endSprintBypass()
    resolvedCaches._sprintBypassCount = math.max(0, resolvedCaches._sprintBypassCount - 1)
    if resolvedCaches._sprintBypassCount > 0 then return end
    local state = resolvedCaches._sprintBypassState
    if not state then return end

    local vim = game:GetService("VirtualInputManager")
    for _, key in ipairs(state.keys) do
        pcall(function() vim:SendKeyEvent(key, true, false, game) end)
    end
    for _, entry in ipairs(state.attrs) do
        pcall(function() entry[1]:SetAttribute(entry[2], true) end)
    end
    for _, obj in ipairs(state.bools) do
        pcall(function() obj.Value = true end)
    end
    resolvedCaches._sprintBypassState = nil
end

function resolvedCaches.sprintShotWindow(seconds)
    resolvedCaches.beginSprintBypass()
    task.delay(seconds or 0.35, function()
        resolvedCaches.endSprintBypass()
    end)
end

local function updateCameraFOV()
    if resolvedCaches.Config.Camera.FOVEnabled then
        resolvedCaches.Camera.FieldOfView = resolvedCaches.Config.Camera.FOV
    end
end

-- Some games hard-lock the camera into first person and hide the local body.
-- Restore the body, hide the camera-attached viewmodel, then re-assert
-- Custom/Follow after the game's own camera update so the lock cannot stick.
local function isBodyPartName(name)
    local n = tostring(name):lower()
    return n:find("head", 1, true) or n:find("torso", 1, true)
        or n:find("arm", 1, true) or n:find("hand", 1, true)
        or n:find("leg", 1, true) or n:find("foot", 1, true)
        or n:find("handle", 1, true)
end

local function restoreThirdPersonState(state)
    if not state then return end
    for inst, saved in next, state.viewParts or {} do
        pcall(function()
            if saved.transparency ~= nil then inst.Transparency = saved.transparency end
            if saved.visible ~= nil then inst.Visible = saved.visible end
            if saved.enabled ~= nil then inst.Enabled = saved.enabled end
        end)
    end
    for inst, saved in next, state.charParts or {} do
        pcall(function()
            if saved.ltm ~= nil then inst.LocalTransparencyModifier = saved.ltm end
            if saved.transparency ~= nil then inst.Transparency = saved.transparency end
        end)
    end
    for key, value in next, state.playerCamera or {} do
        pcall(function() resolvedCaches.LocalPlayer[key] = value end)
    end
    if state.mouseBehavior ~= nil then
        pcall(function() resolvedCaches.UserInputService.MouseBehavior = state.mouseBehavior end)
    end
    state.viewParts = nil
    state.charParts = nil
    state.playerCamera = nil
    state.mouseBehavior = nil
end

local function captureThirdPersonState(char, state)
    local now = tick()
    if state.nextScan and now < state.nextScan then return end
    state.nextScan = now + 0.2

    local okCam, camParts = pcall(function() return resolvedCaches.Camera:GetDescendants() end)
    if okCam then
        for _, inst in ipairs(camParts) do
            local renderable = inst:IsA("BasePart") or inst:IsA("GuiObject")
                or inst:IsA("Beam") or inst:IsA("Trail")
            if renderable and not state.viewParts[inst] then
                local saved = {}
                local okT, t = pcall(function() return inst.Transparency end)
                if okT then saved.transparency = t end
                local okV, v = pcall(function() return inst.Visible end)
                if okV then saved.visible = v end
                local okE, e = pcall(function() return inst.Enabled end)
                if okE then saved.enabled = e end
                state.viewParts[inst] = saved
            end
        end
    end

    if char then
        local okChar, parts = pcall(function() return char:GetDescendants() end)
        if okChar then
            for _, inst in ipairs(parts) do
                if inst:IsA("BasePart") and not state.charParts[inst] then
                    local okL, ltm = pcall(function() return inst.LocalTransparencyModifier end)
                    local okT, transparency = pcall(function() return inst.Transparency end)
                    state.charParts[inst] = {
                        ltm = okL and ltm or 0,
                        transparency = okT and transparency or nil,
                        body = isBodyPartName(inst.Name),
                    }
                end
            end
        end
    end
end

local function applyThirdPersonVisibility(char, state, hideViewmodel)
    for inst, saved in next, state.viewParts or {} do
        if not inst.Parent then
            state.viewParts[inst] = nil
        elseif hideViewmodel then
            if saved.transparency ~= nil then pcall(function() inst.Transparency = 1 end) end
            if saved.visible ~= nil then pcall(function() inst.Visible = false end) end
            if saved.enabled ~= nil then pcall(function() inst.Enabled = false end) end
        end
    end

    for inst, saved in next, state.charParts or {} do
        if not inst.Parent then
            state.charParts[inst] = nil
        else
            pcall(function() inst.LocalTransparencyModifier = 0 end)
            -- Games often make only the local body fully transparent to fake
            -- first person. Bring those body parts back without touching
            -- intentionally invisible helpers like HumanoidRootPart.
            if saved.body and saved.transparency and saved.transparency >= 0.99 then
                pcall(function() inst.Transparency = 0 end)
            end
        end
    end
end

local function updateForceThirdPerson()
    local cfg = resolvedCaches.Config.Camera
    local char = resolvedCaches.LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local state = resolvedCaches._forceThird

    if not cfg.ForceThirdPerson then
        restoreThirdPersonState(state)
        if state and state.hum and state.hum.Parent then
            pcall(function()
                state.hum.CameraOffset = state.offset
                resolvedCaches.Camera.CameraType = state.cameraType
                resolvedCaches.Camera.CameraSubject = state.subject
            end)
        end
        resolvedCaches._forceThird = nil
        return
    end

    if not hum then return end

    if state and state.hum ~= hum then
        restoreThirdPersonState(state)
        pcall(function()
            if state.hum and state.hum.Parent then
                state.hum.CameraOffset = state.offset
                resolvedCaches.Camera.CameraType = state.cameraType
                resolvedCaches.Camera.CameraSubject = state.subject
            end
        end)
        state = nil
    end

    if not state then
        local okType, cameraType = pcall(function() return resolvedCaches.Camera.CameraType end)
        local okSubject, subject = pcall(function() return resolvedCaches.Camera.CameraSubject end)
        local okOffset, offset = pcall(function() return hum.CameraOffset end)
        local playerCamera = {}
        for _, key in ipairs({ "CameraMode", "CameraMaxZoomDistance", "CameraMinZoomDistance" }) do
            local ok, value = pcall(function() return resolvedCaches.LocalPlayer[key] end)
            if ok then playerCamera[key] = value end
        end
        local okMouse, mouseBehavior = pcall(function() return resolvedCaches.UserInputService.MouseBehavior end)
        state = {
            hum = hum,
            cameraType = okType and cameraType or Enum.CameraType.Custom,
            subject = okSubject and subject or nil,
            offset = okOffset and offset or Vector3.new(0, 0, 0),
            playerCamera = playerCamera,
            mouseBehavior = okMouse and mouseBehavior or nil,
            viewParts = setmetatable({}, { __mode = 'k' }),
            charParts = setmetatable({}, { __mode = 'k' }),
            nextScan = 0,
        }
        resolvedCaches._forceThird = state
    end

    local distance = cfg.ThirdPersonDistance
    if type(distance) ~= "number" then distance = 3.5 end
    distance = math.clamp(distance, 0.5, 12)

    pcall(function()
        local cam = resolvedCaches.Camera
        if cam.CameraType ~= Enum.CameraType.Custom then
            cam.CameraType = Enum.CameraType.Custom
        end
        if cam.CameraSubject ~= hum then cam.CameraSubject = hum end
        local wanted = Vector3.new(0, 0, distance)
        if hum.CameraOffset ~= wanted then hum.CameraOffset = wanted end
    end)

    -- Unlock the player's camera the same way the supplied snippet does. Keep a
    -- minimum zoom while forced third person is on: right-click shift lock used
    -- to zoom all the way to 0 and put the camera inside the character.
    pcall(function()
        local player = resolvedCaches.LocalPlayer
        player.CameraMaxZoomDistance = 99999
        player.CameraMode = Enum.CameraMode.Classic
        local minZoom = math.max(1, distance * 0.75)
        if player.CameraMinZoomDistance ~= minZoom then
            player.CameraMinZoomDistance = minZoom
        end
    end)

    -- Roblox's right-click shift lock can still snap the camera onto the head
    -- before this Last-priority step runs. If the camera is inside the body,
    -- push it straight back along the current look direction without changing
    -- where the player is looking.
    pcall(function()
        local cam = resolvedCaches.Camera
        local head = char:FindFirstChild("Head", true) or char:FindFirstChild("HitboxHead", true)
        local focus = head and head.Position or nil
        if not focus then
            local hrp = char:FindFirstChild("HumanoidRootPart", true)
            focus = hrp and (hrp.Position + Vector3.new(0, 1.5, 0)) or nil
        end
        if not focus then return end
        if (cam.CFrame.Position - focus).Magnitude < distance * 0.4 then
            local look = cam.CFrame.LookVector
            if look.Magnitude > 0 then
                cam.CFrame = CFrame.new(focus - look * distance, focus)
            end
        end
    end)

    if cfg.ShiftLock then
        pcall(function()
            if resolvedCaches.UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
                resolvedCaches.UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
            end
        end)
    elseif state.mouseBehavior ~= nil then
        pcall(function() resolvedCaches.UserInputService.MouseBehavior = state.mouseBehavior end)
    end

    captureThirdPersonState(char, state)
    applyThirdPersonVisibility(char, state, cfg.HideViewmodel ~= false)
end

-- Camera stretch / aspect ratio.
-- The old version did `Camera.CFrame = Camera.CFrame * scale` every frame. That
-- scales whatever the camera currently holds, including last frame's already
-- scaled value, so the scale compounds and the view skews/tumbles (what the
-- user saw as "aspect ratio broken"). Capturing/restoring a base CFrame also
-- fought the aimbot: the restore step wrote last frame's camera back over the
-- aimbot's fresh write, which is why the aspect reset and the aim lock moved.
--
-- Now the scale is applied once, after the camera and aimbot have finished, and
-- removed again at the very start of the next frame before the aimbot reads the
-- camera. Undoing with the inverse matrix only removes our scale and keeps any
-- aim the camera currently holds, so aspect and aim no longer fight.
local camStretchMatrix = nil

local function undoCameraStretch()
    local matrix = camStretchMatrix
    if not matrix then return end
    camStretchMatrix = nil
    local cam = resolvedCaches.Camera
    if not cam then return end
    local inv = matrix:Inverse()
    pcall(function() cam.CFrame = cam.CFrame * inv end)
end
resolvedCaches.undoCameraStretch = undoCameraStretch
-- Kept for the unload path; this is now an inverse-undo, not a base restore.
resolvedCaches.restoreCameraStretch = undoCameraStretch

local function updateCameraStretch()
    local cfg = resolvedCaches.Config.CameraStretch
    if not cfg.Enabled then
        undoCameraStretch()
        return
    end
    local cam = resolvedCaches.Camera
    if not cam then return end

    local sx = math.clamp(tonumber(cfg.X) or 1, 0.1, 2)
    local sy = math.clamp(tonumber(cfg.Y) or 1, 0.1, 2)

    -- Never compound if a previous frame's undo was skipped.
    undoCameraStretch()

    local ok, base = pcall(function() return cam.CFrame end)
    if not ok or not base then return end

    local matrix = CFrame.new(0, 0, 0, sx, 0, 0, 0, sy, 0, 0, 0, 1)
    local applied = pcall(function()
        cam.CFrame = base * matrix
    end)
    if applied then
        camStretchMatrix = matrix
    end
end

resolvedCaches.SKY_PRESETS= {
    Sunset           = "5186800496",
    Night            = "15803128405",
    Space            = "136402262",
    Winter           = "9515174277",
    ClassicRobloxSky = "339406852",
    GhostlyNight     = "248432391",
    GalaxySkybox     = "9016402918",
    HDSpace          = "1121496997",
    NightAlt         = "741300412",
    SunsetAlt        = "97016238",
    -- Extra presets below were checked to be real Model assets named as
    -- skyboxes on the Creator Store (the previous eight ids were image/icon
    -- assets, so LoadAsset never produced a Sky). They still fail soft: if the
    -- model contains no Sky, the original sky is left untouched.
    ForestSky        = "18250008954",
    StormySky        = "150284675",
    SnowyMountain    = "402232085",
    RainbowSky       = "16573649975",
    GreenSky         = "348361280",
    OceanSky         = "158518054",
    EpicNightSky     = "143962526",
    SpaceSkyHD       = "957405638",
    CloudySky        = "111906627292355",
    RetroSky         = "17508776627",
}
resolvedCaches.resolvedSkyCache= {}

resolvedCaches.originalSky= resolvedCaches.Lighting:FindFirstChildOfClass("Sky")
resolvedCaches.customSkyInstance= nil

local function clearCustomSky()
    if resolvedCaches.customSkyInstance then
        pcall(function() resolvedCaches.customSkyInstance:Destroy() end)
        resolvedCaches.customSkyInstance = nil
    end
    if resolvedCaches.originalSky and not resolvedCaches.originalSky.Parent then
        pcall(function() resolvedCaches.originalSky.Parent = resolvedCaches.Lighting end)
    end
end

local function applyCustomSky()
    clearCustomSky()
    if not (resolvedCaches.Config.World.SkyEnabled and resolvedCaches.Config.World.SkyCustomId ~= "") then return end

    local assetId = resolvedCaches.Config.World.SkyCustomId
    local template = resolvedCaches.resolvedSkyCache[assetId]
    if template == nil then
        local numId = tonumber(assetId)
        template = (numId and loadAssetModel(numId)) or false
        if template then

            template = template:IsA("Sky") and template or template:FindFirstChildWhichIsA("Sky", true)
        end
        resolvedCaches.resolvedSkyCache[assetId] = template or false
        if not template then
        end
    end
    if not template then return end

    local clone = template:Clone()
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then inst:Destroy() end
    end
    if resolvedCaches.originalSky then resolvedCaches.originalSky.Parent = nil end
    clone.Parent = resolvedCaches.Lighting
    resolvedCaches.customSkyInstance = clone
end

-- SaveManager replays every saved callback at load. Preset callbacks call
-- applyCustomSky/attachAura, which rebuild dropdowns and can re-enter the same
-- callback. One guard per heavy side effect breaks that loop.
local rawApplyCustomSky = applyCustomSky
applyCustomSky = function()
    if resolvedCaches._inApplySky then return end
    resolvedCaches._inApplySky = true
    local ok, err = pcall(rawApplyCustomSky)
    resolvedCaches._inApplySky = false
    if not ok then warn("[scammerhook] applyCustomSky: " .. tostring(err)) end
end

local function updateWorld()
    local W = resolvedCaches.Config.World

    if W.Fullbright then
        resolvedCaches.Lighting.Brightness = 2
        resolvedCaches.Lighting.ClockTime = W.ClockTime
        resolvedCaches.Lighting.GlobalShadows = false
        resolvedCaches.Lighting.Ambient = Color3.new(1, 1, 1)
        resolvedCaches.Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
    end

    if W.NoFog then
        resolvedCaches.Lighting.FogStart = 100000
        resolvedCaches.Lighting.FogEnd = 100000
    elseif W.FogEnabled then
        resolvedCaches.Lighting.FogColor = W.FogColor
        resolvedCaches.Lighting.FogStart = W.FogStart
        resolvedCaches.Lighting.FogEnd = W.FogEnd
    end

    if W.NoAtmosphere then
        local atm = resolvedCaches.Lighting:FindFirstChildOfClass("Atmosphere")
        if atm then
            resolvedCaches.removedAtmosphere = atm
            atm.Parent = nil
        end
    elseif resolvedCaches.removedAtmosphere then
        resolvedCaches.removedAtmosphere.Parent = resolvedCaches.Lighting
        resolvedCaches.removedAtmosphere = nil
    end

    if W.AtmosphereEnabled then
        local atm = resolvedCaches.Lighting:FindFirstChildOfClass("Atmosphere")
        if not atm then
            atm = Instance.new("Atmosphere")
            atm.Parent = resolvedCaches.Lighting
        end
        atm.Density = W.AtmosphereDensity
        atm.Haze = W.AtmosphereHaze
        atm.Glare = W.AtmosphereGlare
        atm.Color = W.AtmosphereColor
    end

    if W.GlobalShadowsOff then
        resolvedCaches.Lighting.GlobalShadows = false
    end

    if W.BrightnessEnabled then
        resolvedCaches.Lighting.Brightness = W.BrightnessValue
    end

    if W.AmbientEnabled then
        resolvedCaches.Lighting.Ambient = W.AmbientColor
        resolvedCaches.Lighting.OutdoorAmbient = W.AmbientColor
    end

    if W.GravityEnabled then
        workspace.Gravity = W.GravityValue
    end
end

local function restoreFullbright()
    resolvedCaches.Lighting.Brightness = resolvedCaches.originalLighting.Brightness
    resolvedCaches.Lighting.ClockTime = resolvedCaches.originalLighting.ClockTime
    resolvedCaches.Lighting.GlobalShadows = resolvedCaches.originalLighting.GlobalShadows
    resolvedCaches.Lighting.Ambient = resolvedCaches.originalLighting.Ambient
    resolvedCaches.Lighting.OutdoorAmbient = resolvedCaches.originalLighting.OutdoorAmbient
end

local function restoreFog()
    resolvedCaches.Lighting.FogStart = resolvedCaches.originalLighting.FogStart
    resolvedCaches.Lighting.FogEnd = resolvedCaches.originalLighting.FogEnd
    resolvedCaches.Lighting.FogColor = resolvedCaches.originalLighting.FogColor
end

local function restoreWorld()
    restoreFullbright()
    restoreFog()
    clearCustomSky()
    workspace.Gravity = resolvedCaches.originalGravity
    restoreDecals()
    local atm = resolvedCaches.Lighting:FindFirstChildOfClass("Atmosphere")
    if atm then
        if resolvedCaches.originalAtmosphereProps then
            atm.Density = resolvedCaches.originalAtmosphereProps.Density
            atm.Haze = resolvedCaches.originalAtmosphereProps.Haze
            atm.Glare = resolvedCaches.originalAtmosphereProps.Glare
            atm.Color = resolvedCaches.originalAtmosphereProps.Color
            atm.Decay = resolvedCaches.originalAtmosphereProps.Decay
        else
            atm:Destroy()
        end
    end
    if resolvedCaches.removedAtmosphere then
        resolvedCaches.removedAtmosphere.Parent = resolvedCaches.Lighting
        resolvedCaches.removedAtmosphere = nil
    end
end

local function clearHeadDown()
    local head = resolvedCaches._headDownHead
    local original = resolvedCaches._headDownOriginal
    if head and original then
        pcall(function() head.CFrame = original end)
    end
    local neck = resolvedCaches._headDownNeck
    local neckTransform = resolvedCaches._headDownNeckTransform
    if neck and neck.Parent and neckTransform then
        pcall(function() neck.Transform = neckTransform end)
    end
    resolvedCaches._headDownHead = nil
    resolvedCaches._headDownOriginal = nil
    resolvedCaches._headDownNeck = nil
    resolvedCaches._headDownNeckTransform = nil
end

-- Head Down rotates only the neck/head joint. FakeDown tilts HumanoidRootPart
-- and flips the whole body; this keeps the rig upright like a first-person view.
-- Animators overwrite Motor6D.Transform before RenderStep, so this is also run
-- from a Last-priority step below instead of only from the Character step.
local function applyHeadDown(char, angle)
    if not char then return end
    local head = char:FindFirstChild("HitboxHead", true) or char:FindFirstChild("Head", true)
    if not head then return end
    local tilt = CFrame.Angles(-math.rad(math.clamp(angle or 80, 0, 89)), 0, 0)
    local neck = char:FindFirstChild("Neck", true) or head:FindFirstChild("Neck", true)
    if neck and neck:IsA("Motor6D") then
        if resolvedCaches._headDownNeck ~= neck then
            local ok, original = pcall(function() return neck.Transform end)
            resolvedCaches._headDownNeck = neck
            resolvedCaches._headDownNeckTransform = ok and original or nil
        end
        pcall(function() neck.Transform = tilt end)
        return
    end
    if resolvedCaches._headDownHead ~= head then
        local ok, original = pcall(function() return head.CFrame end)
        resolvedCaches._headDownHead = head
        resolvedCaches._headDownOriginal = ok and original or nil
    end
    pcall(function() head.CFrame = CFrame.new(head.Position) * tilt end)
end

local function updateAntiAim()
    local AA = resolvedCaches.Config.AntiAim
    if not AA.Enabled or AA.Mode ~= "Head Down" then clearHeadDown() end
    if not AA.Enabled then return end
    -- Fake Lag owns the root part while active; Head Down only touches the neck
    -- joint, so it is safe (and expected) to keep applying it.
    if AA.Mode ~= "Head Down"
        and resolvedCaches.Config.FakeLag.Enabled and resolvedCaches._fakeLagState.active then
        return
    end
    local char = resolvedCaches.LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart", true)
    if not hrp then return end

    if AA.Mode ~= "Desync" and AA.jitterOffset then

        AA.jitterOffset = nil
    end
    if AA.Mode ~= "Reverse" then
        AA.lastReverseLook = nil
    end
    if AA.Mode == "Spin" then
        AA.angle = (AA.angle + AA.Speed) % 360
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, math.rad(AA.angle), 0)
    elseif AA.Mode == "Jitter" then
        AA.flip = not AA.flip
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, AA.flip and math.rad(90) or math.rad(-90), 0)
    elseif AA.Mode == "Head Down" then
        applyHeadDown(char, AA.HeadDownAngle)
    elseif AA.Mode == "FakeDown" then
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(math.rad(-85), 0, 0)
    elseif AA.Mode == "Desync" then

        local now = tick()
        if now - (AA.lastDesyncPick or 0) >= AA.DesyncInterval then
            AA.lastDesyncPick = now
            AA.desyncOffset = math.rad((math.random() * 2 - 1) * AA.DesyncRange)
        end
        local _, camYaw = resolvedCaches.Camera.CFrame:ToEulerAnglesYXZ()
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, camYaw + (AA.desyncOffset or 0), 0)

        if AA.PositionJitterEnabled then
            if AA.jitterOffset then
                hrp.CFrame = hrp.CFrame - AA.jitterOffset
                AA.jitterOffset = nil
            end
            if now - (AA.lastJitterPick or 0) >= AA.PositionJitterInterval then
                AA.lastJitterPick = now
                local s = AA.PositionJitterStrength
                AA.jitterOffset = Vector3.new((math.random() * 2 - 1) * s, 0, (math.random() * 2 - 1) * s)
                hrp.CFrame = hrp.CFrame + AA.jitterOffset
            end
        end
    elseif AA.Mode == "Reverse" then

        local cf = resolvedCaches.Camera.CFrame
        local moveDir = Vector3.new()
        if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + cf.LookVector end
        if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - cf.LookVector end
        if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - cf.RightVector end
        if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + cf.RightVector end
        moveDir = Vector3.new(moveDir.X, 0, moveDir.Z)

        if moveDir.Magnitude > 0.05 then
            AA.lastReverseLook = -moveDir.Unit
        end
        if AA.lastReverseLook then
            hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + AA.lastReverseLook)
        end
    end
end

resolvedCaches.originalWalkSpeed= nil
resolvedCaches.originalJumpHeight= nil
resolvedCaches.flightVelocity= nil
resolvedCaches.flightAttachment= nil

local function updateSpeed()
    local char = resolvedCaches.LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid", true)
    if not hum then return end

    if resolvedCaches.Config.Movement.SpeedEnabled then
        if resolvedCaches.originalWalkSpeed == nil then resolvedCaches.originalWalkSpeed = hum.WalkSpeed end
        hum.WalkSpeed = resolvedCaches.Config.Movement.Speed
    elseif resolvedCaches.originalWalkSpeed ~= nil then
        hum.WalkSpeed = resolvedCaches.originalWalkSpeed
        resolvedCaches.originalWalkSpeed = nil
    end
end

local function updateJumpBoost()
    local char = resolvedCaches.LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid", true)
    if not hum then return end
    if resolvedCaches.Config.Movement.JumpBoostEnabled then
        if resolvedCaches.originalJumpHeight == nil then resolvedCaches.originalJumpHeight = hum.JumpHeight end
        hum.JumpHeight = resolvedCaches.Config.Movement.JumpHeight
    elseif resolvedCaches.originalJumpHeight ~= nil then
        hum.JumpHeight = resolvedCaches.originalJumpHeight
        resolvedCaches.originalJumpHeight = nil
    end
end

local function updateNoclip()
    if not resolvedCaches.Config.Movement.NoclipEnabled then return end
    local char = resolvedCaches.LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = false
        end
    end
end

-- MoveSploit: hold-to-ghost. Collision changes are cached and refreshed at
-- 4 Hz instead of rewriting every character part on every render frame.
resolvedCaches.moveSploitSavedCF = nil
resolvedCaches.moveSploitActive = false
resolvedCaches.moveSploitKeyWasHeld = false
resolvedCaches.moveSploitParts = {}
resolvedCaches.moveSploitNextRefresh = 0

local function applyMoveSploitCollision(char)
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and resolvedCaches.moveSploitParts[part] == nil then
            local ok, collide = pcall(function() return part.CanCollide end)
            if ok then
                resolvedCaches.moveSploitParts[part] = collide
                if collide then pcall(function() part.CanCollide = false end) end
            end
        end
    end
end

local function restoreMoveSploitCollision()
    for part, collide in pairs(resolvedCaches.moveSploitParts) do
        if part.Parent then pcall(function() part.CanCollide = collide end) end
        resolvedCaches.moveSploitParts[part] = nil
    end
end

local function activateMoveSploit()
    local char = resolvedCaches.LocalPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart", true)
    if not hrp then return end
    -- Store the full CFrame so an optional return keeps the player's rotation.
    resolvedCaches.moveSploitSavedCF = hrp.CFrame
    resolvedCaches.moveSploitActive = true
    resolvedCaches.Config.Movement.MoveSploitEnabled = true
    resolvedCaches.moveSploitNextRefresh = 0
    applyMoveSploitCollision(char)
end

local function deactivateMoveSploit()
    resolvedCaches.moveSploitActive = false
    resolvedCaches.Config.Movement.MoveSploitEnabled = false
    restoreMoveSploitCollision()

    if resolvedCaches.Config.Movement.MoveSploitReturn then
        local char = resolvedCaches.LocalPlayer.Character
        local hrp  = char and char:FindFirstChild("HumanoidRootPart", true)
        if hrp and resolvedCaches.moveSploitSavedCF then
            pcall(function() hrp.CFrame = resolvedCaches.moveSploitSavedCF end)
        end
    end
    resolvedCaches.moveSploitSavedCF = nil
end

local function updateMoveSploit()
    local key = Options and Options.MoveSploitKey
    local held = key and key:GetState() or false
    if held ~= resolvedCaches.moveSploitKeyWasHeld then
        resolvedCaches.moveSploitKeyWasHeld = held
        if held then
            activateMoveSploit()
        else
            deactivateMoveSploit()
        end
    end
    if not resolvedCaches.moveSploitActive then return end

    local now = tick()
    if now < resolvedCaches.moveSploitNextRefresh then return end
    resolvedCaches.moveSploitNextRefresh = now + 0.25
    applyMoveSploitCollision(resolvedCaches.LocalPlayer.Character)
end

local function clearFlight()
    if resolvedCaches.flightVelocity then
        pcall(function() resolvedCaches.flightVelocity:Destroy() end)
        resolvedCaches.flightVelocity = nil
    end
    if resolvedCaches.flightAttachment then
        pcall(function() resolvedCaches.flightAttachment:Destroy() end)
        resolvedCaches.flightAttachment = nil
    end
    local char = resolvedCaches.LocalPlayer.Character
    local hum  = char and char:FindFirstChildOfClass("Humanoid", true)
    if hum then pcall(function() hum.PlatformStand = false end) end
end

-- Fake lag / desync state. The server-visible character stays at serverCF while
-- a local-only body and the camera follow localCF. FireServer packets are never
-- held, so shooting keeps working during the desync window.
resolvedCaches._fakeLagState = {
    counter = 0, frozenCF = nil, releasing = false, releaseCount = 0,
    active = false, phase = "Off", mode = "Server Desync",
    char = nil, serverCF = nil, localCF = nil, lastTick = tick(),
    fakeRoot = nil, clone = nil, offsets = {}, hidden = {},
    originalCameraSubject = nil, verticalVel = 0,
}

resolvedCaches.lagPanel = {
    frame = nil, title = nil, method = nil, state = nil, view = nil, shots = nil,
}

function resolvedCaches.fakeLagRestoreReal(st)
    for part, value in pairs(st.hidden) do
        pcall(function() part.LocalTransparencyModifier = value end)
        st.hidden[part] = nil
    end
end

function resolvedCaches.fakeLagCleanup(st, hrp)
    resolvedCaches.fakeLagRestoreReal(st)

    if st.fakeRoot and resolvedCaches.Camera.CameraSubject == st.fakeRoot then
        pcall(function() resolvedCaches.Camera.CameraSubject = st.originalCameraSubject end)
    end

    if hrp and st.localCF then
        -- Let the server catch up to where the local body actually ended up.
        pcall(function() hrp.CFrame = st.localCF end)
    end

    if st.clone then pcall(function() st.clone:Destroy() end) end
    if st.fakeRoot then pcall(function() st.fakeRoot:Destroy() end) end

    for part in pairs(st.offsets) do st.offsets[part] = nil end
    st.clone, st.fakeRoot, st.originalCameraSubject = nil, nil, nil
    st.serverCF, st.localCF = nil, nil
    st.active, st.releasing = false, false
    st.counter, st.releaseCount, st.verticalVel = 0, 0, 0
    st.phase = "Off"
end

function resolvedCaches.fakeLagEnsurePanel()
    if resolvedCaches.lagPanel.frame then return end
    local lib = resolvedCaches.Library
    local panel = resolvedCaches.lagPanel

    panel.frame = lib:Create('Frame', {
        Size = UDim2.fromOffset(250, 96),
        Position = UDim2.new(0, 12, 1, -122),
        BackgroundColor3 = lib.MainColor,
        BorderColor3 = lib.OutlineColor,
        BorderSizePixel = 1,
        Visible = false,
        Parent = lib.ScreenGui,
    })
    pcall(function() lib:AddToRegistry(panel.frame, { BackgroundColor3 = 'MainColor' }, true) end)

    local function addLine(name, y, size, color)
        panel[name] = lib:CreateLabel({
            Size = UDim2.fromOffset(234, size),
            Position = UDim2.fromOffset(8, y),
            Text = "",
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 12,
            TextColor3 = color or (lib.FontColor or Color3.fromRGB(245, 245, 245)),
            BackgroundTransparency = 1,
            Parent = panel.frame,
        }, true)
    end

    addLine("title", 7, 16, lib.AccentColor)
    addLine("method", 24, 15)
    addLine("state", 41, 15)
    addLine("view", 58, 15)
    addLine("shots", 75, 15)
end

function resolvedCaches.fakeLagSetStatus(st, methodText, viewText, shotsText)
    local stateText = st.phase .. "  " .. math.floor(st.counter) .. "/" .. math.floor(resolvedCaches.Config.FakeLag.Intensity) .. "f"
    local show = resolvedCaches.Config.FakeLag.ShowStatus

    if show then
        resolvedCaches.fakeLagEnsurePanel()
        local p = resolvedCaches.lagPanel
        p.frame.Visible = true
        p.title.Text = "FAKE LAG / DESYNC"
        p.method.Text = "Method: " .. methodText
        p.state.Text = "State: " .. stateText
        p.view.Text = viewText
        p.shots.Text = shotsText
    elseif resolvedCaches.lagPanel.frame then
        resolvedCaches.lagPanel.frame.Visible = false
    end

    pcall(function() if resolvedCaches.lagMenuMethod then resolvedCaches.lagMenuMethod:SetText("Method: " .. methodText) end end)
    pcall(function() if resolvedCaches.lagMenuState then resolvedCaches.lagMenuState:SetText("State: " .. stateText) end end)
    pcall(function() if resolvedCaches.lagMenuView then resolvedCaches.lagMenuView:SetText(viewText) end end)
    pcall(function() if resolvedCaches.lagMenuShots then resolvedCaches.lagMenuShots:SetText(shotsText) end end)
end

function resolvedCaches.fakeLagStart(st, char, hrp, hum, mode)
    st.char, st.mode = char, mode
    st.counter, st.releasing, st.releaseCount = 0, false, 0
    st.active = true
    st.phase = "HOLDING"
    st.lastTick = tick()
    st.verticalVel = 0

    if mode ~= "Server Desync" then
        st.serverCF = hrp.CFrame
        st.localCF = hrp.CFrame
        st.phase = "HOLDING"
        return
    end

    st.serverCF = hrp.CFrame
    st.localCF = hrp.CFrame
    st.originalCameraSubject = resolvedCaches.Camera.CameraSubject

    pcall(function()
        st.fakeRoot = Instance.new("Part")
        st.fakeRoot.Name = "TNDFakeLagRoot"
        st.fakeRoot.Archivable = false
        st.fakeRoot.Size = Vector3.new(2, 1, 2)
        st.fakeRoot.Transparency = 1
        st.fakeRoot.CanCollide = false
        st.fakeRoot.Anchored = true
        st.fakeRoot.CFrame = st.localCF
        st.fakeRoot.Parent = workspace
    end)

    if st.fakeRoot then
        local oldArchivable = char.Archivable
        local okClone, clone = pcall(function()
            char.Archivable = false
            local c = char:Clone()
            char.Archivable = oldArchivable
            return c
        end)
        if not okClone then pcall(function() char.Archivable = oldArchivable end) end

        if okClone and clone then
            clone.Name = "TNDFakeLagBody"
            clone.Archivable = false
            local rootInv = st.serverCF:inverse()
            for _, obj in ipairs(clone:GetDescendants()) do
                if obj:IsA("LuaContainer") then
                    obj:Destroy()
                elseif obj:IsA("BasePart") then
                    pcall(function()
                        obj.CanCollide = false
                        obj.Anchored = true
                        obj.LocalTransparencyModifier = 0
                    end)
                    st.offsets[obj] = rootInv * obj.CFrame
                end
            end
            local cloneHum = clone:FindFirstChildOfClass("Humanoid", true)
            if cloneHum then
                pcall(function()
                    cloneHum.PlatformStand = true
                    cloneHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                end)
            end
            clone.Parent = workspace
            st.clone = clone
        end
    end

    -- Hide the real body only on this client. The server keeps rendering the
    -- frozen copy of it, which is what makes this read as server-side lag.
    for _, obj in ipairs(char:GetDescendants()) do
        if obj:IsA("BasePart") then
            st.hidden[obj] = obj.LocalTransparencyModifier
            pcall(function() obj.LocalTransparencyModifier = 1 end)
        end
    end

    pcall(function() hrp.CFrame = st.serverCF end)
    if st.fakeRoot then
        pcall(function() resolvedCaches.Camera.CameraSubject = st.fakeRoot end)
    end
end

function resolvedCaches.fakeLagStepLocal(st, hrp, hum, dt)
    local moveDir = hum and hum.MoveDirection or Vector3.new(0, 0, 0)
    if typeof(moveDir) ~= "Vector3" then moveDir = Vector3.new(0, 0, 0) end
    if moveDir.Magnitude > 1 then moveDir = moveDir.Unit end

    local cfg = resolvedCaches.Config.Movement
    local speed = cfg.SpeedEnabled and cfg.Speed or (hum and hum.WalkSpeed or 16)
    local vel = moveDir * speed
    local UIS = resolvedCaches.UserInputService

    if cfg.FlightEnabled then
        local up = 0
        if UIS:IsKeyDown(Enum.KeyCode.Space) then up = up + 1 end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.C) then up = up - 1 end
        st.verticalVel = up * cfg.FlightSpeed
    else
        local okState, state = pcall(function() return hum and hum:GetState() end)
        local grounded = okState and (state == Enum.HumanoidStateType.Running
            or state == Enum.HumanoidStateType.Landed) or false
        if UIS:IsKeyDown(Enum.KeyCode.Space) and grounded then
            st.verticalVel = cfg.JumpBoostEnabled and cfg.JumpHeight or math.max(50, hum.JumpPower or 50)
        end
        st.verticalVel = st.verticalVel - workspace.Gravity * dt
    end

    vel = vel + Vector3.new(0, st.verticalVel, 0)
    st.localCF = st.localCF + vel * dt

    local floorY = st.serverCF and st.serverCF.Position.Y or st.localCF.Position.Y
    if st.localCF.Position.Y < floorY then
        st.localCF = CFrame.new(Vector3.new(st.localCF.Position.X, floorY, st.localCF.Position.Z))
        st.verticalVel = 0
    end

    local _, camYaw = resolvedCaches.Camera.CFrame:ToEulerAnglesYXZ()
    st.localCF = CFrame.new(st.localCF.Position) * CFrame.Angles(0, camYaw, 0)

    if st.fakeRoot then pcall(function() st.fakeRoot.CFrame = st.localCF end) end
    for part, offset in pairs(st.offsets) do
        if part.Parent then pcall(function() part.CFrame = st.localCF * offset end) end
    end

    -- The real body is hidden locally; keep it pinned for the server.
    pcall(function() hrp.CFrame = st.serverCF end)
end

local function updateFakeLag()
    local cfg = resolvedCaches.Config.FakeLag
    local st = resolvedCaches._fakeLagState
    local char = resolvedCaches.LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart", true)
    local hum = char and char:FindFirstChildOfClass("Humanoid", true)

    local now = tick()
    local dt = math.clamp(now - (st.lastTick or now), 0, 0.1)
    st.lastTick = now

    if not cfg.Enabled then
        if st.active then resolvedCaches.fakeLagCleanup(st, hrp) end
        resolvedCaches.fakeLagSetStatus(st, "Off", "You: normal", "Shots: normal")
        return
    end

    if not (char and hrp and hum) then
        if st.active then resolvedCaches.fakeLagCleanup(st, hrp) end
        resolvedCaches.fakeLagSetStatus(st, "Waiting for character", "You: normal", "Shots: normal")
        return
    end

    if st.active and st.char ~= char then
        resolvedCaches.fakeLagCleanup(st, hrp)
    end

    local mode = cfg.Method == "Client Freeze" and "Client Freeze" or "Server Desync"
    local methodText = mode == "Server Desync"
        and "Server Desync (local body / frozen server view)"
        or "Client Freeze (you also lag)"

    if not st.active then
        resolvedCaches.fakeLagStart(st, char, hrp, hum, mode)
    end

    local shotsText = resolvedCaches.wallbang.active()
        and "Shots: allowed + through walls"
        or "Shots: allowed (desync active)"
    local viewText = st.mode == "Server Desync"
        and "You: moving  |  Server: frozen"
        or "You: frozen  |  Server: frozen"

    if st.releasing then
        st.releaseCount = st.releaseCount - 1
        if st.releaseCount <= 0 then
            resolvedCaches.fakeLagCleanup(st, hrp)
            st.phase = "CATCH-UP"
            resolvedCaches.fakeLagSetStatus(st, methodText, "You: synced  |  Server: caught up", "Shots: allowed")
            return
        end
        st.phase = "CATCH-UP"
        resolvedCaches.fakeLagSetStatus(st, methodText, viewText, shotsText)
        return
    end

    st.counter = st.counter + 1

    if st.mode == "Server Desync" then
        resolvedCaches.fakeLagStepLocal(st, hrp, hum, dt)
    else
        pcall(function() hrp.CFrame = st.serverCF end)
    end

    if st.counter >= math.max(1, math.floor(cfg.Intensity)) then
        st.releasing = true
        st.releaseCount = math.max(1, math.floor(cfg.ReleaseFrames or 3))
        if st.mode == "Server Desync" then
            resolvedCaches.fakeLagRestoreReal(st)
            if st.fakeRoot and resolvedCaches.Camera.CameraSubject == st.fakeRoot then
                pcall(function() resolvedCaches.Camera.CameraSubject = st.originalCameraSubject end)
            end
            if st.clone then pcall(function() st.clone:Destroy() end) end
            if st.fakeRoot then pcall(function() st.fakeRoot:Destroy() end) end
            st.clone, st.fakeRoot = nil, nil
            for part in pairs(st.offsets) do st.offsets[part] = nil end
            pcall(function() hrp.CFrame = st.localCF end)
        end
        st.counter = 0
    end

    resolvedCaches.fakeLagSetStatus(st, methodText, viewText, shotsText)
end

local function updateFlight()
    if not resolvedCaches.Config.Movement.FlightEnabled then
        clearFlight()
        return
    end

    local char = resolvedCaches.LocalPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart", true)
    local hum  = char and char:FindFirstChildOfClass("Humanoid", true)
    if not hrp or not hum then
        clearFlight()
        return
    end

    if not resolvedCaches.flightVelocity or resolvedCaches.flightVelocity.Parent ~= hrp then
        clearFlight()
        resolvedCaches.flightAttachment = Instance.new("Attachment")
        resolvedCaches.flightAttachment.Parent = hrp

        -- LinearVelocity is not in Framebreak's InjectedMovers scan list
        resolvedCaches.flightVelocity = Instance.new("LinearVelocity")
        resolvedCaches.flightVelocity.Attachment0 = resolvedCaches.flightAttachment
        resolvedCaches.flightVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
        resolvedCaches.flightVelocity.MaxForce = math.huge
        resolvedCaches.flightVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
        resolvedCaches.flightVelocity.VectorVelocity = Vector3.zero
        resolvedCaches.flightVelocity.Parent = hrp
    end

    pcall(function() hum.PlatformStand = true end)

    local dir = Vector3.zero
    local cf  = resolvedCaches.Camera.CFrame
    if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cf.LookVector end
    if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cf.LookVector end
    if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cf.RightVector end
    if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cf.RightVector end
    if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
    if resolvedCaches.UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end

    resolvedCaches.flightVelocity.VectorVelocity = (dir.Magnitude > 0) and (dir.Unit * resolvedCaches.Config.Movement.FlightSpeed) or Vector3.zero
end

resolvedCaches.emoteTrack= nil

local function stopEmote()
    if resolvedCaches.emoteTrack then
        pcall(function() resolvedCaches.emoteTrack:Stop(0) end)
        pcall(function() resolvedCaches.emoteTrack:Destroy() end)
    end
    resolvedCaches.emoteTrack = nil
end

-- Build the Animation straight from the user's id. Do NOT InsertService-load or
-- game:GetObjects the id: those pulls load foreign content into the DataModel
-- and are what made enabling an emote reset the character on some games.
local function resolveEmoteAnimation(id)
    local raw = tostring(id or "")
    local numeric = raw:match("rbxassetid://(%d+)")
        or raw:match("[?&]id=(%d+)")
        or raw:match("^(%d+)$")
        or raw:match("(%d+)")
    local animation = Instance.new("Animation")
    if numeric then
        animation.AnimationId = "rbxassetid://" .. numeric
    else
        animation.AnimationId = raw
    end
    return animation
end

local function loadEmote()
    if not (resolvedCaches.Config.Emote.Enabled and resolvedCaches.Config.Emote.Id ~= "") then
        stopEmote()
        return
    end

    local char = resolvedCaches.LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid", true)
    if not hum then
        stopEmote()
        return
    end

    local animator = hum:FindFirstChildOfClass("Animator")
    if not animator then
        local ok
        ok, animator = pcall(function() return hum:WaitForChild("Animator", 2) end)
        if not ok then animator = nil end
    end
    if not animator then
        stopEmote()
        return
    end

    local animation = resolveEmoteAnimation(resolvedCaches.Config.Emote.Id)

    local ok, track = pcall(function() return animator:LoadAnimation(animation) end)
    if not (ok and track) then
        pcall(function() resolvedCaches.Library:Notify("Emote: couldn't load animation " .. tostring(resolvedCaches.Config.Emote.Id), 3) end)
        return
    end

    -- Swap only after the new track loaded, so a bad id can never stop the
    -- currently playing emote or leave the rig in a half-reset pose.
    stopEmote()

    pcall(function() track.Priority = Enum.AnimationPriority.Action4 end)
    track.Looped = resolvedCaches.Config.Emote.Loop
    local okPlay = pcall(function() track:Play(0.1) end)
    if not okPlay then
        pcall(function() track:Destroy() end)
        pcall(function() resolvedCaches.Library:Notify("Emote: couldn't play animation " .. tostring(resolvedCaches.Config.Emote.Id), 3) end)
        return
    end
    pcall(function() track:AdjustSpeed(resolvedCaches.Config.Emote.Speed) end)
    resolvedCaches.emoteTrack = track
    pcall(function() resolvedCaches.Library:Notify("Emote loaded (" .. tostring(resolvedCaches.Config.Emote.Id) .. ")", 2) end)
end

local function updateEmote()
    if not (resolvedCaches.Config.Emote.Enabled and resolvedCaches.Config.Emote.Id ~= "" and resolvedCaches.Config.Emote.Loop) then return end
    if resolvedCaches.emoteTrack and not resolvedCaches.emoteTrack.IsPlaying then
        pcall(function() resolvedCaches.emoteTrack:Play(0.1) end)
        pcall(function() resolvedCaches.emoteTrack:AdjustSpeed(resolvedCaches.Config.Emote.Speed) end)
    end
end

resolvedCaches.emoteCharAddedConn= resolvedCaches.LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    loadEmote()
end)

resolvedCaches.selfCosmetics= { desc = nil, charKey = nil }

function resolvedCaches.restoreSelfCosmetics()
    local state = resolvedCaches.selfCosmetics
    if not state.saved then return end
    for part, data in pairs(state.saved) do
        if part.Parent then
            pcall(function()
                if data.meshId then
                    if part:IsA("MeshPart") then
                        part.MeshId = data.meshId
                    else
                        local mesh = part:FindFirstChildOfClass("SpecialMesh")
                        if mesh then
                            mesh.MeshType = data.meshType
                            mesh.MeshId = data.meshId
                        end
                    end
                end
                part.Transparency = data.transparency
                if data.createdMesh then
                    local mesh = part:FindFirstChildOfClass("SpecialMesh")
                    if mesh then mesh:Destroy() end
                end
                for inst, alpha in pairs(data.decals) do
                    if inst.Parent then inst.Transparency = alpha end
                end
            end)
        end
    end
    state.saved = nil
    state.charKey = nil
end

-- Purely client-sided: edit the character parts directly instead of applying
-- a HumanoidDescription, so the server can't quietly overwrite it.
local function applySelfCosmetics()
    local headless = resolvedCaches.Config.Visuals.HeadlessEnabled
    local korblox = resolvedCaches.Config.Visuals.KorbloxEnabled
    local char = resolvedCaches.LocalPlayer.Character

    if not (headless or korblox) or not char then
        resolvedCaches.restoreSelfCosmetics()
        return
    end

    local state = resolvedCaches.selfCosmetics
    if state.charKey ~= char then
        resolvedCaches.restoreSelfCosmetics()
        state.charKey = char
        state.saved = {}
    end
    if not state.saved then state.saved = {} end

    local function remember(part)
        if not part then return nil end
        local data = state.saved[part]
        if not data then
            data = { transparency = part.Transparency, decals = {}, meshId = nil, meshType = nil, createdMesh = false }
            state.saved[part] = data
        end
        return data
    end

    local function setMesh(part, meshId)
        local data = remember(part)
        if not data then return end
        if part:IsA("MeshPart") then
            if data.meshId == nil then data.meshId = part.MeshId end
            pcall(function() part.MeshId = meshId end)
        else
            local mesh = part:FindFirstChildOfClass("SpecialMesh")
            if not mesh then
                mesh = Instance.new("SpecialMesh")
                mesh.Parent = part
                data.createdMesh = true
            end
            if data.meshId == nil then
                data.meshId = mesh.MeshId
                data.meshType = mesh.MeshType
            end
            pcall(function()
                mesh.MeshType = Enum.MeshType.FileMesh
                mesh.MeshId = meshId
            end)
        end
    end

    local function hidePart(part)
        local data = remember(part)
        if not data then return end
        pcall(function() part.Transparency = 1 end)
        for _, inst in ipairs(part:GetDescendants()) do
            if inst:IsA("Decal") or inst:IsA("Texture") then
                if data.decals[inst] == nil then data.decals[inst] = inst.Transparency end
                pcall(function() inst.Transparency = 1 end)
            end
        end
    end

    if headless then
        hidePart(char:FindFirstChild("Head", true))
    end

    if korblox then
        local leftLeg = char:FindFirstChild("LeftLeg", true)
        local rightLeg = char:FindFirstChild("RightLeg", true)
        if leftLeg then hidePart(leftLeg) end
        if rightLeg then hidePart(rightLeg) end
        setMesh(leftLeg, "rbxassetid://139607673")
        setMesh(rightLeg, "rbxassetid://139607718")
    end
end

resolvedCaches.selfCosmeticsCharConn= resolvedCaches.LocalPlayer.CharacterAdded:Connect(function()
    -- Restore the old character before it despawns, then wait for the new one.
    resolvedCaches.restoreSelfCosmetics()
    task.wait(0.5)
    applySelfCosmetics()
end)

-- ============================================================
-- Model Changer (local / cosmetic)
-- ============================================================
resolvedCaches.modelChanger = { char = nil, model = nil, preset = nil, customId = nil, saved = {}, procedural = false, yOffset = 0 }

resolvedCaches.MODEL_PRESETS = {
    -- Real Creator Store model asset IDs (AssetType 10). Nothing here is
    -- constructed in Lua; every preset goes through InsertService:LoadAsset.
    ["Tung Tung Tung Sahur"]    = "109369994600403",
    ["Tung Tung Sahur Classic"] = "109368325287962",
    ["Noob"]                    = "9928242954",
    ["Retro Noob NPC"]          = "17077329397",
}

local function clearModelChanger()
    local state = resolvedCaches.modelChanger
    if state.model then pcall(function() state.model:Destroy() end) end
    state.model = nil
    state.char = nil
    state.preset = nil
    state.customId = nil
    state.bindings = nil
    state.scale = nil
    for inst, data in pairs(state.saved) do
        if inst.Parent then
            pcall(function()
                if inst:IsA("BasePart") then
                    inst.LocalTransparencyModifier = data.localTransparency or 0
                else
                    inst.Transparency = data.transparency
                end
            end)
        end
    end
    state.saved = {}
end

local function setAvatarHidden(char, hide)
    local state = resolvedCaches.modelChanger
    if hide then
        for _, inst in ipairs(char:GetDescendants()) do
            if (inst:IsA("BasePart") or inst:IsA("Decal")) and state.saved[inst] == nil then
                state.saved[inst] = {
                    transparency = inst.Transparency,
                    localTransparency = inst:IsA("BasePart") and inst.LocalTransparencyModifier or nil,
                }
                pcall(function()
                    if inst:IsA("BasePart") then
                        inst.LocalTransparencyModifier = 1
                    else
                        inst.Transparency = 1
                    end
                end)
            end
        end
    else
        for inst, data in pairs(state.saved) do
            if inst.Parent then
                pcall(function()
                    if inst:IsA("BasePart") then
                        inst.LocalTransparencyModifier = data.localTransparency or 0
                    else
                        inst.Transparency = data.transparency
                    end
                end)
            end
        end
        state.saved = {}
    end
end

-- Model changer helpers. The preset is fitted to the player's real body height
-- and then every preset part is bound to the matching player body part, so the
-- model mirrors idle/walk/attack limb movement instead of sliding rigidly.

local MOVER_BODY_PART_ORDER = {
    "HumanoidRootPart", "Head",
    "UpperTorso", "LowerTorso", "Torso",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
    "Left Arm", "Right Arm", "Left Leg", "Right Leg",
}

local MOVER_PART_SYNONYMS = {
    head = "Head",
    torso = "UpperTorso",
    uppertorso = "UpperTorso",
    lowertorso = "LowerTorso",
    humanoidrootpart = "HumanoidRootPart",
    root = "HumanoidRootPart",
    leftarm = "LeftUpperArm",
    leftupperarm = "LeftUpperArm",
    leftlowerarm = "LeftLowerArm",
    lefthand = "LeftHand",
    rightarm = "RightUpperArm",
    rightupperarm = "RightUpperArm",
    rightlowerarm = "RightLowerArm",
    righthand = "RightHand",
    leftleg = "LeftUpperLeg",
    leftupperleg = "LeftUpperLeg",
    leftlowerleg = "LeftLowerLeg",
    leftfoot = "LeftFoot",
    rightleg = "RightUpperLeg",
    rightupperleg = "RightUpperLeg",
    rightlowerleg = "RightLowerLeg",
    rightfoot = "RightFoot",
}

local function normalizeRigPartName(name)
    return string.lower((name or ""):gsub("[%s_%-]", ""))
end

local function collectPlayerBodyParts(char)
    local parts, seen = {}, {}
    for _, name in ipairs(MOVER_BODY_PART_ORDER) do
        local p = char:FindFirstChild(name, true)
        if p and p:IsA("BasePart") and not seen[p] then
            seen[p] = true
            parts[#parts + 1] = p
        end
    end
    return parts
end

local function rigBodyHeight(model)
    local head = model:FindFirstChild("Head", true)
    local feet = model:FindFirstChild("LeftFoot", true)
        or model:FindFirstChild("RightFoot", true)
        or model:FindFirstChild("LeftLowerLeg", true)
        or model:FindFirstChild("RightLowerLeg", true)
        or model:FindFirstChild("Left Leg", true)
        or model:FindFirstChild("Right Leg", true)
    if head and feet and head:IsA("BasePart") and feet:IsA("BasePart") then
        local top = head.Position.Y + head.Size.Y * 0.5
        local bottom = feet.Position.Y - feet.Size.Y * 0.5
        if top > bottom then return top - bottom end
    end
    local ok, _, size = pcall(function() return model:GetBoundingBox() end)
    if ok and size and size.Y > 0 then return size.Y end
    return nil
end

local function rigFeetY(char, hrp, hum)
    local ok, cf, size = pcall(function() return char:GetBoundingBox() end)
    if ok and cf and size then return cf.Position.Y - size.Y * 0.5 end
    if hrp then return hrp.Position.Y - ((hum and hum.HipHeight or 2) + 0.05) end
    return nil
end

local function buildModelBindings(char, model, playerParts)
    local byName = {}
    for _, p in ipairs(playerParts) do
        local key = normalizeRigPartName(p.Name)
        if not byName[key] then byName[key] = p end
    end

    local bindings = {}
    for _, mp in ipairs(model:GetDescendants()) do
        if mp:IsA("BasePart") then
            local key = normalizeRigPartName(mp.Name)
            local target = byName[key]
            if not target then
                local syn = MOVER_PART_SYNONYMS[key]
                if syn then
                    local cand = char:FindFirstChild(syn, true)
                    if cand and cand:IsA("BasePart") then target = cand end
                end
            end
            if not target and #playerParts > 0 then
                local bestD = math.huge
                for _, pp in ipairs(playerParts) do
                    local d = (mp.Position - pp.Position).Magnitude
                    if d < bestD then bestD, target = d, pp end
                end
            end
            if target then
                bindings[#bindings + 1] = {
                    part = mp,
                    target = target,
                    offset = target.CFrame:Inverse() * mp.CFrame,
                }
            end
        end
    end
    return bindings
end

local function rebuildModelChanger(char)
    local V = resolvedCaches.Config.Visuals
    local state = resolvedCaches.modelChanger
    clearModelChanger()
    if not char then return end

    local id = nil
    if V.ModelPreset == "Custom" then
        id = tonumber(V.ModelCustomId)
    else
        id = tonumber(resolvedCaches.MODEL_PRESETS[V.ModelPreset])
    end

    local model = id and loadAssetModel(id) or nil
    if not model then
        -- Remember the failure so updateModelChanger does not spam
        -- InsertService:LoadAsset every frame for a bad id.
        state.failedKey = V.ModelPreset .. "|" .. tostring(V.ModelCustomId) .. "|" .. tostring(V.ModelScale) .. "|" .. tostring(char)
        state.failedAt = tick()
        return
    end
    state.failedKey = nil

    -- Wrap loose parts (some assets are a bare MeshPart) so pivot/bounding-box
    -- helpers exist, then strip anything that could run or animate. We drive
    -- every part's CFrame ourselves, so the parts stay anchored.
    if not model:IsA("Model") then
        local wrapper = Instance.new("Model")
        model.Parent = wrapper
        model = wrapper
    end

    for _, inst in ipairs(model:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") or inst:IsA("Humanoid") or inst:IsA("Animator") then
            inst:Destroy()
        elseif inst:IsA("BasePart") then
            inst.Anchored = true
            inst.CanCollide = false
            inst.CanQuery = false
            inst.CanTouch = false
            inst.Massless = true
        end
    end

    if not model.PrimaryPart then
        model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
    end

    -- Exact-size fit. Reset to native scale, measure the model's body height,
    -- then scale it to the player's body height. ModelScale is now a multiplier
    -- where 1 = exactly the player's size.
    pcall(function() model:ScaleTo(1) end)
    local playerParts = collectPlayerBodyParts(char)
    local playerHeight = rigBodyHeight(char)
    local modelHeight = rigBodyHeight(model)
    local userScale = math.clamp(tonumber(V.ModelScale) or 1, 0.1, 5)
    local fit = userScale
    if playerHeight and modelHeight and modelHeight > 0.05 then
        fit = (playerHeight / modelHeight) * userScale
    end
    fit = math.clamp(fit, 0.05, 20)
    pcall(function() model:ScaleTo(fit) end)

    -- Align the scaled model onto the player before binding, so nearest-part
    -- matching lines up with the real body and the offsets start from the
    -- player's current pose.
    local hrp = char:FindFirstChild("HumanoidRootPart", true)
    local hum = char:FindFirstChildOfClass("Humanoid", true)
    if hrp then
        local feetY = rigFeetY(char, hrp, hum) or (hrp.Position.Y - 3)
        local pivot = model:GetPivot()
        local okB, bcf, bsz = pcall(function() return model:GetBoundingBox() end)
        local bottomY = (okB and bcf and bsz) and (bcf.Position.Y - bsz.Y * 0.5) or pivot.Position.Y
        local targetPivotY = feetY + (pivot.Position.Y - bottomY)
        local look = hrp.CFrame.LookVector
        look = Vector3.new(look.X, 0, look.Z)
        if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
        look = look.Unit
        local targetPos = Vector3.new(hrp.Position.X, targetPivotY, hrp.Position.Z)
        pcall(function() model:PivotTo(CFrame.lookAt(targetPos, targetPos + look)) end)
    end

    state.bindings = buildModelBindings(char, model, playerParts)
    state.yOffset = 0
    state.procedural = false
    state.scale = V.ModelScale

    model.Parent = resolvedCaches.ensureChamsFolder()
    state.model = model
    state.char = char
    state.preset = V.ModelPreset
    state.customId = V.ModelCustomId

    if V.ModelHideAvatar then setAvatarHidden(char, true) else setAvatarHidden(char, false) end
end

local function updateModelChanger()
    local V = resolvedCaches.Config.Visuals
    local state = resolvedCaches.modelChanger
    if not V.ModelEnabled or V.ModelPreset == "None" then
        if state.model or next(state.saved) or state.bindings then clearModelChanger() end
        return
    end

    local char = resolvedCaches.LocalPlayer.Character
    if not char then
        if state.model then clearModelChanger() end
        return
    end

    local key = V.ModelPreset .. "|" .. tostring(V.ModelCustomId) .. "|" .. tostring(V.ModelScale) .. "|" .. tostring(char)
    local needsRebuild = state.char ~= char
        or state.preset ~= V.ModelPreset
        or (V.ModelPreset == "Custom" and state.customId ~= V.ModelCustomId)
        or state.scale ~= V.ModelScale
        or not (state.model and state.model.Parent)
    if needsRebuild then
        -- On a failed build (usually an invalid Custom asset id) retry at most
        -- once every 5 seconds instead of once per frame. A different char,
        -- preset or id produces a different key and retries immediately.
        if state.failedKey == key and (tick() - (state.failedAt or 0)) < 5 then
            return
        end
        rebuildModelChanger(char)
        if not state.model then return end
    end

    local model = state.model
    local bindings = state.bindings
    if bindings and #bindings > 0 then
        -- Mirror the player's animated rig: each preset part keeps a fixed
        -- offset from its bound player part, so limbs/walk/attacks carry over.
        for i = 1, #bindings do
            local b = bindings[i]
            local part, target = b.part, b.target
            if part and part.Parent and target and target.Parent then
                part.CFrame = target.CFrame * b.offset
            end
        end
        return
    end

    -- Fallback for a single-part / unrigged model: rigid follow at the feet.
    local hrp = char:FindFirstChild("HumanoidRootPart", true)
    local hum = char:FindFirstChildOfClass("Humanoid", true)
    if not hrp then return end
    local hip = (hum and hum.HipHeight or 2) + 0.05
    local feet = hrp.Position - Vector3.new(0, hip, 0)
    local look = hrp.CFrame.LookVector
    look = Vector3.new(look.X, 0, look.Z)
    if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
    look = look.Unit
    local target = feet + Vector3.new(0, state.yOffset or 0, 0)
    pcall(function() model:PivotTo(CFrame.lookAt(target, target + look)) end)
end
resolvedCaches.updateModelChanger = updateModelChanger
resolvedCaches.clearModelChanger = clearModelChanger

resolvedCaches.modelChangerCharConn = resolvedCaches.LocalPlayer.CharacterAdded:Connect(function()
    task.defer(function()
        clearModelChanger()
        if resolvedCaches.Config.Visuals.ModelEnabled then
            pcall(updateModelChanger)
        end
    end)
end)

local function destroyTrailSet(set)
    for _, entry in ipairs(set) do
        pcall(function() entry.trail:Destroy() end)
        pcall(function() entry.att0:Destroy() end)
        pcall(function() entry.att1:Destroy() end)
    end
end

resolvedCaches.trailState= { main = {}, feet = {} }

local function updateTrails()

    local function makeTrailOn(part, offset, color, lifetime, widthScale)
        local att0 = Instance.new("Attachment")
        att0.Name = "BrutalPvP_TrailAtt0"
        att0.Position = offset
        att0.Parent = part

        local att1 = Instance.new("Attachment")
        att1.Name = "BrutalPvP_TrailAtt1"
        att1.Position = -offset
        att1.Parent = part

        local trail = Instance.new("Trail")
        trail.Attachment0 = att0
        trail.Attachment1 = att1
        trail.Lifetime = lifetime
        trail.MinLength = 0
        trail.FaceCamera = true
        trail.Color = ColorSequence.new(color)

        trail.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.15),
            NumberSequenceKeypoint.new(1, 1),
        })
        trail.WidthScale = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(1, 0.15),
        })
        trail.Parent = part

        return { trail = trail, att0 = att0, att1 = att1, part = part }
    end

    local char = resolvedCaches.LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart", true)

    if not (resolvedCaches.Config.Visuals.TrailEnabled and hrp) then
        if #resolvedCaches.trailState.main > 0 then destroyTrailSet(resolvedCaches.trailState.main); resolvedCaches.trailState.main = {} end
    elseif #resolvedCaches.trailState.main == 0 or resolvedCaches.trailState.main[1].part ~= hrp then
        destroyTrailSet(resolvedCaches.trailState.main)
        resolvedCaches.trailState.main = { makeTrailOn(hrp, Vector3.new(0, 1.2, 0), resolvedCaches.Config.Visuals.TrailColor, resolvedCaches.Config.Visuals.TrailLifetime, resolvedCaches.Config.Visuals.TrailWidth) }
    else
        resolvedCaches.trailState.main[1].trail.Color = ColorSequence.new(resolvedCaches.Config.Visuals.TrailColor)
        resolvedCaches.trailState.main[1].trail.Lifetime = resolvedCaches.Config.Visuals.TrailLifetime
    end

    if not (resolvedCaches.Config.Visuals.FootTrailsEnabled and char) then
        if #resolvedCaches.trailState.feet > 0 then destroyTrailSet(resolvedCaches.trailState.feet); resolvedCaches.trailState.feet = {} end
        return
    end

    local leftFoot = char:FindFirstChild("LeftFoot") or char:FindFirstChild("Left Leg")
    local rightFoot = char:FindFirstChild("RightFoot") or char:FindFirstChild("Right Leg")
    if not (leftFoot and rightFoot) then
        if #resolvedCaches.trailState.feet > 0 then destroyTrailSet(resolvedCaches.trailState.feet); resolvedCaches.trailState.feet = {} end
        return
    end

    if #resolvedCaches.trailState.feet == 0 or resolvedCaches.trailState.feet[1].part ~= leftFoot then
        destroyTrailSet(resolvedCaches.trailState.feet)
        resolvedCaches.trailState.feet = {
            makeTrailOn(leftFoot, Vector3.new(0.3, -0.4, 0), resolvedCaches.Config.Visuals.FootTrailColor, resolvedCaches.Config.Visuals.FootTrailLifetime, resolvedCaches.Config.Visuals.FootTrailWidth * 0.4),
            makeTrailOn(rightFoot, Vector3.new(0.3, -0.4, 0), resolvedCaches.Config.Visuals.FootTrailColor, resolvedCaches.Config.Visuals.FootTrailLifetime, resolvedCaches.Config.Visuals.FootTrailWidth * 0.4),
        }
    else
        for _, entry in ipairs(resolvedCaches.trailState.feet) do
            entry.trail.Color = ColorSequence.new(resolvedCaches.Config.Visuals.FootTrailColor)
            entry.trail.Lifetime = resolvedCaches.Config.Visuals.FootTrailLifetime
        end
    end
end

resolvedCaches.orbitTextState= { parts = nil, angle = 0, count = 0 }

local function destroyOrbitText()
    if resolvedCaches.orbitTextState.parts then
        for _, entry in ipairs(resolvedCaches.orbitTextState.parts) do
            pcall(function() entry.part:Destroy() end)
        end
    end
    resolvedCaches.orbitTextState.parts = nil
    resolvedCaches.orbitTextState.count = 0
end

-- Real 3D text: each pixel of every letter is its own block, and each copy
-- orbits at an even angle. Plastic + brightness scaling keeps it readable
-- without the blown-out glow that Neon produced.
local function buildOrbitText()
    local FONT = {
        t = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.." },
        n = { "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#" },
        d = { "####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####." },
        a = { ".###.", "#...#", "#...#", ".####", "#...#", "#...#", ".####" },
        m = { "#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#", "#...#" },
        ["."] = { ".....", ".....", ".....", ".....", ".....", ".##..", ".##.." },
        l = { "#....", "#....", "#....", "#....", "#....", "#....", "#####" },
        o = { ".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###." },
    }
    local text = "lmao"
    local px, spacing = 0.12, 0.135
    local totalCols = #text * 5 + (#text - 1)
    local count = math.floor(math.clamp(resolvedCaches.Config.Visuals.OrbitTextCount or 1, 1, 8))
    local parts = {}

    for copy = 1, count do
        local colBase = 0
        for i = 1, #text do
            local pat = FONT[text:sub(i, i)]
            if pat then
                for row = 1, 7 do
                    local line = pat[row]
                    for col = 1, 5 do
                        if line:sub(col, col) == "#" then
                            local p = Instance.new("Part")
                            p.Name = "BrutalPvP_OrbitText"
                            p.Size = Vector3.new(px, px, px)
                            p.Material = Enum.Material.SmoothPlastic
                            p.Reflectance = 0
                            p.Anchored = true
                            p.CanCollide = false
                            p.CanQuery = false
                            p.CanTouch = false
                            p.CastShadow = false
                            p.Massless = true
                            p.Parent = resolvedCaches.chamsFolder
                            table.insert(parts, {
                                part = p,
                                copy = copy,
                                offset = Vector3.new(
                                    (colBase + col - 1 - (totalCols - 1) / 2) * spacing,
                                    (3 - (row - 1)) * spacing,
                                    0
                                ),
                            })
                        end
                    end
                end
                colBase = colBase + 6
            end
        end
    end

    resolvedCaches.orbitTextState.parts = parts
    resolvedCaches.orbitTextState.count = count
end

local function updateOrbitText()
    local char = resolvedCaches.LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart", true)
    local count = math.floor(math.clamp(resolvedCaches.Config.Visuals.OrbitTextCount or 1, 1, 8))

    if not (resolvedCaches.Config.Visuals.OrbitTextEnabled and hrp) then
        if resolvedCaches.orbitTextState.parts then destroyOrbitText() end
        return
    end

    if not resolvedCaches.orbitTextState.parts or resolvedCaches.orbitTextState.count ~= count then
        destroyOrbitText()
        buildOrbitText()
    end

    local baseColor = resolvedCaches.Config.Visuals.OrbitTextColor or Color3.new(1, 1, 1)
    local brightness = math.clamp(resolvedCaches.Config.Visuals.OrbitTextBrightness or 0.55, 0.05, 1)
    local color = Color3.new(
        math.clamp(baseColor.R * brightness, 0, 1),
        math.clamp(baseColor.G * brightness, 0, 1),
        math.clamp(baseColor.B * brightness, 0, 1)
    )
    for _, entry in ipairs(resolvedCaches.orbitTextState.parts) do
        entry.part.Color = color
    end

    resolvedCaches.orbitTextState.angle = (resolvedCaches.orbitTextState.angle + resolvedCaches.Config.Visuals.OrbitTextSpeed / 60) % 360
    local radius = resolvedCaches.Config.Visuals.OrbitTextRadius
    for copy = 1, count do
        local rad = math.rad((resolvedCaches.orbitTextState.angle + (copy - 1) * (360 / count)) % 360)
        local offset = Vector3.new(math.cos(rad) * radius, resolvedCaches.Config.Visuals.OrbitTextHeight, math.sin(rad) * radius)
        local position = hrp.Position + offset
        -- Face the player so the block letters stay readable while orbiting.
        local base = CFrame.new(position, hrp.Position)
        for _, entry in ipairs(resolvedCaches.orbitTextState.parts) do
            if entry.copy == copy then
                entry.part.CFrame = base * CFrame.new(entry.offset)
            end
        end
    end
end

local function detachAura()
    if resolvedCaches.activeAura.holder then
        pcall(function() resolvedCaches.activeAura.holder:Destroy() end)
    end
    resolvedCaches.activeAura.holder = nil
    resolvedCaches.activeAura.root = nil
    resolvedCaches.activeAura.offsets = nil
    resolvedCaches.activeAura.attachmentOffsets = nil
    resolvedCaches.activeAura.emitterSizes = nil
    resolvedCaches.activeAura.trailWidths = nil
    resolvedCaches.activeAura.originalSizes = nil
end

function resolvedCaches.scaleNumberSequence(seq, scale)
    local ok, keys = pcall(function() return seq.Keypoints end)
    if not ok or not keys then return seq end
    local scaled = {}
    for _, key in ipairs(keys) do
        table.insert(scaled, NumberSequenceKeypoint.new(
            key.Time, key.Value * scale, (key.Envelope or 0) * scale
        ))
    end
    return NumberSequence.new(scaled)
end

local function attachAura()

    resolvedCaches.auraLoadGen = resolvedCaches.auraLoadGen + 1
    local myGen = resolvedCaches.auraLoadGen

    detachAura()
    if not (resolvedCaches.Config.Aura.Enabled and resolvedCaches.Config.Aura.CustomId ~= "") then return end

    local char = resolvedCaches.LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart", true)
    if not hrp then return end

    local assetId = resolvedCaches.Config.Aura.CustomId
    local template = resolvedCaches.aura[assetId]
    if template == nil then
        template = resolveAuraTemplate(assetId) or false
        resolvedCaches.aura[assetId] = template
        if not template then
        end
    end
    if not template then return end

    local clone = template:Clone()

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then
            inst:Destroy()
        end
    end

    local subChildren = {}
    for _, child in ipairs(clone:GetChildren()) do
        if child:IsA("Model") or child:IsA("Folder") then
            table.insert(subChildren, child)
        end
    end
    if #subChildren > 1 then
        local names = {}
        for _, c in ipairs(subChildren) do table.insert(names, c.Name) end

        if Options and Options.AuraSubPart then
            pcall(function() Options.AuraSubPart:SetValues(names) end)
        end

        local chosen = nil
        for _, c in ipairs(subChildren) do
            if c.Name == resolvedCaches.Config.Aura.SubPart then chosen = c end
        end
        chosen = chosen or subChildren[1]
        for _, c in ipairs(subChildren) do
            if c ~= chosen then c:Destroy() end
        end
    end

    clone.Parent = resolvedCaches.chamsFolder

    local root = clone:IsA("BasePart") and clone or clone:FindFirstChildWhichIsA("BasePart", true)
    if not root then
        clone:Destroy()
        return
    end

    local parts = {}
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("BasePart") then table.insert(parts, inst) end
    end
    if clone:IsA("BasePart") then table.insert(parts, clone) end

    for _, part in ipairs(parts) do
        part.Anchored = (part == root)
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Massless = true
        part.Transparency = 1
    end

    local offsets = {}
    local originalSizes = {}
    local attachmentOffsets = {}
    local emitterSizes = {}
    local trailWidths = {}
    for _, part in ipairs(parts) do
        originalSizes[part] = part.Size
        if part ~= root then
            offsets[part] = root.CFrame:ToObjectSpace(part.CFrame)
        end
    end
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Attachment") then
            attachmentOffsets[inst] = inst.Position
        elseif inst:IsA("ParticleEmitter") then
            emitterSizes[inst] = inst.Size
        elseif inst:IsA("Trail") then
            trailWidths[inst] = { inst.Width0, inst.Width1 }
        end
    end

    root.CFrame = hrp.CFrame
    for part, offset in pairs(offsets) do
        part.CFrame = root.CFrame * offset
    end

    if myGen ~= resolvedCaches.auraLoadGen then

        pcall(function() clone:Destroy() end)
        return
    end

    resolvedCaches.activeAura.holder = clone
    resolvedCaches.activeAura.root = root
    resolvedCaches.activeAura.offsets = offsets
    resolvedCaches.activeAura.originalSizes = originalSizes
    resolvedCaches.activeAura.attachmentOffsets = attachmentOffsets
    resolvedCaches.activeAura.emitterSizes = emitterSizes
    resolvedCaches.activeAura.trailWidths = trailWidths
end

local rawAttachAura = attachAura
attachAura = function()
    if resolvedCaches._inAttachAura then return end
    resolvedCaches._inAttachAura = true
    local ok, err = pcall(rawAttachAura)
    resolvedCaches._inAttachAura = false
    if not ok then warn("[scammerhook] attachAura: " .. tostring(err)) end
end

local function updateAuraFollow()
    local root = resolvedCaches.activeAura.root
    if not (root and root.Parent) then

        if resolvedCaches.Config.Aura.Enabled and resolvedCaches.Config.Aura.CustomId ~= "" then
            attachAura()
        end
        return
    end
    local char = resolvedCaches.LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart", true)
    if not hrp then return end

    local scale = resolvedCaches.Config.Aura.Scale
    root.CFrame = hrp.CFrame
    root.CanCollide = false
    root.CanTouch = false
    root.CanQuery = false
    root.Massless = true
    if resolvedCaches.activeAura.originalSizes and resolvedCaches.activeAura.originalSizes[root] then
        root.Size = resolvedCaches.activeAura.originalSizes[root] * scale
    end

    if resolvedCaches.activeAura.offsets then
        for part, offset in pairs(resolvedCaches.activeAura.offsets) do
            if part.Parent then

                local scaledOffset = CFrame.new(offset.Position * scale) * (offset - offset.Position)
                part.CFrame = root.CFrame * scaledOffset
                part.CanCollide = false
                part.CanTouch = false
                part.CanQuery = false
                part.Massless = true
                local origSize = resolvedCaches.activeAura.originalSizes and resolvedCaches.activeAura.originalSizes[part]
                if origSize then part.Size = origSize * scale end
            end
        end

    end

    -- Attachments and particle/trail sizes don't follow BasePart.Size,
    -- so scale them explicitly to keep the whole aura proportional.
    if resolvedCaches.activeAura.attachmentOffsets then
        for attachment, original in pairs(resolvedCaches.activeAura.attachmentOffsets) do
            if attachment.Parent then attachment.Position = original * scale end
        end
    end
    if resolvedCaches.activeAura.emitterSizes then
        for emitter, original in pairs(resolvedCaches.activeAura.emitterSizes) do
            if emitter.Parent then
                pcall(function()
                    emitter.Size = resolvedCaches.scaleNumberSequence(original, scale)
                end)
            end
        end
    end
    if resolvedCaches.activeAura.trailWidths then
        for trail, widths in pairs(resolvedCaches.activeAura.trailWidths) do
            if trail.Parent then
                pcall(function()
                    trail.Width0 = widths[1] * scale
                    trail.Width1 = widths[2] * scale
                end)
            end
        end
    end
end

resolvedCaches.auraCharConn= resolvedCaches.LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    attachAura()
end)

resolvedCaches._autoRotateDisabled= false
local function restoreAutoRotate()
    if not resolvedCaches._autoRotateDisabled then return end
    local char = resolvedCaches.LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.AutoRotate = true end
    resolvedCaches._autoRotateDisabled = false
end

-- Look At Target turns the character rig, not the camera. This keeps the view
-- free (works without shift lock) and is shared by Aimbot and Silent Aim.
function resolvedCaches.faceRig(targetPos)
    local char = resolvedCaches.LocalPlayer.Character
    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
    local hum  = char and char:FindFirstChildOfClass("Humanoid")
    if not (hrp and hum) then return end
    if hum.AutoRotate then
        hum.AutoRotate = false
        resolvedCaches._autoRotateDisabled = true
    end
    resolvedCaches.rigLookWanted = true
    local flatTarget = Vector3.new(targetPos.X, hrp.Position.Y, targetPos.Z)
    if (flatTarget - hrp.Position).Magnitude > 0.1 then
        hrp.CFrame = CFrame.new(hrp.Position, flatTarget)
    end
end

local function updateAimbot()

    -- Menu clicks must never move the camera or pick a new aim target.
    if resolvedCaches.menuIsOpen() then
        resolvedCaches.aimStickyState.target = nil
        resolvedCaches.setCombatTarget(resolvedCaches.aimbotTarget, nil, nil, nil)
        return
    end

    if not (resolvedCaches.Config.Aimbot.Enabled and (resolvedCaches.aimHeld or resolvedCaches.Config.Aimbot.LookAtTarget)) then
        resolvedCaches.aimStickyState.target = nil
        resolvedCaches.setCombatTarget(resolvedCaches.aimbotTarget, nil, nil, nil)
        return
    end

    local targetPlr, targetPos, targetPart = pickOrKeepTarget(
        resolvedCaches.aimStickyState, resolvedCaches.Config.Aimbot.FOV,
        resolvedCaches.Config.Aimbot.TargetPart, resolvedCaches.Config.Aimbot.StickyAim,
        resolvedCaches.Config.Aimbot.VisibleCheck, getAimbotCenter(),
        resolvedCaches.Config.Aimbot.UseClosestPart
    )
    resolvedCaches.setCombatTarget(resolvedCaches.aimbotTarget, targetPlr, targetPos, targetPart)
    if not targetPos then
        return
    end

    -- Look At Target always turns the rig, even while the aim key is held.
    -- It never writes Camera.CFrame, so right click can't lock the view.
    if resolvedCaches.Config.Aimbot.LookAtTarget then
        resolvedCaches.faceRig(targetPos)
        return
    end

    local currentCFrame = resolvedCaches.Camera.CFrame
    local toTarget = (targetPos - currentCFrame.Position).Unit
    local currentLook = currentCFrame.LookVector

    local angleDeg = math.deg(math.acos(math.clamp(currentLook:Dot(toTarget), -1, 1)))
    if angleDeg < 0.5 then return end

    local desiredCFrame = CFrame.new(currentCFrame.Position, targetPos)

    local MAX_DEG = 4
    local function cappedMove(lerp)
        local moved = currentCFrame:Lerp(desiredCFrame, lerp)
        local movedLook = moved.LookVector
        local actualDeg = math.deg(math.acos(math.clamp(currentLook:Dot(movedLook), -1, 1)))
        if actualDeg > MAX_DEG then
            local cappedLerp = lerp * (MAX_DEG / actualDeg)
            return currentCFrame:Lerp(desiredCFrame, cappedLerp)
        end
        return moved
    end

    if resolvedCaches.Config.Aimbot.Smoothness <= 0 then

        resolvedCaches.Camera.CFrame = cappedMove(1)
    else

        local lerpFactor = 1 - math.min(resolvedCaches.Config.Aimbot.Smoothness, 0.95)
        resolvedCaches.Camera.CFrame = cappedMove(lerpFactor)
    end
end

resolvedCaches.silentFovCircle= nil
resolvedCaches.fovFillRings = {}
resolvedCaches.silentFovFillRings = {}
resolvedCaches.FOV_FILL_RING_COUNT = 16
resolvedCaches.targetTracer= nil
resolvedCaches.targetTracerGlow= nil
resolvedCaches.targetTracerDot= nil

resolvedCaches.makeFovFillRings = function(count)
    local rings = {}
    for i = 1, count do
        local ring = Drawing.new("Circle")
        ring.Thickness = 1
        ring.NumSides = 48
        ring.Filled = true
        ring.Transparency = 1
        ring.Visible = false
        rings[i] = ring
    end
    return rings
end

resolvedCaches.lerpFovColor = function(a, b, t)
    return Color3.new(
        a.R + (b.R - a.R) * t,
        a.G + (b.G - a.G) * t,
        a.B + (b.B - a.B) * t
    )
end

resolvedCaches.fovRainbowColor = function(speed, offset)
    local hue = (tick() * (speed or 0) + (offset or 0)) % 1
    return Color3.fromHSV(hue, 1, 1)
end

resolvedCaches.updateFovFill = function(rings, cfg, center, radius)
    if not rings or not cfg or not center or not radius or radius <= 0 or not cfg.FillFOV then
        if rings then
            for i = 1, #rings do rings[i].Visible = false end
        end
        return
    end

    local inner, outer
    if cfg.FillRainbow then
        inner = resolvedCaches.fovRainbowColor(cfg.RainbowSpeed, 0)
        outer = resolvedCaches.fovRainbowColor(cfg.RainbowSpeed, 0.25)
    else
        inner = cfg.FillColor or Color3.new(1, 1, 1)
        outer = cfg.FillGradientColor or inner
    end

    local trans = math.clamp(cfg.FillTransparency or 0.85, 0, 0.99)
    local n = #rings
    if n == 0 then return end

    if not cfg.FillGradient or n == 1 then
        local ring = rings[1]
        ring.Position = center
        ring.Radius = radius
        ring.Color = inner
        ring.Transparency = trans
        ring.Visible = true
        for i = 2, n do rings[i].Visible = false end
        return
    end

    -- Concentric filled circles approximate a radial gradient. Each layer is
    -- very faint; stacked they reach the requested transparency at the center
    -- while the outside edge stays soft.
    local targetAlpha = 1 - trans
    local layerAlpha = targetAlpha <= 0 and 0 or (1 - (1 - targetAlpha) ^ (1 / n))
    local layerTrans = 1 - layerAlpha
    for i = 1, n do
        local t = (i - 1) / (n - 1)
        local ring = rings[i]
        ring.Position = center
        ring.Radius = math.max(1, radius * (1 - t))
        ring.Color = resolvedCaches.lerpFovColor(inner, outer, t)
        ring.Transparency = layerTrans
        ring.Visible = true
    end
end

local function setupFovCircle()
    -- Fill rings are created first so the outline circle draws on top of them.
    resolvedCaches.fovFillRings = resolvedCaches.makeFovFillRings(resolvedCaches.FOV_FILL_RING_COUNT)
    resolvedCaches.silentFovFillRings = resolvedCaches.makeFovFillRings(resolvedCaches.FOV_FILL_RING_COUNT)

    resolvedCaches.fovCircle = Drawing.new("Circle")
    resolvedCaches.fovCircle.Thickness = 1
    resolvedCaches.fovCircle.NumSides = 48
    resolvedCaches.fovCircle.Filled = false
    resolvedCaches.fovCircle.Transparency = 0.5
    resolvedCaches.fovCircle.Visible = false

    resolvedCaches.silentFovCircle = Drawing.new("Circle")
    resolvedCaches.silentFovCircle.Thickness = 1
    resolvedCaches.silentFovCircle.NumSides = 48
    resolvedCaches.silentFovCircle.Filled = false
    resolvedCaches.silentFovCircle.Transparency = 0.5
    resolvedCaches.silentFovCircle.Visible = false

    -- Dark thick line behind the bright line + endpoint dot makes the tracer
    -- readable on bright maps without relying on a glow library.
    resolvedCaches.targetTracerGlow = Drawing.new("Line")
    resolvedCaches.targetTracerGlow.Thickness = 3
    resolvedCaches.targetTracerGlow.Visible = false

    resolvedCaches.targetTracer = Drawing.new("Line")
    resolvedCaches.targetTracer.Thickness = 1
    resolvedCaches.targetTracer.Visible = false

    resolvedCaches.targetTracerDot = Drawing.new("Circle")
    resolvedCaches.targetTracerDot.Radius = 3
    resolvedCaches.targetTracerDot.NumSides = 20
    resolvedCaches.targetTracerDot.Filled = true
    resolvedCaches.targetTracerDot.Thickness = 1
    resolvedCaches.targetTracerDot.Visible = false
end

local function updateFovCircle()
    -- Draw the circle at the exact point the aimbot scans from (the crosshair),
    -- so what you see in the FOV is what actually gets targeted.
    local center = getAimbotCenter()

    local show = resolvedCaches.fovCircle
        and resolvedCaches.Config.Aimbot.ShowFOVCircle
        and (resolvedCaches.Config.Aimbot.Enabled or resolvedCaches.aimHeld)
    if not show then
        if resolvedCaches.fovCircle then resolvedCaches.fovCircle.Visible = false end
        resolvedCaches.updateFovFill(resolvedCaches.fovFillRings, resolvedCaches.Config.Aimbot, center, 0)
        return
    end
    resolvedCaches.fovCircle.Radius = resolvedCaches.Config.Aimbot.FOV
    resolvedCaches.fovCircle.Position = center
    resolvedCaches.fovCircle.Color = resolvedCaches.Config.Aimbot.CircleColor
    resolvedCaches.fovCircle.Visible = true
    resolvedCaches.updateFovFill(resolvedCaches.fovFillRings, resolvedCaches.Config.Aimbot, center, resolvedCaches.Config.Aimbot.FOV)
end

local function updateSilentFovCircle()
    -- Mirror the silent-aim scan centre so its circle matches its targeting.
    local center = resolvedCaches.getSilentAimCenter()

    local show = resolvedCaches.silentFovCircle
        and resolvedCaches.Config.SilentAim.ShowFOVCircle
        and (resolvedCaches.fireHeld or resolvedCaches.Config.SilentAim.Enabled or resolvedCaches.Config.SilentAim.AlwaysOn)
    if not show then
        if resolvedCaches.silentFovCircle then resolvedCaches.silentFovCircle.Visible = false end
        resolvedCaches.updateFovFill(resolvedCaches.silentFovFillRings, resolvedCaches.Config.SilentAim, center, 0)
        return
    end
    resolvedCaches.silentFovCircle.Radius = resolvedCaches.Config.SilentAim.FOV

    resolvedCaches.silentFovCircle.Position = center
    resolvedCaches.silentFovCircle.Color = resolvedCaches.Config.SilentAim.CircleColor
    resolvedCaches.silentFovCircle.Visible = true
    resolvedCaches.updateFovFill(resolvedCaches.silentFovFillRings, resolvedCaches.Config.SilentAim, center, resolvedCaches.Config.SilentAim.FOV)
end

-- Visuals read the already-combat-resolved lock first. Falling back to a
-- fresh full scan here is what made the tracer/crosshair stall on slow games.
function resolvedCaches.getVisualTargetPos()
    local s = resolvedCaches.silentTarget
    if resolvedCaches.Config.SilentAim.Enabled and s and s.plr and s.pos
        and s.plr.Parent and isAlive(s.plr) then
        return s.pos
    end
    local a = resolvedCaches.aimbotTarget
    if resolvedCaches.Config.Aimbot.Enabled and a and a.plr and a.pos
        and a.plr.Parent and isAlive(a.plr) then
        return a.pos
    end
    local _, pos = resolvedCaches.displayCombatTarget(true)
    return pos
end

local function updateTargetTracer()
    local function hideTracer()
        if resolvedCaches.targetTracer then resolvedCaches.targetTracer.Visible = false end
        if resolvedCaches.targetTracerGlow then resolvedCaches.targetTracerGlow.Visible = false end
        if resolvedCaches.targetTracerDot then resolvedCaches.targetTracerDot.Visible = false end
    end

    -- Master toggle lives under Target Info so an old saved Silent Aim config
    -- can't silently keep the line off.
    if not (resolvedCaches.targetTracer and resolvedCaches.Config.TargetInfo.ShowTracer) then
        hideTracer()
        return
    end

    -- Strictly follow the active combat FOV. No standalone radius is used
    -- while Aimbot or Silent Aim is enabled, so the line matches the circle.
    local targetPos = resolvedCaches.getVisualTargetPos()

    local combatEnabled = resolvedCaches.Config.SilentAim.Enabled
        or resolvedCaches.Config.Aimbot.Enabled

    if not targetPos and not combatEnabled then
        local aim = resolvedCaches.Config.Aimbot
        local _, legacyPos = getClosestTarget(
            resolvedCaches.Config.TargetInfo.TracerRadius, aim.TargetPart, false,
            resolvedCaches.getMousePos(),
            aim.UseClosestPart or aim.TargetPart == "Closest"
        )
        targetPos = legacyPos
    end

    if not targetPos then
        hideTracer()
        return
    end

    -- Draw to a clamped on-screen point. Targeting can lock someone off-screen
    -- or behind the camera; hiding the line there is why it looked like the
    -- tracer never appeared.
    local vp = resolvedCaches.Camera.ViewportSize
    local to = resolvedCaches.getMousePos()
    local okProj, sp = pcall(function() return w2vp(targetPos) end)
    if okProj and sp then
        local x, y = sp.X, sp.Y
        if sp.Z <= 0 then
            local camCF = resolvedCaches.Camera.CFrame
            local delta = targetPos - camCF.Position
            x = vp.X / 2 + math.clamp(delta:Dot(camCF.RightVector) * 50, -vp.X / 2, vp.X / 2)
            y = vp.Y / 2 - math.clamp(delta:Dot(camCF.UpVector) * 50, -vp.Y / 2, vp.Y / 2)
        end
        to = Vector2.new(math.clamp(x, 0, vp.X), math.clamp(y, 0, vp.Y))
    end

    local from = resolvedCaches.getMousePos()
    local color = resolvedCaches.Config.TargetInfo.TracerColor or Color3.new(1, 0, 0)
    local shadow = Color3.new(color.R * 0.18, color.G * 0.18, color.B * 0.18)

    resolvedCaches.targetTracerGlow.From = from
    resolvedCaches.targetTracerGlow.To = to
    resolvedCaches.targetTracerGlow.Color = shadow
    resolvedCaches.targetTracerGlow.Visible = true

    resolvedCaches.targetTracer.From = from
    resolvedCaches.targetTracer.To = to
    resolvedCaches.targetTracer.Color = color
    resolvedCaches.targetTracer.Thickness = 1
    resolvedCaches.targetTracer.Visible = true

    resolvedCaches.targetTracerDot.Position = to
    resolvedCaches.targetTracerDot.Color = color
    resolvedCaches.targetTracerDot.Visible = true
end

resolvedCaches.crosshairLines= {}
resolvedCaches.crosshairLabel= nil

local function setupCrosshair()
    for _, key in ipairs({ "top", "bottom", "left", "right" }) do
        local l = Drawing.new("Line")
        l.Thickness = 1
        l.Visible = false
        resolvedCaches.crosshairLines[key] = l
    end
    resolvedCaches.crosshairLabel = Drawing.new("Text")
    resolvedCaches.crosshairLabel.Text = "scammerhook.lmao"
    resolvedCaches.crosshairLabel.Size = 14
    resolvedCaches.crosshairLabel.Center = true
    resolvedCaches.crosshairLabel.Outline = true
    resolvedCaches.crosshairLabel.Font = resolvedCaches.ESP_FONT
    resolvedCaches.crosshairLabel.Visible = false
end

local function getCrosshairPos()
    local mousePos = resolvedCaches.getMousePos()
    local vp = resolvedCaches.Camera.ViewportSize
    local viewCenter = Vector2.new(vp.X / 2, vp.Y / 2)
    if resolvedCaches.Config.Crosshair.LockOnTarget then
        -- Strictly use the active combat FOV / target part, including real locks.
        local pos = resolvedCaches.getVisualTargetPos()
        local combatEnabled = resolvedCaches.Config.SilentAim.Enabled
            or resolvedCaches.Config.Aimbot.Enabled
        if not pos and not combatEnabled then
            local _, legacyPos = getClosestTarget(
                resolvedCaches.Config.Crosshair.LockRadius,
                resolvedCaches.Config.Crosshair.LockTargetPart,
                false, mousePos, false
            )
            pos = legacyPos
        end
        if pos then
            local sp, vis = w2vp(pos)
            if vis then return Vector2.new(sp.X, sp.Y) end
        end
    end

    if resolvedCaches.Config.Crosshair.FollowMouse then return mousePos end

    return viewCenter
end

local function updateCrosshair()
    if not resolvedCaches.Config.Crosshair.Enabled then
        for _, l in pairs(resolvedCaches.crosshairLines) do l.Visible = false end
        if resolvedCaches.crosshairLabel then resolvedCaches.crosshairLabel.Visible = false end
        return
    end

    local center = getCrosshairPos()
    local gap, len = resolvedCaches.Config.Crosshair.Gap, resolvedCaches.Config.Crosshair.Length
    local color, thickness = resolvedCaches.Config.Crosshair.Color, resolvedCaches.Config.Crosshair.Thickness

    if resolvedCaches.Config.Crosshair.SpinEnabled then
        resolvedCaches.Config.Crosshair.spinAngle = (resolvedCaches.Config.Crosshair.spinAngle + resolvedCaches.Config.Crosshair.SpinSpeed / 60) % 360
    end
    local function rotateOffset(ox, oy)
        local a = math.rad(resolvedCaches.Config.Crosshair.spinAngle)
        local c, s = math.cos(a), math.sin(a)
        return center.X + ox * c - oy * s, center.Y + ox * s + oy * c
    end

    local function rv2(ox, oy) local x, y = rotateOffset(ox, oy) return Vector2.new(x, y) end

    resolvedCaches.crosshairLines.top.From, resolvedCaches.crosshairLines.top.To =
        rv2(0, -(gap + len)), rv2(0, -gap)
    resolvedCaches.crosshairLines.bottom.From, resolvedCaches.crosshairLines.bottom.To =
        rv2(0, gap), rv2(0, gap + len)
    resolvedCaches.crosshairLines.left.From, resolvedCaches.crosshairLines.left.To =
        rv2(-(gap + len), 0), rv2(-gap, 0)
    resolvedCaches.crosshairLines.right.From, resolvedCaches.crosshairLines.right.To =
        rv2(gap, 0), rv2(gap + len, 0)

    for _, l in pairs(resolvedCaches.crosshairLines) do
        l.Color = color
        l.Thickness = thickness
        l.Visible = true
    end

    if resolvedCaches.Config.Crosshair.ShowLabel then
        resolvedCaches.crosshairLabel.Position = Vector2.new(center.X, center.Y + gap + len + 10)
        resolvedCaches.crosshairLabel.Color = color
        resolvedCaches.crosshairLabel.Visible = true
    else
        resolvedCaches.crosshairLabel.Visible = false
    end
end

-- Target-selection helpers from the original backup. The newer shared Aimbot
-- helpers stay primary; these are only a fallback when the live-cursor scan
-- finds no target. Stored on resolvedCaches to avoid new top-level locals
-- (Luau main chunk cap is 200).
function resolvedCaches.oldSilentGetCharacterOf(plr)
    if typeof(plr) == "Instance" and plr:IsA("Model") then
        return plr
    end
    local char = plr.Character
    if char then return char end
    char = resolvedCaches.charCache[plr]
    if char and char.Parent then return char end
    local model = workspace:FindFirstChild(plr.Name, true)
    if model and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid", true) then
        resolvedCaches.charCache[plr] = model
        return model
    end
    return nil
end

function resolvedCaches.oldSilentIsAlive(plr)
    local char = resolvedCaches.oldSilentGetCharacterOf(plr)
    if not (char and char.Parent) then return false end
    local hum = char:FindFirstChildOfClass("Humanoid", true)
    if not hum then return false end
    if hum.Health <= 0 then return false end
    if hum:GetState() == Enum.HumanoidStateType.Dead then return false end
    return true
end

-- Backup combat team check only looked at Aimbot.TeamCheck, not ESP.TeamCheck.
function resolvedCaches.oldSilentSameTeam(plr)
    return resolvedCaches.Config.Aimbot.TeamCheck
        and plr.Team
        and resolvedCaches.LocalPlayer.Team
        and plr.Team == resolvedCaches.LocalPlayer.Team
end

function resolvedCaches.oldSilentGetPart(char, name)
    local PART_SYNONYMS = {
        Torso = { "Torso", "UpperTorso" },
        Head  = { "HitboxHead", "Head", "HBox", "Hitbox", "HeadHitbox" },
    }
    for _, candidate in ipairs(PART_SYNONYMS[name] or { name }) do
        local part = char:FindFirstChild(candidate) or char:FindFirstChild(candidate, true)
        if part and part:IsA("BasePart") then return part end
    end
    return char:FindFirstChild("HumanoidRootPart", true)
end

function resolvedCaches.oldSilentW2vp(worldPos)
    return resolvedCaches.Camera:WorldToViewportPoint(worldPos)
end

function resolvedCaches.oldSilentScreenDistance(p1, p2)
    return (Vector2.new(p1.X, p1.Y) - Vector2.new(p2.X, p2.Y)).Magnitude
end

function resolvedCaches.oldSilentIsVisible(originPos, targetPos, targetChar)
    local myChar = resolvedCaches.LocalPlayer.Character
    resolvedCaches.visibilityRaycastParams.FilterDescendantsInstances = myChar and { myChar } or {}
    local result = workspace:Raycast(originPos, targetPos - originPos, resolvedCaches.visibilityRaycastParams)
    if not result then return true end
    return targetChar ~= nil and result.Instance:IsDescendantOf(targetChar)
end

function resolvedCaches.oldSilentGetClosest(fovLimit, partName, requireVisible, center, useClosestPart)
    local best, bestDist, bestPos, bestPart = nil, math.huge, nil, nil
    center = center or Vector2.new(resolvedCaches.LocalMouse.X, resolvedCaches.LocalMouse.Y)
    local eyePos = resolvedCaches.Camera.CFrame.Position

    for _, plr in ipairs(resolvedCaches.cachedPlayers) do
        if plr ~= resolvedCaches.LocalPlayer and resolvedCaches.oldSilentIsAlive(plr) and not resolvedCaches.oldSilentSameTeam(plr) then
            local charForTarget = resolvedCaches.oldSilentGetCharacterOf(plr)
            if charForTarget then
                local partsToCheck = {}
                if useClosestPart then
                    for _, inst in ipairs(charForTarget:GetChildren()) do
                        if inst:IsA("BasePart") then table.insert(partsToCheck, inst) end
                    end
                else
                    local p = resolvedCaches.oldSilentGetPart(charForTarget, partName)
                    if p then table.insert(partsToCheck, p) end
                end

                for _, part in ipairs(partsToCheck) do
                    local okProj, screenPos, onScreen = pcall(function() return resolvedCaches.oldSilentW2vp(part.Position) end)
                    if okProj and onScreen and screenPos.Z >= 0 then
                        local d = resolvedCaches.oldSilentScreenDistance(Vector2.new(screenPos.X, screenPos.Y), center)
                        if d <= fovLimit and d < bestDist then
                            if not requireVisible or resolvedCaches.oldSilentIsVisible(eyePos, part.Position, charForTarget) then
                                best, bestDist, bestPos, bestPart = plr, d, part.Position, part
                            end
                        end
                    end
                end
            end
        end
    end
    return best, bestPos, bestPart
end

function resolvedCaches.oldSilentPickOrKeep(state, fovLimit, partName, stickyEnabled, requireVisible, center)
    if not stickyEnabled then
        state.target = nil
        return resolvedCaches.oldSilentGetClosest(fovLimit, partName, requireVisible, center, false)
    end

    -- Original backup order: keep the sticky target first, without comparing
    -- it against a freshly-scanned candidate.
    if state.target then
        local plr = state.target
        local stillValid = plr.Parent and resolvedCaches.oldSilentIsAlive(plr) and not resolvedCaches.oldSilentSameTeam(plr)
        local stickyChar = stillValid and resolvedCaches.oldSilentGetCharacterOf(plr)
        local part = stickyChar and resolvedCaches.oldSilentGetPart(stickyChar, partName)
        if part then
            local okProj, screenPos, onScreen = pcall(function() return resolvedCaches.oldSilentW2vp(part.Position) end)
            if okProj and onScreen and screenPos.Z >= 0 then
                if not requireVisible or resolvedCaches.oldSilentIsVisible(resolvedCaches.Camera.CFrame.Position, part.Position, stickyChar) then
                    return plr, part.Position, part
                end
            end
        end
        state.target = nil
    end

    local best, bestPos, bestPart = resolvedCaches.oldSilentGetClosest(fovLimit, partName, requireVisible, center, false)
    state.target = best
    return best, bestPos, bestPart
end

-- Silent Aim diagnostics were removed now that the targeting/freeze bugs are
-- fixed. Keep the function as a no-op so the existing call sites stay harmless.
function resolvedCaches.saLog() end

local function updateSilentAim()
    if not resolvedCaches.Config.SilentAim.Enabled then
        resolvedCaches.silentLockPos, resolvedCaches.silentLockPart = nil, nil
        resolvedCaches.setCombatTarget(resolvedCaches.silentTarget, nil, nil, nil)
        resolvedCaches.saLog("UPDATE", "disabled - aim lock cleared", 2)
        return
    end

    -- Freeze targeting while the menu is open; menu cursor movement is not an
    -- intentional aim change, and fire hooks are blocked separately below.
    if resolvedCaches.menuIsOpen() then return end

    -- Use the newer targeting fixes: live cursor position and shared
    -- closest-part / sticky helpers, so HUD, tracer and crosshair agree.
    -- Trigger bots pass the live mouse position so their shot matches the
    -- cursor even when shift-lock makes normal Silent Aim use screen center.
    local mouseCenter = resolvedCaches._triggerMouseCenter or resolvedCaches.getSilentAimCenter()
    local useCP = resolvedCaches.Config.SilentAim.UseClosestPart
        or resolvedCaches.Config.SilentAim.TargetPart == "Closest"
    local targetPlr, pos, part = pickOrKeepTarget(
        resolvedCaches.silentStickyState, resolvedCaches.Config.SilentAim.FOV, resolvedCaches.Config.SilentAim.TargetPart,
        resolvedCaches.Config.SilentAim.StickyAim, resolvedCaches.Config.SilentAim.VisibleCheck, mouseCenter, useCP
    )

    resolvedCaches.saLog("SHARED",
        (useCP and "closest" or "sticky") .. " center=" .. tostring(mouseCenter)
        .. " target=" .. tostring(targetPlr and targetPlr.Name or "none")
        .. " part=" .. tostring(part and part.Name or "none"), 0.5)

    -- Compatibility fallback: if the live-cursor scan finds nothing (some
    -- executors/games report GetMouseLocation badly), retry with the original
    -- LocalMouse-based backup scan so Silent Aim still locks.
    if not pos then
        local oldCenter = Vector2.new(resolvedCaches.LocalMouse.X, resolvedCaches.LocalMouse.Y)
        if resolvedCaches.Config.SilentAim.UseClosestPart then
            targetPlr, pos, part = resolvedCaches.oldSilentGetClosest(
                resolvedCaches.Config.SilentAim.FOV, resolvedCaches.Config.SilentAim.TargetPart,
                resolvedCaches.Config.SilentAim.VisibleCheck, oldCenter, true
            )
            resolvedCaches.silentStickyState.target = targetPlr
        else
            targetPlr, pos, part = resolvedCaches.oldSilentPickOrKeep(
                resolvedCaches.silentStickyState, resolvedCaches.Config.SilentAim.FOV, resolvedCaches.Config.SilentAim.TargetPart,
                resolvedCaches.Config.SilentAim.StickyAim, resolvedCaches.Config.SilentAim.VisibleCheck, oldCenter
            )
        end
        resolvedCaches.saLog("FALLBACK",
            "shared found no target; LocalMouse retry target="
            .. tostring(targetPlr and targetPlr.Name or "none")
            .. " part=" .. tostring(part and part.Name or "none"), 0.5)
    end

    -- Hard type guard. A misordered return from any targeting path used to put
    -- an Instance in pos or a Vector3 in bestDist, which threw inside the
    -- range check and killed the whole Silent Aim update.
    if pos ~= nil then
        local okPos, posKind = pcall(function() return typeof(pos) end)
        if not okPos or posKind ~= "Vector3" then
            resolvedCaches.saLog("BAD_POS", "invalid pos type=" .. tostring(posKind)
                .. " target=" .. tostring(targetPlr and targetPlr.Name or "none")
                .. " part=" .. tostring(part and part.Name or "none"), 0.5, true)
            pos, part, targetPlr = nil, nil, nil
            resolvedCaches.silentStickyState.target = nil
        elseif part ~= nil then
            local okPart, partKind = pcall(function() return typeof(part) end)
            if not okPart or partKind ~= "Instance" then
                resolvedCaches.saLog("BAD_PART", "invalid part type=" .. tostring(partKind), 0.5)
                part = nil
            end
        end
    end

    if pos then
        local char = resolvedCaches.LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart", true)
        if hrp then
            local okRange, dist = pcall(function() return (pos - hrp.Position).Magnitude end)
            if okRange and dist > resolvedCaches.Config.SilentAim.Range then
                resolvedCaches.saLog("RANGE", "target rejected: "
                    .. tostring(math.floor(dist))
                    .. " > " .. tostring(resolvedCaches.Config.SilentAim.Range), 0.5)
                pos, part, targetPlr = nil, nil, nil
                resolvedCaches.silentStickyState.target = nil
            elseif not okRange then
                pos, part, targetPlr = nil, nil, nil
                resolvedCaches.silentStickyState.target = nil
            end
        end
    end
    resolvedCaches.silentLockPos, resolvedCaches.silentLockPart = pos, part
    resolvedCaches.setCombatTarget(resolvedCaches.silentTarget, targetPlr, pos, part)
    resolvedCaches.saLog("LOCK",
        "target=" .. tostring(targetPlr and targetPlr.Name or "none")
        .. " part=" .. tostring(part and part.Name or "none")
        .. " pos=" .. tostring(pos)
        .. " fireHeld=" .. tostring(resolvedCaches.fireHeld)
        .. " redirect=" .. tostring(resolvedCaches.saShouldRedirect()), 0.5)

    -- Jailbird's first-person weapon needs the real crosshair direction.
    -- Rotating the camera at the lock target there prevents the gun firing.
    if resolvedCaches.Config.SilentAim.LookAtTarget and not resolvedCaches.isJailbird()
        and resolvedCaches.silentLockPos and resolvedCaches.fireHeld then
        resolvedCaches.Camera.CFrame = CFrame.new(resolvedCaches.Camera.CFrame.Position, resolvedCaches.silentLockPos)
    end
end

-- Built-in fire handling. The newer shared targeting above stays primary;
-- this always tries the game's real shooting remote first, then falls back to
-- the generic redirect hooks when that remote is unavailable. Everything is
-- stored on resolvedCaches so the Luau main-chunk local cap is untouched.
resolvedCaches.saFiring = false
resolvedCaches.saLastDirectFire = 0
resolvedCaches.dhMainEv = nil
resolvedCaches.saToolConns = {}
resolvedCaches.saCharAddedConn = nil
resolvedCaches.saToolChildAddedConn = nil

function resolvedCaches.getMainEvent()
    -- Jailbird's shooting must stay on its own remote path. Any remote named
    -- MainEvent there is not Da Hood's handler, so never adopt it.
    if resolvedCaches.isJailbird() then
        resolvedCaches.dhMainEv = nil
        return nil
    end
    if resolvedCaches.dhMainEv and resolvedCaches.dhMainEv.Parent then
        return resolvedCaches.dhMainEv
    end
    -- Never WaitForChild here: this can be called from a click/tool event,
    -- and yielding would stall the client and freeze Drawing visuals.
    local ok, ev = pcall(function()
        local rs = game:GetService("ReplicatedStorage")
        return rs:FindFirstChild("MainEvent", true)
    end)
    if ok and ev then
        resolvedCaches.dhMainEv = ev
        resolvedCaches.saLog("REMOTE", "found " .. tostring(ev:GetFullName())
            .. " (" .. tostring(ev.ClassName) .. ")", 2)
        return ev
    end
    resolvedCaches.dhMainEv = nil
    resolvedCaches.saLog("REMOTE", "MainEvent not found in ReplicatedStorage", 2)
    return nil
end

function resolvedCaches.saShouldRedirect()
    if not resolvedCaches.Config.SilentAim.Enabled then return false end
    -- Normal trigger bot must stay a normal game shot even when Silent Aim is
    -- enabled/always-on; its tool activation is marked while it fires.
    if resolvedCaches._normalTriggerFiring then return false end
    if resolvedCaches.saFiring then return true end
    if resolvedCaches.isJailbird() then
        -- Only redirect during a real shot window. Ray/remote rewrites are
        -- separately disabled for Jailbird below; Mouse.Hit may still be used.
        return resolvedCaches.jbShotActive()
    end
    -- Once the real shooting remote is known, generic hooks stay off between
    -- shots so they cannot interfere with the newer targeting/HUD fixes.
    if resolvedCaches.dhMainEv and resolvedCaches.dhMainEv.Parent then
        return false
    end
    return resolvedCaches.fireHeld
end

-- The server's Shoot packet wants the real body part nearest the aim point.
-- Fixed Head mode can produce a lock on a differently-named hitbox, so pick
-- the closest actual BasePart for the packet while keeping the aim point.
function resolvedCaches.saShotPartFor(aimPoint, preferred)
    local char = preferred and preferred.Parent or nil
    if not (char and aimPoint) then return preferred end
    local best, bestDist = preferred, preferred and (preferred.Position - aimPoint).Magnitude or math.huge
    for _, inst in ipairs(char:GetDescendants()) do
        if inst:IsA("BasePart") then
            local d = (inst.Position - aimPoint).Magnitude
            if d < bestDist then best, bestDist = inst, d end
        end
    end
    return best or preferred
end

function resolvedCaches.saDirectFire(source)
    resolvedCaches.saLog("FIRE", "triggered by " .. tostring(source or "unknown"), 0)
    if not resolvedCaches.Config.SilentAim.Enabled then
        resolvedCaches.saLog("FIRE_SKIP", "Silent Aim is disabled", 2, true)
        return false
    end
    if resolvedCaches.saFiring then
        resolvedCaches.saLog("FIRE_SKIP", "already firing in the 0.05s window", 1)
        return false
    end

    local now = tick()
    if now - resolvedCaches.saLastDirectFire < 0.06 then
        resolvedCaches.saLog("FIRE_SKIP", "debounced duplicate trigger", 1)
        return false
    end
    resolvedCaches.saLastDirectFire = now
    resolvedCaches.sprintShotWindow(0.6)

    -- Shared targeting first; updateSilentAim already falls back to the old
    -- LocalMouse helpers only if the newer scan finds no target at all.
    updateSilentAim()
    local aimPoint = resolvedCaches.silentLockPos
    local targetPart = resolvedCaches.saShotPartFor(aimPoint, resolvedCaches.silentLockPart)
    if not aimPoint then
        resolvedCaches.saLog("FIRE_FAIL", "no aim lock - target scan found nothing", 2, true)
        return false
    end

    if resolvedCaches.isJailbird() then
        -- Open a short redirect window for native Jailbird shots. Do NOT send
        -- Da Hood packets; only allow safe Mouse.Hit redirection during the shot.
        if not resolvedCaches.jbCharReady() then
            resolvedCaches.saLog("JAILBIRD_FIRE_SKIP", "local character not ready", 1, true)
            return false
        end
        resolvedCaches.jbFireWindowUntil = tick() + 0.25
        resolvedCaches.fireHeld = true
        registerShotAttempt()
        task.delay(0.25, function()
            if tick() < resolvedCaches.jbFireWindowUntil then return end
            local fireOpt = Options and Options.SilentKey
            local keepHeld = (resolvedCaches.Config.SilentAim.Enabled
                and resolvedCaches.Config.SilentAim.AlwaysOn)
                or (fireOpt and fireOpt:GetState() or false)
            if not keepHeld then resolvedCaches.fireHeld = false end
        end)
        return true
    end

    local mainEv = resolvedCaches.getMainEvent()
    if not mainEv then
        -- Games other than Da Hood have no MainEvent. The generic Mouse.Hit /
        -- Raycast / RemoteArgs hooks are still active, so open the same short
        -- redirect window MB1 already used instead of silently doing nothing.
        resolvedCaches.saLog("FIRE_FALLBACK",
            "no MainEvent - using generic Mouse.Hit/Raycast redirect", 2)
        resolvedCaches.saFiring = false
        resolvedCaches.fireHeld = true
        registerShotAttempt()
        task.delay(0.25, function()
            local fireOpt = Options and Options.SilentKey
            local keepHeld = (resolvedCaches.Config.SilentAim.Enabled
                and resolvedCaches.Config.SilentAim.AlwaysOn)
                or (fireOpt and fireOpt:GetState() or false)
            if not keepHeld then resolvedCaches.fireHeld = false end
        end)
        return true
    end

    resolvedCaches.saFiring = true
    resolvedCaches.fireHeld = true
    registerShotAttempt()

    local teamColor = nil
    pcall(function() teamColor = resolvedCaches.LocalPlayer.TeamColor end)

    resolvedCaches.saLog("FIRE_PACKET",
        "game=" .. tostring(resolvedCaches.detectedGame)
        .. " remote=" .. tostring(mainEv:GetFullName())
        .. " aim=" .. tostring(aimPoint)
        .. " lockPart=" .. tostring(resolvedCaches.silentLockPart and resolvedCaches.silentLockPart.Name or "nil")
        .. " shotPart=" .. tostring(targetPart and targetPart.Name or "nil")
        .. " teamColor=" .. tostring(teamColor), 0)

    -- Send packets on a separate thread. Firing 21 remotes synchronously inside
    -- a click/tool event was stalling Drawing updates and freezing the visuals.
    task.spawn(function()
        local ok, err = pcall(function()
            mainEv:FireServer("UpdateMousePos", aimPoint)
            for _ = 1, 20 do
                mainEv:FireServer("Shoot", aimPoint, targetPart, teamColor)
            end
        end)
        if not ok then
            resolvedCaches.saLog("FIRE_ERR", tostring(err), 2, true)
        end
        resolvedCaches.saLog("FIRE_SENT",
            "UpdateMousePos + 20 Shoot packets attempted; success=" .. tostring(ok), 0)

        task.delay(0.05, function()
            resolvedCaches.saFiring = false
            local fireOpt = Options and Options.SilentKey
            local keepHeld = (resolvedCaches.Config.SilentAim.Enabled and resolvedCaches.Config.SilentAim.AlwaysOn)
                or ((fireOpt and fireOpt:GetState()) or false)
            if not keepHeld then resolvedCaches.fireHeld = false end
            resolvedCaches.saLog("WINDOW_END", "saFiring cleared; fireHeld=" .. tostring(resolvedCaches.fireHeld), 0.2)
        end)
    end)

    return true
end

local function getEquippedTool()
    local char = resolvedCaches.LocalPlayer.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        local ok, tool = pcall(function() return hum:GetEquippedTool() end)
        if ok and tool and tool:IsA("Tool") then return tool end
    end
    for _, obj in ipairs(char:GetChildren()) do
        if obj:IsA("Tool") then return obj end
    end
    return nil
end

-- Scan from the same point the shot should go through. getAimCenter returns
-- the live cursor normally and the viewport centre in locked-crosshair games,
-- so the trigger and the aimbot agree on where the crosshair actually is.
-- LocalMouse.X/Y was unreliable here (it can report a stale/inset corner point).
local function getTriggerMousePos()
    local center = getAimCenter()
    if center then return Vector2.new(center.X, center.Y) end
    return resolvedCaches.getMousePos()
end

-- Fire an actual left mouse press. A real executor click is tried first, then
-- VirtualInputManager (a genuine input event), then firesignal as a last-ditch
-- compatibility path. The old order tried firesignal first, but that only
-- triggers Lua connections; Roblox's own mouse handling ignores it, which is
-- why the trigger bot could look enabled and never shoot.
local function fireTriggerMouse(clickPos, tool)
    resolvedCaches._normalTriggerFiring = true
    resolvedCaches.sprintShotWindow(0.25)
    local fired = false
    local x = math.floor(clickPos.X + 0.5)
    local y = math.floor(clickPos.Y + 0.5)

    if type(mouse1click) == "function" then
        fired = pcall(mouse1click)
    end
    if not fired and type(mouse1press) == "function" and type(mouse1release) == "function" then
        fired = pcall(function()
            mouse1press()
            mouse1release()
        end)
    end
    if not fired then
        fired = pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
            vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
        end)
    end
    if not fired and type(firesignal) == "function" then
        fired = pcall(function()
            firesignal(resolvedCaches.LocalMouse.Button1Down)
            firesignal(resolvedCaches.LocalMouse.Button1Up)
            firesignal(resolvedCaches.LocalMouse.Button1Click)
        end)
    end
    if not fired and tool then
        fired = pcall(function() tool:Activate() end)
    end

    resolvedCaches._normalTriggerFiring = false
    return fired
end

-- Both trigger bots scan from the shared crosshair/cursor point. Normal uses an
-- actual MB1 click; Silent uses the Silent Aim target/fire path with the same
-- point.
local function updateTriggerBots()
    if resolvedCaches.menuIsOpen() then return end
    local now = tick()
    local center = getTriggerMousePos()

    local normal = resolvedCaches.Config.TriggerBot
    if normal.Enabled and now - resolvedCaches.triggerLastFire >= (normal.Delay or 0.12) then
        local _, pos = getClosestTarget(
            normal.FOV or 24, "Head", normal.VisibleCheck ~= false, center, true
        )
        if pos then
            resolvedCaches.triggerLastFire = now
            if fireTriggerMouse(center, getEquippedTool()) then
                registerShotAttempt()
            end
        end
    end

    local silent = resolvedCaches.Config.SilentTriggerBot
    if silent.Enabled and resolvedCaches.Config.SilentAim.Enabled
        and now - resolvedCaches.silentTriggerLastFire >= (silent.Delay or 0.12) then
        local useCP = resolvedCaches.Config.SilentAim.UseClosestPart
            or resolvedCaches.Config.SilentAim.TargetPart == "Closest"
        local _, pos = getClosestTarget(
            resolvedCaches.Config.SilentAim.FOV, resolvedCaches.Config.SilentAim.TargetPart,
            silent.VisibleCheck ~= false, center, useCP
        )
        if pos then
            resolvedCaches.silentTriggerLastFire = now
            resolvedCaches._triggerMouseCenter = center
            pcall(function() resolvedCaches.saDirectFire("silent-trigger") end)
            resolvedCaches._triggerMouseCenter = nil
        end
    end
end
resolvedCaches.updateTriggerBots = updateTriggerBots

function resolvedCaches.saWatchTool(tool)
    if not tool or not tool:IsA("Tool") then return end
    if resolvedCaches.saToolConns[tool] then return end
    resolvedCaches.saToolConns[tool] = tool.Activated:Connect(function()
        if resolvedCaches._normalTriggerFiring then return end
        if resolvedCaches.menuIsOpen() then return end
        resolvedCaches.sprintShotWindow(0.35)
        resolvedCaches.saDirectFire("tool:" .. tostring(tool.Name))
    end)
end

function resolvedCaches.saWatchCharacter(char)
    pcall(function()
        if resolvedCaches.saToolChildAddedConn then resolvedCaches.saToolChildAddedConn:Disconnect() end
    end)
    if not char then return end
    for _, obj in ipairs(char:GetChildren()) do
        if obj:IsA("Tool") then resolvedCaches.saWatchTool(obj) end
    end
    pcall(function()
        resolvedCaches.saToolChildAddedConn = char.ChildAdded:Connect(function(obj)
            if obj:IsA("Tool") then resolvedCaches.saWatchTool(obj) end
        end)
    end)
end

pcall(function()
    resolvedCaches.saCharAddedConn = resolvedCaches.LocalPlayer.CharacterAdded:Connect(function(char)
        task.defer(function() resolvedCaches.saWatchCharacter(char) end)
    end)
end)
resolvedCaches.saWatchCharacter(resolvedCaches.LocalPlayer.Character)

-- Resolve MainEvent in the background instead of inside a shot event.
task.spawn(function()
    while not resolvedCaches.dhMainEv and not resolvedCaches.isJailbird() do
        resolvedCaches.getMainEvent()
        task.wait(1)
    end
end)

local function silentAimFinalDirection(origin, realDir, realMagnitude)
    -- Exact logic from the backup version.
    if math.random() * 100 > resolvedCaches.Config.SilentAim.HitChance then
        return nil
    end

    local aimPoint = resolvedCaches.silentLockPos
    if typeof(aimPoint) ~= "Vector3" then return nil end
    if resolvedCaches.Config.SilentAim.Prediction > 0 and resolvedCaches.silentLockPart then
        local ok, vel = pcall(function() return resolvedCaches.silentLockPart.AssemblyLinearVelocity end)
        if ok and typeof(vel) == "Vector3" then
            aimPoint = aimPoint + vel * resolvedCaches.Config.SilentAim.Prediction
        end
    end

    local toTarget = aimPoint - origin
    if toTarget.Magnitude <= 0 then return nil end
    local idealDir = toTarget.Unit

    local blend = math.clamp(resolvedCaches.Config.SilentAim.Smoothness / 100, 0, 1)
    local finalDir = (blend > 0) and realDir:Lerp(idealDir, 1 - blend) or idealDir
    return finalDir.Unit * realMagnitude
end

local function methodActive(name)
    -- Keep every silent-aim path live. A saved Method value such as "MouseHit"
    -- used to disable the Raycast branch and made shots look untouched.
    return true
end

resolvedCaches.oldMouseIndex = nil
resolvedCaches.mouseHookOk= (not resolvedCaches.Config.SilentAim.StealthMode) and pcall(function()
    resolvedCaches.oldMouseIndex = hookmetamethod(resolvedCaches.LocalMouse, "__index", newcclosure(function(self, key)
        if resolvedCaches._adonisPassthrough then return resolvedCaches.oldMouseIndex(self, key) end
        -- Linoria reads Mouse.X/Y constantly while building/reloading the UI.
        -- Filter by key first so no targeting/checkcaller work runs on those
        -- reads; checkcaller() itself overflowed on some executors.
        if key ~= "Hit" and key ~= "Target" then
            return resolvedCaches.oldMouseIndex(self, key)
        end
        if resolvedCaches._internalMouseHit then
            return resolvedCaches.oldMouseIndex(self, key)
        end
        if resolvedCaches.Config.SilentAim.Enabled and resolvedCaches.saShouldRedirect() and resolvedCaches.silentLockPos and methodActive("MouseHit") then
            if key == "Hit" then
                if math.random() * 100 <= resolvedCaches.Config.SilentAim.HitChance then
                    local aimPoint = resolvedCaches.silentLockPos
                    if resolvedCaches.Config.SilentAim.Prediction > 0 and resolvedCaches.silentLockPart then
                        local ok, vel = pcall(function() return resolvedCaches.silentLockPart.AssemblyLinearVelocity end)
                        if ok and vel then aimPoint = aimPoint + vel * resolvedCaches.Config.SilentAim.Prediction end
                    end
                    resolvedCaches.saLog("MOUSEHIT", "redirected to " .. tostring(aimPoint)
                        .. " part=" .. tostring(resolvedCaches.silentLockPart and resolvedCaches.silentLockPart.Name or "nil"), 1)
                    return CFrame.new(aimPoint)
                end
            elseif key == "Target" and resolvedCaches.silentLockPart then
                return resolvedCaches.silentLockPart
            end
        end
        return resolvedCaches.oldMouseIndex(self, key)
    end))
end)
if resolvedCaches.mouseHookOk and resolvedCaches.oldMouseIndex then
else
end

resolvedCaches.trusted= setmetatable({}, {__mode = "k"})
resolvedCaches.Namecall = nil
resolvedCaches.protected= {
    FakeIndex = true,
    GetChildren2 = true,
    __z = true,
}

-- Wallbang helpers stored on an existing table instead of new top-level
-- locals (Luau caps the main chunk at 200 locals).
resolvedCaches.wallbang = resolvedCaches.wallbang or {}

function resolvedCaches.wallbang.active()
    local st = resolvedCaches._fakeLagState
    return resolvedCaches.Config.FakeLag.DesyncWallbang
        and resolvedCaches.Config.FakeLag.Enabled
        and st and st.active
        and st.mode == "Server Desync"
end

function resolvedCaches.wallbang.enabled()
    return resolvedCaches.Config.SilentAim.Wallbang == true
        or resolvedCaches.wallbang.active() == true
end

function resolvedCaches.wallbang.params()
    if not (resolvedCaches.wallbang.enabled()
        and resolvedCaches.silentLockPart and resolvedCaches.silentLockPart.Parent) then
        return nil
    end
    local params = RaycastParams.new()
    -- Include makes the shot ray ignore every wall and only see the locked
    -- enemy part, so modern workspace:Raycast hits through cover.
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { resolvedCaches.silentLockPart }
    return params
end

function resolvedCaches.wallbang.apply(results)
    -- Legacy FindPartOnRay returns (part, position, normal, material). The
    -- pcall wrapper used by wallbang.results has a boolean at index 1 instead.
    local index = results[1] == true and 2 or 1
    local part = results[index]
    if part and typeof(part) == "Instance" and typeof(resolvedCaches.silentLockPart) == "Instance"
        and resolvedCaches.silentLockPart.Parent then
        local targetParent = resolvedCaches.silentLockPart.Parent
        if part ~= resolvedCaches.silentLockPart and not part:IsDescendantOf(targetParent) then
            results[index] = resolvedCaches.silentLockPart
            if typeof(results[index + 1]) == "Vector3" then
                results[index + 1] = resolvedCaches.silentLockPart.Position
            end
        end
    end
    return results
end

function resolvedCaches.wallbang.results(...)
    local results = table.pack(pcall(resolvedCaches.Namecall, ...))
    if not results[1] then
        return unpack(results, 2, results.n)
    end
    resolvedCaches.wallbang.apply(results)
    return unpack(results, 2, results.n)
end

do -- scope LEGACY_RAY_METHODS and tryMagicBulletRewrite as upvalues only
resolvedCaches.LEGACY_RAY_METHODS= {
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local function tryMagicBulletRewrite(args)
    -- Read the real, unhooked mouse position. checkcaller() overflowed on some
    -- executors, so a plain internal flag marks our own read instead.
    resolvedCaches._internalMouseHit = true
    local okHit, hit = pcall(function() return resolvedCaches.LocalMouse.Hit end)
    resolvedCaches._internalMouseHit = false
    if not (okHit and hit) then return false end
    local mouseHit = hit.Position

    local crosshairHit = mouseHit
    if resolvedCaches.detectedGame and resolvedCaches.detectedGame ~= "Unknown" then
        local camCF = resolvedCaches.Camera.CFrame
        local rcParams = RaycastParams.new()
        rcParams.FilterType = Enum.RaycastFilterType.Exclude
        local myChar = resolvedCaches.LocalPlayer.Character
        if myChar then rcParams.FilterDescendantsInstances = { myChar } end
        local rcResult = workspace:Raycast(camCF.Position, camCF.LookVector * 2000, rcParams)
        crosshairHit = rcResult and rcResult.Position or (camCF.Position + camCF.LookVector * 500)
    end

    local aimPoint = resolvedCaches.silentLockPos
    if resolvedCaches.Config.SilentAim.Prediction > 0 and resolvedCaches.silentLockPart then
        local okVel, vel = pcall(function() return resolvedCaches.silentLockPart.AssemblyLinearVelocity end)
        if okVel and vel then aimPoint = aimPoint + vel * resolvedCaches.Config.SilentAim.Prediction end
    end

    local rewrote = false
    for i, v in ipairs(args) do
        if typeof(v) == "Vector3" then
            local matchMouse = (v - mouseHit).Magnitude <= 4
            local matchCross = (v - crosshairHit).Magnitude <= 10
            if matchMouse or matchCross then
                args[i] = aimPoint
                rewrote = true
            end
        end
    end
    return rewrote
end

resolvedCaches.Namecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    local method = getnamecallmethod()

    -- Executor-owned calls (UI, our own code) should never be inspected by
    -- game anti-cheat logic. Pass them through before any expensive checks.
    if checkcaller and checkcaller() then
        return resolvedCaches.Namecall(self, ...)
    end

    -- Linoria/SaveManager replay calls :Connect, :SetValue, :Display, etc.
    -- while this hook is active. On some executors getcallingscript() itself
    -- re-enters __namecall and blows the C stack. Only gameplay calls need the
    -- hook at all, so everything else passes straight through immediately.
    local protectedMethod = resolvedCaches.protected[method] ~= nil
    local remoteMethod = method == "FireServer" or method == "InvokeServer"
    local wantsCaller = protectedMethod or remoteMethod
    local isRay = self == workspace
        and (method == "Raycast" or resolvedCaches.LEGACY_RAY_METHODS[method] == true)
    local isGameplay = wantsCaller or isRay
        or method == "Kick" or method == "TakeDamage"
        or method == "Destroy"

    if not isGameplay then
        return resolvedCaches.Namecall(self, ...)
    end

    if typeof(self) ~= "Instance" then return resolvedCaches.Namecall(self, ...) end

    -- getcallingscript() is expensive and some executors re-enter __namecall
    -- from it. Only ask for it when Adonis bypass/trust actually needs it;
    -- remote-heavy games were stuttering on every FireServer otherwise.
    local needCaller = protectedMethod or (remoteMethod and (
        resolvedCaches.Config.Bypass.AdonisBlock
        or next(resolvedCaches.trusted) ~= nil
    ))
    local caller = needCaller and getcallingscript and getcallingscript() or nil

    -- Adonis detection probe: return nil and trust this caller for 15s
    if resolvedCaches.protected[method] then
        if caller then resolvedCaches.trusted[caller] = tick() end
        return nil
    end

    -- Trusted callers (Adonis itself after a probe) pass through transparently
    if caller and resolvedCaches.trusted[caller] then
        if tick() - resolvedCaches.trusted[caller] < 15 then
            return resolvedCaches.Namecall(self, ...)
        else
            resolvedCaches.trusted[caller] = nil
        end
    end

    -- Common Adonis/client kick paths.
    if method == "Kick" and self == resolvedCaches.LocalPlayer then return end
    if resolvedCaches.Config.Bypass.AdonisBlock and method == "Destroy" and self == resolvedCaches.LocalPlayer then return end

    -- Direct fire already sends redirected packets; never rewrite them twice.
    -- Jailbird's native fire call must never be skipped here.
    if resolvedCaches.saFiring and not resolvedCaches.isJailbird()
        and (method == "FireServer" or method == "InvokeServer") then
        resolvedCaches.saLog("NAMECALL_SKIP", method .. " passed through during saFiring", 1)
        return resolvedCaches.Namecall(self, ...)
    end

    -- Anti-kick (unconditional, before any other logic)
    if method == "Kick" and self == resolvedCaches.LocalPlayer then return end

    -- Block Adonis UUID remote
    if resolvedCaches.Config.Bypass.AdonisBlock and resolvedCaches.adonisBlockedRemote and self == resolvedCaches.adonisBlockedRemote
        and (method == "FireServer" or method == "InvokeServer") then
        return
    end

    -- Hit confirm
    if method == "TakeDamage" and self:IsA("Humanoid")
        and (resolvedCaches.Config.ESP.HitSoundEnabled or resolvedCaches.Config.ESP.HitFXEnabled or resolvedCaches.Config.ESP.HitChamsEnabled
            or resolvedCaches.Config.ESP.HitNotifyEnabled or resolvedCaches.Config.ESP.HitNumbersEnabled)
        then
        local amount = ...
        if typeof(amount) == "number" and amount > 0
            and (tick() - resolvedCaches.lastFireTime) <= resolvedCaches.Config.ESP.HitConfirmWindow then
            local char = self.Parent
            local plr = char and resolvedCaches.Players:GetPlayerFromCharacter(char)
            if plr and plr ~= resolvedCaches.LocalPlayer and not sameTeam(plr) then
                local hitPart = getPart(char, resolvedCaches.Config.Aimbot.TargetPart)
                if resolvedCaches.Config.ESP.HitSoundEnabled then playHitSound() end
                if resolvedCaches.Config.ESP.HitFXEnabled and hitPart then spawnHitFX(hitPart.Position) end
                if resolvedCaches.Config.ESP.HitChamsEnabled then spawnHitChams(char) end
                if resolvedCaches.Config.ESP.HitNumbersEnabled and hitPart then
                    local sp, vis = w2vp(hitPart.Position)
                    if vis then spawnHitNumber(Vector2.new(sp.X, sp.Y), amount) end
                end
                if resolvedCaches.Config.ESP.HitNotifyEnabled then
                    local now = tick()
                    if now - resolvedCaches._hitNotifyLastAt >= 0.3 then
                        resolvedCaches._hitNotifyLastAt = now
                        local tool = char:FindFirstChildOfClass("Tool")
                        pcall(function()
                            resolvedCaches.Library:Notify(plr.Name .. " has been hit by " .. (tool and tool.Name or "something"), 2)
                        end)
                    end
                end
            end
        end
    end

    -- Silent aim. Only shot-shaped namecalls reach the redirect logic, so GUI
    -- :Connect/:SetValue calls never touch the hooks. _internalRay keeps our
    -- own visibility/HUD raycasts clean without calling checkcaller() on every
    -- namecall (that overflowed the C stack on some executors).
    if not resolvedCaches.Config.SilentAim.StealthMode and resolvedCaches.Config.SilentAim.Enabled
        and resolvedCaches.silentLockPos then
        local rayCall = self == workspace and (method == "Raycast" or resolvedCaches.LEGACY_RAY_METHODS[method])
        local remoteCall = method == "FireServer" and resolvedCaches.Config.SilentAim.Method == "RemoteArgs"
        local jb = resolvedCaches.isJailbird()
        if (rayCall or remoteCall) and not resolvedCaches._internalRay and resolvedCaches.saShouldRedirect()
            and not (jb and (rayCall or remoteCall)) then
        if self == workspace then
            if method == "Raycast" and methodActive("Raycast") then
                local args = { ... }
                local origin, direction = args[1], args[2]
                if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                    if resolvedCaches.jbRayOriginAllowed(origin)
                        and resolvedCaches.jbRayDirectionAllowed(direction, origin) then
                        local newDir = silentAimFinalDirection(origin, direction.Unit, direction.Magnitude)
                        if newDir then
                            args[2] = newDir
                            -- Wallbang: make the real raycast ignore cover and
                            -- only collide with the locked enemy part.
                            if resolvedCaches.wallbang.enabled() then
                                local wallParams = resolvedCaches.wallbang.params()
                                if wallParams then args[3] = wallParams end
                            end
                            resolvedCaches.saLog("RAYCAST_REDIRECT", "workspace:Raycast direction rewritten", 1)
                            return resolvedCaches.Namecall(self, unpack(args))
                        end
                    end
                end
            elseif resolvedCaches.LEGACY_RAY_METHODS[method] and methodActive("FindPartOnRay") then
                local args = { ... }
                local ray = args[1]
                if typeof(ray) == "Ray" then
                    if resolvedCaches.jbRayOriginAllowed(ray.Origin)
                        and resolvedCaches.jbRayDirectionAllowed(ray.Direction, ray.Origin) then
                        local newDir = silentAimFinalDirection(ray.Origin, ray.Direction.Unit, ray.Direction.Magnitude)
                        if newDir then
                            args[1] = Ray.new(ray.Origin, newDir)
                            resolvedCaches.saLog("RAY_REDIRECT", method .. " ray rewritten", 1)
                            local results = table.pack(resolvedCaches.Namecall(self, unpack(args)))
                            -- Legacy ray methods return the hit Instance, so a
                            -- wall hit can be rewritten to the locked target.
                            if resolvedCaches.wallbang.enabled() then
                                resolvedCaches.wallbang.apply(results)
                            end
                            return unpack(results, 1, results.n)
                        end
                    end
                end
            end
        elseif method == "FireServer" and resolvedCaches.Config.SilentAim.Method == "RemoteArgs" and not resolvedCaches.isJailbird() then
            if math.random() * 100 <= resolvedCaches.Config.SilentAim.HitChance then
                local args = { ... }
                if tryMagicBulletRewrite(args) then
                    resolvedCaches.saLog("REMOTE_REWRITE", "FireServer args rewritten", 1)
                    return resolvedCaches.Namecall(self, unpack(args))
                end
            end
        end
        end
    end

    return resolvedCaches.Namecall(self, ...)
end))
end -- close do block (LEGACY_RAY_METHODS / tryMagicBulletRewrite upvalue scope)
resolvedCaches.loadLog("namecall + raycast + Mouse.Hit hooks installed")

-- UUID remote blocker: hooks FireServer on any UUID-named RemoteEvent (Adonis/anti-cheat pattern)
resolvedCaches.uuidBlockedRemotes= {}
local function isUUID(name)
    if typeof(name) ~= "string" then return false end
    return string.match(name, "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end
local function blockUUIDRemote(remote)
    if resolvedCaches.uuidBlockedRemotes[remote] then return end
    resolvedCaches.uuidBlockedRemotes[remote] = true
    if not hookfunction then return end
    local oldFS
    pcall(function()
        oldFS = hookfunction(remote.FireServer, newcclosure(function(self, ...)
            if self == remote and resolvedCaches.Config.Bypass.AdonisBlock then return end
            return oldFS(self, ...)
        end))
    end)
    -- Also set adonisBlockedRemote for namecall-level block (first UUID remote found)
    if not resolvedCaches.adonisBlockedRemote then resolvedCaches.adonisBlockedRemote = remote end
end
local function scanUUIDRemotes()
    local RS = game:GetService("ReplicatedStorage")
    for _, child in ipairs(RS:GetChildren()) do
        if child:IsA("RemoteEvent") and isUUID(child.Name) then
            blockUUIDRemote(child)
        end
    end
end
scanUUIDRemotes()
game:GetService("ReplicatedStorage").ChildAdded:Connect(function(child)
    if child:IsA("RemoteEvent") and isUUID(child.Name) then
        blockUUIDRemote(child)
    end
end)
task.spawn(function()
    while true do
        scanUUIDRemotes()
        task.wait(1)
    end
end)
resolvedCaches.loadLog("UUID/Adonis remote blocker active")

task.defer(function()
    local RS = game:GetService("ReplicatedStorage")
    local adonisRE = RS:FindFirstChild("d03682d6-7f03-4979-ab13-597331a85d9d")
    if not adonisRE then
        adonisRE = RS:WaitForChild("d03682d6-7f03-4979-ab13-597331a85d9d", 10)
    end
    if not adonisRE then
        return
    end
    resolvedCaches.adonisBlockedRemote = adonisRE
    local ok, conns = pcall(getconnections, adonisRE.OnClientEvent)
    if not ok or not conns or not conns[1] then
        return
    end
    local origFn = conns[1].Function
    conns[1]:Disconnect()
    adonisRE.OnClientEvent:Connect(function(...)
        resolvedCaches._adonisPassthrough = true
        pcall(origFn, ...)
        resolvedCaches._adonisPassthrough = false
    end)
end)

if resolvedCaches.Config.SilentAim.StealthMode then
    -- Restored verbatim from the backup's stealth-mode hooks.
    local origRC
    local rcOk = pcall(function()
        origRC = hookfunction(workspace.Raycast, function(self, origin, direction, params)
            if not resolvedCaches._internalRay and resolvedCaches.Config.SilentAim.Enabled
                and resolvedCaches.saShouldRedirect() and resolvedCaches.silentLockPos then
                if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                    if resolvedCaches.jbRayOriginAllowed(origin)
                        and resolvedCaches.jbRayDirectionAllowed(direction, origin) then
                        local newDir = silentAimFinalDirection(origin, direction.Unit, direction.Magnitude)
                        if newDir then
                            direction = newDir
                            if resolvedCaches.wallbang.enabled() then
                                local wallParams = resolvedCaches.wallbang.params()
                                if wallParams then params = wallParams end
                            end
                        end
                    end
                end
            end
            return origRC(self, origin, direction, params)
        end)
    end)
    if rcOk then
    else
    end

    local origFPOR
    pcall(function()
        origFPOR = hookfunction(workspace.FindPartOnRay, function(self, ray, ...)
            if not resolvedCaches._internalRay and resolvedCaches.Config.SilentAim.Enabled
                and resolvedCaches.saShouldRedirect() and resolvedCaches.silentLockPos then
                if typeof(ray) == "Ray" then
                    if resolvedCaches.jbRayOriginAllowed(ray.Origin)
                        and resolvedCaches.jbRayDirectionAllowed(ray.Direction, ray.Origin) then
                        local newDir = silentAimFinalDirection(ray.Origin, ray.Direction.Unit, ray.Direction.Magnitude)
                        if newDir then ray = Ray.new(ray.Origin, newDir) end
                    end
                end
            end
            local part, position, normal, material = origFPOR(self, ray, ...)
            -- Legacy ray methods return the wall Instance directly. Rewrite a
            -- blocked hit to the locked enemy part while wallbang is enabled.
            if resolvedCaches.wallbang.enabled() and part and typeof(part) == "Instance"
                and typeof(resolvedCaches.silentLockPart) == "Instance"
                and resolvedCaches.silentLockPart.Parent then
                local targetParent = resolvedCaches.silentLockPart.Parent
                if part ~= resolvedCaches.silentLockPart and not part:IsDescendantOf(targetParent) then
                    part = resolvedCaches.silentLockPart
                    position = resolvedCaches.silentLockPart.Position
                end
            end
            return part, position, normal, material
        end)
    end)
end

resolvedCaches.rawgetHookOld= nil
resolvedCaches.gcinfoHookOld = nil
resolvedCaches.collectgarbageHookOld = nil
local function armDetectBypass()
    local gameMt, mouseMt
    pcall(function()
        gameMt  = getrawmetatable(game)
        mouseMt = resolvedCaches.oldMouseIndex and getrawmetatable(resolvedCaches.LocalMouse) or nil
    end)

    if not resolvedCaches.rawgetHookOld and gameMt and hookfunction and rawget then
        pcall(function()
            resolvedCaches.rawgetHookOld = hookfunction(rawget, newcclosure(function(tbl, key)
                if resolvedCaches.Config.Bypass.NamecallDetect and tbl == gameMt and key == "__namecall" then
                    return resolvedCaches.Namecall
                end
                if resolvedCaches.Config.Bypass.IndexDetect and mouseMt and tbl == mouseMt and key == "__index" then
                    return resolvedCaches.oldMouseIndex
                end
                return resolvedCaches.rawgetHookOld(tbl, key)
            end))
        end)
    end

    -- Common Adonis GC-count checks compare gcinfo()/collectgarbage("count")
    -- before and after yielding. When enabled, return a stable value.
    if hookfunction and not resolvedCaches.gcinfoHookOld and type(gcinfo) == "function" then
        pcall(function()
            local base = gcinfo()
            resolvedCaches.gcinfoHookOld = hookfunction(gcinfo, newcclosure(function(...)
                if resolvedCaches.Config.Bypass.NamecallDetect or resolvedCaches.Config.Bypass.IndexDetect then
                    return base
                end
                return resolvedCaches.gcinfoHookOld(...)
            end))
        end)
    end
    if hookfunction and not resolvedCaches.collectgarbageHookOld and type(collectgarbage) == "function" then
        pcall(function()
            local base = collectgarbage("count")
            resolvedCaches.collectgarbageHookOld = hookfunction(collectgarbage, newcclosure(function(opt, ...)
                if (resolvedCaches.Config.Bypass.NamecallDetect or resolvedCaches.Config.Bypass.IndexDetect)
                    and (opt == "count" or opt == nil) then
                    return base
                end
                return resolvedCaches.collectgarbageHookOld(opt, ...)
            end))
        end)
    end
end

local function updateHeldKeys()
    local aimOpt, fireOpt, hitConfirmOpt = Options.AimbotKey, Options.SilentKey, Options.HitConfirmKey

    local gpAim  = resolvedCaches.UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2)
    local gpFire = resolvedCaches.UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)

    local newAimHeld = (resolvedCaches.Config.Aimbot.Enabled and resolvedCaches.Config.Aimbot.AlwaysOn) or resolvedCaches.isMobile or gpAim or (aimOpt and aimOpt:GetState() or false)
    if newAimHeld ~= resolvedCaches.aimHeld then
        resolvedCaches.aimHeld = newAimHeld
        if not resolvedCaches.aimHeld then resolvedCaches.aimStickyState.target = nil end
    end

    local newFireHeld = (resolvedCaches.Config.SilentAim.Enabled and resolvedCaches.Config.SilentAim.AlwaysOn) or resolvedCaches.isMobile or gpFire or (fireOpt and fireOpt:GetState() or false)
    if newFireHeld ~= resolvedCaches.fireHeld then
        resolvedCaches.fireHeld = newFireHeld
        if not resolvedCaches.fireHeld then
            resolvedCaches.silentStickyState.target = nil
        end
    end

    if resolvedCaches.fireHeld or (hitConfirmOpt and hitConfirmOpt:GetState()) then
        registerShotAttempt()
    end
end

resolvedCaches.autoLoadSource       = nil
resolvedCaches.autoLoadConn         = nil
resolvedCaches.autoLoadRearm        = nil
resolvedCaches.autoLoadLastPlaceId  = game.PlaceId
resolvedCaches.autoReloading        = false

-- queue_on_teleport alone is unreliable on game switches. Re-arm it on every
-- OnTeleport event so the executor still has the source at the last moment.
function resolvedCaches.installAutoReload()
    if resolvedCaches.autoLoadConn then return end
    local function rearm()
        if not (resolvedCaches.Config.Settings.AutoLoadEnabled
            and resolvedCaches.Config.Settings.AutoLoadInstant
            and queue_on_teleport and resolvedCaches.autoLoadSource) then return end
        pcall(queue_on_teleport, resolvedCaches.autoLoadSource)
    end
    resolvedCaches.autoLoadRearm = rearm
    pcall(function()
        resolvedCaches.autoLoadConn = resolvedCaches.LocalPlayer.OnTeleport:Connect(function(state)
            if state ~= Enum.TeleportState.Failed then rearm() end
        end)
    end)
end

-- If the script survives a place change, reload it immediately instead of
-- waiting for the next manual inject. The guard prevents double reloads when
-- OnTeleport and the PlaceId watcher both fire.
function resolvedCaches.checkAutoLoadGameChange()
    if not (resolvedCaches.Config.Settings.AutoLoadEnabled
        and resolvedCaches.Config.Settings.AutoLoadInstant
        and resolvedCaches.autoLoadSource) then return end

    local pid = game.PlaceId
    if resolvedCaches.autoLoadLastPlaceId == nil then
        resolvedCaches.autoLoadLastPlaceId = pid
        return
    end
    if pid == resolvedCaches.autoLoadLastPlaceId then return end

    resolvedCaches.autoLoadLastPlaceId = pid
    if resolvedCaches.autoReloading then return end
    resolvedCaches.autoReloading = true

    local source = resolvedCaches.autoLoadSource

    task.spawn(function()
        task.wait(0.35)
        pcall(function()
            local env = resolvedCaches.getenv()
            if env.BrutalPvP_Unload then env.BrutalPvP_Unload() end
        end)
        task.wait(0.1)
        local ok, err = pcall(function() loadstring(source)() end)
        if not ok then
            pcall(function()
                resolvedCaches.Library:Notify("Auto Load: instant reload failed: " .. tostring(err), 5)
            end)
        end
        resolvedCaches.autoReloading = false
    end)
end

local function armTeleportReinject()
    if not resolvedCaches.Config.Settings.AutoLoadEnabled then return end

    if not queue_on_teleport then
        pcall(function() resolvedCaches.Library:Notify("Auto Load: your executor doesn't support queue_on_teleport", 4) end)
        return
    end

    local path = resolvedCaches.Config.Settings.AutoLoadPath
    if not (path and path ~= "") then
        pcall(function() resolvedCaches.Library:Notify("Auto Load: set a script file path first", 3) end)
        return
    end

    if not (isfile and readfile) then
        pcall(function() resolvedCaches.Library:Notify("Auto Load: your executor doesn't support isfile/readfile", 4) end)
        return
    end

    if not isfile(path) then
        pcall(function() resolvedCaches.Library:Notify("Auto Load: no file found at \"" .. tostring(path) .. "\" (path is relative to your executor's workspace, not a Windows path)", 5) end)
        return
    end

    local ok, source = pcall(readfile, path)
    if not (ok and source and source ~= "") then
        pcall(function() resolvedCaches.Library:Notify("Auto Load: couldn't read the file at \"" .. tostring(path) .. "\"", 4) end)
        return
    end

    -- Refuse to re-inject a stale cached copy. This is the most common reason
    -- the Silent Aim fixes appear to "not apply" after a game change.
    local MARKER = "TND SILENT FIX v28"
    if not string.find(source, MARKER, 1, true) then
        resolvedCaches.autoLoadSource = nil
        pcall(function() resolvedCaches.Library:Notify(
            "Auto Load: cached script is OLD (missing " .. MARKER .. "). Paste the fresh file into your executor workspace or turn Auto Load off.", 6) end)
        return
    end

    -- Keep the source cached so an in-place place change can reload instantly.
    resolvedCaches.autoLoadSource = source
    resolvedCaches.autoLoadLastPlaceId = game.PlaceId
    resolvedCaches.installAutoReload()

    local okQueue = pcall(queue_on_teleport, source)
    if not okQueue then
        pcall(function() resolvedCaches.Library:Notify("Auto Load: queue_on_teleport failed; instant game-change mode still active", 4) end)
        return
    end

    pcall(function() resolvedCaches.Library:Notify("Auto Load armed (" .. tostring(path) .. ") | instant game change on", 2) end)
end

local function teleportSnapshotPath()
    if resolvedCaches.usingKiwisense then
        return resolvedCaches.Kiwisense.Folders.Directory .. "/_TeleportSnapshot.json"
    end
    if resolvedCaches.SaveManager then
        return resolvedCaches.SaveManager.Folder .. "/settings/_TeleportSnapshot.json"
    end
    return "BrutalPvP/settings/_TeleportSnapshot.json"
end

local function updateTeleportSnapshot()
    if not (resolvedCaches.Config.Settings.AutoLoadEnabled and queue_on_teleport) then return end
    local now = tick()
    if now - (resolvedCaches.lastTeleportSnapshotAt or 0) < 3 then return end
    resolvedCaches.lastTeleportSnapshotAt = now
    pcall(function()
        if resolvedCaches.usingKiwisense then
            writefile(teleportSnapshotPath(), resolvedCaches.Kiwisense:GetConfig())
        else
            resolvedCaches.SaveManager:Save("_TeleportSnapshot")
        end
    end)
end

-- ============================================================
-- Game Detection
-- ============================================================
local function applyGameProfile(profile)
    resolvedCaches.detectedGame       = profile.name
    resolvedCaches.detectedGameSource = profile.source or "profile"
    resolvedCaches.rayCastOriginTol   = profile.rayCastOriginTol or 20
    -- Marketplace/in-match names may differ from the root Jailbird name.
    if resolvedCaches.isJailbird() then
        resolvedCaches.rayCastOriginTol = math.max(resolvedCaches.rayCastOriginTol, 5000)
    end
    print("[scammerhook] Game detected: " .. tostring(profile.name)
        .. " | PlaceId: " .. tostring(game.PlaceId)
        .. " | GameId: " .. tostring(game.GameId)
        .. " | source: " .. tostring(resolvedCaches.detectedGameSource))
    pcall(function() resolvedCaches.Library:Notify("scammerhook | Detected: " .. profile.name, 5) end)
    pcall(function()
        local label = resolvedCaches.detectedGameLabel
        if label then label:SetText("Game: " .. profile.name) end
    end)
    if profile.name == "Framebreak" then
        task.spawn(function()
            local ok, aim = pcall(function()
                return require(resolvedCaches.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Controllers"):WaitForChild("Aim"))
            end)
            if ok and aim then resolvedCaches.framebreakAim = aim end
        end)
    end
end

task.spawn(function()
    -- Retry a few times: some games create their module folders after the
    -- first load, so a single 2 second check used to miss them.
    for attempt = 1, 5 do
        task.wait(attempt == 1 and 2 or 1.5)

        local pid = game.PlaceId
        local gid = game.GameId
        local GAME_PROFILES = {
            {
                name             = "Framebreak",
                placeIds         = {},
                gameIds          = {},
                rayCastOriginTol = 50,
                detect = function()
                    local rs = game:GetService("ReplicatedStorage")
                    local shared = rs:FindFirstChild("Shared", true)
                    if shared then
                        for _, child in ipairs(shared:GetDescendants()) do
                            if child:IsA("ModuleScript") and #child.Name >= 20 and child.Name:match("^[0-9a-f]+$") then
                                return true
                            end
                        end
                    end
                    local ps = resolvedCaches.LocalPlayer and resolvedCaches.LocalPlayer:FindFirstChild("PlayerScripts")
                    local controllers = ps and ps:FindFirstChild("Controllers")
                    return controllers ~= nil and controllers:FindFirstChild("Aim") ~= nil
                end,
            },
            {
                name             = "Jailbird",
                placeIds         = { 14772802900, 6055959032 },
                gameIds          = { 5091490171, 2194874153 },
                -- Jailbird bullets can originate at the muzzle, far from the
                -- camera. Keep every camera/muzzle ray inside the redirect gate.
                rayCastOriginTol = 5000,
                detect           = function() return resolvedCaches.isJailbird() end,
            },
            {
                name             = "Jailbreak",
                placeIds         = { 606849621 },
                gameIds          = {},
                rayCastOriginTol = 50,
                detect = function() return game.PlaceId == 606849621 end,
            },
        }

        -- Exact IDs first, then folder/module signatures.
        for _, profile in ipairs(GAME_PROFILES) do
            for _, id in ipairs(profile.placeIds or {}) do
                if id == pid then
                    profile.source = "PlaceId"
                    applyGameProfile(profile)
                    return
                end
            end
            for _, id in ipairs(profile.gameIds or {}) do
                if id == gid then
                    profile.source = "GameId"
                    applyGameProfile(profile)
                    return
                end
            end
        end
        for _, profile in ipairs(GAME_PROFILES) do
            if profile.detect then
                local ok, result = pcall(profile.detect)
                if ok and result then
                    profile.source = "signature"
                    applyGameProfile(profile)
                    return
                end
            end
        end

        -- Final fallback: use the real marketplace name instead of "Unknown".
        if attempt == 5 and resolvedCaches.detectedGame == "Unknown" then
            local name = "Place " .. tostring(pid)
            local okProduct, product = pcall(function()
                return game:GetService("MarketplaceService"):GetProductInfo(pid)
            end)
            if okProduct and product and type(product.Name) == "string" and product.Name ~= "" then
                name = product.Name
            end
            applyGameProfile({ name = name, rayCastOriginTol = 20, source = "Marketplace" })
            return
        end
    end
end)
resolvedCaches.loadLog("game detection started (background retries)")

local okWindow, windowResult = pcall(function()
    return resolvedCaches.Library:CreateWindow({
        Title = "scammerhook.lmao",
        Center = true,
        AutoShow = true,
        TabPadding = 8,
        MenuFadeTime = 0.2,
    })
end)
if not (okWindow and windowResult) then
    pcall(function()
        resolvedCaches.loadLog("window creation failed: " .. tostring(windowResult))
    end)
    print("[scammerhook] Menu window failed to build: " .. tostring(windowResult))
    pcall(function()
        resolvedCaches.showFatal("menu window failed to build: " .. tostring(windowResult))
    end)
    return
end
resolvedCaches.Window = windowResult

-- Some games stack their own full-screen UIs above the library's default
-- DisplayOrder, so the menu opened but sat hidden behind them. Raise the menu
-- container above game UI and make sure it is enabled.
pcall(function()
    local gui = nil
    if resolvedCaches.usingKiwisense then
        local holder = resolvedCaches.Kiwisense and resolvedCaches.Kiwisense.Holder
        gui = holder and holder.Instance or nil
    else
        local lib = resolvedCaches.Library
        gui = lib and lib.ScreenGui or nil
    end
    if gui then
        gui.DisplayOrder = 999
        gui.Enabled = true
    end
end)

-- Apply the configured menu key immediately instead of waiting until the key
-- picker is registered much later. If an unrelated UI step errors in between,
-- the menu can still be reopened with the user's key.
if resolvedCaches.usingKiwisense then
    pcall(function()
        local name = tostring(resolvedCaches.Config.Settings.MenuToggleKey or "RightControl")
        name = string.gsub(name, "^Enum%.KeyCode%.", "")
        name = string.gsub(name, "^Enum%.UserInputType%.", "")
        local mapped
        if name == "MB1" or name == "MouseButton1" then
            mapped = "Enum.UserInputType.MouseButton1"
        elseif name == "MB2" or name == "MouseButton2" then
            mapped = "Enum.UserInputType.MouseButton2"
        elseif name == "" or name == "None" then
            mapped = "Enum.KeyCode.Z"
        else
            mapped = "Enum.KeyCode." .. name
        end
        resolvedCaches.Kiwisense.MenuKeybind = mapped
    end)
end

-- Force the Kiwisense HUD ScreenGui to exist before the menu builds its tabs,
-- so the target HUD / ESP layering is stable from the first frame.
if resolvedCaches.usingKiwisense then
    pcall(function() local _ = resolvedCaches.Library.ScreenGui end)
end

-- The watermark and keybind list are library-owned HUD elements. The keybind
-- list has to exist before any keybind component is built, otherwise the
-- library never registers the binds into it. Creation is retried only once per
-- element so a transient failure cannot duplicate the panel.
resolvedCaches.watermark = nil
resolvedCaches.keybindList = nil
resolvedCaches._hudInit = { watermark = false, keybindList = false }

resolvedCaches.ensureHudObjects = function()
    if not resolvedCaches.usingKiwisense then return end
    local K = resolvedCaches.Kiwisense
    if not K then return end

    if not resolvedCaches._hudInit.watermark and type(K.Watermark) == "function" then
        resolvedCaches._hudInit.watermark = true
        local ok, wm = pcall(function()
            return K:Watermark("scammerhook.lmao", "135215559087473")
        end)
        if ok then resolvedCaches.watermark = wm end
    end

    if not resolvedCaches._hudInit.keybindList and type(K.KeybindsList) == "function" then
        resolvedCaches._hudInit.keybindList = true
        local ok, kl = pcall(function() return K:KeybindsList() end)
        if ok then resolvedCaches.keybindList = kl end
    end
end

resolvedCaches.applyKeybindListVisibility = function(visible)
    visible = visible and true or false
    if resolvedCaches.usingKiwisense then
        resolvedCaches.ensureHudObjects()
        local kl = resolvedCaches.keybindList
        if kl and type(kl.SetVisibility) == "function" then
            pcall(function() kl:SetVisibility(visible) end)
        end
    else
        pcall(function() resolvedCaches.Library.KeybindFrame.Visible = visible end)
    end
end

resolvedCaches.applyWatermarkVisibility = function(visible)
    visible = visible and true or false
    if resolvedCaches.usingKiwisense then
        resolvedCaches.ensureHudObjects()
        local wm = resolvedCaches.watermark
        if wm and type(wm.SetVisibility) == "function" then
            pcall(function() wm:SetVisibility(visible) end)
        end
        return
    end

    local lib = resolvedCaches.Library
    if not lib then return end
    if visible then
        pcall(function()
            if type(lib.SetWatermark) == "function" then
                lib:SetWatermark("scammerhook.lmao")
            elseif lib.Watermark then
                lib.Watermark.Visible = true
            end
            -- Linoria parks its watermark off-screen by default.
            if lib.Watermark then
                lib.Watermark.Position = UDim2.fromOffset(10, 10)
            end
        end)
    else
        pcall(function()
            if type(lib.SetWatermarkVisibility) == "function" then
                lib:SetWatermarkVisibility(false)
            end
        end)
    end
end

resolvedCaches.ensureHudObjects()
resolvedCaches.applyKeybindListVisibility(resolvedCaches.Config.Settings.ShowKeybindList ~= false)
resolvedCaches.applyWatermarkVisibility(resolvedCaches.Config.Settings.ShowWatermark ~= false)

if resolvedCaches.isMobile and not resolvedCaches.usingKiwisense then
    task.defer(function()
        -- Scale the real Linoria window (Window.Holder is the Outer frame).
        -- The old code looked for Library.GUI, which Linoria never exposes,
        -- so the scale was never actually applied.
        local holder = resolvedCaches.Window and resolvedCaches.Window.Holder
        if holder then
            local function applyMobileScale()
                local vp = workspace.CurrentCamera.ViewportSize
                local scale = math.min((vp.X - 8) / 550, (vp.Y - 110) / 600, 0.78)
                scale = math.clamp(scale, 0.5, 0.78)

                local s = holder:FindFirstChildOfClass("UIScale")
                if not s then
                    s = Instance.new("UIScale")
                    s.Parent = holder
                end
                s.Scale = scale

                -- Anchor near the top so the keyboard / bottom safe area can't
                -- cover the menu on phones.
                holder.AnchorPoint = Vector2.new(0.5, 0)
                holder.Position = UDim2.new(0.5, 0, 0, 54)
            end

            applyMobileScale()
            pcall(function()
                workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyMobileScale)
            end)

            -- Dedicated transparent drag strip across the title bar. Touch
            -- InputBegan on Linoria's Outer is unreliable in some executors,
            -- so this Active handle is the primary mobile drag target.
            local function currentMenuScale()
                local s = holder:FindFirstChildOfClass("UIScale")
                return s and s.Scale or 1
            end

            local dragState = nil

            local function beginWindowDrag(input)
                if input.UserInputType ~= Enum.UserInputType.Touch
                    and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
                if not input.Position then return end
                local sc = currentMenuScale()
                if sc <= 0 then sc = 1 end
                dragState = {
                    input = input,
                    start = Vector2.new(input.Position.X, input.Position.Y),
                    startPos = holder.Position,
                    scale = sc,
                }
            end

            local function applyWindowDrag(point)
                if not dragState or not point then return end
                local sc = dragState.scale or 1
                local dx = (point.X - dragState.start.X) / sc
                local dy = (point.Y - dragState.start.Y) / sc
                local p = dragState.startPos
                holder.Position = UDim2.new(p.X.Scale, p.X.Offset + dx, p.Y.Scale, p.Y.Offset + dy)
            end

            local function endWindowDrag(input)
                if not dragState then return end
                if input and input ~= dragState.input then return end
                dragState = nil
            end

            local handle = Instance.new("Frame")
            handle.Name = "TND_MobileDragHandle"
            handle.BackgroundTransparency = 1
            handle.BorderSizePixel = 0
            handle.Position = UDim2.new(0, 0, 0, 0)
            handle.Size = UDim2.new(1, 0, 0, 30)
            handle.ZIndex = 1000
            handle.Active = true
            handle.Visible = true
            handle.Parent = holder
            resolvedCaches._windowDragHandle = handle

            handle.InputBegan:Connect(beginWindowDrag)
            handle.InputChanged:Connect(function(input)
                if not dragState then return end
                if input ~= dragState.input and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
                if input.Position then
                    applyWindowDrag(Vector2.new(input.Position.X, input.Position.Y))
                end
            end)
            handle.InputEnded:Connect(endWindowDrag)

            resolvedCaches._windowDragMoveConn = resolvedCaches.UserInputService.TouchMoved:Connect(function(touch)
                if dragState then
                    applyWindowDrag(Vector2.new(touch.Position.X, touch.Position.Y))
                end
            end)
            resolvedCaches._windowDragEndConn = resolvedCaches.UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Touch then endWindowDrag(input) end
            end)
        end

        -- Touch clicks are handled inside the patched Linoria source loaded at
        -- startup; no CoreGui FireButton1 bridge is needed (and it never
        -- reached Linoria's InputBegan handlers anyway).
    end)
end

resolvedCaches.LabelRefs= {}
-- Some ids resolve to plain tables without SetVisible, and SaveManager Load
-- replays every callback at startup. Type-check plus pcall means a bad option
-- can never throw here; this runs on toggles, not per frame.
local function sv(ids, v)
    for i = 1, #ids do
        local opt = Options[ids[i]]
        if opt then
            local setVisible = opt.SetVisible
            if type(setVisible) == "function" then pcall(setVisible, opt, v) end
        end
    end
end
local function sr(keys, v)
    for i = 1, #keys do
        local ref = resolvedCaches.LabelRefs[keys[i]]
        if ref then
            local setVisible = ref.SetVisible
            if type(setVisible) == "function" then pcall(setVisible, ref, v) end
        end
    end
end

resolvedCaches.Tabs= {
    Visuals   = resolvedCaches.Window:AddTab("Visuals"),
    Effects   = resolvedCaches.Window:AddTab("Effects"),
    Cosmetics = resolvedCaches.Window:AddTab("Cosmetics"),
    Combat    = resolvedCaches.Window:AddTab("Combat"),
    Movement  = resolvedCaches.Window:AddTab("Movement"),
    Misc      = resolvedCaches.Window:AddTab("Misc"),
    World     = resolvedCaches.Window:AddTab("World"),
    NPC       = resolvedCaches.Window:AddTab("NPC"),
    Config    = resolvedCaches.Window:AddTab("Config"),
}

resolvedCaches.ESPBox= resolvedCaches.Tabs.Visuals:AddLeftGroupbox("ESP")

resolvedCaches.ESPBox:AddToggle("ESPEnabled", {
    Text = "Enable ESP", Default = resolvedCaches.Config.ESP.Enabled,
    Callback = function(v)
        resolvedCaches.Config.ESP.Enabled = v
        sv({"ESPBoxStyle","ESPSkeleton","ESPRole","ESPChinaHat","ESPTracers","ESPTracerPosition","ESPName","ESPHealth","ESPHealthBar","ESPDistance","ESPTeamCheck","ESPMaxDistance"}, v)
        sr({"ESPSkeletonColor","ESPRoleMurdererColor","ESPRoleSheriffColor","ESPRoleInnocentColor","ESPChinaHatColor","ESPTracerColor","ESPBoxColor","ESPNameColor","ESPHealthColor"}, v)
    end,
})
resolvedCaches.ESPBox:AddDropdown("ESPBoxStyle", {
    Values = { "None", "2D", "Filled", "3D" }, Default = 2,
    Text = "Box Style",
    Callback = function(v) resolvedCaches.Config.ESP.BoxStyle = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPSkeleton", {
    Text = "Skeleton", Default = resolvedCaches.Config.ESP.Skeleton,
    Callback = function(v) resolvedCaches.Config.ESP.Skeleton = v end,
})
resolvedCaches.LabelRefs.ESPSkeletonColor = resolvedCaches.ESPBox:AddLabel("Skeleton Color")
resolvedCaches.LabelRefs.ESPSkeletonColor:AddColorPicker("ESPSkeletonColor", {
    Default = resolvedCaches.Config.ESP.SkeletonColor, Title = "Skeleton Color",
    Callback = function(v) resolvedCaches.Config.ESP.SkeletonColor = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPRole", {
    Text = "Role ESP (MM2)", Default = resolvedCaches.Config.ESP.Role,
    Callback = function(v)
        resolvedCaches.Config.ESP.Role = v
        sr({"ESPRoleMurdererColor","ESPRoleSheriffColor","ESPRoleInnocentColor","ESPNameColor"}, v)
    end,
})
resolvedCaches.LabelRefs.ESPRoleMurdererColor = resolvedCaches.ESPBox:AddLabel("Murderer Color")
resolvedCaches.LabelRefs.ESPRoleMurdererColor:AddColorPicker("ESPRoleMurdererColor", {
    Default = resolvedCaches.Config.ESP.RoleMurdererColor, Title = "Murderer Color",
    Callback = function(v) resolvedCaches.Config.ESP.RoleMurdererColor = v end,
})
resolvedCaches.LabelRefs.ESPRoleSheriffColor = resolvedCaches.ESPBox:AddLabel("Sheriff Color")
resolvedCaches.LabelRefs.ESPRoleSheriffColor:AddColorPicker("ESPRoleSheriffColor", {
    Default = resolvedCaches.Config.ESP.RoleSheriffColor, Title = "Sheriff Color",
    Callback = function(v) resolvedCaches.Config.ESP.RoleSheriffColor = v end,
})
resolvedCaches.LabelRefs.ESPRoleInnocentColor = resolvedCaches.ESPBox:AddLabel("Innocent Color")
resolvedCaches.LabelRefs.ESPRoleInnocentColor:AddColorPicker("ESPRoleInnocentColor", {
    Default = resolvedCaches.Config.ESP.RoleInnocentColor, Title = "Innocent Color",
    Callback = function(v) resolvedCaches.Config.ESP.RoleInnocentColor = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPChinaHat", {
    Text = "China Hat", Default = resolvedCaches.Config.ESP.ChinaHat,
    Callback = function(v) resolvedCaches.Config.ESP.ChinaHat = v end,
})
resolvedCaches.LabelRefs.ESPChinaHatColor = resolvedCaches.ESPBox:AddLabel("China Hat Color")
resolvedCaches.LabelRefs.ESPChinaHatColor:AddColorPicker("ESPChinaHatColor", {
    Default = resolvedCaches.Config.ESP.ChinaHatColor, Title = "China Hat Color",
    Callback = function(v) resolvedCaches.Config.ESP.ChinaHatColor = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPTracers", {
    Text = "Tracers", Default = resolvedCaches.Config.ESP.Tracers,
    Callback = function(v) resolvedCaches.Config.ESP.Tracers = v end,
})
resolvedCaches.LabelRefs.ESPTracerColor = resolvedCaches.ESPBox:AddLabel("Tracer Color")
resolvedCaches.LabelRefs.ESPTracerColor:AddColorPicker("ESPTracerColor", {
    Default = resolvedCaches.Config.ESP.TracerColor, Title = "Tracer Color",
    Callback = function(v) resolvedCaches.Config.ESP.TracerColor = v end,
})
resolvedCaches.ESPBox:AddDropdown("ESPTracerPosition", {
    Values = { "Top", "Middle", "Bottom", "Mouse" }, Default = 4,
    Text = "Tracer Position",
    Callback = function(v) resolvedCaches.Config.ESP.TracerPosition = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPName", {
    Text = "Names", Default = resolvedCaches.Config.ESP.Name,
    Callback = function(v) resolvedCaches.Config.ESP.Name = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPHealth", {
    Text = "Health", Default = resolvedCaches.Config.ESP.Health,
    Callback = function(v) resolvedCaches.Config.ESP.Health = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPHealthBar", {
    Text = "Health Bar", Default = resolvedCaches.Config.ESP.HealthBar,
    Callback = function(v) resolvedCaches.Config.ESP.HealthBar = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPDistance", {
    Text = "Distance", Default = resolvedCaches.Config.ESP.Distance,
    Callback = function(v) resolvedCaches.Config.ESP.Distance = v end,
})
resolvedCaches.ESPBox:AddToggle("ESPTeamCheck", {
    Text = "Skip Teammates", Default = resolvedCaches.Config.ESP.TeamCheck,
    Callback = function(v) resolvedCaches.Config.ESP.TeamCheck = v end,
})
resolvedCaches.ESPBox:AddSlider("ESPMaxDistance", {
    Text = "Max Distance", Default = resolvedCaches.Config.ESP.MaxDistance,
    Min = 100, Max = 100000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.MaxDistance = v end,
})
resolvedCaches.LabelRefs.ESPBoxColor = resolvedCaches.ESPBox:AddLabel("Box Color")
resolvedCaches.LabelRefs.ESPBoxColor:AddColorPicker("ESPBoxColor", {
    Default = resolvedCaches.Config.ESP.BoxColor, Title = "Box Color",
    Callback = function(v) resolvedCaches.Config.ESP.BoxColor = v end,
})
resolvedCaches.LabelRefs.ESPNameColor = resolvedCaches.ESPBox:AddLabel("Name/Distance Color")
resolvedCaches.LabelRefs.ESPNameColor:AddColorPicker("ESPNameColor", {
    Default = resolvedCaches.Config.ESP.NameColor, Title = "Name/Distance Color",
    Callback = function(v) resolvedCaches.Config.ESP.NameColor = v end,
})
resolvedCaches.LabelRefs.ESPHealthColor = resolvedCaches.ESPBox:AddLabel("Health Color")
resolvedCaches.LabelRefs.ESPHealthColor:AddColorPicker("ESPHealthColor", {
    Default = resolvedCaches.Config.ESP.HealthColor, Title = "Health Color",
    Callback = function(v) resolvedCaches.Config.ESP.HealthColor = v end,
})

resolvedCaches.HitConfirmBox= resolvedCaches.Tabs.Effects:AddLeftGroupbox("Hit Confirm")

resolvedCaches.HitConfirmBox:AddSlider("ESPHitConfirmWindow", {
    Text = "Confirm Window (sec)", Default = resolvedCaches.Config.ESP.HitConfirmWindow,
    Min = 0.1, Max = 2, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.HitConfirmWindow = v end,
})
resolvedCaches.LabelRefs.HitConfirmKey = resolvedCaches.HitConfirmBox:AddLabel("Fire Key")
resolvedCaches.LabelRefs.HitConfirmKey:AddKeyPicker("HitConfirmKey", {
    Default = "MB1", Mode = "Hold", Text = "Hit Confirm Fire Key",
})
resolvedCaches.HitConfirmBox:AddToggle("ESPHitSound", {
    Text = "Hit Sound", Default = resolvedCaches.Config.ESP.HitSoundEnabled,
    Callback = function(v)
        resolvedCaches.Config.ESP.HitSoundEnabled = v
        sv({"ESPHitSoundName","ESPHitSoundVolume"}, v)
    end,
})
resolvedCaches.HitConfirmBox:AddDropdown("ESPHitSoundName", {
    Values = { "Default", "Bell", "Bubble", "Pop", "Fatality", "Bonk", "Minecraft", "MarioCoin", "CSGO", "TF2Crit", "Cod", "Lazer", "Neverlose" },
    Default = 1, Text = "Hit Sound",
    Callback = function(v) resolvedCaches.Config.ESP.HitSoundName = v end,
})
resolvedCaches.HitConfirmBox:AddSlider("ESPHitSoundVolume", {
    Text = "Hit Sound Volume", Default = resolvedCaches.Config.ESP.HitSoundVolume,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.HitSoundVolume = v end,
})
resolvedCaches.HitConfirmBox:AddToggle("ESPHitNotify", {
    Text = "Hit Notifications", Default = resolvedCaches.Config.ESP.HitNotifyEnabled,
    Callback = function(v) resolvedCaches.Config.ESP.HitNotifyEnabled = v end,
})
resolvedCaches.HitConfirmBox:AddToggle("ESPHitNumbers", {
    Text = "Hit Numbers", Default = resolvedCaches.Config.ESP.HitNumbersEnabled,
    Callback = function(v) resolvedCaches.Config.ESP.HitNumbersEnabled = v end,
})
resolvedCaches.LabelRefs.ESPHitNumberColor = resolvedCaches.HitConfirmBox:AddLabel("Hit Number Color")
resolvedCaches.LabelRefs.ESPHitNumberColor:AddColorPicker("ESPHitNumberColor", {
    Default = resolvedCaches.Config.ESP.HitNumberColor, Title = "Hit Number Color",
    Callback = function(v) resolvedCaches.Config.ESP.HitNumberColor = v end,
})
resolvedCaches.HitConfirmBox:AddToggle("ESPHitFX", {
    Text = "Hit FX", Default = resolvedCaches.Config.ESP.HitFXEnabled,
    Callback = function(v)
        resolvedCaches.Config.ESP.HitFXEnabled = v
        sv({"ESPHitFXPreset","ESPHitFXCustomId","ESPHitFXDuration","ESPHitFXEmitCount"}, v)
    end,
})
resolvedCaches.HitConfirmBox:AddDropdown("ESPHitFXPreset", {
    Values = { "Custom", "Burst", "Sparks", "Gun", "Glitch" }, Default = 1,
    Text = "Hit FX Preset",
    Callback = function(v)
        resolvedCaches.Config.ESP.HitFXPreset = v
        if v ~= "Custom" then
            resolvedCaches.Config.ESP.HitFXCustomId = resolvedCaches.HITFX_PRESETS[v]
            if Options.ESPHitFXCustomId then Options.ESPHitFXCustomId:SetValue(resolvedCaches.HITFX_PRESETS[v]) end
        end
    end,
})
resolvedCaches.HitConfirmBox:AddInput("ESPHitFXCustomId", {
    Text = "Custom Hit FX Asset Id", Default = resolvedCaches.Config.ESP.HitFXCustomId,
    Numeric = true,
    Callback = function(v)
        resolvedCaches.Config.ESP.HitFXCustomId = v
        resolvedCaches.Config.ESP.HitFXPreset = "Custom"
    end,
})
resolvedCaches.HitConfirmBox:AddSlider("ESPHitFXDuration", {
    Text = "Hit FX Duration", Default = resolvedCaches.Config.ESP.HitFXDuration,
    Min = 0.5, Max = 10, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.HitFXDuration = v end,
})
resolvedCaches.HitConfirmBox:AddSlider("ESPHitFXEmitCount", {
    Text = "Hit FX Particles", Default = resolvedCaches.Config.ESP.HitFXEmitCount,
    Min = 1, Max = 100, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.HitFXEmitCount = v end,
})
resolvedCaches.HitConfirmBox:AddToggle("ESPHitChams", {
    Text = "Hit Chams", Default = resolvedCaches.Config.ESP.HitChamsEnabled,
    Callback = function(v)
        resolvedCaches.Config.ESP.HitChamsEnabled = v
        sv({"ESPHitChamsFillTransparency","ESPHitChamsDuration"}, v)
        sr({"ESPHitChamsColor","ESPHitChamsOutlineColor"}, v)
    end,
})
resolvedCaches.LabelRefs.ESPHitChamsColor = resolvedCaches.HitConfirmBox:AddLabel("Hit Chams Fill")
resolvedCaches.LabelRefs.ESPHitChamsColor:AddColorPicker("ESPHitChamsColor", {
    Default = resolvedCaches.Config.ESP.HitChamsColor, Title = "Hit Chams Fill Color",
    Callback = function(v) resolvedCaches.Config.ESP.HitChamsColor = v end,
})
resolvedCaches.HitConfirmBox:AddSlider("ESPHitChamsFillTransparency", {
    Text = "Fill Transparency", Default = resolvedCaches.Config.ESP.HitChamsFillTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.HitChamsFillTransparency = v end,
})
resolvedCaches.LabelRefs.ESPHitChamsOutlineColor = resolvedCaches.HitConfirmBox:AddLabel("Hit Chams Outline")
resolvedCaches.LabelRefs.ESPHitChamsOutlineColor:AddColorPicker("ESPHitChamsOutlineColor", {
    Default = resolvedCaches.Config.ESP.HitChamsOutlineColor, Title = "Hit Chams Outline Color",
    Callback = function(v) resolvedCaches.Config.ESP.HitChamsOutlineColor = v end,
})
resolvedCaches.HitConfirmBox:AddSlider("ESPHitChamsDuration", {
    Text = "Hit Chams Duration", Default = resolvedCaches.Config.ESP.HitChamsDuration,
    Min = 0.5, Max = 10, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.HitChamsDuration = v end,
})

resolvedCaches.KillEffectsBox= resolvedCaches.Tabs.Effects:AddLeftGroupbox("Kill Effects")

resolvedCaches.KillEffectsBox:AddToggle("ESPKillNotify", {
    Text = "Kill Notifications", Default = resolvedCaches.Config.ESP.KillNotifyEnabled,
    Callback = function(v) resolvedCaches.Config.ESP.KillNotifyEnabled = v end,
})
resolvedCaches.KillEffectsBox:AddToggle("ESPKillAura", {
    Text = "Kill Aura", Default = resolvedCaches.Config.ESP.KillAuraEnabled,
    Callback = function(v)
        resolvedCaches.Config.ESP.KillAuraEnabled = v
        sv({"ESPKillAuraPreset","ESPKillAuraCustomId","ESPKillAuraDuration","ESPKillAuraEmitCount"}, v)
    end,
})
resolvedCaches.KillEffectsBox:AddDropdown("ESPKillAuraPreset", {
    Values = { "Custom", "VFXAuras", "DarknestAura", "WingsAura", "TheAura", "SungJinwooAura", "BlueFireVFX", "RedAuraVFX", "FourAurasPack", "AuraVFX", "SaiyanAura", "LightningAura", "AuraRNG", "MultiAuraPack" }, Default = 1,
    Text = "Kill Aura Preset",
    Callback = function(v)
        resolvedCaches.Config.ESP.KillAuraPreset = v
        if v ~= "Custom" then
            resolvedCaches.Config.ESP.KillAuraCustomId = resolvedCaches.AURA_PRESETS[v]
            if Options.ESPKillAuraCustomId then Options.ESPKillAuraCustomId:SetValue(resolvedCaches.AURA_PRESETS[v]) end
        end
    end,
})
resolvedCaches.KillEffectsBox:AddInput("ESPKillAuraCustomId", {
    Text = "Custom Kill Aura Asset Id", Default = resolvedCaches.Config.ESP.KillAuraCustomId,
    Numeric = true,
    Callback = function(v)
        resolvedCaches.Config.ESP.KillAuraCustomId = v
        resolvedCaches.Config.ESP.KillAuraPreset = "Custom"
    end,
})
resolvedCaches.KillEffectsBox:AddSlider("ESPKillAuraDuration", {
    Text = "Kill Aura Duration", Default = resolvedCaches.Config.ESP.KillAuraDuration,
    Min = 0.5, Max = 10, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.KillAuraDuration = v end,
})
resolvedCaches.KillEffectsBox:AddSlider("ESPKillAuraEmitCount", {
    Text = "Kill Aura Particles", Default = resolvedCaches.Config.ESP.KillAuraEmitCount,
    Min = 1, Max = 100, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.ESP.KillAuraEmitCount = v end,
})

resolvedCaches.ChamsBox= resolvedCaches.Tabs.Visuals:AddRightGroupbox("Chams")

resolvedCaches.ChamsBox:AddToggle("ChamsEnabled", {
    Text = "Enable Chams", Default = resolvedCaches.Config.Chams.Enabled,
    Callback = function(v)
        resolvedCaches.Config.Chams.Enabled = v
        sv({"ChamsThroughWalls","ChamsStyle","ChamsMaterial","ChamsTexturePreset","ChamsTextureId","ChamsFillTransparency","ChamsOutlineTransparency","ChamsWallOutlineTransparency","ChamsSelfEnabled","ChamsGunEnabled"}, v)
        sr({"ChamsFillColor","ChamsOutlineColor","ChamsWallColor"}, v)
        local selfOn = v and resolvedCaches.Config.Chams.SelfEnabled
        sr({"ChamsSelfColor"}, selfOn)
        local gunOn = v and resolvedCaches.Config.Chams.GunEnabled
        sv({"ChamsGunFillTransparency"}, gunOn)
        sr({"ChamsGunColor","ChamsGunOutlineColor"}, gunOn)
    end,
})
resolvedCaches.ChamsBox:AddToggle("ChamsThroughWalls", {
    Text = "Show Through Walls", Default = resolvedCaches.Config.Chams.ThroughWalls,
    Callback = function(v) resolvedCaches.Config.Chams.ThroughWalls = v end,
})
resolvedCaches.ChamsBox:AddDropdown("ChamsStyle", {
    Values = { "Color", "Material", "Texture" }, Default = 2,
    Text = "Style",
    Callback = function(v) resolvedCaches.Config.Chams.Style = v end,
})
resolvedCaches.ChamsBox:AddDropdown("ChamsMaterial", {

    Values = { "Neon", "Glass", "Foil", "Metal", "SmoothPlastic", "Ice", "ForceField",
               "Marble", "Granite", "DiamondPlate", "CorrodedMetal" }, Default = 1,
    Text = "Material",
    Callback = function(v) resolvedCaches.Config.Chams.MaterialName = v end,
})
resolvedCaches.ChamsBox:AddDropdown("ChamsTexturePreset", {
    Values = { "Custom", "Chrome", "Hologram", "CarbonFiber", "WoodTexture" }, Default = 1,
    Text = "Texture Preset",
    Callback = function(v)
        resolvedCaches.Config.Chams.TexturePreset = v
        if v ~= "Custom" then
            resolvedCaches.Config.Chams.TextureId = resolvedCaches.TEXTURE_PRESETS[v]
            if Options.ChamsTextureId then Options.ChamsTextureId:SetValue(resolvedCaches.TEXTURE_PRESETS[v]) end
        end
    end,
})
resolvedCaches.ChamsBox:AddInput("ChamsTextureId", {
    Text = "Custom Texture Asset Id", Default = resolvedCaches.Config.Chams.TextureId,
    Numeric = true,
    Callback = function(v)
        resolvedCaches.Config.Chams.TextureId = v
        resolvedCaches.Config.Chams.TexturePreset = "Custom"
    end,
})
resolvedCaches.LabelRefs.ChamsFillColor = resolvedCaches.ChamsBox:AddLabel("Fill Color")
resolvedCaches.LabelRefs.ChamsFillColor:AddColorPicker("ChamsFillColor", {
    Default = resolvedCaches.Config.Chams.FillColor, Title = "Fill Color",
    Callback = function(v) resolvedCaches.Config.Chams.FillColor = v end,
})
resolvedCaches.ChamsBox:AddSlider("ChamsFillTransparency", {
    Text = "Fill Transparency", Default = resolvedCaches.Config.Chams.FillTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Chams.FillTransparency = v end,
})
resolvedCaches.LabelRefs.ChamsOutlineColor = resolvedCaches.ChamsBox:AddLabel("Outline Color")
resolvedCaches.LabelRefs.ChamsOutlineColor:AddColorPicker("ChamsOutlineColor", {
    Default = resolvedCaches.Config.Chams.OutlineColor, Title = "Outline Color",
    Callback = function(v) resolvedCaches.Config.Chams.OutlineColor = v end,
})
resolvedCaches.ChamsBox:AddSlider("ChamsOutlineTransparency", {
    Text = "Outline Transparency", Default = resolvedCaches.Config.Chams.OutlineTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Chams.OutlineTransparency = v end,
})
resolvedCaches.LabelRefs.ChamsWallColor = resolvedCaches.ChamsBox:AddLabel("Wall Color (through walls)")
resolvedCaches.LabelRefs.ChamsWallColor:AddColorPicker("ChamsWallColor", {
    Default = resolvedCaches.Config.Chams.WallColor, Title = "Wall Color",
    Callback = function(v) resolvedCaches.Config.Chams.WallColor = v end,
})
resolvedCaches.ChamsBox:AddSlider("ChamsWallOutlineTransparency", {
    Text = "Wall Outline Transparency", Default = resolvedCaches.Config.Chams.WallOutlineTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Chams.WallOutlineTransparency = v end,
})
resolvedCaches.ChamsBox:AddToggle("ChamsSelfEnabled", {
    Text = "Self Chams", Default = resolvedCaches.Config.Chams.SelfEnabled,
    Callback = function(v)
        resolvedCaches.Config.Chams.SelfEnabled = v
        sv({"ChamsSelfFillTransparency","ChamsSelfOutlineTransparency"}, v)
        sr({"ChamsSelfColor","ChamsSelfOutlineColor"}, v)
    end,
})
resolvedCaches.LabelRefs.ChamsSelfColor = resolvedCaches.ChamsBox:AddLabel("Self Chams Color")
resolvedCaches.LabelRefs.ChamsSelfColor:AddColorPicker("ChamsSelfColor", {
    Default = resolvedCaches.Config.Chams.SelfColor, Title = "Self Chams Color",
    Callback = function(v) resolvedCaches.Config.Chams.SelfColor = v end,
})
resolvedCaches.ChamsBox:AddSlider("ChamsSelfFillTransparency", {
    Text = "Self Fill Transparency", Default = resolvedCaches.Config.Chams.SelfFillTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Chams.SelfFillTransparency = v end,
})
resolvedCaches.LabelRefs.ChamsSelfOutlineColor = resolvedCaches.ChamsBox:AddLabel("Self Outline Color")
resolvedCaches.LabelRefs.ChamsSelfOutlineColor:AddColorPicker("ChamsSelfOutlineColor", {
    Default = resolvedCaches.Config.Chams.SelfOutlineColor, Title = "Self Outline Color",
    Callback = function(v) resolvedCaches.Config.Chams.SelfOutlineColor = v end,
})
resolvedCaches.ChamsBox:AddSlider("ChamsSelfOutlineTransparency", {
    Text = "Self Outline Transparency", Default = resolvedCaches.Config.Chams.SelfOutlineTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Chams.SelfOutlineTransparency = v end,
})
resolvedCaches.ChamsBox:AddToggle("ChamsGunEnabled", {
    Text = "Gun Chams", Default = resolvedCaches.Config.Chams.GunEnabled,
    Callback = function(v)
        resolvedCaches.Config.Chams.GunEnabled = v
        sv({"ChamsGunFillTransparency","ChamsGunMaterialEnabled"}, v)
        sr({"ChamsGunColor","ChamsGunOutlineColor"}, v)
    end,
})
resolvedCaches.LabelRefs.ChamsGunColor = resolvedCaches.ChamsBox:AddLabel("Gun Chams Color")
resolvedCaches.LabelRefs.ChamsGunColor:AddColorPicker("ChamsGunColor", {
    Default = resolvedCaches.Config.Chams.GunColor, Title = "Gun Chams Color",
    Callback = function(v) resolvedCaches.Config.Chams.GunColor = v end,
})
resolvedCaches.ChamsBox:AddSlider("ChamsGunFillTransparency", {
    Text = "Gun Fill Transparency", Default = resolvedCaches.Config.Chams.GunFillTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Chams.GunFillTransparency = v end,
})
resolvedCaches.LabelRefs.ChamsGunOutlineColor = resolvedCaches.ChamsBox:AddLabel("Gun Outline Color")
resolvedCaches.LabelRefs.ChamsGunOutlineColor:AddColorPicker("ChamsGunOutlineColor", {
    Default = resolvedCaches.Config.Chams.GunOutlineColor, Title = "Gun Outline Color",
    Callback = function(v) resolvedCaches.Config.Chams.GunOutlineColor = v end,
})
resolvedCaches.ChamsBox:AddToggle("ChamsGunMaterialEnabled", {
    Text = "Gun Use Cham Material", Default = resolvedCaches.Config.Chams.GunMaterialEnabled,
    Callback = function(v) resolvedCaches.Config.Chams.GunMaterialEnabled = v end,
})

resolvedCaches.CrosshairBox= resolvedCaches.Tabs.Visuals:AddRightGroupbox("Crosshair")
resolvedCaches.CrosshairBox:AddToggle("CrosshairEnabled", {
    Text = "Enable Crosshair", Default = resolvedCaches.Config.Crosshair.Enabled,
    Callback = function(v)
        resolvedCaches.Config.Crosshair.Enabled = v
        sv({"CrosshairLength","CrosshairThickness","CrosshairGap","CrosshairShowLabel","CrosshairFollowMouse","CrosshairLockOnTarget","CrosshairLockTargetPart","CrosshairLockRadius","CrosshairSpinEnabled"}, v)
        sr({"CrosshairColor"}, v)
    end,
})
resolvedCaches.CrosshairBox:AddSlider("CrosshairLength", {
    Text = "Length", Default = resolvedCaches.Config.Crosshair.Length,
    Min = 2, Max = 40, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Crosshair.Length = v end,
})
resolvedCaches.CrosshairBox:AddSlider("CrosshairThickness", {
    Text = "Size (Thickness)", Default = resolvedCaches.Config.Crosshair.Thickness,
    Min = 1, Max = 8, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Crosshair.Thickness = v end,
})
resolvedCaches.CrosshairBox:AddSlider("CrosshairGap", {
    Text = "Gap", Default = resolvedCaches.Config.Crosshair.Gap,
    Min = 0, Max = 30, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Crosshair.Gap = v end,
})
resolvedCaches.LabelRefs.CrosshairColor = resolvedCaches.CrosshairBox:AddLabel("Crosshair Color")
resolvedCaches.LabelRefs.CrosshairColor:AddColorPicker("CrosshairColor", {
    Default = resolvedCaches.Config.Crosshair.Color, Title = "Crosshair Color",
    Callback = function(v) resolvedCaches.Config.Crosshair.Color = v end,
})
resolvedCaches.CrosshairBox:AddToggle("CrosshairShowLabel", {
    Text = "Show Label", Default = resolvedCaches.Config.Crosshair.ShowLabel,
    Callback = function(v) resolvedCaches.Config.Crosshair.ShowLabel = v end,
})
resolvedCaches.CrosshairBox:AddToggle("CrosshairFollowMouse", {
    Text = "Follow Mouse", Default = resolvedCaches.Config.Crosshair.FollowMouse,
    Callback = function(v) resolvedCaches.Config.Crosshair.FollowMouse = v end,
})
resolvedCaches.CrosshairBox:AddToggle("CrosshairLockOnTarget", {
    Text = "Lock Crosshair Onto Target", Default = resolvedCaches.Config.Crosshair.LockOnTarget,
    Callback = function(v) resolvedCaches.Config.Crosshair.LockOnTarget = v end,
})
resolvedCaches.CrosshairBox:AddDropdown("CrosshairLockTargetPart", {
    Values = { "Head", "HumanoidRootPart", "Torso" }, Default = 1,
    Text = "Lock Target Part",
    Callback = function(v) resolvedCaches.Config.Crosshair.LockTargetPart = v end,
})
resolvedCaches.CrosshairBox:AddSlider("CrosshairLockRadius", {
    Text = "Lock Radius (no combat)", Default = resolvedCaches.Config.Crosshair.LockRadius,
    Min = 10, Max = 1000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Crosshair.LockRadius = v end,
})
resolvedCaches.CrosshairBox:AddToggle("CrosshairSpinEnabled", {
    Text = "Spin", Default = resolvedCaches.Config.Crosshair.SpinEnabled,
    Callback = function(v)
        resolvedCaches.Config.Crosshair.SpinEnabled = v
        if not v then resolvedCaches.Config.Crosshair.spinAngle = 0 end
        sv({"CrosshairSpinSpeed"}, v)
    end,
})
resolvedCaches.CrosshairBox:AddSlider("CrosshairSpinSpeed", {
    Text = "Spin Speed (deg/s)", Default = resolvedCaches.Config.Crosshair.SpinSpeed,
    Min = 10, Max = 720, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Crosshair.SpinSpeed = v end,
})

resolvedCaches.CameraBox= resolvedCaches.Tabs.Visuals:AddLeftGroupbox("Camera")
resolvedCaches.CameraBox:AddToggle("CameraFOVEnabled", {
    Text = "Override FOV", Default = resolvedCaches.Config.Camera.FOVEnabled,
    Callback = function(v)
        resolvedCaches.Config.Camera.FOVEnabled = v
        resolvedCaches.Camera.FieldOfView = v and resolvedCaches.Config.Camera.FOV or resolvedCaches.originalFOV
        sv({"CameraFOV"}, v)
    end,
})
resolvedCaches.CameraBox:AddSlider("CameraFOV", {
    Text = "Field of View", Default = resolvedCaches.Config.Camera.FOV,
    Min = 1, Max = 120, Rounding = 0, Compact = true,
    Callback = function(v)
        resolvedCaches.Config.Camera.FOV = v
        if resolvedCaches.Config.Camera.FOVEnabled then resolvedCaches.Camera.FieldOfView = v end
    end,
})
resolvedCaches.CameraBox:AddToggle("CameraForceThirdPerson", {
    Text = "Force Third Person", Default = resolvedCaches.Config.Camera.ForceThirdPerson,
    Callback = function(v)
        resolvedCaches.Config.Camera.ForceThirdPerson = v
        sv({"CameraThirdPersonDistance","CameraHideViewmodel","CameraShiftLock"}, v)
        pcall(updateForceThirdPerson)
    end,
})
resolvedCaches.CameraBox:AddSlider("CameraThirdPersonDistance", {
    Text = "Camera Distance", Default = resolvedCaches.Config.Camera.ThirdPersonDistance,
    Min = 0.5, Max = 12, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.Camera.ThirdPersonDistance = v end,
})
resolvedCaches.CameraBox:AddToggle("CameraHideViewmodel", {
    Text = "Hide First Person Hands", Default = resolvedCaches.Config.Camera.HideViewmodel,
    Callback = function(v)
        resolvedCaches.Config.Camera.HideViewmodel = v
        pcall(updateForceThirdPerson)
    end,
})
resolvedCaches.CameraBox:AddToggle("CameraShiftLock", {
    Text = "Shift Lock View", Default = resolvedCaches.Config.Camera.ShiftLock,
    Callback = function(v)
        resolvedCaches.Config.Camera.ShiftLock = v
        pcall(updateForceThirdPerson)
    end,
})
resolvedCaches.ARBox= resolvedCaches.Tabs.Visuals:AddLeftGroupbox("Aspect Ratio")
resolvedCaches.ARBox:AddToggle("AREnabled", {
    Text = "Enable Stretch", Default = resolvedCaches.Config.CameraStretch.Enabled,
    Callback = function(v)
        resolvedCaches.Config.CameraStretch.Enabled = v
        sv({"ARX","ARY"}, v)
    end,
})
resolvedCaches.ARBox:AddSlider("ARX", {
    Text = "X Scale", Default = resolvedCaches.Config.CameraStretch.X * 100,
    Min = 10, Max = 200, Rounding = 0, Suffix = "%",
    Callback = function(v) resolvedCaches.Config.CameraStretch.X = v / 100 end,
})
resolvedCaches.ARBox:AddSlider("ARY", {
    Text = "Y Scale", Default = resolvedCaches.Config.CameraStretch.Y * 100,
    Min = 10, Max = 200, Rounding = 0, Suffix = "%",
    Callback = function(v) resolvedCaches.Config.CameraStretch.Y = v / 100 end,
})
resolvedCaches.AuraBox= resolvedCaches.Tabs.Cosmetics:AddLeftGroupbox("Aura")
resolvedCaches.AuraBox:AddToggle("AuraEnabled", {
    Text = "Enable Aura", Default = resolvedCaches.Config.Aura.Enabled,
    Callback = function(v)
        resolvedCaches.Config.Aura.Enabled = v
        attachAura()
        sv({"AuraPreset","AuraCustomId","AuraSubPart","AuraScale"}, v)
    end,
})
resolvedCaches.AuraBox:AddDropdown("AuraPreset", {
    Values = { "Custom", "VFXAuras", "DarknestAura", "WingsAura", "TheAura", "SungJinwooAura", "BlueFireVFX", "RedAuraVFX", "FourAurasPack", "AuraVFX", "SaiyanAura", "LightningAura", "AuraRNG", "MultiAuraPack" }, Default = 1,
    Text = "Aura Preset",
    Callback = function(v)
        resolvedCaches.Config.Aura.Preset = v
        if v ~= "Custom" then
            resolvedCaches.Config.Aura.CustomId = resolvedCaches.AURA_PRESETS[v]
            if Options.AuraCustomId then Options.AuraCustomId:SetValue(resolvedCaches.AURA_PRESETS[v]) end
        end
        attachAura()
    end,
})
resolvedCaches.AuraBox:AddInput("AuraCustomId", {
    Text = "Custom Aura Asset Id", Default = resolvedCaches.Config.Aura.CustomId,
    Numeric = true,
    Callback = function(v)
        resolvedCaches.Config.Aura.CustomId = v
        resolvedCaches.Config.Aura.Preset = "Custom"
        attachAura()
    end,
})
resolvedCaches.AuraBox:AddDropdown("AuraSubPart", {
    Values = { "(auto)" }, Default = 1,
    Text = "Sub-Part",
    Callback = function(v)
        resolvedCaches.Config.Aura.SubPart = (v ~= "(auto)") and v or ""
        attachAura()
    end,
})
resolvedCaches.AuraBox:AddSlider("AuraScale", {
    Text = "Aura Size", Default = resolvedCaches.Config.Aura.Scale,
    Min = 0.25, Max = 3, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Aura.Scale = v end,
})

resolvedCaches.SelfCosmeticsBox= resolvedCaches.Tabs.Cosmetics:AddLeftGroupbox("Self Cosmetics")
resolvedCaches.SelfCosmeticsBox:AddToggle("VisualsHeadless", {
    Text = "Headless", Default = resolvedCaches.Config.Visuals.HeadlessEnabled,
    Callback = function(v) resolvedCaches.Config.Visuals.HeadlessEnabled = v; applySelfCosmetics() end,
})
resolvedCaches.SelfCosmeticsBox:AddToggle("VisualsKorblox", {
    Text = "Korblox Legs", Default = resolvedCaches.Config.Visuals.KorbloxEnabled,
    Callback = function(v) resolvedCaches.Config.Visuals.KorbloxEnabled = v; applySelfCosmetics() end,
})

resolvedCaches.ModelChangerBox= resolvedCaches.Tabs.Cosmetics:AddRightGroupbox("Model Changer")
resolvedCaches.ModelChangerBox:AddToggle("VisualsModelEnabled", {
    Text = "Enable Model Changer", Default = resolvedCaches.Config.Visuals.ModelEnabled,
    Callback = function(v)
        resolvedCaches.Config.Visuals.ModelEnabled = v
        sv({"VisualsModelPreset","VisualsModelCustomId","VisualsModelScale","VisualsModelHideAvatar"}, v)
        if not v then pcall(resolvedCaches.clearModelChanger) end
        pcall(resolvedCaches.updateModelChanger)
    end,
})
resolvedCaches.ModelChangerBox:AddDropdown("VisualsModelPreset", {
    Values = { "None", "Tung Tung Tung Sahur", "Tung Tung Sahur Classic", "Noob", "Retro Noob NPC", "Custom" }, Default = 1,
    Text = "Model Preset",
    Callback = function(v)
        resolvedCaches.Config.Visuals.ModelPreset = v
        pcall(resolvedCaches.clearModelChanger)
        pcall(resolvedCaches.updateModelChanger)
    end,
})
resolvedCaches.ModelChangerBox:AddInput("VisualsModelCustomId", {
    Text = "Custom Model Asset Id", Default = resolvedCaches.Config.Visuals.ModelCustomId,
    Numeric = true,
    Callback = function(v)
        resolvedCaches.Config.Visuals.ModelCustomId = v
        resolvedCaches.Config.Visuals.ModelPreset = "Custom"
        pcall(resolvedCaches.clearModelChanger)
        pcall(resolvedCaches.updateModelChanger)
    end,
})
resolvedCaches.ModelChangerBox:AddSlider("VisualsModelScale", {
    Text = "Model Scale", Default = resolvedCaches.Config.Visuals.ModelScale,
    Min = 0.25, Max = 3, Rounding = 2, Compact = true,
    Callback = function(v)
        resolvedCaches.Config.Visuals.ModelScale = v
        pcall(resolvedCaches.clearModelChanger)
        pcall(resolvedCaches.updateModelChanger)
    end,
})
resolvedCaches.ModelChangerBox:AddToggle("VisualsModelHideAvatar", {
    Text = "Hide My Avatar", Default = resolvedCaches.Config.Visuals.ModelHideAvatar,
    Callback = function(v)
        resolvedCaches.Config.Visuals.ModelHideAvatar = v
        pcall(resolvedCaches.clearModelChanger)
        pcall(resolvedCaches.updateModelChanger)
    end,
})

resolvedCaches.TrailsBox= resolvedCaches.Tabs.Cosmetics:AddRightGroupbox("Trails")
resolvedCaches.TrailsBox:AddToggle("VisualsTrail", {
    Text = "Movement Trail", Default = resolvedCaches.Config.Visuals.TrailEnabled,
    Callback = function(v)
        resolvedCaches.Config.Visuals.TrailEnabled = v
        sv({"VisualsTrailLifetime","VisualsTrailWidth"}, v)
        sr({"VisualsTrailColor"}, v)
    end,
})
resolvedCaches.LabelRefs.VisualsTrailColor = resolvedCaches.TrailsBox:AddLabel("Trail Color")
resolvedCaches.LabelRefs.VisualsTrailColor:AddColorPicker("VisualsTrailColor", {
    Default = resolvedCaches.Config.Visuals.TrailColor, Title = "Trail Color",
    Callback = function(v) resolvedCaches.Config.Visuals.TrailColor = v end,
})
resolvedCaches.TrailsBox:AddSlider("VisualsTrailLifetime", {
    Text = "Trail Length (seconds)", Default = resolvedCaches.Config.Visuals.TrailLifetime,
    Min = 0.2, Max = 3, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.TrailLifetime = v end,
})
resolvedCaches.TrailsBox:AddSlider("VisualsTrailWidth", {
    Text = "Trail Width", Default = resolvedCaches.Config.Visuals.TrailWidth,
    Min = 0.25, Max = 3, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.TrailWidth = v end,
})
resolvedCaches.TrailsBox:AddToggle("VisualsFootTrails", {
    Text = "Foot Trails", Default = resolvedCaches.Config.Visuals.FootTrailsEnabled,
    Callback = function(v)
        resolvedCaches.Config.Visuals.FootTrailsEnabled = v
        sv({"VisualsFootTrailLifetime","VisualsFootTrailWidth"}, v)
        sr({"VisualsFootTrailColor"}, v)
    end,
})
resolvedCaches.LabelRefs.VisualsFootTrailColor = resolvedCaches.TrailsBox:AddLabel("Foot Trail Color")
resolvedCaches.LabelRefs.VisualsFootTrailColor:AddColorPicker("VisualsFootTrailColor", {
    Default = resolvedCaches.Config.Visuals.FootTrailColor, Title = "Foot Trail Color",
    Callback = function(v) resolvedCaches.Config.Visuals.FootTrailColor = v end,
})
resolvedCaches.TrailsBox:AddSlider("VisualsFootTrailLifetime", {
    Text = "Foot Trail Length (seconds)", Default = resolvedCaches.Config.Visuals.FootTrailLifetime,
    Min = 0.2, Max = 3, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.FootTrailLifetime = v end,
})
resolvedCaches.TrailsBox:AddSlider("VisualsFootTrailWidth", {
    Text = "Foot Trail Width", Default = resolvedCaches.Config.Visuals.FootTrailWidth,
    Min = 0.25, Max = 3, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.FootTrailWidth = v end,
})

resolvedCaches.OrbitTextBox= resolvedCaches.Tabs.Cosmetics:AddLeftGroupbox("Orbit Text")
resolvedCaches.OrbitTextBox:AddToggle("VisualsOrbitText", {
    Text = "Enable Orbit Text", Default = resolvedCaches.Config.Visuals.OrbitTextEnabled,
    Callback = function(v)
        resolvedCaches.Config.Visuals.OrbitTextEnabled = v
        sv({"VisualsOrbitTextCount","VisualsOrbitTextBrightness","VisualsOrbitTextRadius","VisualsOrbitTextSpeed","VisualsOrbitTextHeight"}, v)
        sr({"VisualsOrbitTextColor"}, v)
    end,
})
resolvedCaches.LabelRefs.VisualsOrbitTextColor = resolvedCaches.OrbitTextBox:AddLabel("3D Text Color")
resolvedCaches.LabelRefs.VisualsOrbitTextColor:AddColorPicker("VisualsOrbitTextColor", {
    Default = resolvedCaches.Config.Visuals.OrbitTextColor, Title = "3D Text Color",
    Callback = function(v) resolvedCaches.Config.Visuals.OrbitTextColor = v end,
})
resolvedCaches.OrbitTextBox:AddSlider("VisualsOrbitTextCount", {
    Text = "Text Copies", Default = resolvedCaches.Config.Visuals.OrbitTextCount,
    Min = 1, Max = 8, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.OrbitTextCount = math.floor(v + 0.5) end,
})
resolvedCaches.OrbitTextBox:AddSlider("VisualsOrbitTextBrightness", {
    Text = "Text Brightness", Default = resolvedCaches.Config.Visuals.OrbitTextBrightness,
    Min = 0.1, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.OrbitTextBrightness = v end,
})
resolvedCaches.OrbitTextBox:AddSlider("VisualsOrbitTextRadius", {
    Text = "Orbit Radius", Default = resolvedCaches.Config.Visuals.OrbitTextRadius,
    Min = 1, Max = 12, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.OrbitTextRadius = v end,
})
resolvedCaches.OrbitTextBox:AddSlider("VisualsOrbitTextSpeed", {
    Text = "Orbit Speed", Default = resolvedCaches.Config.Visuals.OrbitTextSpeed,
    Min = 10, Max = 360, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.OrbitTextSpeed = v end,
})
resolvedCaches.OrbitTextBox:AddSlider("VisualsOrbitTextHeight", {
    Text = "Orbit Height", Default = resolvedCaches.Config.Visuals.OrbitTextHeight,
    Min = -3, Max = 10, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.Visuals.OrbitTextHeight = v end,
})

resolvedCaches.AimbotBox= resolvedCaches.Tabs.Combat:AddLeftGroupbox("Aimbot")

resolvedCaches.AimbotBox:AddToggle("AimbotEnabled", {
    Text = "Enable Aimbot", Default = resolvedCaches.Config.Aimbot.Enabled,
    Callback = function(v)
        resolvedCaches.Config.Aimbot.Enabled = v
        sv({"AimbotAlwaysOn","AimbotCenterScreenAim","AimbotStickyAim","AimbotFOV","AimbotSmoothness","AimbotTargetPart","AimbotShowFOV","AimbotFillFOV","AimbotGradientFill","AimbotRainbowFill","AimbotRainbowSpeed","AimbotFillTransparency","AimbotVisibleCheck","AimbotLookAtTarget","AimbotTeamCheck"}, v)
        sr({"AimbotKey","AimbotCircleColor","AimbotFillColor","AimbotFillGradientColor"}, v)
    end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotAlwaysOn", {
    Text = "Always On (No Hold)", Default = resolvedCaches.Config.Aimbot.AlwaysOn,
    Callback = function(v) resolvedCaches.Config.Aimbot.AlwaysOn = v end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotCenterScreenAim", {
    Text = "Center Screen Aim", Default = resolvedCaches.Config.Aimbot.CenterScreenAim,
    Callback = function(v) resolvedCaches.Config.Aimbot.CenterScreenAim = v end,
})

resolvedCaches.LabelRefs.AimbotKey = resolvedCaches.AimbotBox:AddLabel("Aimbot Key")

resolvedCaches.LabelRefs.AimbotKey:AddKeyPicker("AimbotKey", {
    Default = "MB2", Mode = "Hold", Text = "Aimbot Key",
})
resolvedCaches.AimbotBox:AddToggle("AimbotStickyAim", {
    Text = "Sticky Aim", Default = resolvedCaches.Config.Aimbot.StickyAim,
    Callback = function(v) resolvedCaches.Config.Aimbot.StickyAim = v; resolvedCaches.aimStickyState.target = nil end,
})
resolvedCaches.AimbotBox:AddSlider("AimbotFOV", {
    Text = "FOV Radius", Default = resolvedCaches.Config.Aimbot.FOV,
    Min = 10, Max = 500, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Aimbot.FOV = v end,
})
resolvedCaches.AimbotBox:AddSlider("AimbotSmoothness", {
    Text = "Smoothness", Default = resolvedCaches.Config.Aimbot.Smoothness,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Aimbot.Smoothness = v end,
})
resolvedCaches.AimbotBox:AddDropdown("AimbotTargetPart", {
    Values = { "Head", "HumanoidRootPart", "Torso", "Closest" }, Default = 1,
    Text = "Target Part",
    Callback = function(v)
        resolvedCaches.Config.Aimbot.TargetPart = v
        resolvedCaches.Config.Aimbot.UseClosestPart = (v == "Closest")
        resolvedCaches.aimStickyState.target = nil
    end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotShowFOV", {
    Text = "Show FOV Circle", Default = resolvedCaches.Config.Aimbot.ShowFOVCircle,
    Callback = function(v) resolvedCaches.Config.Aimbot.ShowFOVCircle = v end,
})
resolvedCaches.LabelRefs.AimbotCircleColor = resolvedCaches.AimbotBox:AddLabel("FOV Circle Color")
resolvedCaches.LabelRefs.AimbotCircleColor:AddColorPicker("AimbotCircleColor", {
    Default = resolvedCaches.Config.Aimbot.CircleColor, Title = "FOV Circle Color",
    Callback = function(v) resolvedCaches.Config.Aimbot.CircleColor = v end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotFillFOV", {
    Text = "Fill FOV", Default = resolvedCaches.Config.Aimbot.FillFOV,
    Callback = function(v) resolvedCaches.Config.Aimbot.FillFOV = v end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotGradientFill", {
    Text = "Gradient Fill", Default = resolvedCaches.Config.Aimbot.FillGradient,
    Callback = function(v) resolvedCaches.Config.Aimbot.FillGradient = v end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotRainbowFill", {
    Text = "Rainbow Fill", Default = resolvedCaches.Config.Aimbot.FillRainbow,
    Callback = function(v) resolvedCaches.Config.Aimbot.FillRainbow = v end,
})
resolvedCaches.AimbotBox:AddSlider("AimbotRainbowSpeed", {
    Text = "Rainbow Speed", Default = resolvedCaches.Config.Aimbot.RainbowSpeed,
    Min = 0, Max = 2, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Aimbot.RainbowSpeed = v end,
})
resolvedCaches.AimbotBox:AddSlider("AimbotFillTransparency", {
    Text = "Fill Transparency", Default = resolvedCaches.Config.Aimbot.FillTransparency,
    Min = 0, Max = 0.99, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Aimbot.FillTransparency = v end,
})
resolvedCaches.LabelRefs.AimbotFillColor = resolvedCaches.AimbotBox:AddLabel("Fill Color")
resolvedCaches.LabelRefs.AimbotFillColor:AddColorPicker("AimbotFillColor", {
    Default = resolvedCaches.Config.Aimbot.FillColor, Title = "FOV Fill Color",
    Callback = function(v) resolvedCaches.Config.Aimbot.FillColor = v end,
})
resolvedCaches.LabelRefs.AimbotFillGradientColor = resolvedCaches.AimbotBox:AddLabel("Fill Gradient Color")
resolvedCaches.LabelRefs.AimbotFillGradientColor:AddColorPicker("AimbotFillGradientColor", {
    Default = resolvedCaches.Config.Aimbot.FillGradientColor, Title = "FOV Fill Gradient Color",
    Callback = function(v) resolvedCaches.Config.Aimbot.FillGradientColor = v end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotVisibleCheck", {
    Text = "Visible Check", Default = resolvedCaches.Config.Aimbot.VisibleCheck,
    Callback = function(v) resolvedCaches.Config.Aimbot.VisibleCheck = v end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotLookAtTarget", {
    Text = "Look At Target", Default = resolvedCaches.Config.Aimbot.LookAtTarget,
    Callback = function(v) resolvedCaches.Config.Aimbot.LookAtTarget = v end,
})
resolvedCaches.AimbotBox:AddToggle("AimbotTeamCheck", {
    Text = "Skip Teammates", Default = resolvedCaches.Config.Aimbot.TeamCheck,
    Callback = function(v) resolvedCaches.Config.Aimbot.TeamCheck = v end,
})

resolvedCaches.FlickBox= resolvedCaches.Tabs.Combat:AddLeftGroupbox("Flick Bot")
resolvedCaches.FlickBox:AddToggle("FlickEnabled", {
    Text = "Enable Flick Bot", Default = resolvedCaches.Config.Flick.Enabled,
    Callback = function(v)
        resolvedCaches.Config.Flick.Enabled = v
        sv({"FlickFOV","FlickRange","FlickTargetPart","FlickHold"}, v)
        sr({"FlickKey"}, v)
    end,
})
resolvedCaches.LabelRefs.FlickKey = resolvedCaches.FlickBox:AddLabel("Flick Key")
resolvedCaches.LabelRefs.FlickKey:AddKeyPicker("FlickKey", {
    Default = resolvedCaches.Config.Flick.Key, Mode = "Hold", Text = "Flick Key",
})
resolvedCaches.FlickBox:AddSlider("FlickFOV", {
    Text = "Flick FOV (degrees)", Default = resolvedCaches.Config.Flick.FOV,
    Min = 10, Max = 360, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Flick.FOV = v end,
})
resolvedCaches.FlickBox:AddSlider("FlickRange", {
    Text = "Flick Range (studs)", Default = resolvedCaches.Config.Flick.Range,
    Min = 50, Max = 3000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Flick.Range = v end,
})
resolvedCaches.FlickBox:AddDropdown("FlickTargetPart", {
    Values = { "Head", "HumanoidRootPart", "Torso", "Closest" }, Default = 1,
    Text = "Flick Target Part",
    Callback = function(v) resolvedCaches.Config.Flick.TargetPart = v end,
})
resolvedCaches.FlickBox:AddSlider("FlickHold", {
    Text = "Flick Hold (seconds)", Default = resolvedCaches.Config.Flick.Hold,
    Min = 0.03, Max = 0.5, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.Flick.Hold = v end,
})

resolvedCaches.AntiAimBox= resolvedCaches.Tabs.Combat:AddLeftGroupbox("Anti-Aim")
resolvedCaches.AntiAimBox:AddToggle("AAEnabled", {
    Text = "Enable Anti-Aim", Default = resolvedCaches.Config.AntiAim.Enabled,
    Callback = function(v)
        resolvedCaches.Config.AntiAim.Enabled = v
        sv({"AAMode","AASpeed","AAHeadDownAngle","AADesyncRange","AADesyncInterval","AAPositionJitter","AAPositionJitterStrength","AAPositionJitterInterval"}, v)
    end,
})
resolvedCaches.AntiAimBox:AddDropdown("AAMode", {
    Values = { "Spin", "Jitter", "FakeDown", "Head Down", "Desync", "Reverse" }, Default = 1,
    Text = "Mode",
    Callback = function(v) resolvedCaches.Config.AntiAim.Mode = v end,
})
resolvedCaches.AntiAimBox:AddSlider("AASpeed", {
    Text = "Spin Speed", Default = resolvedCaches.Config.AntiAim.Speed,
    Min = 1, Max = 60, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.AntiAim.Speed = v end,
})
resolvedCaches.AntiAimBox:AddSlider("AAHeadDownAngle", {
    Text = "Head Down Angle", Default = resolvedCaches.Config.AntiAim.HeadDownAngle,
    Min = 10, Max = 89, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.AntiAim.HeadDownAngle = v end,
})
resolvedCaches.AntiAimBox:AddSlider("AADesyncRange", {
    Text = "Desync Range", Default = resolvedCaches.Config.AntiAim.DesyncRange,
    Min = 10, Max = 170, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.AntiAim.DesyncRange = v end,
})
resolvedCaches.AntiAimBox:AddSlider("AADesyncInterval", {
    Text = "Desync Interval", Default = resolvedCaches.Config.AntiAim.DesyncInterval,
    Min = 0.05, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.AntiAim.DesyncInterval = v end,
})
resolvedCaches.AntiAimBox:AddToggle("AAPositionJitter", {
    Text = "Position Jitter", Default = resolvedCaches.Config.AntiAim.PositionJitterEnabled,
    Callback = function(v) resolvedCaches.Config.AntiAim.PositionJitterEnabled = v end,
})
resolvedCaches.AntiAimBox:AddSlider("AAPositionJitterStrength", {
    Text = "Jitter Strength", Default = resolvedCaches.Config.AntiAim.PositionJitterStrength,
    Min = 0.5, Max = 8, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.AntiAim.PositionJitterStrength = v end,
})
resolvedCaches.AntiAimBox:AddSlider("AAPositionJitterInterval", {
    Text = "Jitter Interval", Default = resolvedCaches.Config.AntiAim.PositionJitterInterval,
    Min = 0.02, Max = 0.5, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.AntiAim.PositionJitterInterval = v end,
})
resolvedCaches.SilentBox= resolvedCaches.Tabs.Combat:AddRightGroupbox("Silent Aim")

resolvedCaches.SilentBox:AddToggle("SilentEnabled", {
    Text = "Enable Silent Aim", Default = resolvedCaches.Config.SilentAim.Enabled,
    Callback = function(v)
        resolvedCaches.Config.SilentAim.Enabled = v
        sv({"SilentAlwaysOn","SilentStealthMode","SilentWallbang","SilentStickyAim","SilentTargetPart","SilentUseClosestPart","SilentMethod","SilentRange","SilentHitChance","SilentPrediction","SilentSmoothness","SilentVisibleCheck","SilentLookAtTarget","SilentFOV","SilentShowFOV","SilentFillFOV","SilentGradientFill","SilentRainbowFill","SilentRainbowSpeed","SilentFillTransparency"}, v)
        sr({"SilentKey","SilentCircleColor","SilentFillColor","SilentFillGradientColor"}, v)
    end,
})
resolvedCaches.SilentBox:AddToggle("SilentAlwaysOn", {
    Text = "Always On (No Hold)", Default = resolvedCaches.Config.SilentAim.AlwaysOn,
    Callback = function(v) resolvedCaches.Config.SilentAim.AlwaysOn = v end,
})
resolvedCaches.SilentBox:AddButton({
    Text = "Reset Silent Aim State",
    Func = function()
        resolvedCaches.silentLockPos, resolvedCaches.silentLockPart = nil, nil
        resolvedCaches.silentStickyState.target = nil
        resolvedCaches.fireHeld = false
        resolvedCaches.saFiring = false
        resolvedCaches.Library:Notify("Silent aim state reset.", 2)
    end,
})
resolvedCaches.SilentBox:AddToggle("SilentStealthMode", {

    Text = "Stealth Mode", Default = resolvedCaches.Config.SilentAim.StealthMode,
    Callback = function(v) resolvedCaches.Config.SilentAim.StealthMode = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentWallbang", {
    Text = "Wallbang (through walls)", Default = resolvedCaches.Config.SilentAim.Wallbang,
    Callback = function(v) resolvedCaches.Config.SilentAim.Wallbang = v end,
})
resolvedCaches.LabelRefs.SilentKey = resolvedCaches.SilentBox:AddLabel("Fire Key")
resolvedCaches.LabelRefs.SilentKey:AddKeyPicker("SilentKey", {
    Default = "MB1", Mode = "Hold", Text = "Fire Key",
})
resolvedCaches.SilentBox:AddToggle("SilentStickyAim", {
    Text = "Sticky Aim", Default = resolvedCaches.Config.SilentAim.StickyAim,
    Callback = function(v) resolvedCaches.Config.SilentAim.StickyAim = v; resolvedCaches.silentStickyState.target = nil end,
})
resolvedCaches.SilentBox:AddDropdown("SilentTargetPart", {
    Values = { "Head", "HumanoidRootPart", "Torso" }, Default = 1,
    Text = "Target Part",
    Callback = function(v) resolvedCaches.Config.SilentAim.TargetPart = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentUseClosestPart", {
    Text = "Closest Part To Cursor", Default = resolvedCaches.Config.SilentAim.UseClosestPart,
    Callback = function(v) resolvedCaches.Config.SilentAim.UseClosestPart = v; resolvedCaches.silentStickyState.target = nil end,
})
resolvedCaches.SilentBox:AddDropdown("SilentMethod", {

    Values = { "All", "Raycast", "FindPartOnRay", "MouseHit", "RemoteArgs" }, Default = 1,
    Text = "Method",
    Callback = function(v) resolvedCaches.Config.SilentAim.Method = v end,
})
resolvedCaches.SilentBox:AddSlider("SilentRange", {
    Text = "Range (studs)", Default = resolvedCaches.Config.SilentAim.Range,
    Min = 50, Max = 3000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentAim.Range = v end,
})
resolvedCaches.SilentBox:AddSlider("SilentHitChance", {
    Text = "Hit Chance (%)", Default = resolvedCaches.Config.SilentAim.HitChance,
    Min = 0, Max = 100, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentAim.HitChance = v end,
})
resolvedCaches.SilentBox:AddSlider("SilentPrediction", {
    Text = "Prediction (sec)", Default = resolvedCaches.Config.SilentAim.Prediction,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentAim.Prediction = v end,
})
resolvedCaches.SilentBox:AddSlider("SilentSmoothness", {
    Text = "Smoothness", Default = resolvedCaches.Config.SilentAim.Smoothness,
    Min = 0, Max = 100, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentAim.Smoothness = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentVisibleCheck", {
    Text = "Visible Check", Default = resolvedCaches.Config.SilentAim.VisibleCheck,
    Callback = function(v) resolvedCaches.Config.SilentAim.VisibleCheck = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentLookAtTarget", {
    Text = "Look At Target", Default = resolvedCaches.Config.SilentAim.LookAtTarget,
    Callback = function(v) resolvedCaches.Config.SilentAim.LookAtTarget = v end,
})
resolvedCaches.SilentBox:AddSlider("SilentFOV", {
    Text = "FOV Radius", Default = resolvedCaches.Config.SilentAim.FOV,
    Min = 10, Max = 1000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentAim.FOV = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentShowFOV", {
    Text = "Show FOV Circle", Default = resolvedCaches.Config.SilentAim.ShowFOVCircle,
    Callback = function(v) resolvedCaches.Config.SilentAim.ShowFOVCircle = v end,
})
resolvedCaches.LabelRefs.SilentCircleColor = resolvedCaches.SilentBox:AddLabel("FOV Circle Color")
resolvedCaches.LabelRefs.SilentCircleColor:AddColorPicker("SilentCircleColor", {
    Default = resolvedCaches.Config.SilentAim.CircleColor, Title = "FOV Circle Color",
    Callback = function(v) resolvedCaches.Config.SilentAim.CircleColor = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentFillFOV", {
    Text = "Fill FOV", Default = resolvedCaches.Config.SilentAim.FillFOV,
    Callback = function(v) resolvedCaches.Config.SilentAim.FillFOV = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentGradientFill", {
    Text = "Gradient Fill", Default = resolvedCaches.Config.SilentAim.FillGradient,
    Callback = function(v) resolvedCaches.Config.SilentAim.FillGradient = v end,
})
resolvedCaches.SilentBox:AddToggle("SilentRainbowFill", {
    Text = "Rainbow Fill", Default = resolvedCaches.Config.SilentAim.FillRainbow,
    Callback = function(v) resolvedCaches.Config.SilentAim.FillRainbow = v end,
})
resolvedCaches.SilentBox:AddSlider("SilentRainbowSpeed", {
    Text = "Rainbow Speed", Default = resolvedCaches.Config.SilentAim.RainbowSpeed,
    Min = 0, Max = 2, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentAim.RainbowSpeed = v end,
})
resolvedCaches.SilentBox:AddSlider("SilentFillTransparency", {
    Text = "Fill Transparency", Default = resolvedCaches.Config.SilentAim.FillTransparency,
    Min = 0, Max = 0.99, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentAim.FillTransparency = v end,
})
resolvedCaches.LabelRefs.SilentFillColor = resolvedCaches.SilentBox:AddLabel("Fill Color")
resolvedCaches.LabelRefs.SilentFillColor:AddColorPicker("SilentFillColor", {
    Default = resolvedCaches.Config.SilentAim.FillColor, Title = "FOV Fill Color",
    Callback = function(v) resolvedCaches.Config.SilentAim.FillColor = v end,
})
resolvedCaches.LabelRefs.SilentFillGradientColor = resolvedCaches.SilentBox:AddLabel("Fill Gradient Color")
resolvedCaches.LabelRefs.SilentFillGradientColor:AddColorPicker("SilentFillGradientColor", {
    Default = resolvedCaches.Config.SilentAim.FillGradientColor, Title = "FOV Fill Gradient Color",
    Callback = function(v) resolvedCaches.Config.SilentAim.FillGradientColor = v end,
})

resolvedCaches.CombatBox = resolvedCaches.Tabs.Combat:AddLeftGroupbox("Combat")
resolvedCaches.CombatBox:AddToggle("ShootWhileSprinting", {
    Text = "Shoot While Sprinting", Default = resolvedCaches.Config.Combat.ShootWhileSprinting,
    Callback = function(v) resolvedCaches.Config.Combat.ShootWhileSprinting = v end,
})

resolvedCaches.TriggerBox = resolvedCaches.Tabs.Combat:AddRightGroupbox("Trigger Bot")
resolvedCaches.TriggerBox:AddToggle("TriggerEnabled", {
    Text = "Trigger Bot (Mouse MB1)", Default = resolvedCaches.Config.TriggerBot.Enabled,
    Callback = function(v)
        resolvedCaches.Config.TriggerBot.Enabled = v
        sv({"TriggerDelay","TriggerFOV","TriggerVisibleCheck"}, v)
    end,
})
resolvedCaches.TriggerBox:AddSlider("TriggerDelay", {
    Text = "Shot Delay (sec)", Default = resolvedCaches.Config.TriggerBot.Delay,
    Min = 0.02, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.TriggerBot.Delay = v end,
})
resolvedCaches.TriggerBox:AddSlider("TriggerFOV", {
    Text = "Crosshair Radius", Default = resolvedCaches.Config.TriggerBot.FOV,
    Min = 4, Max = 150, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.TriggerBot.FOV = v end,
})
resolvedCaches.TriggerBox:AddToggle("TriggerVisibleCheck", {
    Text = "Only When Visible", Default = resolvedCaches.Config.TriggerBot.VisibleCheck,
    Callback = function(v) resolvedCaches.Config.TriggerBot.VisibleCheck = v end,
})
resolvedCaches.TriggerBox:AddToggle("SilentTriggerEnabled", {
    Text = "Silent Trigger Bot (Mouse)", Default = resolvedCaches.Config.SilentTriggerBot.Enabled,
    Callback = function(v)
        resolvedCaches.Config.SilentTriggerBot.Enabled = v
        sv({"SilentTriggerDelay","SilentTriggerVisibleCheck"}, v)
    end,
})
resolvedCaches.TriggerBox:AddSlider("SilentTriggerDelay", {
    Text = "Silent Shot Delay (sec)", Default = resolvedCaches.Config.SilentTriggerBot.Delay,
    Min = 0.02, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.SilentTriggerBot.Delay = v end,
})
resolvedCaches.TriggerBox:AddToggle("SilentTriggerVisibleCheck", {
    Text = "Only When Visible", Default = resolvedCaches.Config.SilentTriggerBot.VisibleCheck,
    Callback = function(v) resolvedCaches.Config.SilentTriggerBot.VisibleCheck = v end,
})
resolvedCaches.TriggerBox:AddLabel("Both use your live mouse cursor. Silent trigger needs Silent Aim.")

resolvedCaches.NPCBox = resolvedCaches.Tabs.NPC:AddLeftGroupbox("NPC Targeting")
resolvedCaches.NPCBox:AddToggle("NPCEnabled", {
    Text = "Enable NPC Targeting", Default = resolvedCaches.Config.NPC.Enabled,
    Callback = function(v)
        resolvedCaches.Config.NPC.Enabled = v
        sv({"NPCMaxDistance"}, v or resolvedCaches.Config.NPC.ESP)
        resolvedCaches.refreshNpcCache(true)
    end,
})
resolvedCaches.NPCBox:AddToggle("NPCEspEnabled", {
    Text = "NPC ESP", Default = resolvedCaches.Config.NPC.ESP,
    Callback = function(v)
        resolvedCaches.Config.NPC.ESP = v
        sv({"NPCMaxDistance"}, v or resolvedCaches.Config.NPC.Enabled)
        sr({"NPCColor"}, v)
        resolvedCaches.refreshNpcCache(true)
    end,
})
resolvedCaches.NPCBox:AddSlider("NPCMaxDistance", {
    Text = "Max Distance", Default = resolvedCaches.Config.NPC.MaxDistance,
    Min = 100, Max = 100000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.NPC.MaxDistance = v end,
})
resolvedCaches.LabelRefs.NPCColor = resolvedCaches.NPCBox:AddLabel("NPC Color")
resolvedCaches.LabelRefs.NPCColor:AddColorPicker("NPCColor", {
    Default = resolvedCaches.Config.NPC.Color, Title = "NPC Color",
    Callback = function(v) resolvedCaches.Config.NPC.Color = v end,
})
resolvedCaches.NPCBox:AddLabel("Adds non-player Humanoids to Aimbot, Silent Aim, Flick Bot and Trigger Bot.")

resolvedCaches.NPCInfoBox = resolvedCaches.Tabs.NPC:AddRightGroupbox("How It Works")
resolvedCaches.NPCInfoBox:AddLabel("Targeting stacks NPCs on top of players.")
resolvedCaches.NPCInfoBox:AddLabel("NPC ESP follows your Visuals > ESP box/name/health/distance toggles.")
resolvedCaches.NPCInfoBox:AddLabel("Tracers follow the global ESP tracer toggle.")

resolvedCaches.EmoteBox= resolvedCaches.Tabs.Misc:AddLeftGroupbox("Emote")
resolvedCaches.EmoteBox:AddToggle("EmoteEnabled", {
    Text = "Enable Emote", Default = resolvedCaches.Config.Emote.Enabled,
    Callback = function(v)
        resolvedCaches.Config.Emote.Enabled = v; loadEmote()
        sv({"EmoteId","EmoteLoop","EmoteSpeed"}, v)
    end,
})
resolvedCaches.EmoteBox:AddInput("EmoteId", {
    Text = "Emote Animation Id", Default = resolvedCaches.Config.Emote.Id,
    Numeric = true,
    Callback = function(v) resolvedCaches.Config.Emote.Id = v; loadEmote() end,
})
resolvedCaches.EmoteBox:AddToggle("EmoteLoop", {
    Text = "Loop Emote", Default = resolvedCaches.Config.Emote.Loop,
    Callback = function(v) resolvedCaches.Config.Emote.Loop = v; loadEmote() end,
})
resolvedCaches.EmoteBox:AddSlider("EmoteSpeed", {
    Text = "Emote Speed", Default = resolvedCaches.Config.Emote.Speed,
    Min = 0.1, Max = 3, Rounding = 2, Compact = true,
    Callback = function(v)
        resolvedCaches.Config.Emote.Speed = v
        if resolvedCaches.emoteTrack then pcall(function() resolvedCaches.emoteTrack:AdjustSpeed(v) end) end
    end,
})

resolvedCaches.FakeLagBox= resolvedCaches.Tabs.Misc:AddRightGroupbox("Fake Lag")
resolvedCaches.FakeLagBox:AddToggle("FakeLagEnabled", {
    Text = "Enable Fake Lag", Default = resolvedCaches.Config.FakeLag.Enabled,
    Callback = function(v)
        resolvedCaches.Config.FakeLag.Enabled = v
        if not v then
            resolvedCaches.fakeLagCleanup(resolvedCaches._fakeLagState, nil)
        end
        sv({"FakeLagMethod","FakeLagIntensity","FakeLagReleaseFrames","FakeLagDesyncWallbang","FakeLagShowStatus"}, v)
    end,
})
resolvedCaches.FakeLagBox:AddDropdown("FakeLagMethod", {
    Values = { "Server Desync", "Client Freeze" }, Default = 1,
    Text = "Method",
    Callback = function(v)
        resolvedCaches.Config.FakeLag.Method = v
        resolvedCaches.fakeLagCleanup(resolvedCaches._fakeLagState, nil)
    end,
})
resolvedCaches.FakeLagBox:AddSlider("FakeLagIntensity", {
    Text = "Intensity (frames)", Default = resolvedCaches.Config.FakeLag.Intensity,
    Min = 2, Max = 30, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.FakeLag.Intensity = v end,
})
resolvedCaches.FakeLagBox:AddSlider("FakeLagReleaseFrames", {
    Text = "Catch-up Frames", Default = resolvedCaches.Config.FakeLag.ReleaseFrames,
    Min = 1, Max = 10, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.FakeLag.ReleaseFrames = v end,
})
resolvedCaches.FakeLagBox:AddToggle("FakeLagDesyncWallbang", {
    Text = "Shoot Through Walls While Desynced", Default = resolvedCaches.Config.FakeLag.DesyncWallbang,
    Callback = function(v) resolvedCaches.Config.FakeLag.DesyncWallbang = v end,
})
resolvedCaches.FakeLagBox:AddToggle("FakeLagShowStatus", {
    Text = "Show Lag Status Panel", Default = resolvedCaches.Config.FakeLag.ShowStatus,
    Callback = function(v)
        resolvedCaches.Config.FakeLag.ShowStatus = v
        sv({"LagStatusMethod","LagStatusState","LagStatusView","LagStatusShots"}, v)
    end,
})

resolvedCaches.LagStatusBox= resolvedCaches.Tabs.Misc:AddRightGroupbox("Lag Status")
resolvedCaches.lagMenuMethod = resolvedCaches.LagStatusBox:AddLabel("Method: Off")
resolvedCaches.lagMenuState  = resolvedCaches.LagStatusBox:AddLabel("State: Off")
resolvedCaches.lagMenuView   = resolvedCaches.LagStatusBox:AddLabel("You: normal  |  Server: normal")
resolvedCaches.lagMenuShots  = resolvedCaches.LagStatusBox:AddLabel("Shots: normal")

resolvedCaches.TargetInfoBox= resolvedCaches.Tabs.Misc:AddRightGroupbox("Target Info")
resolvedCaches.TargetInfoBox:AddToggle("TargetInfoEnabled", {
    Text = "Enable", Default = resolvedCaches.Config.TargetInfo.Enabled,
    Callback = function(v)
        resolvedCaches.Config.TargetInfo.Enabled = v
        sv({"TargetInfoUseCombat","TargetInfoShowDistance","TargetInfoShowSource"}, v)
    end,
})
resolvedCaches.TargetInfoBox:AddToggle("TargetInfoUseCombat", {
    Text = "Follow Aimbot / Silent Aim", Default = resolvedCaches.Config.TargetInfo.UseCombatTarget,
    Callback = function(v) resolvedCaches.Config.TargetInfo.UseCombatTarget = v end,
})
resolvedCaches.TargetInfoBox:AddToggle("TargetInfoShowDistance", {
    Text = "Show Distance", Default = resolvedCaches.Config.TargetInfo.ShowDistance,
    Callback = function(v) resolvedCaches.Config.TargetInfo.ShowDistance = v end,
})
resolvedCaches.TargetInfoBox:AddToggle("TargetInfoShowSource", {
    Text = "Show Target Source", Default = resolvedCaches.Config.TargetInfo.ShowSource,
    Callback = function(v) resolvedCaches.Config.TargetInfo.ShowSource = v end,
})
resolvedCaches.TargetInfoBox:AddToggle("TargetInfoShowTracer", {
    Text = "Show Target Tracer", Default = resolvedCaches.Config.TargetInfo.ShowTracer,
    Callback = function(v) resolvedCaches.Config.TargetInfo.ShowTracer = v end,
})
resolvedCaches.LabelRefs.TargetInfoTracerColor = resolvedCaches.TargetInfoBox:AddLabel("Tracer Color")
resolvedCaches.LabelRefs.TargetInfoTracerColor:AddColorPicker("TargetInfoTracerColor", {
    Default = resolvedCaches.Config.TargetInfo.TracerColor, Title = "Target Tracer Color",
    Callback = function(v) resolvedCaches.Config.TargetInfo.TracerColor = v end,
})
resolvedCaches.TargetInfoBox:AddSlider("TargetInfoTracerRadius", {
    Text = "Tracer Radius (no combat)", Default = resolvedCaches.Config.TargetInfo.TracerRadius,
    Min = 50, Max = 1200, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.TargetInfo.TracerRadius = v end,
})

resolvedCaches.BypassBox= resolvedCaches.Tabs.Misc:AddLeftGroupbox("Bypass")
resolvedCaches.BypassBox:AddToggle("BypassAntiKick", {
    Text = "Anti-Kick", Default = resolvedCaches.Config.Bypass.AntiKick,
    Callback = function(v) resolvedCaches.Config.Bypass.AntiKick = v end,
})
resolvedCaches.BypassBox:AddToggle("BypassAdonisBlock", {
    Text = "Block Adonis Remotes", Default = resolvedCaches.Config.Bypass.AdonisBlock,
    Callback = function(v) resolvedCaches.Config.Bypass.AdonisBlock = v end,
})
resolvedCaches.BypassBox:AddToggle("BypassNamecallDetect", {
    Text = "Namecall Detect Bypass", Default = resolvedCaches.Config.Bypass.NamecallDetect,
    Callback = function(v)
        resolvedCaches.Config.Bypass.NamecallDetect = v
        if v then armDetectBypass() end
    end,
})
resolvedCaches.BypassBox:AddToggle("BypassIndexDetect", {
    Text = "Index Detect Bypass", Default = resolvedCaches.Config.Bypass.IndexDetect,
    Callback = function(v)
        resolvedCaches.Config.Bypass.IndexDetect = v
        if v then armDetectBypass() end
    end,
})

resolvedCaches.MovementBox= resolvedCaches.Tabs.Movement:AddLeftGroupbox("Movement")
resolvedCaches.MovementBox:AddToggle("MovementSpeedEnabled", {
    Text = "Speed Hack", Default = resolvedCaches.Config.Movement.SpeedEnabled,
    Callback = function(v)
        resolvedCaches.Config.Movement.SpeedEnabled = v
        sv({"MovementSpeed"}, v)
    end,
})
resolvedCaches.MovementBox:AddSlider("MovementSpeed", {
    Text = "Walk Speed", Default = resolvedCaches.Config.Movement.Speed,
    Min = 16, Max = 200, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Movement.Speed = v end,
})
resolvedCaches.MovementBox:AddToggle("MovementFlightEnabled", {
    Text = "Flight", Default = resolvedCaches.Config.Movement.FlightEnabled,
    Callback = function(v)
        resolvedCaches.Config.Movement.FlightEnabled = v
        sv({"MovementFlightSpeed"}, v)
    end,
})
resolvedCaches.MovementBox:AddSlider("MovementFlightSpeed", {
    Text = "Flight Speed", Default = resolvedCaches.Config.Movement.FlightSpeed,
    Min = 20, Max = 300, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Movement.FlightSpeed = v end,
})
resolvedCaches.MovementBox:AddToggle("MovementJumpBoostEnabled", {
    Text = "Jump Boost", Default = resolvedCaches.Config.Movement.JumpBoostEnabled,
    Callback = function(v)
        resolvedCaches.Config.Movement.JumpBoostEnabled = v
        sv({"MovementJumpHeight"}, v)
    end,
})
resolvedCaches.MovementBox:AddSlider("MovementJumpHeight", {
    Text = "Jump Height", Default = resolvedCaches.Config.Movement.JumpHeight,
    Min = 7, Max = 300, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.Movement.JumpHeight = v end,
})
resolvedCaches.MovementBox:AddToggle("MovementNoclip", {
    Text = "Noclip", Default = resolvedCaches.Config.Movement.NoclipEnabled,
    Callback = function(v) resolvedCaches.Config.Movement.NoclipEnabled = v end,
})

resolvedCaches.MoveSploitBox= resolvedCaches.Tabs.Movement:AddRightGroupbox("MoveSploit")
resolvedCaches.LabelRefs.MoveSploitKey = resolvedCaches.MoveSploitBox:AddLabel("Key")
resolvedCaches.LabelRefs.MoveSploitKey:AddKeyPicker("MoveSploitKey", {
    Default = "None", Mode = "Hold", Text = "MoveSploit Key",
})
resolvedCaches.MoveSploitBox:AddToggle("MovementMoveSploitReturn", {
    Text = "Return On Release", Default = resolvedCaches.Config.Movement.MoveSploitReturn,
    Callback = function(v) resolvedCaches.Config.Movement.MoveSploitReturn = v end,
})

resolvedCaches.WorldBox= resolvedCaches.Tabs.World:AddLeftGroupbox("World")
resolvedCaches.WorldBox:AddToggle("WorldFullbright", {
    Text = "Fullbright", Default = resolvedCaches.Config.World.Fullbright,
    Callback = function(v)
        resolvedCaches.Config.World.Fullbright = v
        if not v then restoreFullbright() end
    end,
})
resolvedCaches.WorldBox:AddSlider("WorldClockTime", {
    Text = "Time of Day", Default = resolvedCaches.Config.World.ClockTime,
    Min = 0, Max = 24, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.ClockTime = v end,
})
resolvedCaches.WorldBox:AddToggle("WorldNoFog", {
    Text = "No Fog", Default = resolvedCaches.Config.World.NoFog,
    Callback = function(v)
        resolvedCaches.Config.World.NoFog = v
        if not v then restoreFog() end
    end,
})
resolvedCaches.WorldBox:AddToggle("WorldNoAtmosphere", {
    Text = "No Atmosphere", Default = resolvedCaches.Config.World.NoAtmosphere,
    Callback = function(v) resolvedCaches.Config.World.NoAtmosphere = v end,
})
resolvedCaches.WorldBox:AddToggle("WorldGlobalShadowsOff", {
    Text = "No Shadows", Default = resolvedCaches.Config.World.GlobalShadowsOff,
    Callback = function(v)
        resolvedCaches.Config.World.GlobalShadowsOff = v
        if not v then resolvedCaches.Lighting.GlobalShadows = resolvedCaches.originalLighting.GlobalShadows end
    end,
})
resolvedCaches.WorldBox:AddToggle("WorldRemoveDecals", {
    Text = "Remove Decals", Default = resolvedCaches.Config.World.RemoveDecals,
    Callback = function(v)
        resolvedCaches.Config.World.RemoveDecals = v
        if v then removeDecals() else restoreDecals() end
    end,
})

resolvedCaches.AtmosphereBox= resolvedCaches.Tabs.World:AddRightGroupbox("Atmosphere")
resolvedCaches.AtmosphereBox:AddToggle("AtmosphereEnabled", {
    Text = "Enable Custom Atmosphere", Default = resolvedCaches.Config.World.AtmosphereEnabled,
    Callback = function(v)
        resolvedCaches.Config.World.AtmosphereEnabled = v
        if not v then
            local atm = resolvedCaches.Lighting:FindFirstChildOfClass("Atmosphere")
            if atm then
                if resolvedCaches.originalAtmosphereProps then
                    atm.Density = resolvedCaches.originalAtmosphereProps.Density
                    atm.Haze = resolvedCaches.originalAtmosphereProps.Haze
                    atm.Glare = resolvedCaches.originalAtmosphereProps.Glare
                    atm.Color = resolvedCaches.originalAtmosphereProps.Color
                    atm.Decay = resolvedCaches.originalAtmosphereProps.Decay
                else
                    atm:Destroy()
                end
            end
        end
        sv({"AtmosphereDensity","AtmosphereHaze","AtmosphereGlare"}, v)
        sr({"AtmosphereColor"}, v)
    end,
})
resolvedCaches.AtmosphereBox:AddSlider("AtmosphereDensity", {
    Text = "Density", Default = resolvedCaches.Config.World.AtmosphereDensity,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.AtmosphereDensity = v end,
})
resolvedCaches.AtmosphereBox:AddSlider("AtmosphereHaze", {
    Text = "Haze", Default = resolvedCaches.Config.World.AtmosphereHaze,
    Min = 0, Max = 10, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.AtmosphereHaze = v end,
})
resolvedCaches.AtmosphereBox:AddSlider("AtmosphereGlare", {
    Text = "Glare", Default = resolvedCaches.Config.World.AtmosphereGlare,
    Min = 0, Max = 1, Rounding = 2, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.AtmosphereGlare = v end,
})
resolvedCaches.LabelRefs.AtmosphereColor = resolvedCaches.AtmosphereBox:AddLabel("Atmosphere Color")
resolvedCaches.LabelRefs.AtmosphereColor:AddColorPicker("AtmosphereColor", {
    Default = resolvedCaches.Config.World.AtmosphereColor, Title = "Atmosphere Color",
    Callback = function(v) resolvedCaches.Config.World.AtmosphereColor = v end,
})

resolvedCaches.FogBox= resolvedCaches.Tabs.World:AddLeftGroupbox("Fog Changer")
resolvedCaches.FogBox:AddToggle("FogEnabled", {
    Text = "Enable Custom Fog", Default = resolvedCaches.Config.World.FogEnabled,
    Callback = function(v)
        resolvedCaches.Config.World.FogEnabled = v
        if not v then restoreFog() end
        sv({"FogStart","FogEnd"}, v)
        sr({"FogColor"}, v)
    end,
})
resolvedCaches.LabelRefs.FogColor = resolvedCaches.FogBox:AddLabel("Fog Color")
resolvedCaches.LabelRefs.FogColor:AddColorPicker("FogColor", {
    Default = resolvedCaches.Config.World.FogColor, Title = "Fog Color",
    Callback = function(v) resolvedCaches.Config.World.FogColor = v end,
})
resolvedCaches.FogBox:AddSlider("FogStart", {
    Text = "Fog Start", Default = resolvedCaches.Config.World.FogStart,
    Min = 0, Max = 2000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.FogStart = v end,
})
resolvedCaches.FogBox:AddSlider("FogEnd", {
    Text = "Fog End", Default = resolvedCaches.Config.World.FogEnd,
    Min = 10, Max = 5000, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.FogEnd = v end,
})

resolvedCaches.SkyBox= resolvedCaches.Tabs.World:AddRightGroupbox("Sky")
resolvedCaches.SkyBox:AddToggle("SkyEnabled", {
    Text = "Enable Custom Sky", Default = resolvedCaches.Config.World.SkyEnabled,
    Callback = function(v)
        resolvedCaches.Config.World.SkyEnabled = v
        applyCustomSky()
        sv({"SkyPreset","SkyCustomId"}, v)
    end,
})
resolvedCaches.SkyBox:AddDropdown("SkyPreset", {
    Values = { "Custom", "Sunset", "Night", "Space", "Winter", "ClassicRobloxSky", "GhostlyNight", "GalaxySkybox", "HDSpace", "NightAlt", "SunsetAlt", "ForestSky", "StormySky", "SnowyMountain", "RainbowSky", "GreenSky", "OceanSky", "EpicNightSky", "SpaceSkyHD", "CloudySky", "RetroSky" }, Default = 1,
    Text = "Sky Preset",
    Callback = function(v)
        resolvedCaches.Config.World.SkyPreset = v
        if v ~= "Custom" then
            resolvedCaches.Config.World.SkyCustomId = resolvedCaches.SKY_PRESETS[v]
            -- Setting the id textbox fires its callback; suppress the
            -- "switch preset to Custom" branch during that programmatic write.
            resolvedCaches._skyPresetSelecting = true
            if Options.SkyCustomId then Options.SkyCustomId:SetValue(resolvedCaches.SKY_PRESETS[v]) end
            resolvedCaches._skyPresetSelecting = false
        end
        applyCustomSky()
    end,
})
resolvedCaches.SkyBox:AddInput("SkyCustomId", {
    Text = "Custom Sky Asset Id", Default = resolvedCaches.Config.World.SkyCustomId,
    Numeric = true,
    Callback = function(v)
        resolvedCaches.Config.World.SkyCustomId = v
        if not resolvedCaches._skyPresetSelecting then
            resolvedCaches.Config.World.SkyPreset = "Custom"
        end
        applyCustomSky()
    end,
})

resolvedCaches.LightingBox= resolvedCaches.Tabs.World:AddLeftGroupbox("Lighting")
resolvedCaches.LightingBox:AddToggle("WorldBrightnessEnabled", {
    Text = "Custom Brightness", Default = resolvedCaches.Config.World.BrightnessEnabled,
    Callback = function(v)
        resolvedCaches.Config.World.BrightnessEnabled = v
        if not v then resolvedCaches.Lighting.Brightness = resolvedCaches.originalLighting.Brightness end
        sv({"WorldBrightness"}, v)
    end,
})
resolvedCaches.LightingBox:AddSlider("WorldBrightness", {
    Text = "Brightness", Default = resolvedCaches.Config.World.BrightnessValue,
    Min = 0, Max = 10, Rounding = 1, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.BrightnessValue = v end,
})
resolvedCaches.LightingBox:AddToggle("WorldAmbientEnabled", {
    Text = "Custom Ambient", Default = resolvedCaches.Config.World.AmbientEnabled,
    Callback = function(v)
        resolvedCaches.Config.World.AmbientEnabled = v
        if not v then
            resolvedCaches.Lighting.Ambient = resolvedCaches.originalLighting.Ambient
            resolvedCaches.Lighting.OutdoorAmbient = resolvedCaches.originalLighting.OutdoorAmbient
        end
        sr({"WorldAmbientColor"}, v)
    end,
})
resolvedCaches.LabelRefs.WorldAmbientColor = resolvedCaches.LightingBox:AddLabel("Ambient Color")
resolvedCaches.LabelRefs.WorldAmbientColor:AddColorPicker("WorldAmbientColor", {
    Default = resolvedCaches.Config.World.AmbientColor, Title = "Ambient Color",
    Callback = function(v) resolvedCaches.Config.World.AmbientColor = v end,
})

resolvedCaches.PhysicsBox= resolvedCaches.Tabs.World:AddRightGroupbox("Physics")
resolvedCaches.PhysicsBox:AddToggle("WorldGravityEnabled", {
    Text = "Custom Gravity", Default = resolvedCaches.Config.World.GravityEnabled,
    Callback = function(v)
        resolvedCaches.Config.World.GravityEnabled = v
        if not v then workspace.Gravity = resolvedCaches.originalGravity end
        sv({"WorldGravity"}, v)
    end,
})
resolvedCaches.PhysicsBox:AddSlider("WorldGravity", {
    Text = "Gravity", Default = resolvedCaches.Config.World.GravityValue,
    Min = 0, Max = 500, Rounding = 0, Compact = true,
    Callback = function(v) resolvedCaches.Config.World.GravityValue = v end,
})

resolvedCaches.GameInfoBox= resolvedCaches.Tabs.Config:AddLeftGroupbox("Game Info")
resolvedCaches.detectedGameLabel = resolvedCaches.GameInfoBox:AddLabel("Game: " .. resolvedCaches.detectedGame)
resolvedCaches.GameInfoBox:AddLabel("PlaceId: " .. tostring(game.PlaceId))

resolvedCaches.MenuBox= resolvedCaches.Tabs.Config:AddLeftGroupbox("Menu")
resolvedCaches.MenuBox:AddButton({
    Text = "Unload",
    Func = function()
        local env = resolvedCaches.getenv()
        if env.BrutalPvP_Unload then env.BrutalPvP_Unload() end
    end,
})
resolvedCaches.MenuBox:AddButton({
    Text = "Delete Saved Config",
    Func = function()
        local deleted = false
        pcall(function()
            if resolvedCaches.usingKiwisense then
                local K = resolvedCaches.Kiwisense
                local autoFile = K.Folders.Directory .. "/AutoLoadConfig (do not modify this).json"
                if isfile and isfile(autoFile) and delfile then
                    delfile(autoFile)
                    deleted = true
                end
                if listfiles and delfile then
                    for _, file in ipairs(listfiles(K.Folders.Configs) or {}) do
                        if string.sub(file, -5) == ".json" then
                            pcall(delfile, file)
                            deleted = true
                        end
                    end
                end
            else
                local folder = resolvedCaches.SaveManager.Folder .. "/settings"
                local ptrFile = folder .. "/autoload"
                if isfile and isfile(ptrFile) then
                    local cfgName = readfile(ptrFile)
                    local cfgFile = folder .. "/" .. cfgName .. ".json"
                    if isfile(cfgFile) then delfile(cfgFile) end
                    delfile(ptrFile)
                    deleted = true
                end
            end
        end)
        resolvedCaches.Library:Notify(deleted and "Config deleted - defaults load next inject." or "No saved config found.", 4)
    end,
})
-- Linoria uses Library.ToggleKeybind to decide which key opens/closes the
-- menu; otherwise it falls back to RightControl / RightShift.
resolvedCaches.LabelRefs.MenuToggleKey = resolvedCaches.MenuBox:AddLabel("Menu Toggle Key")
resolvedCaches.LabelRefs.MenuToggleKey:AddKeyPicker("MenuToggleKey", {
    Default = resolvedCaches.Config.Settings.MenuToggleKey,
    Text = "Menu Key",
    Modes = { "Always" }, Mode = "Always",
    Callback = function(v)
        resolvedCaches.Config.Settings.MenuToggleKey = v
        resolvedCaches.Library.ToggleKeybind = Options.MenuToggleKey
        -- The adapter's metatable only rewrites Kiwisense's MenuKeybind on the
        -- first assignment, so push later key-picker changes explicitly.
        if resolvedCaches.usingKiwisense and resolvedCaches.Kiwisense then
            local k = tostring(v)
            if k == "MB1" then k = "Enum.UserInputType.MouseButton1"
            elseif k == "MB2" then k = "Enum.UserInputType.MouseButton2"
            elseif k == "None" or k == "" then k = "Enum.KeyCode.Z"
            else k = "Enum.KeyCode." .. k end
            resolvedCaches.Kiwisense.MenuKeybind = k
        end
    end,
})
resolvedCaches.Library.ToggleKeybind = Options.MenuToggleKey
resolvedCaches.MenuBox:AddToggle("SettingsShowKeybindList", {
    Text = "Show Keybind List", Default = resolvedCaches.Config.Settings.ShowKeybindList,
    Callback = function(v)
        resolvedCaches.Config.Settings.ShowKeybindList = v
        resolvedCaches.applyKeybindListVisibility(v)
    end,
})
resolvedCaches.MenuBox:AddToggle("SettingsShowWatermark", {
    Text = "Show Watermark", Default = resolvedCaches.Config.Settings.ShowWatermark ~= false,
    Callback = function(v)
        resolvedCaches.Config.Settings.ShowWatermark = v
        resolvedCaches.applyWatermarkVisibility(v)
    end,
})

resolvedCaches.AutoLoadBox= resolvedCaches.Tabs.Config:AddRightGroupbox("Auto Load")
resolvedCaches.AutoLoadBox:AddToggle("SettingsAutoLoad", {
    Text = "Auto Load", Default = resolvedCaches.Config.Settings.AutoLoadEnabled,
    Callback = function(v)
        resolvedCaches.Config.Settings.AutoLoadEnabled = v
        sv({"SettingsAutoLoadInstant","SettingsAutoLoadPath"}, v)
        armTeleportReinject()
    end,
})
resolvedCaches.AutoLoadBox:AddToggle("SettingsAutoLoadInstant", {
    Text = "Instant Game Change", Default = resolvedCaches.Config.Settings.AutoLoadInstant,
    Callback = function(v)
        resolvedCaches.Config.Settings.AutoLoadInstant = v
        if v then armTeleportReinject() end
    end,
})
resolvedCaches.AutoLoadBox:AddInput("SettingsAutoLoadPath", {
    Text = "Script Filename", Default = resolvedCaches.Config.Settings.AutoLoadPath,
    Callback = function(v) resolvedCaches.Config.Settings.AutoLoadPath = v; armTeleportReinject() end,
})
resolvedCaches.AutoLoadBox:AddButton({
    Text = "Re-Arm Auto Load Now",
    Func = function() armTeleportReinject() end,
})

if resolvedCaches.usingKiwisense then
    local K = resolvedCaches.Kiwisense
    local ConfigsBox = resolvedCaches.Tabs.Config:AddLeftGroupbox("Configs")
    local AutoloadBox = resolvedCaches.Tabs.Config:AddRightGroupbox("Auto Config")
    local selectedName = nil
    local nameInput = ""

    local function configFolder() return K.Folders.Configs end
    local function autoPath() return K.Folders.Directory .. "/AutoLoadConfig (do not modify this).json" end
    local function listConfigs()
        local out = {}
        pcall(function()
            if listfiles then
                for _, file in ipairs(listfiles(configFolder()) or {}) do
                    local name = string.match(file, "([^/\\]+)%.json$")
                    if name then table.insert(out, name) end
                end
            end
        end)
        table.sort(out)
        return out
    end
    local function refreshConfigList()
        local list = listConfigs()
        if #list == 0 then list = { "(no configs)" } end
        pcall(function() Options.ConfigList:SetValues(list) end)
    end

    local initialConfigs = listConfigs()
    if #initialConfigs == 0 then initialConfigs = { "(no configs)" } end

    ConfigsBox:AddDropdown("ConfigList", {
        Values = initialConfigs, Default = 1,
        Text = "Configs",
        Callback = function(v) selectedName = v end,
    })
    ConfigsBox:AddInput("ConfigName", {
        Text = "Config Name", Default = nameInput,
        Callback = function(v) nameInput = v end,
    })
    ConfigsBox:AddButton({
        Text = "Create / Save",
        Func = function()
            local name = nameInput
            if not name or name == "" then
                resolvedCaches.Library:Notify("Enter a config name first.", 3)
                return
            end
            local ok = pcall(function()
                if isfolder and not isfolder(configFolder()) then
                    pcall(makefolder, configFolder())
                end
                writefile(configFolder() .. "/" .. name .. ".json", K:GetConfig())
            end)
            refreshConfigList()
            resolvedCaches.Library:Notify(ok and ("Saved config: " .. name) or "Could not save config.", 3)
        end,
    })
    ConfigsBox:AddButton({
        Text = "Load Selected",
        Func = function()
            if not selectedName or selectedName == "(no configs)" then return end
            local ok, data = pcall(function() return readfile(configFolder() .. "/" .. selectedName .. ".json") end)
            if ok and data then
                local loaded = K:LoadConfig(data)
                resolvedCaches.Library:Notify(loaded and ("Loaded: " .. selectedName) or "Failed to load config.", 3)
            end
        end,
    })
    ConfigsBox:AddButton({
        Text = "Delete Selected",
        Func = function()
            if not selectedName or selectedName == "(no configs)" then return end
            local path = configFolder() .. "/" .. selectedName .. ".json"
            local ok = pcall(function()
                if delfile then delfile(path) end
            end)
            refreshConfigList()
            resolvedCaches.Library:Notify(ok and ("Deleted: " .. selectedName) or "Could not delete config.", 3)
        end,
    })
    ConfigsBox:AddButton({
        Text = "Refresh List",
        Func = function() refreshConfigList() end,
    })

    AutoloadBox:AddButton({
        Text = "Set Selected As Autoload",
        Func = function()
            if not selectedName or selectedName == "(no configs)" then return end
            pcall(function()
                writefile(autoPath(), readfile(configFolder() .. "/" .. selectedName .. ".json"))
            end)
            resolvedCaches.Library:Notify("Autoload set: " .. selectedName, 3)
        end,
    })
    AutoloadBox:AddButton({
        Text = "Set Current As Autoload",
        Func = function()
            pcall(function() writefile(autoPath(), K:GetConfig()) end)
            resolvedCaches.Library:Notify("Current settings set as autoload.", 3)
        end,
    })
    AutoloadBox:AddButton({
        Text = "Remove Autoload",
        Func = function()
            pcall(function() writefile(autoPath(), "") end)
            resolvedCaches.Library:Notify("Autoload removed.", 3)
        end,
    })

    -- Kiwisense menu theme editor. The preset dropdown only stages a choice;
    -- the Apply button commits it so loading a config never re-applies a preset
    -- over the saved custom colours.
    local ThemeBox = resolvedCaches.Tabs.Config:AddRightGroupbox("Menu Theme")
    local themeKeys = {
        "Background", "Inline", "Shadow", "Text", "Image",
        "Dark Gradient", "Inactive Text", "Element", "Accent", "Border",
    }
    local themeLabels = {
        Background = "Background",
        Inline = "Panel",
        Shadow = "Shadow",
        Text = "Text",
        Image = "Image",
        ["Dark Gradient"] = "Gradient",
        ["Inactive Text"] = "Inactive Text",
        Element = "Element",
        Accent = "Accent",
        Border = "Border",
    }
    local themePickers = {}
    local applyingTheme = false

    local presetNames = {}
    for name in pairs(K.Themes or {}) do presetNames[#presetNames + 1] = name end
    table.sort(presetNames)
    if #presetNames == 0 then presetNames = { "Preset" } end
    local selectedPreset = (K.Themes and K.Themes["Preset"]) and "Preset" or presetNames[1]

    ThemeBox:AddDropdown("MenuThemePreset", {
        Text = "Theme Preset",
        Values = presetNames,
        Default = selectedPreset,
        Callback = function(v) selectedPreset = v end,
    })

    local function applyPreset(name)
        local preset = K.Themes and K.Themes[name]
        if not preset then return end
        applyingTheme = true
        for key, color in pairs(preset) do
            if K.Theme and color then
                pcall(function() K:ChangeTheme(key, color) end)
                local picker = themePickers[key]
                if picker then pcall(function() picker:Set(color, 0) end) end
            end
        end
        applyingTheme = false
    end

    ThemeBox:AddButton({
        Text = "Apply Preset",
        Func = function() applyPreset(selectedPreset) end,
    })
    ThemeBox:AddButton({
        Text = "Reset To Preset",
        Func = function() applyPreset("Preset") end,
    })

    for i, key in ipairs(themeKeys) do
        local row = ThemeBox:AddLabel(themeLabels[key] or key)
        themePickers[key] = row:AddColorPicker("MenuTheme_" .. i, {
            Title = key,
            Default = (K.Theme and K.Theme[key]) or Color3.new(1, 1, 1),
            Alpha = 0,
            Callback = function(color)
                if applyingTheme or not color or not K.Theme then return end
                pcall(function() K:ChangeTheme(key, color) end)
            end,
        })
    end

    -- Load the autoload payload now (Kiwisense's own Init is never called).
    pcall(function()
        if isfile and isfile(autoPath()) then
            local data = readfile(autoPath())
            if type(data) == "string" and data ~= "" then
                K:LoadConfig(data)
            end
        end
    end)
else
    local save = resolvedCaches.SaveManager
    local theme = resolvedCaches.ThemeManager
    if save and theme then
        save:SetLibrary(resolvedCaches.Library)
        theme:SetLibrary(resolvedCaches.Library)
        save:IgnoreThemeSettings()
        save:SetFolder("BrutalPvP")
        theme:SetFolder("BrutalPvP")
        save:BuildConfigSection(resolvedCaches.Tabs.Config)

        theme.BuiltInThemes["Black & White"] = { 9, {
            FontColor       = "ffffff",
            MainColor       = "0d0d0d",
            AccentColor     = "e6e6e6",
            BackgroundColor = "000000",
            OutlineColor    = "2e2e2e",
        } }

        theme:ApplyToTab(resolvedCaches.Tabs.Config)

        pcall(function() Options.ThemeManager_ThemeList:SetValue("Black & White") end)

        save:LoadAutoloadConfig()
    end
end

if isfile and isfile(teleportSnapshotPath()) then
    pcall(function()
        if resolvedCaches.usingKiwisense then
            local data = readfile(teleportSnapshotPath())
            if type(data) == "string" and data ~= "" then
                resolvedCaches.Kiwisense:LoadConfig(data)
            end
        else
            resolvedCaches.SaveManager:Load("_TeleportSnapshot")
        end
    end)
    pcall(function() delfile(teleportSnapshotPath()) end)
end

-- Both libraries create the floating keybind panel hidden. Apply the saved
-- setting after config load so it actually appears when enabled.
resolvedCaches.applyKeybindListVisibility(resolvedCaches.Config.Settings.ShowKeybindList ~= false)

task.defer(function()
    sv({"ESPBoxStyle","ESPSkeleton","ESPRole","ESPChinaHat","ESPTracers","ESPTracerPosition","ESPName","ESPHealth","ESPHealthBar","ESPDistance","ESPTeamCheck","ESPMaxDistance"}, resolvedCaches.Config.ESP.Enabled)
    sr({"ESPSkeletonColor","ESPRoleMurdererColor","ESPRoleSheriffColor","ESPRoleInnocentColor","ESPChinaHatColor","ESPTracerColor","ESPBoxColor","ESPNameColor","ESPHealthColor"}, resolvedCaches.Config.ESP.Enabled)
    sv({"ESPHitSoundName","ESPHitSoundVolume"}, resolvedCaches.Config.ESP.HitSoundEnabled)
    sv({"ESPHitFXPreset","ESPHitFXCustomId","ESPHitFXDuration","ESPHitFXEmitCount"}, resolvedCaches.Config.ESP.HitFXEnabled)
    sv({"ESPHitChamsFillTransparency","ESPHitChamsDuration"}, resolvedCaches.Config.ESP.HitChamsEnabled)
    sr({"ESPHitChamsColor","ESPHitChamsOutlineColor"}, resolvedCaches.Config.ESP.HitChamsEnabled)
    sv({"ESPKillAuraPreset","ESPKillAuraCustomId","ESPKillAuraDuration","ESPKillAuraEmitCount"}, resolvedCaches.Config.ESP.KillAuraEnabled)
    sv({"ChamsThroughWalls","ChamsStyle","ChamsMaterial","ChamsTexturePreset","ChamsTextureId","ChamsFillTransparency","ChamsOutlineTransparency","ChamsWallOutlineTransparency","ChamsSelfEnabled","ChamsGunEnabled"}, resolvedCaches.Config.Chams.Enabled)
    sr({"ChamsFillColor","ChamsOutlineColor","ChamsWallColor"}, resolvedCaches.Config.Chams.Enabled)
    local selfOn = resolvedCaches.Config.Chams.Enabled and resolvedCaches.Config.Chams.SelfEnabled
    sv({"ChamsSelfFillTransparency","ChamsSelfOutlineTransparency"}, selfOn)
    sr({"ChamsSelfColor","ChamsSelfOutlineColor"}, selfOn)
    local gunOn = resolvedCaches.Config.Chams.Enabled and resolvedCaches.Config.Chams.GunEnabled
    sv({"ChamsGunFillTransparency","ChamsGunMaterialEnabled"}, gunOn)
    sr({"ChamsGunColor","ChamsGunOutlineColor"}, gunOn)
    sv({"CrosshairLength","CrosshairThickness","CrosshairGap","CrosshairShowLabel","CrosshairFollowMouse","CrosshairLockOnTarget","CrosshairLockTargetPart","CrosshairLockRadius","CrosshairSpinEnabled"}, resolvedCaches.Config.Crosshair.Enabled)
    sr({"CrosshairColor"}, resolvedCaches.Config.Crosshair.Enabled)
    sv({"CrosshairSpinSpeed"}, resolvedCaches.Config.Crosshair.Enabled and resolvedCaches.Config.Crosshair.SpinEnabled)
    sv({"CameraFOV"}, resolvedCaches.Config.Camera.FOVEnabled)
    sv({"ARX","ARY"}, resolvedCaches.Config.CameraStretch.Enabled)
    sv({"AuraPreset","AuraCustomId","AuraSubPart","AuraScale"}, resolvedCaches.Config.Aura.Enabled)
    sv({"VisualsTrailLifetime","VisualsTrailWidth"}, resolvedCaches.Config.Visuals.TrailEnabled)
    sr({"VisualsTrailColor"}, resolvedCaches.Config.Visuals.TrailEnabled)
    sv({"VisualsFootTrailLifetime","VisualsFootTrailWidth"}, resolvedCaches.Config.Visuals.FootTrailsEnabled)
    sr({"VisualsFootTrailColor"}, resolvedCaches.Config.Visuals.FootTrailsEnabled)
    sv({"VisualsOrbitTextCount","VisualsOrbitTextBrightness","VisualsOrbitTextRadius","VisualsOrbitTextSpeed","VisualsOrbitTextHeight"}, resolvedCaches.Config.Visuals.OrbitTextEnabled)
    sr({"VisualsOrbitTextColor"}, resolvedCaches.Config.Visuals.OrbitTextEnabled)
    sv({"VisualsModelPreset","VisualsModelCustomId","VisualsModelScale","VisualsModelHideAvatar"}, resolvedCaches.Config.Visuals.ModelEnabled)
    sv({"AimbotAlwaysOn","AimbotCenterScreenAim","AimbotStickyAim","AimbotFOV","AimbotSmoothness","AimbotTargetPart","AimbotShowFOV","AimbotFillFOV","AimbotGradientFill","AimbotRainbowFill","AimbotRainbowSpeed","AimbotFillTransparency","AimbotVisibleCheck","AimbotLookAtTarget","AimbotTeamCheck"}, resolvedCaches.Config.Aimbot.Enabled)
    sr({"AimbotKey","AimbotCircleColor","AimbotFillColor","AimbotFillGradientColor"}, resolvedCaches.Config.Aimbot.Enabled)
    sv({"FlickFOV","FlickRange","FlickTargetPart","FlickHold"}, resolvedCaches.Config.Flick.Enabled)
    sr({"FlickKey"}, resolvedCaches.Config.Flick.Enabled)
    local npcUiOn = resolvedCaches.Config.NPC.Enabled or resolvedCaches.Config.NPC.ESP
    sv({"NPCMaxDistance"}, npcUiOn)
    sr({"NPCColor"}, resolvedCaches.Config.NPC.ESP)
    sv({"AAMode","AASpeed","AADesyncRange","AADesyncInterval","AAPositionJitter","AAPositionJitterStrength","AAPositionJitterInterval"}, resolvedCaches.Config.AntiAim.Enabled)
    sv({"SilentAlwaysOn","SilentStealthMode","SilentWallbang","SilentStickyAim","SilentTargetPart","SilentUseClosestPart","SilentMethod","SilentRange","SilentHitChance","SilentPrediction","SilentSmoothness","SilentVisibleCheck","SilentLookAtTarget","SilentFOV","SilentShowFOV","SilentFillFOV","SilentGradientFill","SilentRainbowFill","SilentRainbowSpeed","SilentFillTransparency"}, resolvedCaches.Config.SilentAim.Enabled)
    sr({"SilentKey","SilentCircleColor","SilentFillColor","SilentFillGradientColor"}, resolvedCaches.Config.SilentAim.Enabled)
    sv({"TargetInfoUseCombat","TargetInfoShowDistance","TargetInfoShowSource"}, resolvedCaches.Config.TargetInfo.Enabled)
    sv({"FakeLagMethod","FakeLagIntensity","FakeLagReleaseFrames","FakeLagDesyncWallbang","FakeLagShowStatus"}, resolvedCaches.Config.FakeLag.Enabled)
    sv({"LagStatusMethod","LagStatusState","LagStatusView","LagStatusShots"}, resolvedCaches.Config.FakeLag.ShowStatus)
    sv({"MovementSpeed"}, resolvedCaches.Config.Movement.SpeedEnabled)
    sv({"MovementFlightSpeed"}, resolvedCaches.Config.Movement.FlightEnabled)
    sv({"MovementJumpHeight"}, resolvedCaches.Config.Movement.JumpBoostEnabled)
    sv({"AtmosphereDensity","AtmosphereHaze","AtmosphereGlare"}, resolvedCaches.Config.World.AtmosphereEnabled)
    sr({"AtmosphereColor"}, resolvedCaches.Config.World.AtmosphereEnabled)
    sv({"FogStart","FogEnd"}, resolvedCaches.Config.World.FogEnabled)
    sr({"FogColor"}, resolvedCaches.Config.World.FogEnabled)
    sv({"SkyPreset","SkyCustomId"}, resolvedCaches.Config.World.SkyEnabled)
    sv({"WorldBrightness"}, resolvedCaches.Config.World.BrightnessEnabled)
    sr({"WorldAmbientColor"}, resolvedCaches.Config.World.AmbientEnabled)
    sv({"WorldGravity"}, resolvedCaches.Config.World.GravityEnabled)
    sv({"EmoteId","EmoteLoop","EmoteSpeed"}, resolvedCaches.Config.Emote.Enabled)
    sv({"SettingsAutoLoadInstant","SettingsAutoLoadPath"}, resolvedCaches.Config.Settings.AutoLoadEnabled)
    armTeleportReinject()
end)
resolvedCaches.loadLog("menu built + saved settings loaded")

resolvedCaches.applyWatermarkVisibility(resolvedCaches.Config.Settings.ShowWatermark ~= false)

resolvedCaches.mobileGui = nil
if resolvedCaches.isMobile then
    pcall(function()
        resolvedCaches.mobileGui = Instance.new("ScreenGui")
        resolvedCaches.mobileGui.Name = "BrutalPvP_MobileUI"
        resolvedCaches.mobileGui.ResetOnSpawn = false
        resolvedCaches.mobileGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        resolvedCaches.mobileGui.Parent = game:GetService("CoreGui")

        local vp = workspace.CurrentCamera.ViewportSize

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 56, 0, 56)
        -- Bottom-left keeps the toggle clear of the top-anchored menu.
        btn.Position = UDim2.new(0, 12, 0, vp.Y - 70)
        btn.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
        btn.BackgroundTransparency = 0.15
        btn.BorderSizePixel = 0
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Text = "TND"
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.AutoButtonColor = false
        btn.Parent = resolvedCaches.mobileGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = btn

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(90, 90, 90)
        stroke.Thickness = 1
        stroke.Parent = btn

        -- Linoria exposes Toggle(), not ToggleUI(). The old button called a
        -- method that doesn't exist, so it never opened the menu.
        local function toggleMenu()
            local now = tick()
            if now - (resolvedCaches._lastMobileToggle or 0) < 0.25 then return end
            resolvedCaches._lastMobileToggle = now
            pcall(function()
                if type(resolvedCaches.Library.Toggle) == "function" then
                    resolvedCaches.Library:Toggle()
                elseif type(resolvedCaches.Library.ToggleUI) == "function" then
                    resolvedCaches.Library:ToggleUI()
                end
            end)
        end

        local dragging = false
        local moved = false
        local activeInput = nil
        local startPoint, startPos

        btn.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.Touch
                and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            activeInput = input
            dragging = true
            moved = false
            startPoint = Vector2.new(input.Position.X, input.Position.Y)
            startPos = btn.Position
        end)

        local function applyDragPoint(point)
            if (point - startPoint).Magnitude > 8 then moved = true end
            if moved then
                local vp2 = workspace.CurrentCamera.ViewportSize
                btn.Position = UDim2.new(
                    0, math.clamp(startPos.X.Offset + (point.X - startPoint.X), 0, vp2.X - 56),
                    0, math.clamp(startPos.Y.Offset + (point.Y - startPoint.Y), 0, vp2.Y - 56)
                )
            end
        end

        btn.InputChanged:Connect(function(input)
            if not dragging then return end
            if input ~= activeInput and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            applyDragPoint(Vector2.new(input.Position.X, input.Position.Y))
        end)

        -- InputChanged can hand back a different InputObject for each touch
        -- move, so also follow the global TouchMoved stream.
        resolvedCaches.UserInputService.TouchMoved:Connect(function(touch)
            if dragging then
                applyDragPoint(Vector2.new(touch.Position.X, touch.Position.Y))
            end
        end)

        btn.InputEnded:Connect(function(input)
            if input ~= activeInput then return end
            activeInput = nil
            dragging = false
            if not moved then toggleMenu() end
        end)

        -- Fallbacks for executors that fire click/tap instead of InputEnded.
        btn.MouseButton1Click:Connect(toggleMenu)
        if btn.TouchTap then btn.TouchTap:Connect(toggleMenu) end
    end)
    resolvedCaches.loadLog("mobile floating TND button + drag/dropdown + global hit-test scroll ready")
end

armTeleportReinject()
resolvedCaches.loadLog("auto load state checked")

setupFovCircle()
setupCrosshair()
resolvedCaches.loadLog("visuals ready (FOV circles + fill/gradient, crosshair, tracer, target info)")

resolvedCaches.ANTIAIM_STEP_NAME= "BrutalPvP_AntiAim"

resolvedCaches.safeStepWarnedAt= {}
local function safeStep(name, fn)
    local ok, err = pcall(fn)
    if not ok then
        local now = tick()
        if now - (resolvedCaches.safeStepWarnedAt[name] or 0) >= 2 then
            resolvedCaches.safeStepWarnedAt[name] = now
        end
    end
end

resolvedCaches._renderFrame= 0
resolvedCaches.mainRenderConn= resolvedCaches.RunService.RenderStepped:Connect(function()
    resolvedCaches._renderFrame = resolvedCaches._renderFrame + 1
    resolvedCaches.Camera = workspace.CurrentCamera
    resolvedCaches.rigLookWanted = false

    -- Remove last frame's aspect scale before anything reads the camera, so the
    -- aimbot (and the game camera) always work from an unscaled CFrame.
    safeStep("undoCameraStretch", resolvedCaches.undoCameraStretch)
    -- Refresh the non-player Humanoid list before combat targeting reads it.
    safeStep("refreshNpcCache", resolvedCaches.refreshNpcCache)
    safeStep("updateHeldKeys", updateHeldKeys)
    safeStep("updateCameraFOV", updateCameraFOV)
    safeStep("updateAimbot", updateAimbot)
    safeStep("updateSilentAim", updateSilentAim)
    safeStep("updateTriggerBots", resolvedCaches.updateTriggerBots)
    -- Neither Look At Target wanted the rig this frame: give AutoRotate back.
    if not resolvedCaches.rigLookWanted then restoreAutoRotate() end
    safeStep("updateFlight", updateFlight)
    safeStep("updateJumpBoost", updateJumpBoost)
    safeStep("updateNoclip", updateNoclip)
    safeStep("updateMoveSploit", updateMoveSploit)
    safeStep("updateFakeLag", updateFakeLag)
    -- Camera stretch is bound separately at camera priorities (see below) so
    -- it is applied after the camera and undone before it reads the CFrame.
    safeStep("updateModelChanger", resolvedCaches.updateModelChanger)

    -- Visuals keep running at full rate even while the menu is open. The old
    -- "menu open = low-power mode" skipped ESP/trails/aura/world entirely,
    -- which looked like the ESP froze and the aura stopped following whenever
    -- the UI was up. Keeping the work here is what the user asked for.
    local visualEvery = 2
    local heavyEvery = 4

    if resolvedCaches._renderFrame % visualEvery == 0 then
        safeStep("updateESP", updateESP)
        safeStep("updateTrails", updateTrails)
        safeStep("updateHitConfirm", updateHitConfirm)
        safeStep("updateHitNumbers", updateHitNumbers)
        safeStep("updateFovCircle", updateFovCircle)
        safeStep("updateSilentFovCircle", updateSilentFovCircle)
        safeStep("updateTargetTracer", updateTargetTracer)
        safeStep("updateCrosshair", updateCrosshair)
        safeStep("updateOrbitText", updateOrbitText)
        safeStep("updateSpeed", updateSpeed)
    end

    if resolvedCaches._renderFrame % heavyEvery == 0 then
        safeStep("updateChams", updateChams)
        safeStep("updateAuraFollow", updateAuraFollow)
        safeStep("updateWorld", updateWorld)
        safeStep("updateEmote", updateEmote)
        safeStep("updateTeleportSnapshot", updateTeleportSnapshot)
        safeStep("checkAutoLoadGameChange", resolvedCaches.checkAutoLoadGameChange)
    end

    -- Keep hiding the panel when Target Info is off.
    if resolvedCaches._renderFrame % visualEvery == 0 then
        safeStep("updateTargetInfoPanel", updateTargetInfoPanel)
    end
end)

-- Animators write neck/root CFrames before RenderStep. Running anti-aim at Last
-- makes Head Down and the other rig modes stick instead of being overwritten.
resolvedCaches.RunService:BindToRenderStep(resolvedCaches.ANTIAIM_STEP_NAME, Enum.RenderPriority.Last.Value, function()
    safeStep("updateAntiAim", updateAntiAim)
end)
-- Run after the game's camera code so first-person locks cannot overwrite it.
resolvedCaches.FORCE_THIRD_STEP_NAME = "BrutalPvP_ForceThirdPerson"
resolvedCaches.RunService:BindToRenderStep(resolvedCaches.FORCE_THIRD_STEP_NAME, Enum.RenderPriority.Last.Value, function()
    safeStep("updateForceThirdPerson", updateForceThirdPerson)
end)
-- Camera priority + 1 puts the flick after the default camera script, so the
-- snap is the final CFrame written that frame.
resolvedCaches.FLICK_STEP_NAME = "BrutalPvP_FlickBot"
resolvedCaches.RunService:BindToRenderStep(
    resolvedCaches.FLICK_STEP_NAME,
    Enum.RenderPriority.Camera.Value + 1,
    function() safeStep("updateFlickBot", resolvedCaches.updateFlickBot) end
)
-- Aspect ratio / camera stretch. The scale is applied just after the camera
-- (and flick bot) so the scaled CFrame is what renders. It is undone at the
-- start of the next render frame, before the aimbot reads the camera.
resolvedCaches.CAMSTRETCH_APPLY_STEP_NAME = "BrutalPvP_CameraStretchApply"
resolvedCaches.RunService:BindToRenderStep(
    resolvedCaches.CAMSTRETCH_APPLY_STEP_NAME,
    Enum.RenderPriority.Camera.Value + 2,
    function() safeStep("updateCameraStretch", updateCameraStretch) end
)
resolvedCaches.loadLog("render loop + anti-aim + flick bot bound")

attachAura()

-- Fire the game's real shooting remote first; if that path is unavailable,
-- fall back to the generic fireHeld redirect window for other games.
resolvedCaches.LocalMouse.Button1Down:Connect(function()
    if resolvedCaches.menuIsOpen() or resolvedCaches._normalTriggerFiring then return end
    resolvedCaches.sprintShotWindow(0.35)
    if not (resolvedCaches.Config.SilentAim.Enabled and resolvedCaches.silentLockPos) then return end
    if resolvedCaches.saDirectFire("MB1") then return end

    resolvedCaches.fireHeld = true
    task.delay(0.25, function()
        local fireOpt = Options and Options.SilentKey
        if not (fireOpt and fireOpt:GetState()) then
            resolvedCaches.fireHeld = false
        end
    end)
end)

-- Right-click is the game's shift-lock key. Re-assert our locked-center third
-- person state right after it so the camera cannot zoom inside the body.
-- The same hook also handles the non-MB1 Silent Aim fire key.
resolvedCaches.UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if resolvedCaches.Config.Camera.ForceThirdPerson
        and resolvedCaches.Config.Camera.ShiftLock
        and input.UserInputType == Enum.UserInputType.MouseButton2
        and not resolvedCaches.menuIsOpen() then
        task.defer(function() pcall(updateForceThirdPerson) end)
    end
    if gameProcessed then return end
    if resolvedCaches.menuIsOpen() then return end
    local fireOpt = Options and Options.SilentKey
    local key = resolvedCaches.keyNameOf(fireOpt) or (fireOpt and fireOpt.Value)
    if not key or key == "MB1" then return end
    local pressed = false
    if key == "MB2" then
        pressed = input.UserInputType == Enum.UserInputType.MouseButton2
    elseif input.UserInputType == Enum.UserInputType.Keyboard then
        pressed = input.KeyCode.Name == key
    end
    if pressed and resolvedCaches.Config.SilentAim.Enabled and resolvedCaches.silentLockPos then
        resolvedCaches.sprintShotWindow(0.35)
        resolvedCaches.saDirectFire("key:" .. tostring(key))
    end
end)
resolvedCaches.loadLog("silent aim fire hooks ready (MB1, MB2, key, tools)")

local function Unload()
    resolvedCaches._unloaded = true
    for _, set in pairs(resolvedCaches.espCache) do resolvedCaches.destroyDrawingSet(set) end
    resolvedCaches.espCache = {}
    pcall(function() if resolvedCaches.TI.frame then resolvedCaches.TI.frame:Destroy() end end)
    for _, fx in ipairs(resolvedCaches.hitNumberState.active) do pcall(function() fx.label:Remove() end) end
    for _, label in ipairs(resolvedCaches.hitNumberState.pool) do pcall(function() label:Remove() end) end
    resolvedCaches.hitNumberState.active, resolvedCaches.hitNumberState.pool = {}, {}
    destroyTrailSet(resolvedCaches.trailState.main)
    destroyTrailSet(resolvedCaches.trailState.feet)
    destroyOrbitText()
    pcall(function() resolvedCaches.selfCosmeticsCharConn:Disconnect() end)
    pcall(function() resolvedCaches.modelChangerCharConn:Disconnect() end)
    pcall(clearModelChanger)
    resolvedCaches.restoreSelfCosmetics()
    for plr in pairs(resolvedCaches.champCache) do clearChamsFor(plr) end
    clearSelfChams()
    pcall(function() resolvedCaches.chamsFolder:Destroy() end)
    pcall(function() resolvedCaches.chamsPlayerAddedConn:Disconnect() end)
    pcall(function() resolvedCaches.selfCharAddedConn:Disconnect() end)
    for _, conn in pairs(resolvedCaches.chamsCharConns) do pcall(function() conn:Disconnect() end) end
    detachAura()
    pcall(function() resolvedCaches.auraCharConn:Disconnect() end)
    resolvedCaches.Camera.FieldOfView = resolvedCaches.originalFOV
    resolvedCaches.Config.SilentAim.Enabled = false
    resolvedCaches.Config.TriggerBot.Enabled = false
    resolvedCaches.Config.SilentTriggerBot.Enabled = false
    resolvedCaches._normalTriggerFiring = false
    pcall(clearHeadDown)
    resolvedCaches.saFiring = false
    pcall(function() if resolvedCaches.saCharAddedConn then resolvedCaches.saCharAddedConn:Disconnect() end end)
    pcall(function() if resolvedCaches.saToolChildAddedConn then resolvedCaches.saToolChildAddedConn:Disconnect() end end)
    for _, conn in pairs(resolvedCaches.saToolConns) do pcall(function() conn:Disconnect() end) end
    resolvedCaches.saToolConns = {}
    restoreAutoRotate()
    if resolvedCaches.oldMouseIndex then
        pcall(function() hookmetamethod(resolvedCaches.LocalMouse, "__index", resolvedCaches.oldMouseIndex) end)
    end
    if resolvedCaches.Namecall then
        pcall(function() hookmetamethod(game, "__namecall", resolvedCaches.Namecall) end)
    end
    if resolvedCaches.rawgetHookOld then
        pcall(function() hookfunction(rawget, resolvedCaches.rawgetHookOld) end)
    end
    if resolvedCaches.gcinfoHookOld then
        pcall(function() hookfunction(gcinfo, resolvedCaches.gcinfoHookOld) end)
    end
    if resolvedCaches.collectgarbageHookOld then
        pcall(function() hookfunction(collectgarbage, resolvedCaches.collectgarbageHookOld) end)
    end
    resolvedCaches.Config.FakeLag.Enabled = false
    resolvedCaches.fakeLagCleanup(resolvedCaches._fakeLagState, nil)
    pcall(function() if resolvedCaches.lagPanel.frame then resolvedCaches.lagPanel.frame:Destroy() end end)
    if resolvedCaches.moveSploitActive then deactivateMoveSploit() end
    resolvedCaches.Config.Movement.FlightEnabled = false
    clearFlight()
    if resolvedCaches.originalWalkSpeed ~= nil then
        local hum = resolvedCaches.LocalPlayer.Character and resolvedCaches.LocalPlayer.Character:FindFirstChildOfClass("Humanoid", true)
        if hum then pcall(function() hum.WalkSpeed = resolvedCaches.originalWalkSpeed end) end
        resolvedCaches.originalWalkSpeed = nil
    end
    for _, sound in ipairs(resolvedCaches.hitSoundPool or {}) do
        pcall(function() sound:Destroy() end)
    end
    resolvedCaches.hitSoundPool = {}
    resolvedCaches.hitSound = nil
    restoreWorld()
    if resolvedCaches.fovCircle then resolvedCaches.fovCircle:Remove() end
    if resolvedCaches.silentFovCircle then resolvedCaches.silentFovCircle:Remove() end
    for _, ring in ipairs(resolvedCaches.fovFillRings or {}) do pcall(function() ring:Remove() end) end
    for _, ring in ipairs(resolvedCaches.silentFovFillRings or {}) do pcall(function() ring:Remove() end) end
    if resolvedCaches.targetTracerGlow then resolvedCaches.targetTracerGlow:Remove() end
    if resolvedCaches.targetTracer then resolvedCaches.targetTracer:Remove() end
    if resolvedCaches.targetTracerDot then resolvedCaches.targetTracerDot:Remove() end
    for _, l in pairs(resolvedCaches.crosshairLines) do pcall(function() l:Remove() end) end
    if resolvedCaches.crosshairLabel then pcall(function() resolvedCaches.crosshairLabel:Remove() end) end
    resolvedCaches.Config.Camera.ForceThirdPerson = false
    pcall(updateForceThirdPerson)
    pcall(function() resolvedCaches.mainRenderConn:Disconnect() end)
    pcall(function() resolvedCaches.RunService:UnbindFromRenderStep(resolvedCaches.ANTIAIM_STEP_NAME) end)
    pcall(function()
        if resolvedCaches.FORCE_THIRD_STEP_NAME then
            resolvedCaches.RunService:UnbindFromRenderStep(resolvedCaches.FORCE_THIRD_STEP_NAME)
        end
        if resolvedCaches.FLICK_STEP_NAME then
            resolvedCaches.RunService:UnbindFromRenderStep(resolvedCaches.FLICK_STEP_NAME)
        end
        if resolvedCaches.CAMSTRETCH_RESTORE_STEP_NAME then
            resolvedCaches.RunService:UnbindFromRenderStep(resolvedCaches.CAMSTRETCH_RESTORE_STEP_NAME)
        end
        if resolvedCaches.CAMSTRETCH_APPLY_STEP_NAME then
            resolvedCaches.RunService:UnbindFromRenderStep(resolvedCaches.CAMSTRETCH_APPLY_STEP_NAME)
        end
    end)
    pcall(function() if resolvedCaches.restoreCameraStretch then resolvedCaches.restoreCameraStretch() end end)
    pcall(function() if resolvedCaches.espScreenGui then resolvedCaches.espScreenGui:Destroy() end end)
    pcall(function() if resolvedCaches.hudScreenGui then resolvedCaches.hudScreenGui:Destroy() end end)
    pcall(function() if resolvedCaches._windowDragHandle then resolvedCaches._windowDragHandle:Destroy() end end)
    pcall(function() if resolvedCaches._windowDragMoveConn then resolvedCaches._windowDragMoveConn:Disconnect() end end)
    pcall(function() if resolvedCaches._windowDragEndConn then resolvedCaches._windowDragEndConn:Disconnect() end end)
    resolvedCaches._windowDragHandle = nil
    resolvedCaches._windowDragMoveConn = nil
    resolvedCaches._windowDragEndConn = nil
    pcall(function() resolvedCaches.Library:Unload() end)
    pcall(function() if resolvedCaches.mobileGui then resolvedCaches.mobileGui:Destroy() end end)
end

resolvedCaches.getenv().BrutalPvP_Unload = Unload
resolvedCaches.loadLog("READY - all systems loaded")
