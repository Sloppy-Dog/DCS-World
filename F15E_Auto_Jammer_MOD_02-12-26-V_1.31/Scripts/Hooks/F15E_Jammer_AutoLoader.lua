-- ============================================================
-- F15E_Jammer_AutoLoader.lua
-- Hook loader for F15E_Auto_Jammer.lua
-- VERSION: v1.31
--
-- Install to:
--   Saved Games\DCS\Scripts\Hooks\
--
-- Jammer file:
--   Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua
--
-- The Hook:
--   1) reads the file using IO (allowed inside the Hook);
--   2) waits for the simulation to actually be running;
--   3) injects the script's CONTENT into the Mission Environment
--      using net.dostring_in("mission", "a_do_script(...)");
--   4) (v1.29) confirms the jammer is really running by reading a
--      heartbeat the jammer publishes, and logs the result.
--
-- Does not use dofile() in the Mission Environment, because IO/LFS
-- are sanitized in that environment by default.
--
-- CHANGELOG:
--   v1.31 - Fixed the "no heartbeat" WARNING still showing with v1.30.
--          Real v1.30 log: token now correct, but the jammer's first
--          main-loop tick (its only heartbeat source) came 14 s and,
--          in a 2nd mission, 13 MINUTES after injection - mission time
--          is frozen while the player is in the briefing/pause screen,
--          and this loader timed out after 20 s of real time. The
--          jammer now publishes the heartbeat as soon as it LOADS
--          ("<token>@loaded"), and also sets the mission flag
--          F15E_JAMMER_HB = 1. This loader accepts any of three
--          proofs: heartbeat in the "server" state, heartbeat in the
--          "mission" state, or the flag read via the "server" state.
--   v1.30 - Fixed a FALSE "no heartbeat" warning. A real dcs.log showed
--          the v1.29 fix working (jammer started on both missions; the
--          2nd one even reported "previous token=<1st mission>",
--          confirming the old guard survived between missions), but
--          the jammer logged "token manual" and the loader never saw
--          its heartbeat. Cause: net.dostring_in("mission") and the
--          environment a_do_script() runs the jammer in are DIFFERENT
--          Lua states - globals set in one are invisible to the other.
--          Now: (1) the token is handed to the jammer INSIDE the
--          injected code (prepended on line 1, so line numbers in any
--          error stay the same); (2) the heartbeat is read from the
--          "server" state (the mission scripting environment where
--          the jammer actually runs - same state other community hooks
--          use to read mission flags), falling back to "mission";
--          (3) the WARNING is only raised when the "server" state
--          answered and had no heartbeat; if it can't be read at all,
--          an INFO line says the check was not possible (the jammer's
--          own "script loaded (token ...)" line is then the proof).
--   v1.29 - Fixed the "silent failure" on the 2nd+ mission of a DCS
--          session. dcs.log of a real test showed: mission 1 loaded
--          fine; mission 2 (same .miz, flown again) logged "payload
--          sent" but the jammer never started, with no error. The
--          old guard was a plain boolean (_G.F15E_JAMMER_LOADED =
--          true) set in the mission Lua state; that state evidently
--          survived into the next mission, so the injection was
--          SKIPPED silently. Now:
--          (1) the guard is a per-mission TOKEN (new one on every
--              onMissionLoadBegin), so a leftover value from a
--              previous mission can never block a new one;
--          (2) the injected chunk RETURNS a status string (INJECTED /
--              SKIPPED / ERROR, plus the previous guard values), which
--              is logged as "return=..." - before, it returned nothing;
--          (3) after injecting, the hook polls a heartbeat the jammer
--              publishes (F15E_JAMMER_HEARTBEAT, carrying the token)
--              and logs "CONFIRMED running" or, after
--              CONFIRM_TIMEOUT_SEC, a clear WARNING pointing to the
--              DO SCRIPT FILE fallback. It never re-injects on its
--              own (that could start two copies of the jammer).
-- ============================================================

local JAMMER_SCRIPT_PATH =
    (lfs.writedir() .. "Scripts/F15E_Auto_Jammer.lua"):gsub("\\", "/")

local CONFIRM_POLL_SEC    = 2    -- how often to look for the heartbeat
local CONFIRM_TIMEOUT_SEC = 20   -- give up (and warn) after this long

local missionCounter = 0

local state = {
    missionLoaded = false,
    simStarted = false,
    injected = false,
    attempt = 0,
    lastAttempt = -1000,
    token = nil,
    injectedAt = nil,
    lastConfirmPoll = -1000,
    confirmDone = false,
}

local function newToken()
    missionCounter = missionCounter + 1
    return string.format("%d-%d", os.time(), missionCounter)
end

-- Picks a Lua long-string delimiter that does not appear in the payload.
local function makeLongString(s)
    for n = 0, 20 do
        local eq = string.rep("=", n)
        local closeToken = "]" .. eq .. "]"
        if not string.find(s, closeToken, 1, true) then
            return "[" .. eq .. "[" .. s .. "]" .. eq .. "]"
        end
    end
    return nil
end

local function readJammer()
    local f, err = io.open(JAMMER_SCRIPT_PATH, "r")
    if not f then
        return nil, "Jammer file not found: " ..
            JAMMER_SCRIPT_PATH .. " | error=" .. tostring(err)
    end

    local code = f:read("*a")
    f:close()

    if type(code) ~= "string" or code == "" then
        return nil, "Jammer file is empty or could not be read."
    end

    return code
end

local function injectJammer()
    if state.injected then
        return true
    end

    local now = os.clock()

    -- Avoids hammering the Mission Environment if something goes wrong.
    if now - state.lastAttempt < 2 then
        return false
    end

    state.lastAttempt = now
    state.attempt = state.attempt + 1

    if not state.token then
        state.token = newToken()
    end
    local tok = state.token

    local code, err = readJammer()
    if not code then
        log.write(
            "F15E_JAMMER_LOADER",
            log.ERROR,
            "Failed to read jammer file: " .. tostring(err)
        )
        return false
    end

    -- v1.30: hand the token to the jammer INSIDE its own code (it runs
    -- in a different Lua state than this dostring_in chunk). Prepended
    -- on the same line as the file's first line (a comment), so line
    -- numbers in error messages don't shift.
    code = "F15E_JAMMER_TOKEN = '" .. tok .. "'; " .. code

    local wrapped = makeLongString(code)
    if not wrapped then
        log.write(
            "F15E_JAMMER_LOADER",
            log.ERROR,
            "Could not create a safe delimiter for the script."
        )
        return false
    end

    -- IMPORTANT:
    -- a_do_script() must run inside the Mission Environment.
    -- The jammer code is sent over as a single string.
    -- v1.29: per-mission token guard + a status string as the return
    -- value (net.dostring_in hands it back to us as "result").
    local injectCode =
        "local prevTok = tostring(rawget(_G, 'F15E_JAMMER_TOKEN')); " ..
        "local prevLegacy = tostring(rawget(_G, 'F15E_JAMMER_LOADED')); " ..
        "if rawget(_G, 'F15E_JAMMER_TOKEN') == '" .. tok .. "' then " ..
            "return 'SKIPPED: already injected for this mission (token " .. tok .. ")' " ..
        "end " ..
        "_G.F15E_JAMMER_TOKEN = '" .. tok .. "'; " ..
        "local ok_, err_ = pcall(a_do_script, " .. wrapped .. "); " ..
        "if not ok_ then " ..
            "_G.F15E_JAMMER_TOKEN = nil; " ..
            "env.info('F15E_JAMMER: error during a_do_script: ' .. tostring(err_)); " ..
            "return 'ERROR: ' .. tostring(err_) " ..
        "end " ..
        "return 'INJECTED token=" .. tok .. " (previous token=' .. prevTok .. ', legacy guard=' .. prevLegacy .. ')'"

    local ok, result = pcall(function()
        return net.dostring_in("mission", injectCode)
    end)

    if not ok then
        log.write(
            "F15E_JAMMER_LOADER",
            log.ERROR,
            "net.dostring_in failed: " .. tostring(result)
        )
        return false
    end

    log.write(
        "F15E_JAMMER_LOADER",
        log.INFO,
        "F15E_JAMMER payload sent to the Mission Environment. attempt=" ..
            tostring(state.attempt) ..
            " return=" .. tostring(result)
    )

    state.injected = true
    state.injectedAt = os.clock()
    return true
end

-- v1.29/v1.30: looks for the heartbeat the jammer's main loop
-- publishes (F15E_JAMMER_HEARTBEAT = "<token>@<mission time>") in the
-- mission scripting environment ("server" state), with "mission" as a
-- fallback. Logs once: CONFIRMED, a WARNING (the scripting environment
-- answered but has no heartbeat for this mission), or an INFO saying
-- the check wasn't possible. Diagnostic only - never re-injects.
local HB_PROBE = "return tostring(rawget(_G, 'F15E_JAMMER_HEARTBEAT'))"

local function probe(stateName)
    local ok, res = pcall(function() return net.dostring_in(stateName, HB_PROBE) end)
    if not ok then return nil, "<error: " .. tostring(res) .. ">" end
    return tostring(res), nil
end

local function confirmJammer()
    if state.confirmDone or not state.injected or not state.injectedAt then
        return
    end

    local now = os.clock()
    if now - state.lastConfirmPoll < CONFIRM_POLL_SEC then
        return
    end
    state.lastConfirmPoll = now

    local want = state.token .. "@"
    local srv, srvErr = probe("server")
    local mis, misErr = probe("mission")

    -- v1.31: 3rd proof - the mission user flag set by the jammer at
    -- load (user flags are shared by DCS's Lua states). Flags start
    -- at 0 in every new mission, so 1 means THIS mission's jammer.
    local okF, flag = pcall(function()
        return net.dostring_in("server", "return tostring(trigger.misc.getUserFlag('F15E_JAMMER_HB'))")
    end)
    flag = okF and tostring(flag) or nil
    if flag == "1" then
        state.confirmDone = true
        log.write(
            "F15E_JAMMER_LOADER",
            log.INFO,
            "CONFIRMED: jammer is running in this mission (flag F15E_JAMMER_HB=1; heartbeat server=" ..
                tostring(srv or srvErr) .. ", mission=" .. tostring(mis or misErr) .. ")"
        )
        return
    end

    for _, pair in ipairs({{"server", srv}, {"mission", mis}}) do
        if pair[2] and string.find(pair[2], want, 1, true) == 1 then
            state.confirmDone = true
            log.write(
                "F15E_JAMMER_LOADER",
                log.INFO,
                "CONFIRMED: jammer is running in this mission (heartbeat=" .. pair[2] ..
                    ", read from '" .. pair[1] .. "' state)"
            )
            return
        end
    end

    if now - state.injectedAt >= CONFIRM_TIMEOUT_SEC then
        state.confirmDone = true
        local detail = "server=" .. tostring(srv or srvErr) .. ", mission=" .. tostring(mis or misErr) ..
            ", flag=" .. tostring(flag)
        -- "server" answered with something real (a string, even "nil")
        -- but not our heartbeat -> the jammer is genuinely not running.
        if srv and srv ~= "" then
            log.write(
                "F15E_JAMMER_LOADER",
                log.WARNING,
                "WARNING: no heartbeat from the jammer " .. tostring(CONFIRM_TIMEOUT_SEC) ..
                    "s after injection (expected token " .. tostring(state.token) ..
                    "; " .. detail .. "). The jammer is probably NOT running - " ..
                    "use the DO SCRIPT FILE fallback described in the README."
            )
        else
            log.write(
                "F15E_JAMMER_LOADER",
                log.INFO,
                "Could not verify the jammer via heartbeat (" .. detail .. "). " ..
                    "Check above for 'F15E_JAMMER: ... script loaded ... (token " ..
                    tostring(state.token) .. ")' - if present, the jammer IS running."
            )
        end
    end
end

local callbacks = {}

function callbacks.onMissionLoadBegin()
    state.missionLoaded = false
    state.simStarted = false
    state.injected = false
    state.attempt = 0
    state.lastAttempt = -1000
    state.token = newToken()   -- v1.29: fresh guard for every mission
    state.injectedAt = nil
    state.lastConfirmPoll = -1000
    state.confirmDone = false

    log.write(
        "F15E_JAMMER_LOADER",
        log.INFO,
        "onMissionLoadBegin - preparing autoload (token " .. state.token .. ")"
    )
end

function callbacks.onMissionLoadEnd()
    state.missionLoaded = true

    log.write(
        "F15E_JAMMER_LOADER",
        log.INFO,
        "onMissionLoadEnd - mission loaded; waiting for simulation frame"
    )
end

function callbacks.onSimulationStart()
    state.simStarted = true

    log.write(
        "F15E_JAMMER_LOADER",
        log.INFO,
        "onSimulationStart - ready to inject"
    )
end

function callbacks.onSimulationFrame()
    if not state.missionLoaded then
        return
    end

    if not state.simStarted then
        -- Some versions/flows may not fire in exactly the expected
        -- order; the frame itself already confirms the simulation is
        -- active.
        state.simStarted = true
    end

    if not state.injected then
        injectJammer()
    else
        confirmJammer()
    end
end

function callbacks.onSimulationStop()
    state.missionLoaded = false
    state.simStarted = false
    state.injected = false
    state.injectedAt = nil
    state.confirmDone = false

    log.write(
        "F15E_JAMMER_LOADER",
        log.INFO,
        "onSimulationStop - autoloader state reset"
    )
end

local ok, err = pcall(function()
    DCS.setUserCallbacks(callbacks)
end)

if ok then
    log.write(
        "F15E_JAMMER_LOADER",
        log.INFO,
        "F15E_Jammer_AutoLoader v1.31 loaded successfully"
    )
else
    log.write(
        "F15E_JAMMER_LOADER",
        log.ERROR,
        "DCS.setUserCallbacks failed: " .. tostring(err)
    )
end
