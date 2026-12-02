F-15E AUTO JAMMER - MOD (Scripts + Hooks)                         v1.33
=========================================================================

An automatic electronic-warfare (EW) suite for the RAZBAM F-15E Suite 4+
in DCS World. Fully automatic by default - no menu to open, no button
to press - with optional control from the real TEWS cockpit switches.

CONTENTS
  1. What it does
  2. Installation
  3. Confirming it works
  4. Using it in flight
  5. Multiplayer
  6. Settings you can change
  7. Limitations (read this)
  8. Troubleshooting
  9. Uninstalling
 10. Version history


1. WHAT IT DOES
-------------------------------------------------------------------------
Three jamming "sets" (programs) run at the same time:

  SET 1 - OFFENSIVE  Suppresses enemy SEARCH radars (SAM SR) and enemy
                     aircraft in range. Broad, weak, low heat cost.
  SET 2 - SPOT       Focuses on the single highest-priority threat.
                     Enemy aircraft always beat SAMs; among SAMs, the
                     closer and more dangerous one wins. Stronger,
                     moderate heat cost.
  SET 3 - DEFENSIVE  Chance to defeat RADAR-guided missiles fired at you
                     (active/semi-active radar and radio-command SAMs).
                     IR missiles (AIM-9, R-73, R-60, R-27ET, MANPADS...)
                     are never affected. Fast heat cost.

Range: about 37 NM, with a burn-through curve - below 22 NM the jamming
gets progressively weaker, as in real life.

THERMAL MANAGEMENT: one 0-100% heat gauge shared by the three sets.
  80%  -> LOW POWER (weaker, shorter range)
  100% -> OVERHEAT: the whole system shuts down for 90 s.
It cools down whenever no set is active.

WINGMAN EW (F10 -> Other -> "Wingman EW"): your AI F-15E wingmen use
DCS's own native jammer ("Music") and can have their radar silenced
("Radar"). The menu shows the ACTION available (e.g. "Music Off" while
Music is on). Defaults: Music ON, Radar OFF. With Music ON, wingmen also
get a missile-defense roll of their own.

EW STATUS (F10 -> Other -> "EW Status"): an on-demand snapshot - heat,
thermal state, range, each set's mode and activity, the Spot target
with live range, tracked missiles and the wingmen's state.


2. INSTALLATION
-------------------------------------------------------------------------
All paths below are inside "Saved Games\DCS\" (or "DCS.openbeta").

STEP 1 - Jammer + loader (REQUIRED)
  Close DCS, then copy from this package:
      Scripts\F15E_Auto_Jammer.lua
          -> Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua
      Scripts\Hooks\F15E_Jammer_AutoLoader.lua
          -> Saved Games\DCS\Scripts\Hooks\F15E_Jammer_AutoLoader.lua
  That's all that is needed for a fully automatic jammer (all sets in
  AUTO). Fly any mission with the F-15E.

STEP 2 - Cockpit switch control (OPTIONAL)
  a) Copy Scripts\F15E_Jammer_Switches_Export.lua
         -> Saved Games\DCS\Scripts\F15E_Jammer_Switches_Export.lua

  b) Add this block to YOUR Export.lua (Saved Games\DCS\Scripts\
     Export.lua). If it already has other blocks (Tacview, etc.), add
     this one alongside them - don't delete anything:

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

     Copy it from a text editor, never from text pasted out of a chat or
     log window (that broke a whole Export.lua during development).

  c) Allow file access for mission scripts. In the GAME INSTALL folder
     (not Saved Games):
         <DCS install>\Scripts\MissionScripting.lua
     put "--" in front of ONLY these two lines:
         --sanitizeModule('io')
         --sanitizeModule('lfs')
     Leave 'os', 'require', 'loadlib' and 'package' as they are.

     !! EVERY DCS UPDATE RESTORES THIS FILE - redo step (c) after each
        update. The jammer keeps working without it (all sets AUTO);
        only the switches are lost.
     !! SECURITY: with io/lfs unblocked, any mission you load can read
        and write files on your PC. Fly only missions you trust.


3. CONFIRMING IT WORKS
-------------------------------------------------------------------------
Open Saved Games\DCS\Logs\dcs.log. For EVERY mission you must see these
two lines with the SAME token:

    F15E_JAMMER: v1.33 script loaded ... (token 1796188648-1) ...
    F15E_JAMMER_LOADER: ... return=INJECTED token=1796188648-1 ...

and, once you are in the cockpit:

    F15E_JAMMER: F-15E player detected: <your name> ...

Cockpit switches (step 2): look for
    F15E_JAMMER: SWITCH_STATE_FILE resolved to C:\...\F15E_Jammer_Switches_state.txt
"resolved to nil" means step 2(c) is missing or was undone by an update.

Useful lines while flying (for tuning/feedback):
    F15E_JAMMER: weapon 'R-77' guidance=3 -> JAMMABLE        (once per type)
    F15E_JAMMER: <you> Set 3 - missile ... roll=0.31 chance=0.50 -> ...
    F15E_JAMMER: wingman F15E - missile ... roll=0.12 chance=0.35 -> ...


4. USING IT IN FLIGHT
-------------------------------------------------------------------------
TEWS PANEL (Right Console) - only with step 2 installed:
    ICS ON/OFF      Master. OFF = all three sets off (no heat).
    SET 1/2/3       AUTO (switch DOWN) = the set runs automatically.
    MAN/AUTO        MAN  (switch UP)   = the set stays silent until CMD.

CMD BUTTON (stick chaff/flare, pilot OR WSO) wakes up sets in MAN:
    Set 1 and Set 3 - active for 60 s
    Set 2           - active while it keeps a target (no fixed timer)
Messages show "(MANUAL)" when a set was woken up by CMD.
If chaff AND flare both reach zero, MAN sets behave like AUTO until you
rearm (there is no other way left to signal the jammer).

ON-SCREEN MESSAGES (pilot and WSO): one line when each set turns ON or
OFF, the Spot target's name, LOW POWER / OVERHEAT, wingman missile
warnings. Turn them off with STATUS_MESSAGES_MODE = "OFF" (section 6).
"EW Status" in F10 works either way.


5. MULTIPLAYER
-------------------------------------------------------------------------
- Every human F-15E gets its OWN jammer: own heat, sets, Spot target,
  missile defense and "EW Status".
- Every flight (group) with a human F-15E gets its OWN "Wingman EW"
  menu, controlling only that flight's AI wingmen. Two humans in the
  SAME flight share that flight's menu (DCS F10 menus are per group) -
  coordinate on the radio.
- If two or more humans share a flight, messages start with the
  player's name ("Bravo: EW: SPOT JAMMING ON - ...").
- Cockpit switches and CMD only work for the player HOSTING the
  mission: Export.lua writes the switch file on each player's own PC
  and only the host's file is visible to the mission. Everyone else
  runs all sets in AUTO ("EW Status": "Switches: host only in
  multiplayer"). On a dedicated server, nobody has switch control.
  This is a DCS limitation.
- Install on the HOST (the machine running the mission). Clients don't
  need the mod for the jammer itself.


6. SETTINGS YOU CAN CHANGE
-------------------------------------------------------------------------
Near the top of Scripts\F15E_Auto_Jammer.lua (save, then reload the
mission):

  STATUS_MESSAGES_MODE              "ON" / "OFF"   on-screen messages
  F15_RANGE_SCALE                   0.75           jamming range scale
  BURN_THROUGH_RANGE_NM             22             burn-through starts
  MISSILE_DISRUPT_RANGE_NM          10             your Set 3 range
  MISSILE_DISRUPT_CHANCE            0.50           your Set 3 chance
  WINGMAN_MISSILE_DISRUPT_RANGE_NM  10             wingman defense range
  WINGMAN_MISSILE_DISRUPT_CHANCE    0.35           wingman defense chance
  HEAT_RATE_OFFENSIVE/SPOTON/DEFENSIVE             heat per set (%/s)
  HEAT_LOCKOUT_SEC                  90             overheat lockout
  WINGMAN_ECM_TYPES                 {"F-15ESE"}    wingman types with a
                                                   real jammer
  WINGMAN_ECM_SCOPE                 "GROUP"        or "COALITION"
  AIR_ROE_RESTORE_VALUE             OPEN_FIRE_WEAPON_FREE
                                    what jammed enemy fighters return to


7. LIMITATIONS (READ THIS)
-------------------------------------------------------------------------
- Sets 1 and 2 only affect AI. Their "jamming" is a scripted effect
  (the AI target holds fire for a few seconds). Human pilots and
  Combined Arms operators are not affected - DCS gives scripts no way
  to touch a human's radar.
- Against humans, what works is: your Set 3 (it acts on the MISSILE,
  whoever fired it), your wingmen's native "Music" (real DCS ECM), and
  your own F-15E's native jammer, if the module implements it.
- Set 3 and the wingman defense REMOVE a missile on a successful roll -
  a game abstraction of a missile losing track, not a physical model.
- A failed roll means the missile is yours to defeat: notch, chaff,
  terrain.


8. TROUBLESHOOTING
-------------------------------------------------------------------------
"script loaded" line missing / "return=SKIPPED" / "return=ERROR":
  The auto-loader didn't start the jammer. Guaranteed fallback:
    Mission Editor -> Triggers -> new trigger "4 MISSION START",
    action "DO SCRIPT FILE" -> Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua
    -> save the mission. Behavior is identical.

Switches do nothing:
  - dcs.log "SWITCH_STATE_FILE resolved to nil" -> redo step 2(c).
  - No "F15E_JMR_SW_EXPORT: ... started" line -> step 2(a)/(b).
  - Multiplayer client -> expected, see section 5.

"player found in a non-eligible aircraft typeName=..." in dcs.log:
  A DCS update renamed the F-15E. Send that line to the author.


9. UNINSTALLING
-------------------------------------------------------------------------
Delete:
    Saved Games\DCS\Scripts\F15E_Auto_Jammer.lua
    Saved Games\DCS\Scripts\Hooks\F15E_Jammer_AutoLoader.lua
    Saved Games\DCS\Scripts\F15E_Jammer_Switches_Export.lua   (if installed)
    Saved Games\DCS\Scripts\F15E_Jammer_Switches_state.txt    (if present)
Remove the F15E_JAMMER_SWITCHES block from your Export.lua, and restore
the two MissionScripting.lua lines (or just let the next DCS update do it).


10. VERSION HISTORY
-------------------------------------------------------------------------
Full technical changelog: top of Scripts\F15E_Auto_Jammer.lua and of
Scripts\Hooks\F15E_Jammer_AutoLoader.lua. Intermediate packages
v1.23-v1.32 are kept in the "F15E_Auto_Jammer_archive" folder.

v1.33  Balancing: wingman defense chance 0.50 -> 0.35 (it stacks on top
       of DCS's native ECM); your own Set 3 rolls are now logged.
v1.29-v1.32  Fixed the jammer silently not starting on the 2nd mission
       of a DCS session (loader guard survived between missions).
v1.27-v1.28  Multiplayer: own jammer per human F-15E; own "Wingman EW"
       per flight.
v1.26  F10 items cleaned up on slot change / death (no orphans or
       duplicates).
v1.25  F10 "EW Status" report.
v1.24  Separate settings for the wingman missile defense.
v1.23  Fixes: jammed enemy fighters no longer turn passive; overlapping
       pulses no longer cut holds short; IR missiles no longer "jammed".
v1.22 and earlier: see the script changelog (Sets 1/2/3, thermal
       system, TEWS switches, CMD trigger, native wingman ECM...).
