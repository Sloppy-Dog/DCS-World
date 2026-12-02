F-15E AUTO JAMMER - MOD (Scripts + Hooks)
=========================================================================

WHAT'S NEW IN v1.31 - REPLACE BOTH FILES (jammer AND Hooks loader)
------------------------------------------------------------------------
- Really removes the false "WARNING: no heartbeat" (v1.30 still showed
  it when you stayed in the briefing/pause screen for more than 20 s:
  mission time doesn't run there, so the jammer's main loop hadn't
  ticked yet). The jammer now reports in the moment it loads. Expected:
      F15E_JAMMER: v1.31 script loaded ... (token ...)
      F15E_JAMMER_LOADER: CONFIRMED: jammer is running in this mission

WHAT'S NEW IN v1.30 - REPLACE BOTH FILES (jammer AND Hooks loader)
------------------------------------------------------------------------
- Removes a FALSE "WARNING: no heartbeat from the jammer" that v1.29
  logged even though the jammer was running normally. The log now
  shows the real per-mission token in the jammer's own line, e.g.:
      F15E_JAMMER: v1.30 script loaded ... (token 1796184438-2)
      F15E_JAMMER_LOADER: CONFIRMED: jammer is running in this mission
  If DCS doesn't allow the check, you'll see an INFO line "Could not
  verify the jammer via heartbeat" instead - then the "script loaded
  ... (token ...)" line above it is the proof that it is running.

WHAT'S NEW IN v1.29 - REPLACE BOTH FILES (jammer AND Hooks loader)
------------------------------------------------------------------------
- Fixed the jammer silently NOT starting on the 2nd mission of a DCS
  session (e.g. flying a mission again from the Mission Editor without
  restarting DCS). Replace:
      Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua
      Saved Games\DCS\Scripts\Hooks\F15E_Jammer_AutoLoader.lua
- dcs.log now says clearly whether the jammer really started:
      F15E_JAMMER_LOADER: ... return=INJECTED token=...
      F15E_JAMMER_LOADER: CONFIRMED: jammer is running in this mission
  If instead you see "WARNING: no heartbeat from the jammer", use the
  DO SCRIPT FILE fallback described below.

WHAT'S NEW IN v1.28 (same install, just replace the file)
------------------------------------------------------------------------
- Multiplayer: every flight (group) with a human F-15E now has its OWN
  "Wingman EW" menu (F10 -> Other), controlling only that flight's AI
  wingmen - Music (ECM) and Radar, plus the wingman missile defense.
  One flight turning Music OFF doesn't affect any other flight.
- Two humans in the SAME flight (e.g. a 4-ship with lead + element
  lead) share that flight's menu - DCS creates F10 menus per group.
  Coordinate on the radio before toggling.
- A flight's Music/Radar choice is remembered if its players leave and
  come back to the same slot group.

WHAT'S NEW IN v1.27 (same install, just replace the file)
------------------------------------------------------------------------
- Multiplayer: EVERY human F-15E now gets its own jammer, with its own
  heat, sets, Spot target, missile defense and status (before, only the
  first F-15E player found was served). Single player is unchanged.
- If two or more human F-15Es are in the same flight, status messages
  start with the player's name ("Bravo: EW: SPOT JAMMING ON - ...") and
  "EW Status" shows one block per aircraft.
- Cockpit switches (TEWS panel) and the CMD trigger only work for the
  player HOSTING the mission - Export.lua writes the switch file on each
  player's own PC, and only the host's file is visible to the mission.
  This is a DCS limitation. Everyone else runs all sets in AUTO, and
  their "EW Status" shows: "Switches: host only in multiplayer".
- On a dedicated server nobody has cockpit switch control (all AUTO).

WHAT'S NEW IN v1.26 (same install, just replace the file)
------------------------------------------------------------------------
- F10 items ("Wingman EW" and "EW Status") are now removed from your
  previous slot's group when you change slot, and removed when you die,
  eject or leave the slot - then rebuilt automatically when you're back
  in an F-15E. No more orphaned items another player could use, and no
  more duplicated entries with out-of-date labels after returning to
  your original slot. dcs.log shows each removal, e.g.:
      F15E_JAMMER: 'Wingman EW' F10 menu removed from groupId=10
      (group changed to 30)

WHAT'S NEW IN v1.25 (same install, just replace the file)
------------------------------------------------------------------------
- New F10 -> Other -> "EW Status" item. Shows a one-time snapshot
  (12 s on screen) of the whole system, e.g.:
      EW STATUS
      ICS ON | Heat 38% NORMAL | Range 37 NM
      SET 1 OFFENSIVE  MAN  - ACTIVE (armed 58s)
      SET 2 SPOT       AUTO - ON Su-27 (AIR, tier 3, 15 NM)
      SET 3 DEFENSIVE  MAN  - armed 58s
      Wingmen: 1 | Music ON | Radar OFF
  It only appears when requested, so it also works with
  STATUS_MESSAGES_MODE = "OFF". If the cockpit switch data from
  Export.lua isn't arriving, an extra "Switches: ..." line says so.

WHAT'S NEW IN v1.24 (same install, just replace the file)
------------------------------------------------------------------------
- AI wingmen's missile defense now has its OWN settings, separate from
  your own Set 3. Near the top of F15E_Auto_Jammer.lua:
      WINGMAN_MISSILE_DISRUPT_RANGE_NM  = 10    -- from the wingman
      WINGMAN_MISSILE_DISRUPT_CHANCE    = 0.50  -- 0.0 to 1.0
      WINGMAN_MISSILE_DISRUPT_DELAY_MAX = 5.0   -- seconds
  Defaults equal the player's values (no behavior change until edited).
- dcs.log now records every wingman defense roll, e.g.:
      F15E_JAMMER: wingman F-15ESE - missile 'R-77' at 9.8 NM:
      roll=0.31 chance=0.50 -> DISRUPT scheduled

WHAT'S NEW IN v1.23 (bug fixes - same install, just replace the file)
------------------------------------------------------------------------
- Enemy fighters no longer turn passive after being jammed: their ROE
  is now restored to "Open Fire, Weapon Free" (configurable at the top
  of F15E_Auto_Jammer.lua: AIR_ROE_RESTORE_VALUE).
- Overlapping jamming pulses on the same target no longer cut a hold
  short - each unit now has a single "held until" time.
- Set 3 (and wingman missile defense) now only acts against
  RADAR-dependent missiles (active/semi-active radar and radio-command
  SAMs), using the game's own guidance data. IR missiles (R-60, R-27ET,
  Magic, Igla, Stinger, etc.) are no longer "jammed". dcs.log shows
  one line per missile type seen, e.g.:
      F15E_JAMMER: weapon 'R-77' guidance=3 -> JAMMABLE
      F15E_JAMMER: weapon 'R-27ET' guidance=2 -> ignored

INSTALLATION
------------
1. Close DCS World.
2. Copy the "Scripts" folder from this package into:
       Saved Games\DCS\
   (or "Saved Games\DCS.openbeta\", depending on your install)

   Expected result after copying:
       Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua
       Saved Games\DCS\Scripts\Hooks\F15E_Jammer_AutoLoader.lua

   If a "Scripts" folder already exists, just add these two files
   inside it (no need to delete anything already there).

3. Start DCS normally and fly any mission with the F-15ESE.
   The jammer activates on its own - no menu, no toggle - automatic
   from the moment the mission loads.

HOW TO CONFIRM IT INSTALLED CORRECTLY
----------------------------------------
IMPORTANT: the log line "F15E_JAMMER_LOADER: ...payload sent..." only
confirms that the net.dostring_in CALL did not error out - it does
NOT confirm the jammer actually started running inside the mission.

The real proof is these TWO lines, coming from INSIDE
F15E_Auto_Jammer.lua itself (look for "F15E_JAMMER:" without
"_LOADER"):
    F15E_JAMMER: script loaded in the mission environment, ...
    F15E_JAMMER: F-15E player detected (groupId=...) - ...

If both lines show up, the jammer is really running. If only the
"_LOADER" log appears and these two never show up, use the fallback
below.

IF SOMETHING FAILS (guaranteed fallback)
-------------------------------------------
We've stress-tested this auto-load method a lot and it has shown some
instability on certain setups (silent failure, or a "trigger nil"
error). If "F15E_JAMMER: script loaded..." never shows up in the log,
use the manual method, which has worked without exception in every
test so far:
  1. Open the mission in the Mission Editor.
  2. Go to Triggers > add a trigger (e.g. type "4 MISSION START"),
     action "DO SCRIPT FILE", pointing to
     Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua.
  3. Save the mission.
The jammer's behavior itself is identical either way - only HOW it
gets loaded changes.

STATUS MESSAGES (ON/OFF on screen)
-------------------------------------
Controlled directly in the F15E_Auto_Jammer.lua file, near the top:

    local STATUS_MESSAGES_MODE = "ON"  -- "ON" or "OFF"

Defaults to "ON" during the beta phase. To disable, change it to
"OFF", save the file, and reload the mission (or restart DCS). There
is no F10 menu for this anymore - just that one line in the script.

COCKPIT SWITCH CONTROL (TEWS panel - Right Console)
--------------------------------------------------------
The jammer can now be controlled by the physical TEWS panel switches:
ICS ON/OFF (master) + SET 1/2/3 MAN/AUTO. Each set only operates when
its switch is in AUTO and the master is ON. In MAN/OFF, the
corresponding set is fully stopped (no heat cost, no suppression at
all).

To enable this, besides the usual two files, you need to:

1. Copy Scripts\F15E_Jammer_Switches_Export.lua (from this package) to
   Saved Games\DCS\Scripts\F15E_Jammer_Switches_Export.lua

2. Add this block to YOUR OWN Export.lua
   (Saved Games\DCS\Scripts\Export.lua) - if you already have similar
   blocks (Tacview, ModernF15E, etc.), just add this one alongside
   them, without deleting the others:

    --[[ F15E_JAMMER_SWITCHES BEGIN EXPORT BLOCK ]]
    do
        local lfs_status, lfs_mod = pcall(require, 'lfs')
        if lfs_status and lfs_mod and type(lfs_mod.writedir) == "function" then
            local exportPath = lfs_mod.writedir() .. [[Scripts\F15E_Jammer_Switches_Export.lua]]
            local export_status, err = pcall(dofile, exportPath)
            if not export_status then
                log.write("F15E_JMR_SW_EXPORT", log.ERROR, "Failed to execute F15E_Jammer_Switches_Export.lua: " .. tostring(err))
            end
        else
            log.write("F15E_JMR_SW_EXPORT", log.ERROR, "Failed to load LuaFileSystem or invalid lfs.writedir()")
        end
    end
    --[[ F15E_JAMMER_SWITCHES END EXPORT BLOCK ]]

IMPORTANT: copy this block from an actual file (text editor), never
from example text pasted directly out of chat/log output - pasting
log output by mistake breaks the whole file (this actually happened
during this mod's development).

How to confirm it's working: open dcs.log and look for
"F15E_JMR_SW_EXPORT: F15E_Jammer_Switches_Export.lua started". The
state file lives at
Saved Games\DCS\Scripts\F15E_Jammer_Switches_state.txt - its content
should change (e.g. from "1,0,0,0" to "1,1,0,0") as you move the TEWS
panel switches in flight.

If you don't install this part, the jammer keeps working exactly as
before (everything always on, automatic) - this is an optional,
backward-compatible feature.

REQUIRED FOR THE COCKPIT SWITCHES: MissionScripting.lua
-----------------------------------------------------------
The mission-side jammer reads the switch state file, which needs 'io'
and 'lfs' in the mission environment. DCS blocks them by default in
the GAME INSTALL folder (not Saved Games):
    <DCS install>\Scripts\MissionScripting.lua
Comment out ONLY these two lines (add -- in front):
    --sanitizeModule('io')
    --sanitizeModule('lfs')
Leave 'os', 'require', 'loadlib' and 'package' as they are.

IMPORTANT: every DCS update RESTORES this file - redo the edit after
each update. Symptom when it was restored: dcs.log shows
    F15E_JAMMER: SWITCH_STATE_FILE resolved to nil
and "EW Status" shows "Switches: N/A (io/lfs sanitized) - all AUTO".
The jammer still works (all sets AUTO) - only the switches are lost.

SECURITY NOTE: with io/lfs unblocked, any mission you load can read
and write files on your PC. Only fly missions from sources you trust.

MANUAL TRIGGER IN MAN (CMD chaff/flare button)
--------------------------------------------------
If a set is in MAN, it stays idle until the crew (pilot OR WSO)
presses CMD (the stick's chaff/flare button, up or down). This lets
you stay in emission silence while still having reactive self-defense
when you actually need it.

Duration after triggering:
    Set 1 (Offensive) - 60 seconds
    Set 2 (Spot-on)   - for as long as the "lock" lasts (drops off
                         once the priority threat is gone, no fixed
                         timer)
    Set 3 (Defensive) - 60 seconds

Status messages append "(MANUAL)" when the trigger came from CMD, to
tell it apart from AUTO during testing.

This uses the SAME F15E_Jammer_Switches_Export.lua (already includes
LoGetSnares()-based detection - remaining chaff/flare count) - no
additional install step beyond what's already described above.

EDGE CASE: no chaff/flare left (count at zero)
--------------------------------------------------------
If chaff AND flare both reach zero, there's no more "count drop" left
to detect the CMD press. In that case, sets in MAN become
continuously available (as if in AUTO) for as long as that condition
lasts - the crew has no other way to signal us, and blocking their
self-defense would be worse than defaulting to available. Returns to
normal behavior as soon as chaff or flare is rearmed/restocked.

UNINSTALLING
------------
Delete these files:
    Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua
    Saved Games\DCS\Scripts\Hooks\F15E_Jammer_AutoLoader.lua
    Saved Games\DCS\Scripts\F15E_Jammer_Switches_Export.lua (if installed)
    Saved Games\DCS\Scripts\F15E_Jammer_Switches_state.txt (if present)
And remove the F15E_JAMMER_SWITCHES block from your Export.lua, if added.
