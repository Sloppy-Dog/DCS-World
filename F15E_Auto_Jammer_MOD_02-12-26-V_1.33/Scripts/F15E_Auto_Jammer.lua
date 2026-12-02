-- ============================================================
-- F15E_Auto_Jammer.lua
-- VERSION: v1.33 (EN)
-- ============================================================
-- CHANGELOG:
--   v1.33 - Balancing pass after the first real test with an AI
--          wingman: 98 missiles rolled against it, 51 disrupted (52%,
--          matching the 0.50 setting), and it survived ~5 min under a
--          very dense SAM barrage. Since that wingman ALSO runs DCS's
--          native ECM (Music ON), the scripted roll stacks on top of
--          a real jammer: WINGMAN_MISSILE_DISRUPT_CHANCE lowered from
--          0.50 to 0.35. The player's own Set 3 now logs every roll
--          unconditionally ("<player> Set 3 - missile ... roll=...
--          chance=... -> DISRUPT scheduled / failed"), same format as
--          the wingman log, so both rates can be compared in dcs.log.
--          Same test confirmed TELE (radio-command) guidance must stay
--          jammable: DCS reports Tunguska 9M311 and Pantsir 57E6 as
--          guidance=8.
--   v1.32 - Removed the heartbeat global and the F15E_JAMMER_HB user
--          flag (v1.29-v1.31): the AutoLoader can't read them in single
--          player (see the loader's v1.32 changelog), so they only
--          produced false warnings. Kept: the per-mission token
--          (MY_TOKEN) and the "superseded by a newer copy" self-stop.
--   v1.31 - Heartbeat is now published the moment this script LOADS
--          ("<token>@loaded"), not only from the main loop. A real
--          v1.30 dcs.log showed why: the main loop runs on MISSION
--          time, which stays frozen while the player sits in the
--          briefing / pause screen (first loop came 14 s and, in a 2nd
--          mission, 13 MINUTES after injection), while the loader gave
--          up after 20 s of REAL time -> false "no heartbeat" WARNING.
--          Also sets the mission user flag F15E_JAMMER_HB = 1 at load
--          (flags are shared between DCS's Lua states), as a second
--          way for the loader to confirm.
--   v1.30 - No logic change here. The AutoLoader v1.30 now hands the
--          per-mission token to this script inside the injected code
--          (v1.29 set it in a different Lua state, so this script
--          logged "token manual" and its heartbeat was invisible to the
--          loader, causing a false "no heartbeat" WARNING). The "script
--          loaded" line should now show the real token.
--   v1.29 - Loader reliability (see F15E_Jammer_AutoLoader.lua v1.29).
--          A real dcs.log showed the jammer silently NOT starting on
--          the 2nd mission of a DCS session: the loader's old boolean
--          guard (_G.F15E_JAMMER_LOADED) survived from the previous
--          mission and blocked the injection. The loader now uses a
--          per-mission token; this script remembers it (MY_TOKEN),
--          publishes _G.F15E_JAMMER_HEARTBEAT = "<token>@<time>" every
--          tick so the loader can log "CONFIRMED running", and stops
--          itself if a newer token appears (never two copies). The
--          "script loaded" log line now shows the version and token.
--   v1.28 - Multi-player support, step E2: Wingman EW is now PER FLIGHT
--          (group). Every group with at least one human F-15E gets its
--          own "Wingman EW" F10 submenu and its own Music/Radar state,
--          controlling only that flight's AI wingmen (S.flights, see
--          syncFlights()). Before, it followed a single "primary"
--          player and other flights' AI wingmen got neither ECM nor
--          missile defense. Wingman missile defense now follows the
--          Music toggle of the wingman's OWN flight, and its messages go
--          only to that flight. Each flight's Music/Radar choice is
--          remembered if its humans leave and come back to the same
--          group. Two humans in the same group share that group's menu
--          (DCS F10 menus are per group). COALITION scope: AI aircraft
--          outside any human F-15E flight are controlled by the flight
--          with the lowest groupId on that side (single owner per AI).
--          The "primary aircraft" concept (S.player/S.groupId) is gone.
--   v1.27 - Multi-player support, step E1: every human F-15E now has
--          its OWN jammer state (was: only the first F-15E player
--          found was served at all). Per-aircraft (S.aircraft[unitKey],
--          see newAircraftState()): heat/Low Power/overheat lockout,
--          Sets 1/2/3 state, Spot target, tracked missiles, cockpit
--          switches and MAN/CMD windows. A missile is matched to the
--          aircraft it targets. Status messages go to each aircraft's
--          group and are prefixed with the player's name when two or
--          more human F-15Es share a group. The F10 "EW Status" item
--          now exists in every group with a tracked F-15E, and shows
--          one block per aircraft (named when the group has several).
--          Cockpit switches: the Export.lua state file only exists on
--          the machine running the mission, so it is applied ONLY to
--          that machine's aircraft (findSwitchHost(): the single
--          tracked aircraft, or the one matching the host's player name
--          via net.get_player_info). Other players stay in AUTO - a DCS
--          limitation - and their "EW Status" says so. Enemy scans are
--          shared per coalition per tick (getScan()), so N players
--          don't cost N full scans. Wingman EW stays attached to one
--          "primary" aircraft (S.player/S.groupId) until step E2.
--          Single-player behavior verified identical to v1.26 in the
--          offline mock tests.
--   v1.26 - F10 menu cleanup on slot change / player loss. Before, the
--          "Wingman EW" submenu and the "EW Status" item were created
--          for each new group but never removed from the previous one:
--          (1) orphaned items stayed in the old group - in multiplayer,
--          whoever took that slot could toggle YOUR wingmen's
--          Music/Radar; (2) returning to the original slot created a
--          second copy, with the old copy's labels out of date (e.g.
--          "Music Off" while Music was already off). Now:
--          removeWingmanMenu()/removeStatusMenu() delete the items from
--          the group they were created for before rebuilding them on a
--          new group, and also when the tracked player is lost (death,
--          ejection, leaving the slot) - rebuilt automatically when an
--          F-15E player is detected again. Wingman submenu children are
--          now always added/removed on S.wingmanMenuGroupId (the group
--          that owns the submenu), not the current S.groupId.
--   v1.25 - Added an on-demand F10 -> Other -> "EW Status" item: shows
--          (for STATUS_REPORT_SEC) ICS master, heat % and thermal state
--          (NORMAL / LOW POWER / OVERHEAT with lockout countdown),
--          current jam range, each set's mode (AUTO/MAN) and activity
--          (Set 1 active/standby/armed countdown; Set 2 current target
--          with LIVE range; Set 3 number of tracked missiles), wingmen
--          count + Music/Radar state, and a warning if the cockpit
--          switch data isn't arriving from Export.lua. Works even with
--          STATUS_MESSAGES_MODE = "OFF" (it's only shown on request).
--          Created with the same once-per-group + explicit logging
--          pattern as the v1.21 Wingman EW menu.
--   v1.24 - Wingman missile defense now has its OWN tuning constants
--          (WINGMAN_MISSILE_DISRUPT_RANGE_NM / _CHANCE / _DELAY_MAX),
--          independent from the player's Set 3 (MISSILE_DISRUPT_*).
--          Defaults equal the player's values, so behavior is
--          unchanged until you edit them. scheduleMissileKill() now
--          takes an optional max-delay argument. Added an
--          unconditional dcs.log line per wingman roll (missile type,
--          range, roll, chance, result) to measure the real success
--          rate while tuning.
--   v1.23 - Three bug fixes found in code review:
--          (1) AIR ROE restore: after a suppression hold ended, enemy
--          aircraft were restored to AI.Option.Air ROE OPEN_FIRE -
--          which for AIRCRAFT means "engage only targets designated
--          in the tasking", silently turning e.g. a CAP flight
--          passive for the rest of the mission after its first jam.
--          Now restored to AIR_ROE_RESTORE_VALUE (default
--          OPEN_FIRE_WEAPON_FREE). Ground/naval keep OPEN_FIRE (which
--          is correct for AI.Option.Ground), now also configurable via
--          GROUND_ROE_RESTORE_VALUE.
--          (2) Overlapping holds: each pulse scheduled its own restore
--          timer, so an OLDER pulse's timer could re-open fire in the
--          middle of a NEWER, longer hold (scan every 4s vs. holds of
--          up to 8s, and Sets 1+2 can hit the same unit). Now each
--          unit keeps a single "held until" timestamp (S.holdUntil);
--          a restore timer only re-opens fire if no later hold has
--          extended it.
--          (3) Set 3 / wingman defense guidance filter: the old
--          name-based isRadarGuided() only excluded "AIM-9", "R-73"
--          and names containing "IR" - so R-60, R-27T/ET, Magic,
--          Python, Igla, Stinger, Mistral, etc. were treated as
--          radar-guided and could be "jammed" (destroyed). Now uses
--          the weapon's own descriptor (getDesc().guidance) - only
--          active/semi-active radar and command-guided (TELE, e.g.
--          SA-2/SA-3/SA-10 class) missiles qualify; see
--          JAMMABLE_GUIDANCE. Falls back to an expanded name list
--          only if the descriptor is unavailable. Logs each missile
--          type's guidance once (dcs.log) to help verify in testing.
--   v1.22 - Added Set 3-style missile disruption for AI wingmen
--          (WINGMAN_ECM_TYPES, same eligibility as the native EW
--          menu), as a reinforcement to the real ALQ-135's
--          self-protection - which degrades tracking but never
--          actually destroys an inbound missile. Deliberately
--          independent of the player's own heat/ICS system: no
--          thermal cost, no overheat lockout, gated only by
--          S.wingmenEcmOn ("Music" in the F10 Wingman EW menu).
--          Uses the same MISSILE_DISRUPT_RANGE_NM/CHANCE constants as
--          the player's Set 3. JammerEventHandler now also tracks
--          missiles fired at any currently known wingman (not just
--          the player) in a separate table
--          (S.wingmanTrackedMissiles), resolved by a new
--          runWingmanMissileDefense(), called independently from
--          mainLoop so it's unaffected by jamCycle's early returns
--          (overheat, ICS master off, etc.) - matching how the
--          native ECM_USING/RADAR_USING toggles already work for
--          wingmen.
--   v1.21 - The v1.20 F10 menu did not appear in-game, with no error
--          in dcs.log (script ran clean, player+wingman detection
--          both logged fine). Since there's no confirmed root cause
--          from the log alone, hardened the menu creation instead of
--          guessing blindly: the "Wingman EW" submenu is now created
--          EXPLICITLY via missionCommands.addSubMenuForGroup, and its
--          RETURNED path is reused for every add/remove afterward,
--          rather than a hand-built {"Wingman EW"} table passed to
--          addCommandForGroup (which has shown inconsistent submenu
--          auto-creation behavior in some DCS versions). All calls
--          now wrapped in safe() with explicit success/failure
--          logging ("'Wingman EW' F10 menu created for groupId=..."
--          or "FAILED to create...") so the next test's dcs.log will
--          say definitively whether creation succeeded, instead of
--          staying silent either way.
--   v1.20 - Wingman native EW is now player-controlled via the F10 ->
--          Other -> "Wingman EW" menu, Jane's F-15 style: two items,
--          "Radar On/Off" and "Music On/Off" (Music = ECM), each
--          showing the ACTION you can take - picking it flips the
--          state and the item's own label swaps to the opposite
--          action. Defaults: Radar OFF, Music ON. Replaces the
--          v1.19 behavior of forcing ECM_USING=ALWAYS_USE
--          automatically on every eligible AI wingman - now the
--          player decides, and wingmen's radar can be silenced too
--          (AI.Option.Air.id.RADAR_USING). A wingman detected after
--          a toggle has already been used picks up whatever the
--          player currently has selected, not a hardcoded default.
--   v1.19 - Added native ECM for AI wingmen (AI.Option.Air.id.
--          ECM_USING = ALWAYS_USE), confirmed in-game to produce a
--          real jamming effect against human radars - unlike Sets
--          1/2/3, which fake it via WEAPON_HOLD for the player's own
--          F-15E. Completely independent system: no thermal cost, no
--          range curve, no tie to the ICS cockpit switches - it's a
--          standing setting applied once per eligible AI wingman
--          (same group as the tracked player by default; never
--          applied to another human's aircraft). See
--          WINGMAN_ECM_ENABLED/SCOPE/TYPES below to configure.
--   v1.18 - Range scale raised from 60% to 75% of the EA-18G's
--          effective range (F15_RANGE_SCALE), and added a
--          burn-through curve for Sets 1 and 2: below
--          BURN_THROUGH_RANGE_NM (22 NM), target resistance now
--          increases progressively as range keeps dropping (up to
--          +0.50 at point-blank), instead of the previous flat
--          in-range/out-of-range cutoff. Rationale: at the old 60%
--          scale, max range (29.4 NM normal / 25 NM in Low Power)
--          sat almost on top of DCS's real self-protection jammer
--          burn-through range (~20-25 NM), leaving very little
--          margin for the jammer to matter against longer-range SAMs
--          (S-300-class engagement envelopes reach well past 29 NM)
--          before it was already close to the point real jamming
--          would fail anyway. The wider range restores that margin;
--          the new curve keeps close-range engagements realistically
--          harder to jam instead of relying on a hard range cutoff.
--          Set 3 (missile disruption) is unaffected - separate,
--          much shorter-range mechanic.
--   v1.0 - Base jammer: 3 sets (Offensive/Spot-on/Defensive), range
--          70% of the EA-18G, tier-based priority table, packaged
--          as a mod (Hook auto-load + DO SCRIPT FILE fallback).
--   v1.1 - Added 6 ON/OFF status messages (Offensive, Spot-on with
--          the threat name, Defensive) for beta testing.
--   v1.2 - Added an F10 > Other menu to toggle the status messages
--          on/off (proved unreliable in testing).
--   v1.3 - F10 menu removed; replaced by the manual
--          STATUS_MESSAGES_MODE ("ON"/"OFF") flag at the top of the
--          file.
--   v1.4 - Range reduced from 70% to 60% of the EA-18G, to reflect
--          the difference in electrical power budget dedicated to
--          EW between the two aircraft (see the comment on
--          F15_RANGE_SCALE, below). Effectiveness (success chance
--          of each set) remains at the original values.
--   v1.5 - Added an AIR domain (air threats - fighters/bombers) to
--          Sets 1 and 2, with ABSOLUTE priority over the SAM domain
--          (ground + naval, unified). Added naval SAM systems
--          (Kirov, Slava, Neustrashimy, Krivak, Grisha, Tarantul,
--          Project 22160/TorM2KM) and new ground types (1L13 EWR,
--          SON_9) to the priority table, extracted from a real test
--          mission (.miz) without needing to fly it. Suppression on
--          aircraft uses AI.Option.Air (analogous to the
--          AI.Option.Ground already used for SAMs).
--   v1.6 - Added the Chinese HQ-7 (mobile SHORAD, 3 units: LN_SP,
--          STR_SP, LN_P) and ZSU-23-4 Shilka (radar-guided AAA) to
--          the priority table, tier 1 - same short-range/older-
--          generation point-defense category as
--          CHAP_PantsirS1/2S6 Tunguska.
--   v1.7 - Added a priority table for BLUE units (Patriot, NASAMS,
--          Hawk, various EWRs, Ticonderoga, Arleigh Burke, Perry,
--          Western fighters across several generations), extracted
--          from a real test mission. CONFIRMED (no code change
--          needed): Sets 1 and 2 already only attack the coalition
--          OPPOSITE the player's, via enemySide()/scanEmitters()/
--          scanAirThreats() - if the F-15E is NEUTRAL, enemySide()
--          returns nil and both scans come back empty, so Sets 1/2
--          attack no one. Set 3 (defensive) already was, and remains,
--          coalition-agnostic - it only protects the player from any
--          missile that has them as its target, regardless of who
--          fired it.
--   v1.8 - Added thermal management (0-100% heat system, analogous to
--          the EA-18G/_Timberwolf_'s MRAD, adapted for the F-15E's
--          FIXED internal system). Each set contributes a different
--          heating rate when active (Set 1 slow - lasts ~33min
--          continuous, like DCS's native jammers; Set 2 moderate -
--          ~6-7min; Set 3 fast - ~2min, "full throttle" against a
--          direct threat). At 80% heat it enters automatic LOW POWER
--          (effectiveness drops: hold -30%, target resistance +0.15,
--          range -15%). At 100%, the ENTIRE system locks out for 90s
--          (faithful to the original EA-18G - confirmed with the user
--          that Set 3 also stops in this scenario, not exempt).
--          Cools at -0.60%/s when no set is active.
--   v1.9 - Added control via physical cockpit switches (TEWS panel,
--          Right Console): ICS ON/OFF (master) + SET 1/2/3 MAN/AUTO.
--          Each set only operates automatically when its switch is in
--          AUTO and the master is ON; in MAN/OFF the corresponding set
--          is fully stopped (no heat cost, no suppression at all).
--          Reads the state via F15E_Jammer_Switches_Export.lua
--          (Export.lua, uses GetDevice(0):get_argument_value() -
--          confirmed as the correct method after diagnostic testing,
--          since named devices like EWS_JMR aren't externally
--          accessible that way). If the state file doesn't exist
--          (Export not installed), defaults to everything on -
--          identical to previous versions' behavior, so it doesn't
--          break anyone who hasn't set up the switches yet.
--   v1.10 - Added manual triggering of MAN sets via the stick's CMD
--          (chaff/flare) button, for both pilot and WSO. Detected via
--          LoGetSnares() (Export.lua) - any drop in the remaining
--          chaff OR flare count counts as an actuation (doesn't tell
--          seats apart, since the count is shared aircraft-wide). No
--          change in AUTO. In MAN, the corresponding set only
--          activates when CMD is pressed: Set 1 and Set 3 stay active
--          for a fixed 60s; Set 2 stays armed for as long as
--          runSpotOn() keeps finding a valid target (duration = "for
--          as long as the lock lasts", no fixed timer) - once the
--          target is gone, it disarms and needs a fresh CMD press to
--          re-engage. Status messages append "(MANUAL)" when the
--          trigger came from CMD, to tell it apart from AUTO during
--          testing.
--   v1.11 - Fixed an edge case in manual triggering
--          (F15E_Jammer_Switches_Export.lua only, no change to the
--          main file): if chaff AND flare both reach ZERO, "count
--          drop" detection goes blind (there's nothing left to drop).
--          In that case, sets in MAN become continuously available,
--          just like AUTO, for as long as that condition lasts - the
--          crew has no other way to signal us, and blocking their
--          self-defense would be worse than defaulting to available.
--          Returns to normal behavior (requires CMD) as soon as
--          chaff or flare is rearmed/restocked.
--   v1.12 - Fixed a critical bug: SWITCH_STATE_FILE called
--          lfs.writedir() directly, unprotected, at script startup.
--          If 'lfs' is sanitized (not unsanitized in
--          MissionScripting.lua, or reset by a DCS update), this
--          broke the ENTIRE script with "attempt to index global
--          'lfs' (a nil value)" before the jammer even started
--          running. Now wrapped in pcall - if lfs isn't available,
--          SWITCH_STATE_FILE stays nil and only cockpit-switch
--          reading gets disabled (the jammer keeps working normally,
--          fully automatic, as before v1.9).
--   v1.13 - Diagnostics: added an unconditional log (doesn't depend
--          on DEBUG_MESSAGES) whenever S.swMaster changes value, to
--          investigate a report that turning off the ICS switch
--          doesn't stop the jammer (it keeps running until the
--          thermal limit). The gate logic in jamCycle looks correct
--          on code review - this log will confirm whether the value
--          read from the switch matches what the pilot actually did,
--          before changing anything else.
--   v1.14 - Fixed a real bug in F15E_Jammer_Switches_Export.lua (no
--          change in this file): the v1.11 "chaff/flare depleted"
--          fallback didn't distinguish "ran out during the flight"
--          from "the aircraft never had chaff/flare from the start"
--          - in that second case, the fallback stayed permanently
--          active from second one, even with zero real actuations.
--          Now requires at least ONE reading with chaff/flare > 0
--          before allowing the fallback. Also added an unconditional
--          log in Export.lua itself whenever the raw ICS ON/OFF
--          value changes - a second diagnostic point, independent of
--          the log already in this mission script, to investigate a
--          report that turning off the ICS master doesn't stop the
--          jammer (it wasn't the chaff/flare bug - user confirmed a
--          loaded loadout and the specific master switch).
--   v1.15 - Additional diagnostics: testing confirmed the Export.lua
--          log ("ICS master raw changed") fires correctly
--          (1.000 -> 0.000 -> 1.000), but the corresponding log in
--          the mission script NEVER fired - meaning the problem is
--          between the file write and the mission-side read, not in
--          reading the switch itself. Added: (1) a log of the
--          resolved SWITCH_STATE_FILE path in both scripts (to rule
--          out both sides pointing at different files, e.g. separate
--          DCS/DCS.openbeta installs); (2) a periodic log (1x/s) of
--          the raw content the mission script reads from the file,
--          even when the read fails or the pattern doesn't match -
--          to directly compare against Export.lua's write logs and
--          find where the information gets lost.
--   v1.16 - CONFIRMED AND RESOLVED: root cause was
--          MissionScripting.lua (game install folder) sanitizing
--          'io'/'lfs' again in the MISSION environment (likely reset
--          by a DCS update). Export.lua was never affected (runs
--          unsandboxed, always had io/lfs) - only the mission script
--          was. User confirmed reopening MissionScripting.lua and
--          re-commenting the lines - the log showed
--          SWITCH_STATE_FILE stopping being nil and the ICS master
--          syncing perfectly (<1s latency) across 6 consecutive
--          toggles. Removed the verbose "read from file" log (1x/s,
--          only used for this diagnostic) - kept just the
--          state-change log, much lighter for long sessions.
--   v1.17 - Fixed a real bug in F15E_Jammer_Switches_Export.lua (no
--          change in this file): the 0/1 convention for the SET
--          1/2/3 MAN/AUTO switches was inverted - physically, DOWN
--          is AUTO and UP is MAN (confirmed via a real cockpit
--          photo), but the code assumed the opposite (based on the
--          "MAN/AUTO" name order). This caused two reported
--          symptoms, both from the SAME cause: (1) the "(MANUAL)"
--          message appearing with the switch in AUTO; (2) CMD
--          manually triggering the jammer even with the switch in
--          AUTO, when it should be fully independent of chaff/flare
--          in that case. Fixed by inverting the raw-to-bit
--          translation written to the state file (toBitAutoDown()) -
--          the mission script keeps interpreting "1 = AUTO"
--          normally, with no need to know about the physical
--          inversion.
-- ============================================================

-- ============================================================
-- Automatic/seamless radar jammer for the F-15ESE (S4+).
-- Based on the technique used by "Growler_AEA_with_MRAD.lua" (by
-- _Timberwolf_), adapted for fully automatic operation (no F10 menu,
-- no manual toggle) with 3 simultaneous "sets" (programs):
--
--   SET 1 - OFFENSIVE : suppresses enemy SEARCH radars (SAM SR) and
--                        ALL enemy aircraft within range,
--                        prioritizing ones that haven't locked onto
--                        anyone yet.
--   SET 2 - SPOT-ON    : focuses on the SINGLE highest-priority
--                        threat at the moment (see the priority
--                        formula below), with stronger and more
--                        frequent suppression than Set 1.
--                        DOMAIN PRIORITY: any AIR threat within range
--                        automatically beats any SAM, ground or
--                        naval, regardless of tier/distance - only
--                        when no enemy aircraft is within range does
--                        the tier/distance formula decide between
--                        SAMs.
--   SET 3 - DEFENSIVE  : probabilistic disruption of radar-guided
--                        missiles fired at the player (already covers
--                        launches from both SAMs AND aircraft, no
--                        distinction needed - DCS's shot event is the
--                        same for both).
--
-- THERMAL MANAGEMENT (cuts across all 3 sets): a single 0-100% heat
-- accumulator, fed by whichever set is active (different rates - Set
-- 1 very slow, Set 2 moderate, Set 3 fast). At 80% it enters LOW
-- POWER (effectiveness drops); at 100% the ENTIRE system locks out
-- for 90s, Set 3 included - see HEAT_RATE_* below.
--
-- API LIMITATION (DCS Mission Scripting Environment): the game does
-- not expose "this specific radar/aircraft is locked onto this
-- specific aircraft". Because of that, just like the original
-- Growler script, we use the presence of the SAM SR attribute as
-- "searching" and SAM TR/STR as "likely locking" as a proxy for the
-- SAM domain; for the AIR domain, since aircraft have no such
-- attribute distinction, any enemy aircraft within range is treated
-- as eligible in both sets. The jamming effect itself is applied via
-- a temporary ROE = WEAPON_HOLD on the target's AI controller
-- (AI.Option.Ground for SAMs, AI.Option.Air for aircraft - the same
-- standard "soft-kill" technique used in DCS mission scripts), with a
-- resistance (ECCM) chance based on the threat's danger tier.
--
-- PRIORITY FORMULA (Set 2 - Spot-on, WITHIN each domain):
--   score = tierWeight[tier] / max(rangeNm, 1)
-- This makes distance dominate the outcome when the range difference
-- is large (a much closer SA-6 beats a farther SA-21, as specified),
-- while tier still breaks ties between threats at similar distances.
-- The tier weights (TIER_WEIGHT) are adjustable below.
-- ============================================================

-- ============================================================
-- CONFIG
-- ============================================================

local ELIGIBLE_TYPES = {["F-15ESE"] = true}

local JAM_TICK_SEC          = 2.0   -- main jamming cycle interval
local PLAYER_CHECK_SEC      = 2.0   -- player check interval
local SCAN_EVERY_N_TICKS    = 2     -- full scan every N ticks (reduces cost)
local MAX_EMITTERS_CONSIDERED = 180

-- ============================================================
-- OPERATING RANGE
-- ============================================================
-- 75% of the effective range of the original EA-18G script
-- (_Timberwolf_), which already applies its own internal 0.7
-- multiplier on top of a 70 NM base. This 75% factor is ADDITIONAL,
-- applied on top of that. (Raised from 60% in v1.18, once the
-- burn-through curve below took over the job of making close-range
-- suppression harder - the flat 60% cutoff was leaving almost no
-- usable margin against longer-range SAMs before the jammer even
-- started to help.)
--
-- Rationale (electrical power budget available for EW):
--   EA-18G: 130 kVA of internal AIRCRAFT generation + 82 kW per
--   ALQ-99 pod (2 pods = additional generation DEDICATED exclusively
--   to jamming, added on top of the internal supply).
--   F-15E: 150 kVA of TOTAL internal generation, but no dedicated
--   extra generation for EW - that power is shared with the radar,
--   avionics, and the aircraft's other systems.
-- In other words, even though the F-15E has more total generation,
-- the EA-18G has far more power AVAILABLE specifically for jamming
-- (shared internal + dedicated pod generation). The 60% factor
-- emulates that difference in power budget available for EW.
local F15_RANGE_SCALE = 0.75
local EA18G_BASE_NM   = 70   -- same tuned base as the original script
local EA18G_RANGE_MUL = 0.7  -- EA-18G's internal multiplier

-- ============================================================
-- BURN-THROUGH CURVE
-- ============================================================
-- Real radar jamming has a "burn-through range": below this distance,
-- the target's real echo becomes strong enough (relative to the
-- jamming signal) that the radar starts seeing through the jamming,
-- with effectiveness fading out progressively as range keeps
-- dropping - not an instant on/off. This models that same idea for
-- Sets 1 and 2 (Set 3 is a separate, much shorter-range mechanic -
-- missile disruption - and is not affected by this curve).
--
-- BURN_THROUGH_RANGE_NM: distance at which the curve starts to bite
-- (no effect at/above this range). Chosen from the ~20-25 NM range
-- commonly cited for DCS's native self-protection jammers.
-- BURN_THROUGH_MAX_RESIST_ADD: extra resistance added at point-blank
-- (0 NM) range - fades linearly to 0 at BURN_THROUGH_RANGE_NM.
local BURN_THROUGH_RANGE_NM        = 22
local BURN_THROUGH_MAX_RESIST_ADD  = 0.50

-- Returns the extra resistance chance (0 to BURN_THROUGH_MAX_RESIST_ADD)
-- caused by burn-through at this range. 0 at/above the threshold,
-- rising linearly as range drops toward 0.
local function burnThroughAdd(rangeNm)
    if rangeNm >= BURN_THROUGH_RANGE_NM then return 0 end
    local frac = 1 - (rangeNm / BURN_THROUGH_RANGE_NM)  -- 0 at threshold, 1 at 0 NM
    return frac * BURN_THROUGH_MAX_RESIST_ADD
end

-- Defensive (missile disruption)
local MISSILE_DISRUPT_RANGE_NM   = 10
local MISSILE_DISRUPT_CHANCE     = 0.50
local MISSILE_DISRUPT_DELAY_MAX  = 5.0

-- Wingman missile defense (v1.24) - SEPARATE from the player's Set 3
-- above, so AI wingmen's survivability can be tuned on its own. Range
-- is measured from the WINGMAN (the missile's target), not from the
-- player. Range/delay equal the player's values; CHANCE was lowered
-- from 0.50 to 0.35 in v1.33 after a real test (see changelog). Set it
-- back to 0.50 for the v1.24-v1.32 behavior.
-- Note: wingmen with "Music" ON already run DCS's NATIVE ECM, which
-- degrades enemy tracking on its own; this extra roll stacks on top.
local WINGMAN_MISSILE_DISRUPT_RANGE_NM  = 10
local WINGMAN_MISSILE_DISRUPT_CHANCE    = 0.35  -- v1.33: was 0.50 (see changelog)
local WINGMAN_MISSILE_DISRUPT_DELAY_MAX = 5.0

-- ============================================================
-- ROE RESTORE VALUES (v1.23)
-- ============================================================
-- What a suppressed unit's ROE is set back to once its hold ends.
-- The DCS scripting API cannot READ a unit's current ROE, so the
-- original value can't be saved - these are the restore targets.
--
-- AIR: OPEN_FIRE_WEAPON_FREE = engages designated targets first,
-- then any target of opportunity (normal "hostile CAP" behavior).
-- Do NOT use AI.Option.Air.val.ROE.OPEN_FIRE here: for aircraft it
-- means "designated targets ONLY" and leaves fighters passive.
-- Use WEAPON_FREE if your missions' enemy flights are set to that.
--
-- GROUND/NAVAL: OPEN_FIRE is the DCS default for ground units.
local AIR_ROE_RESTORE_VALUE    = AI.Option.Air.val.ROE.OPEN_FIRE_WEAPON_FREE
local GROUND_ROE_RESTORE_VALUE = AI.Option.Ground.val.ROE.OPEN_FIRE

-- ============================================================
-- MISSILE GUIDANCE FILTER (v1.23) - Set 3 and wingman defense
-- ============================================================
-- Only missiles whose guidance depends on a radar can be affected
-- by a radar jammer. Read from weapon:getDesc().guidance
-- (Weapon.GuidanceType). TELE = radio-command guidance (e.g. S-75,
-- S-125, S-300P class SAMs), which relies on a ground tracking
-- radar - kept as jammable. IR, TV, laser, INS are never jammed.
local JAMMABLE_GUIDANCE = {}
pcall(function()
    JAMMABLE_GUIDANCE[Weapon.GuidanceType.RADAR_ACTIVE]      = true
    JAMMABLE_GUIDANCE[Weapon.GuidanceType.RADAR_SEMI_ACTIVE] = true
    JAMMABLE_GUIDANCE[Weapon.GuidanceType.TELE]              = true
end)

-- ============================================================
-- THERMAL MANAGEMENT (heat system analogous to the EA-18G/
-- _Timberwolf_'s MRAD, adapted for the F-15E's FIXED internal system -
-- no pod selection like the Growler). Single 0-100% accumulator, fed
-- by whichever of the 3 sets is active, with two response tiers just
-- like the original in spirit:
--   80%  -> automatic LOW POWER (effectiveness drops, stays active)
--   100% -> OVERHEAT (the ENTIRE system locks out for
--           HEAT_LOCKOUT_SEC, faithful to the original EA-18G - Set 3
--           also stops, a choice explicitly confirmed with the user)
-- ============================================================

-- Heating rate (%/second) PER ACTIVE SET. Small values = lasts a
-- long time (Set 1, like DCS's native jammers today); large values =
-- heats up fast (Set 3, "full throttle" against a direct threat).
-- Contributions ADD UP if more than one set is active at once.
local HEAT_RATE_OFFENSIVE = 0.05   -- Set 1: ~33 min continuous to 100%
local HEAT_RATE_SPOTON    = 0.25   -- Set 2: ~6-7 min continuous
local HEAT_RATE_DEFENSIVE = 0.80   -- Set 3: ~2 min continuous

local HEAT_COOL_RATE = 0.60  -- cooling (%/s) when no set is active

local HEAT_LOW_POWER_THRESHOLD    = 80  -- % - enters Low Power
local HEAT_LOW_POWER_HYSTERESIS   = 5   -- % - must drop to 75% to exit Low Power (avoids flapping)
local HEAT_OVERHEAT_THRESHOLD     = 100 -- % - locks everything out
local HEAT_LOCKOUT_SEC            = 90  -- seconds of total lockout after overheating

-- Modifiers applied under LOW POWER (same philosophy as the
-- Growler's powerMods()): reduces suppression strength/duration,
-- increases the target's resistance chance, reduces range.
local LOW_POWER_HOLD_MUL   = 0.70
local LOW_POWER_RESIST_ADD = 0.15
local LOW_POWER_RANGE_MUL  = 0.85

-- ============================================================
-- COCKPIT SWITCHES (TEWS panel - Right Console)
-- ============================================================
-- Reads the state file written by F15E_Jammer_Switches_Export.lua
-- (runs in the Export.lua environment - the only place a cockpit
-- argument value can be read externally, see GetDevice(0) in that
-- file). Format: one line "M,1,2,3,C" with 0/1 for each switch and
-- C = a CMD actuation counter:
--   M = ICS ON/OFF (master - if OFF, all 3 sets shut down together)
--   1 = ICS SET 1 MAN/AUTO (Offensive only runs in AUTO)
--   2 = ICS SET 2 MAN/AUTO (Spot-on only runs in AUTO)
--   3 = ICS SET 3 MAN/AUTO (Defensive only runs in AUTO)
--   C = monotonic integer counter of CMD (chaff/flare) button
--       actuations, detected via LoGetSnares() - any set in MAN can
--       be manually triggered by pressing CMD (up or down, pilot or
--       WSO - the count is shared aircraft-wide, doesn't tell them
--       apart).
--
-- If the file doesn't exist (testers who haven't installed the
-- matching Export.lua yet), the jammer defaults to everything ON -
-- identical to previous versions' behavior, so it doesn't break
-- anyone who hasn't set up the switches yet.
--
-- IMPORTANT: lfs may be sanitized (not unsanitized in
-- MissionScripting.lua, or reset by a DCS update) - in that case,
-- SWITCH_STATE_FILE stays nil and updateSwitchState() just bails out
-- immediately, without breaking the rest of the jammer (which doesn't
-- depend on io/lfs anywhere else).
local SWITCH_STATE_FILE = nil
do
    local ok, path = pcall(function()
        return lfs.writedir() .. "Scripts/F15E_Jammer_Switches_state.txt"
    end)
    if ok then SWITCH_STATE_FILE = path end
    pcall(function()
        env.info("F15E_JAMMER: SWITCH_STATE_FILE resolved to " .. tostring(SWITCH_STATE_FILE))
    end)
end
local SWITCH_POLL_SEC = 1.0

-- Duration of the manual trigger (MAN + CMD) for Sets 1 and 3, in
-- seconds. Set 2 has no fixed duration - it stays armed for as long
-- as runSpotOn() keeps finding a valid target (see jamCycle).
local MANUAL_TRIGGER_DURATION_SEC = 60

-- Debug messages (NOT shown to the player by default - seamless)
local DEBUG_MESSAGES = false
local DEBUG_TO_UNIT  = false  -- if true, sends debug text to the player (testing use)

-- ============================================================
-- STATUS MESSAGES (BETA TEST) - MANUAL CONTROL
-- ============================================================
-- Change "ON" to "OFF" on the line below to disable the 6 status
-- messages (Offensive/Spot/Defensive ON and OFF) on the player's
-- screen. You need to save the file and reload the mission (or
-- restart DCS) for the change to take effect.
--
-- Default during the test phase: "ON"
--
local STATUS_MESSAGES_MODE = "ON"  -- "ON" or "OFF"
-- ============================================================

local STATUS_MESSAGES_ENABLED = (tostring(STATUS_MESSAGES_MODE):upper() == "ON")
local STATUS_MSG_DURATION_SEC = 6

-- ============================================================
-- PRIORITY TABLE (exact typeName -> danger tier)
-- Built from real data captured via F15E_EW_Diagnostic_FileLog.lua
-- and debrief.log (DCS's real unit naming, which does NOT follow a
-- single consistent pattern - hence exact-match, not regex).
--
-- Tier 4 = most modern/dangerous (S-400, S-300V4, S-300VM)
-- Tier 3 = S-300PMU1/PMU2
-- Tier 2 = S-300PS, S-300V, SA-11 Buk
-- Tier 1 = S-200, Kub, S-75, S-125 (legacy)
-- EXCLUDED = decoys / non-threats (never jammed, never prioritized)
-- ============================================================

local TIER_WEIGHT = {[1]=1.0, [2]=1.4, [3]=1.9, [4]=2.5}
local DEFAULT_TIER = 1  -- unknown typeName falls back here (assumed a threat, not ignored)

local PRIORITY_TIER = {
    -- ---- Tier 4: S-400 ----
    ["S-400 51P6A (40N6E) ln"]   = 4,
    ["S-400 51P6A (9M96E2) ln"]  = 4,
    ["S-400 51P6A ln"]           = 4,
    ["S-400 55K6 cp"]            = 4,
    ["S-400 91N6E sr"]           = 4,
    ["S-400 92N6E mast tr"]      = 4,
    ["S-400 92N6E tr"]           = 4,
    ["S-400 96L6E mast sr"]      = 4,
    ["S-400 96L6E sr"]           = 4,

    -- ---- Tier 4: S-300V4 / S-300VM ----
    ["S-300V4 9A82M-2E ln"]      = 4,
    ["S-300V4 9A83M-2E ln"]      = 4,
    ["S-300V4 9A84M-2E ln"]      = 4,
    ["S-300V4 9S15MDE sr"]       = 4,
    ["S-300V4 9S19M-1E sr"]      = 4,
    ["S-300V4 9S32M-1E tr"]      = 4,
    ["S-300V4 9S457-2E cp"]      = 4,
    ["S-300VM 9A82ME ln"]        = 4,
    ["S-300VM 9A83ME ln"]        = 4,
    ["S-300VM 9S15M2 sr"]        = 4,
    ["S-300VM 9S19M2 sr"]        = 4,
    ["S-300VM 9S32ME tr"]        = 4,
    ["S-300VM 9S457ME cp"]       = 4,

    -- ---- Tier 3: S-300PMU1 / PMU2 ----
    ["S-300PMU2 40B6M tr"]       = 3,
    ["S-300PMU2 54K6E2 cp"]      = 3,
    ["S-300PMU2 5P85SE2 ln"]     = 3,
    ["S-300PMU2 64H6E2 sr"]      = 3,
    ["S-300PMU2 92H6E tr"]       = 3,
    ["S-300PMU1 30N6E tr"]       = 3,
    ["S-300PMU1 40B6M tr"]       = 3,
    ["S-300PMU1 40B6MD sr"]      = 3,
    ["S-300PMU1 54K6 cp"]        = 3,
    ["S-300PMU1 5P85CE ln"]      = 3,
    ["S-300PMU1 5P85DE ln"]      = 3,
    ["S-300PMU1 64N6E sr"]       = 3,

    -- ---- Tier 2: S-300PS / S-300V (legacy) / SA-11 Buk ----
    ["S-300PS 30N6 TRAILER tr"]      = 2,
    ["S-300PS 40B6M tr"]             = 2,
    ["S-300PS 40B6MD sr"]            = 2,
    ["S-300PS 54K6 cp"]              = 2,
    ["S-300PS 5P85C ln"]             = 2,
    ["S-300PS 5P85D ln"]             = 2,
    ["S-300PS 5P85DE ln"]            = 2,
    ["S-300PS 5P85_1_mod ln"]        = 2,
    ["S-300PS 64H6E MOD sr"]         = 2,
    ["S-300PS 64H6E sr"]             = 2,
    ["S-300PS SA-10B 30N6 MAST tr"]  = 2,
    ["S-300PS SA-10B 54K6 cp"]       = 2,
    ["S-300PS SA-10B 76N6E sr"]      = 2,
    ["S-300V 9A82 ln"]               = 2,
    ["S-300V 9A83 ln"]               = 2,
    ["S-300V 9S15 sr"]               = 2,
    ["S-300V 9S19 sr"]               = 2,
    ["S-300V 9S32 tr"]               = 2,
    ["S-300V 9S457 cp"]              = 2,
    ["SA-11 Buk CC 9S470M1"]         = 2,
    ["SA-11 Buk LN 9A310M1"]         = 2,
    ["SA-11 Buk SR 9S18M1"]          = 2,

    -- ---- Tier 1: legacy (S-200, Kub, S-75, S-125) and short range ----
    ["RLS_19J6"]           = 1,  -- S-200 "Tin Shield" SR
    ["RPC_5N62V"]          = 1,  -- S-200 "Square Pair" TR
    ["Kub 1S91 str"]       = 1,
    ["Kub 2P25 ln"]        = 1,
    ["SNR_75V"]            = 1,  -- S-75 "Fan Song" TR
    ["S_75M_Volhov"]       = 1,
    ["p-19 s-125 sr"]      = 1,
    ["CHAP_PantsirS1"]     = 1,  -- short-range point defense
    ["2S6 Tunguska"]       = 1,
    ["ZSU-23-4 Shilka"]    = 1,  -- radar-guided AAA (Gun Dish), very short range, older generation

    -- ---- Tier 1: Chinese HQ-7 (mobile SHORAD, based on the French Crotale) ----
    ["HQ-7_LN_SP"]  = 1,  -- self-propelled launcher
    ["HQ-7_STR_SP"] = 1,  -- self-propelled search/track radar
    ["HQ-7_LN_P"]   = 1,  -- towed launcher

    -- ---- EXCLUDED: not real threats, never targeted ----
    ["34Ya6E Gazetchik E decoy"] = -1,
    ["SA-14 Strela-3 manpad"]    = -1,  -- MANPAD: out of scope for this jammer

    -- ---- Additional ground units (extracted from a real test mission) ----
    ["1L13 EWR"] = 1,  -- early warning radar, no fire-control capability
    ["SON_9"]    = 1,  -- fire-control radar (paired with KS-19), legacy

    -- ================================================================
    -- SAM DOMAIN - NAVAL (shipborne systems, same SAM SR/TR/STR
    -- attributes as ground systems - handled in the SAME list)
    -- ================================================================
    ["PIOTR"]                        = 4,  -- Kirov-class, S-300F/FM Fort
    ["MOSCOW"]                       = 4,  -- Slava-class, S-300F Fort
    ["NEUSTRASH"]                    = 3,  -- Neustrashimy-class, Kinzhal/Shtil
    ["REZKY"]                        = 2,  -- Krivak-class, SA-N-4 Osa-M
    ["ALBATROS"]                     = 2,  -- Krivak/Grisha-class, SA-N-4
    ["CHAP_Project22160_TorM2KM"]    = 2,  -- Tor-M2KM module (comparable to Pantsir/Tunguska)
    ["MOLNIYA"]                      = 1,  -- Tarantul-class, minimal air defense
    ["CHAP_Project22160"]            = 1,  -- base version, no relevant SAM module
    ["BDK-775"]                      = 1,  -- Ropucha-class (landing ship), no relevant SAM

    -- ================================================================
    -- AIR DOMAIN - air threats (extracted from a real test mission)
    -- Tier here reflects the air-to-air/BVR danger to the F-15E, not
    -- ground-radar sophistication like the SAM domain.
    -- ================================================================
    -- Tier 4: 4+ gen/long-range interceptor, most dangerous radar/BVR
    ["MiG-31"] = 4,  -- Zaslon radar, long-range BVR interceptor
    ["Su-30"]  = 4,  -- advanced multirole

    -- Tier 3: 4th generation (air superiority/multirole fighter)
    ["MiG-29 Fulcrum"] = 3,
    ["MiG-29S"]        = 3,
    ["Su-27"]          = 3,
    ["Su-33"]          = 3,

    -- Tier 2: advanced 3rd generation
    ["MiG-23MLD"] = 2,
    ["MiG-25PD"]  = 2,

    -- Tier 1: older 1st-3rd generation, no relevant BVR capability
    ["MiG-15bis"]    = 1,
    ["MiG-15bis_FC"] = 1,
    ["MiG-19P"]      = 1,
    ["MiG-21Bis"]    = 1,

    -- Tier 1: bombers/AWACS - not fighters, low direct air-to-air threat
    ["Tu-142"]  = 1,
    ["Tu-160"]  = 1,
    ["Tu-22M3"] = 1,
    ["Tu-95MS"] = 1,
    ["A-50"]    = 1,

    -- ================================================================
    -- SAM DOMAIN - BLUE (ground and naval, extracted from a real test
    -- mission). Same single table - coalition filtering is already
    -- done in enemySide()/scanEmitters()/scanAirThreats(), so the tier
    -- here applies regardless of which side operates the system.
    -- ================================================================
    ["Patriot str"] = 4,
    ["Patriot EPP"] = 4,
    ["Patriot ECS"] = 4,
    ["Patriot AMG"] = 4,
    ["Patriot cp"]  = 4,
    ["Patriot ln"]  = 4,

    ["NASAMS_Command_Post"]    = 3,
    ["NASAMS_LN_B"]            = 3,
    ["NASAMS_LN_C"]            = 3,
    ["NASAMS_Radar_MPQ64F1"]   = 3,

    ["Hawk pcp"]  = 2,
    ["Hawk sr"]   = 2,
    ["Hawk cwar"] = 2,
    ["Hawk tr"]   = 2,
    ["Hawk ln"]   = 2,

    ["EWR 1L119 Nebo-SVU"]       = 1,  -- early warning radar, no fire-control
    ["EWR 55G6U NEBO-U"]         = 1,
    ["EWR P-37 BAR LOCK"]        = 1,
    ["EWR Generic radar tower"]  = 1,
    ["FPS-117"]                  = 1,
    ["HEMTT_C-RAM_Phalanx"]      = 1,  -- very short range point defense, radar-guided
    ["Vulcan"]                   = 1,  -- M163, radar-guided short-range AAA

    ["M1097 Avenger"] = -1,  -- Stinger is infrared-guided, out of scope (like the SA-14)

    ["TICONDEROG"]           = 4,  -- Aegis + SM-2/6
    ["USS_Arleigh_Burke_IIa"]= 4,  -- Aegis + SM-2/6
    ["PERRY"]                = 2,  -- Mk13/SM-1, older

    -- ================================================================
    -- AIR DOMAIN - BLUE (extracted from a real test mission)
    -- ================================================================
    ["F-14A-135-GR-Early"] = 4,  -- AWG-9/Phoenix, very long-range BVR

    ["F-16C_50"]       = 3,
    ["F-16C bl.52d"]   = 3,
    ["F-15ESE"]        = 3,
    ["F-15C"]          = 3,
    ["F/A-18C"]        = 3,
    ["FA-18C_hornet"]  = 3,

    ["F-4E-45MC"]      = 2,
    ["Mirage-F1B"]     = 2,
    ["Mirage-F1BE"]    = 2,
    ["Mirage-F1CE"]    = 2,
    ["Mirage-F1CR"]    = 2,
    ["Mirage-F1EE"]    = 2,
    ["Mirage-F1M-CE"]  = 2,
    ["Mirage-F1M-EE"]  = 2,
    ["AJS37"]          = 2,
    ["F-16A MLU"]      = 2,
    ["F-16A"]          = 2,
    ["F-16C bl.50"]    = 3,

    ["F-5E"]         = 1,
    ["F-5E-3_FC"]    = 1,
    ["F-86F Sabre"]  = 1,
    ["F-86F_FC"]     = 1,

    ["E-2C"] = 1,  -- AWACS, not a fighter
    ["E-3A"] = 1,  -- AWACS, not a fighter
}

-- ============================================================
-- GLOBAL STATE
-- ============================================================

-- v1.27: state is split in two levels.
--   S          = shared/global state (one per mission).
--   S.aircraft = [unitKey] = per-aircraft state (one per human F-15E),
--                created by newAircraftState() below. Each human
--                F-15E now has its OWN heat, sets, Spot target,
--                tracked missiles and cockpit-switch state.
--   S.flights  = [groupId] = per-flight state (v1.28): Wingman EW
--                menu, Music/Radar toggles and AI wingmen of each
--                group that has at least one human F-15E.
local S = {
    aircraft = {},            -- [unitKey] = per-aircraft state (v1.27)
    groupCounts = {},         -- [groupId] = number of tracked human F-15Es in it
    tickCount = 0,
    eccmBlock = {},        -- [unitKey] = timestamp until which it resists
    holdUntil = {},        -- [unitKey] = latest suppression hold end time (v1.23)
    loggedGuidance = {},   -- [weaponTypeName] = true once its guidance was logged (v1.23)
    loggedOtherType = false,

    -- Cockpit switches file (Export.lua). The file lives on the disk of
    -- the machine running the MISSION (the host), so it can only ever
    -- describe the host's own cockpit - see findSwitchHost().
    lastSwitchCheck = 0,
    lastCmdPressCount = nil,  -- nil = haven't read the counter yet (avoids arming everything on first poll)
    switchHostKey = nil,      -- unitKey of the aircraft the switch file applies to
    loggedNoSwitchHost = false,

    -- Wingman native EW (AI.Option.Air.id.ECM_USING / RADAR_USING),
    -- controlled from the F10 menu - Jane's F-15 style toggles.
    -- v1.28: per flight (group) - see syncFlights(). Defaults per new
    -- flight: Music ON, Radar OFF.
    flights = {},             -- [groupId] = flight state
    flightSettings = {},      -- [groupId] = {ecmOn, radarOn} remembered across flight loss
    wingmanOwner = {},        -- [unitKey] = groupId of the flight controlling that AI wingman

    -- F10 "EW Status" report: one item per group that has at least one
    -- tracked human F-15E (v1.27; was a single item in v1.25/v1.26)
    statusMenus = {},         -- [groupId] = path returned by addCommandForGroup
    lastWingmanCheck = 0,

    -- Wingman self-defense missile disruption (Set 3-style, gated by
    -- wingmenEcmOn/"Music" only - no thermal system, independent of
    -- the player's own Set 3/heat).
    wingmanTrackedMissiles = {},  -- [key] = {weapon=w, target=unit, gid=flight groupId}
    wingmanMissileRolls = {},     -- [key] = true once disruption has been rolled
}

-- ============================================================
-- UTIL
-- ============================================================

local function safe(f, default)
    local ok, v = pcall(f)
    if ok then return v end
    return default
end

local function nmToM(nm) return nm * 1852 end
local function mToNm(m) return m / 1852 end

local function dist2D(a, b)
    local dx = a.x - b.x
    local dz = a.z - b.z
    return math.sqrt(dx*dx + dz*dz)
end

local function clamp(x, a, b)
    if x < a then return a end
    if x > b then return b end
    return x
end

local _rand = math.random

local function randf(a, b) return a + _rand() * (b - a) end

local function dbg(text)
    if not DEBUG_MESSAGES then return end
    if DEBUG_TO_UNIT then
        for gid in pairs(S.groupCounts) do
            trigger.action.outTextForGroup(gid, "[F15E JMR] " .. text, 3)
        end
    end
end

local function unitKey(u)
    local ok, id = pcall(function() return u:getID() end)
    if ok and id then return tostring(id) end
    return tostring(u)
end

local function tierForUnit(u)
    local tn = safe(function() return u:getTypeName() end, nil)
    if not tn then return DEFAULT_TIER end
    local t = PRIORITY_TIER[tn]
    if t == nil then return DEFAULT_TIER end
    return t
end

local function isExcluded(u)
    local tn = safe(function() return u:getTypeName() end, nil)
    return tn ~= nil and PRIORITY_TIER[tn] == -1
end

local function displayName(u)
    local d = safe(function() return u:getDesc() end, nil)
    if d and d.displayName and d.displayName ~= "" then return d.displayName end
    return safe(function() return u:getTypeName() end, "?")
end

local function describeThreat(u, tier, rangeNm, domain)
    local tag = (domain == "AIR") and "AIR" or "SAM"
    return string.format("%s (%s, tier %d, %.0f NM)", displayName(u), tag, tier, rangeNm)
end

-- v1.27: when more than one human F-15E shares the same group, every
-- message is prefixed with that aircraft's player name, so each crew
-- can tell which aircraft a message refers to.
local function crewPrefix(A)
    if A and A.groupId and (S.groupCounts[A.groupId] or 0) > 1 then
        return tostring(A.name) .. ": "
    end
    return ""
end

-- Standard DCS text message for the whole crew (pilot + WSO), sent
-- only on the state TRANSITION of each set. v1.27: A = the aircraft
-- state the message is about (sent to that aircraft's group).
local function reportStatus(A, kind, isOn, extra)
    if not STATUS_MESSAGES_ENABLED or not A or not A.groupId then return end

    local label
    if kind == "OFFENSIVE" then
        local suffix = (isOn and extra) and " (MANUAL)" or ""
        label = (isOn and "EW: OFFENSIVE JAMMING ON" or "EW: OFFENSIVE JAMMING OFF") .. suffix
    elseif kind == "SPOT" then
        if isOn then
            label = "EW: SPOT JAMMING ON - " .. tostring(extra)
        else
            label = "EW: SPOT JAMMING OFF"
        end
    elseif kind == "DEFENSIVE" then
        local suffix = (isOn and extra) and " (MANUAL)" or ""
        label = (isOn and "EW: MISSILE DEFEAT ACTIVE" or "EW: MISSILE DEFEAT OFF") .. suffix
    elseif kind == "LOWPOWER" then
        label = isOn and "EW: THERMAL LOW POWER" or "EW: THERMAL NORMAL"
    elseif kind == "OVERHEAT" then
        label = isOn and "EW: THERMAL OVERHEAT - JAMMER OFFLINE" or "EW: THERMAL SYSTEM READY"
    else
        label = kind .. (isOn and " ON" or " OFF")
    end

    trigger.action.outTextForGroup(A.groupId, crewPrefix(A) .. label, STATUS_MSG_DURATION_SEC)
end

local function hasAttr(u, a)
    return safe(function() return u:hasAttribute(a) end, false)
end

-- ============================================================
-- PLAYER TRACKING (same logic as the diagnostic script)
-- ============================================================

-- v1.27: returns ALL human-occupied eligible aircraft (was: the first
-- one only), in a stable order (coalition, group, unit order).
local function findPlayers()
    local found = {}
    for _, side in ipairs({coalition.side.BLUE, coalition.side.RED}) do
        local groups = safe(function()
            return coalition.getGroups(side, Group.Category.AIRPLANE)
        end, {})
        for _, g in ipairs(groups or {}) do
            local units = safe(function() return g:getUnits() end, {})
            for _, u in ipairs(units or {}) do
                local alive = safe(function() return u:isExist() and u:getLife() > 0 end, false)
                local pname = safe(function() return u:getPlayerName() end, nil)
                local tn = safe(function() return u:getTypeName() end, "?")
                if alive and pname then
                    if ELIGIBLE_TYPES[tn] then
                        found[#found + 1] = u
                    elseif not S.loggedOtherType then
                        -- Helps diagnose if the F-15E's typeName changed
                        -- in a patch and no longer matches
                        -- ELIGIBLE_TYPES.
                        env.info("F15E_JAMMER: player found in a non-eligible aircraft typeName='" .. tn .. "'")
                        S.loggedOtherType = true
                    end
                end
            end
        end
    end
    return found
end

-- v1.27: fresh per-aircraft state. Everything that used to live in the
-- single global S for "the" player now lives here, one per human F-15E.
-- A respawn creates a new unit (new ID) and therefore a fresh state
-- (cold jammer, heat 0).
local function newAircraftState(u, key)
    return {
        unit = u,
        key = key,
        groupId = nil,
        name = safe(function() return u:getPlayerName() end, nil) or key,

        trackedMissiles = {},  -- [key] = weapon
        missileRolls = {},     -- [key] = true once disruption has been rolled

        -- ON/OFF state of each set, so a message is only sent on
        -- TRANSITION (not every cycle).
        offState = false,
        spotState = false,
        spotTargetKey = nil,
        spotTarget = nil,      -- current Set 2 target unit (live range in the report)
        spotTier = nil,
        spotDomain = nil,
        defState = false,

        -- Thermal management
        heat = 0,              -- 0-100%
        lowPower = false,
        overheated = false,
        lockoutUntil = 0,

        -- Cockpit switches (default = everything on/AUTO; only the
        -- switch host's aircraft is ever updated from the state file)
        swMaster = true,
        sw1 = true,
        sw2 = true,
        sw3 = true,
        switchesRead = false,  -- true once the state file was parsed OK for THIS aircraft

        -- Manual trigger (MAN + CMD)
        manualUntil1 = 0,      -- timestamp until which Set 1 manual stays active
        manualArmed2 = false,  -- Set 2 manual: stays true for as long as the "lock" lasts
        manualUntil3 = 0,      -- timestamp until which Set 3 manual stays active
    }
end

local function sortedAircraftKeys()
    local keys = {}
    for k in pairs(S.aircraft) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        local na, nb = tonumber(a), tonumber(b)
        if na and nb then return na < nb end
        return tostring(a) < tostring(b)
    end)
    return keys
end

-- v1.27: refreshes S.aircraft from the current list of human F-15Es,
-- keeps each one's state across ticks and logs arrivals/departures.
local function updatePlayers()
    local list = findPlayers()
    local newSet = {}

    for _, u in ipairs(list) do
        local key = unitKey(u)
        local A = S.aircraft[key]
        if not A then
            A = newAircraftState(u, key)
        end
        A.unit = u
        local g = safe(function() return u:getGroup() end, nil)
        A.groupId = g and safe(function() return g:getID() end, nil)
        newSet[key] = A
        if not S.aircraft[key] then
            env.info("F15E_JAMMER: F-15E player detected: " .. tostring(A.name) ..
                " (unit=" .. key .. ", groupId=" .. tostring(A.groupId) .. ") - auto jammer active")
        end
    end

    for key, A in pairs(S.aircraft) do
        if not newSet[key] then
            env.info("F15E_JAMMER: F-15E player lost: " .. tostring(A.name) .. " (unit=" .. key .. ")")
        end
    end

    S.aircraft = newSet

    S.groupCounts = {}
    for _, A in pairs(S.aircraft) do
        if A.groupId then
            S.groupCounts[A.groupId] = (S.groupCounts[A.groupId] or 0) + 1
        end
    end
end

-- v1.27: which aircraft does the cockpit switch file belong to? The
-- file is written by Export.lua on the machine running the MISSION, so
-- it describes that machine's cockpit only. Rule:
--   1) only one human F-15E tracked (single player, or a solo host)
--      -> that aircraft;
--   2) several -> the one whose player name matches the local
--      (hosting) player, via net.get_player_info(), if available;
--   3) otherwise -> none (everyone stays in AUTO; logged once).
-- Clients in multiplayer can never feed their switches to the host's
-- mission environment - a DCS limitation, not something we can fix.
local function findSwitchHost()
    local keys = sortedAircraftKeys()
    if #keys == 0 then return nil end
    if #keys == 1 then return keys[1] end

    local myName = safe(function()
        return net.get_player_info(net.get_my_player_id(), "name")
    end, nil)
    if myName then
        for _, k in ipairs(keys) do
            if S.aircraft[k].name == myName then return k end
        end
    end

    if not S.loggedNoSwitchHost then
        S.loggedNoSwitchHost = true
        env.info("F15E_JAMMER: several F-15E players and the host's aircraft could not be identified - " ..
            "cockpit switch file not applied to anyone (all sets AUTO)")
    end
    return nil
end

local function enemySideOf(u)
    local c = safe(function() return u:getCoalition() end, nil)
    if c == coalition.side.BLUE then return coalition.side.RED end
    if c == coalition.side.RED then return coalition.side.BLUE end
end

-- ============================================================
-- WINGMAN NATIVE EW MENU (Jane's F-15 style: Radar On/Off, Music On/Off)
-- ============================================================
-- Confirmed in testing: DCS's real, engine-native jammer (the same
-- "ECM Using" flag exposed as an AI option/Mission Editor field)
-- produces a genuine effect against human radars, unlike the
-- WEAPON_HOLD hack Sets 1/2/3 use to fake jamming for the player's
-- own F-15E. AI wingmen flying an aircraft with a real jammer
-- modeled (the RAZBAM F-15ESE included - confirmed via ALQ135.lua
-- and in-game testing) can simply be told to use it - no simulation
-- needed, no thermal system, no range curve. This is completely
-- independent from Sets 1/2/3 and the ICS cockpit switches: it never
-- checks S.swMaster/heat/overheat, since it isn't part of that fake
-- system - it's a standing setting on the real one.
--
-- Two independent toggles, controlled from the F10 -> Other menu,
-- Jane's F-15-style: the menu shows the ACTION you can take (not the
-- current state) - e.g. while ECM is on, the visible item reads
-- "Music Off"; picking it turns ECM off and the item flips to read
-- "Music On". Same idea for the wingmen's own radar.
--   Defaults: Radar = OFF, Music (ECM) = ON.
--
-- v1.28: PER FLIGHT. Every group (flight) with at least one human
-- F-15E has its OWN "Wingman EW" menu and its own Music/Radar state,
-- controlling only that flight's AI wingmen. Two humans in the SAME
-- group share that group's menu (DCS F10 menus are per group).
--
-- SCOPE: "GROUP" (default) only configures other AI units in the
-- SAME GROUP as the flight's human(s). Set WINGMAN_ECM_SCOPE to
-- "COALITION" to also cover every eligible AI aircraft on the side
-- that is NOT in any human F-15E flight - those are controlled by the
-- flight with the lowest groupId on that side (one owner, no conflicts).
-- ============================================================

local WINGMAN_ECM_ENABLED   = true
local WINGMAN_ECM_SCOPE     = "GROUP"  -- "GROUP" or "COALITION"
local WINGMAN_ECM_CHECK_SEC = 5.0      -- wingmen rarely change, no need to poll every tick
local WINGMAN_MENU_NAME     = "Wingman EW"

local ECM_ON_VALUE    = AI.Option.Air.val.ECM_USING.ALWAYS_USE
local ECM_OFF_VALUE   = AI.Option.Air.val.ECM_USING.NEVER_USE
local RADAR_ON_VALUE  = AI.Option.Air.val.RADAR_USING.FOR_SEARCH_IF_REQUIRED  -- DCS's own normal/default AI behavior
local RADAR_OFF_VALUE = AI.Option.Air.val.RADAR_USING.NEVER

-- Aircraft types known to have a REAL jammer modeled by DCS/the
-- module - add more here (e.g. "F-16C_50", "M-2000C",
-- "F-14A-135-GR", "F-14B", "FA-18C_hornet") if your flights mix in
-- other jammer-equipped types.
local WINGMAN_ECM_TYPES = {["F-15ESE"] = true}

local function isHumanControlled(u)
    return safe(function() return u:getPlayerName() ~= nil end, false)
end

-- ---- v1.28: per-FLIGHT state (one per group with a human F-15E) ----
-- S.flights[groupId] = {
--     groupId, side,
--     ecmOn, radarOn,    -- this flight's own Music/Radar toggles
--     knownWingmen,      -- [unitKey] = unit (AI wingmen this flight controls)
--     menuPath,          -- "Wingman EW" submenu path in THIS group's F10
--     lastCheck,         -- last wingman refresh time
-- }
-- S.flightSettings[groupId] = {ecmOn, radarOn}: remembered when a
--     flight disappears (everyone died/left), restored if a human
--     F-15E comes back to that same group.
-- S.wingmanOwner[unitKey] = groupId: each AI wingman is controlled by
--     ONE flight only (matters for COALITION scope).

local function applyWingmanOptions(F, u)
    safe(function()
        local ctrl = u:getController()
        if not ctrl then return end
        ctrl:setOption(AI.Option.Air.id.ECM_USING, F.ecmOn and ECM_ON_VALUE or ECM_OFF_VALUE)
        ctrl:setOption(AI.Option.Air.id.RADAR_USING, F.radarOn and RADAR_ON_VALUE or RADAR_OFF_VALUE)
    end, nil)
end

local function applyToAllKnownWingmen(F)
    for key, u in pairs(F.knownWingmen) do
        if safe(function() return u:isExist() end, false) then
            applyWingmanOptions(F, u)
        else
            F.knownWingmen[key] = nil
            if S.wingmanOwner[key] == F.groupId then S.wingmanOwner[key] = nil end
        end
    end
end

-- Lowest groupId among the flights of a coalition: in COALITION scope,
-- that flight also controls the side's AI aircraft that are NOT in any
-- human F-15E flight (so two flights never fight over the same AI).
local function coalitionOwnerGid(side)
    local best = nil
    for gid, F in pairs(S.flights) do
        if F.side == side and (best == nil or gid < best) then best = gid end
    end
    return best
end

-- Finds eligible AI wingmen for flight F and applies F's CURRENT toggle
-- state to any newly detected one (so a late-joining/respawned wingman
-- picks up whatever that flight has already selected).
local function refreshWingmenList(F, now)
    if not WINGMAN_ECM_ENABLED then return end
    if now - F.lastCheck < WINGMAN_ECM_CHECK_SEC then return end
    F.lastCheck = now

    local function considerUnit(u)
        if not u or not safe(function() return u:isExist() end, false) then return end
        local key = unitKey(u)
        if S.aircraft[key] then return end                 -- a tracked human F-15E itself
        if isHumanControlled(u) then return end            -- never touch another human's aircraft
        local tn = safe(function() return u:getTypeName() end, "?")
        if not WINGMAN_ECM_TYPES[tn] then return end
        local owner = S.wingmanOwner[key]
        if owner and owner ~= F.groupId and S.flights[owner] then return end  -- belongs to another flight
        if not F.knownWingmen[key] then
            F.knownWingmen[key] = u
            S.wingmanOwner[key] = F.groupId
            applyWingmanOptions(F, u)
            env.info("F15E_JAMMER: wingman detected and configured: " .. displayName(u) ..
                " (flight groupId=" .. tostring(F.groupId) .. ")")
        end
    end

    -- The flight's own group always comes first (reached through one of
    -- its tracked human aircraft).
    local g = nil
    for _, A in pairs(S.aircraft) do
        if A.groupId == F.groupId then
            g = safe(function() return A.unit:getGroup() end, nil)
            if g then break end
        end
    end
    if g then
        for _, u in ipairs(safe(function() return g:getUnits() end, {}) or {}) do considerUnit(u) end
    end

    if WINGMAN_ECM_SCOPE == "COALITION" and F.side and coalitionOwnerGid(F.side) == F.groupId then
        local groups = safe(function() return coalition.getGroups(F.side, Group.Category.AIRPLANE) end, {})
        for _, og in ipairs(groups or {}) do
            local ogid = safe(function() return og:getID() end, nil)
            if not (ogid and S.flights[ogid]) then        -- other human flights handle their own group
                for _, u in ipairs(safe(function() return og:getUnits() end, {}) or {}) do considerUnit(u) end
            end
        end
    end
end

-- ---- F10 menu: label = the ACTION available, not the current state ----
local function radarActionLabel(F) return F.radarOn and "Radar Off" or "Radar On" end
local function ecmActionLabel(F)   return F.ecmOn and "Music Off" or "Music On" end

local function removeWingmanItem(F, label)
    if not F.menuPath then return end
    local path = {}
    for i, v in ipairs(F.menuPath) do path[i] = v end
    path[#path + 1] = label
    safe(function() missionCommands.removeItemForGroup(F.groupId, path) end, nil)
end

local onToggleWingmanRadar, onToggleWingmanEcm  -- forward declarations

-- The handler receives the flight's groupId as its argument (DCS
-- passes the 5th argument of addCommandForGroup back to the handler).
local function addWingmanCommand(F, label, handler)
    if not F.menuPath then return end
    safe(function()
        missionCommands.addCommandForGroup(F.groupId, label, F.menuPath, handler, F.groupId)
    end, nil)
end

local function rememberFlightSettings(F)
    S.flightSettings[F.groupId] = {ecmOn = F.ecmOn, radarOn = F.radarOn}
end

onToggleWingmanRadar = function(gid)
    local F = gid and S.flights[gid]
    if not F then return end
    local oldLabel = radarActionLabel(F)
    F.radarOn = not F.radarOn
    rememberFlightSettings(F)
    removeWingmanItem(F, oldLabel)
    addWingmanCommand(F, radarActionLabel(F), onToggleWingmanRadar)
    applyToAllKnownWingmen(F)
    if STATUS_MESSAGES_ENABLED then
        trigger.action.outTextForGroup(F.groupId,
            "EW: Wingmen radar " .. (F.radarOn and "ON" or "OFF"), STATUS_MSG_DURATION_SEC)
    end
end

onToggleWingmanEcm = function(gid)
    local F = gid and S.flights[gid]
    if not F then return end
    local oldLabel = ecmActionLabel(F)
    F.ecmOn = not F.ecmOn
    rememberFlightSettings(F)
    removeWingmanItem(F, oldLabel)
    addWingmanCommand(F, ecmActionLabel(F), onToggleWingmanEcm)
    applyToAllKnownWingmen(F)
    if STATUS_MESSAGES_ENABLED then
        trigger.action.outTextForGroup(F.groupId,
            "EW: Wingmen music (ECM) " .. (F.ecmOn and "ON" or "OFF"), STATUS_MSG_DURATION_SEC)
    end
end

-- IMPORTANT (v1.21): the submenu is created EXPLICITLY via
-- missionCommands.addSubMenuForGroup, and its RETURNED path is what
-- gets reused for every child add/remove afterward - rather than a
-- hand-built {"Wingman EW"} table. Some DCS versions have shown
-- inconsistent behavior letting addCommandForGroup implicitly create
-- a brand-new submenu from an ad-hoc path table.
local function createWingmanMenu(F)
    local path = safe(function()
        return missionCommands.addSubMenuForGroup(F.groupId, WINGMAN_MENU_NAME)
    end, nil)
    if not path then
        env.info("F15E_JAMMER: FAILED to create the 'Wingman EW' F10 submenu for groupId=" .. tostring(F.groupId))
        return
    end
    F.menuPath = path
    addWingmanCommand(F, radarActionLabel(F), onToggleWingmanRadar)
    addWingmanCommand(F, ecmActionLabel(F), onToggleWingmanEcm)
    env.info("F15E_JAMMER: 'Wingman EW' F10 menu created for groupId=" .. tostring(F.groupId))
end

-- v1.26 cleanup idea, now per flight: removes the whole submenu
-- (children included) from that flight's group.
local function removeWingmanMenu(F, reason)
    if not F.menuPath then return end
    local path = F.menuPath
    safe(function() missionCommands.removeItemForGroup(F.groupId, path) end, nil)
    F.menuPath = nil
    env.info("F15E_JAMMER: 'Wingman EW' F10 menu removed from groupId=" .. tostring(F.groupId) ..
        " (" .. tostring(reason) .. ")")
end

-- v1.28: one flight per group that currently has at least one tracked
-- human F-15E. New flights get their menu (with remembered or default
-- settings); flights left without any human F-15E lose their menu and
-- release their wingmen (wingmen keep the last options applied).
local function syncFlights()
    if not WINGMAN_ECM_ENABLED then return end

    local wanted = {}
    for _, A in pairs(S.aircraft) do
        if A.groupId and not wanted[A.groupId] then
            wanted[A.groupId] = safe(function() return A.unit:getCoalition() end, nil)
        end
    end

    for gid, F in pairs(S.flights) do
        if not wanted[gid] then
            removeWingmanMenu(F, "no F-15E player left in the group")
            for key in pairs(F.knownWingmen) do
                if S.wingmanOwner[key] == gid then S.wingmanOwner[key] = nil end
            end
            S.flights[gid] = nil
        end
    end

    for gid, side in pairs(wanted) do
        if not S.flights[gid] then
            local saved = S.flightSettings[gid]
            local ecmOn, radarOn = true, false      -- defaults: Music ON, Radar OFF
            if saved then ecmOn, radarOn = saved.ecmOn, saved.radarOn end
            local F = {
                groupId = gid,
                side = side,
                ecmOn = ecmOn,
                radarOn = radarOn,
                knownWingmen = {},
                menuPath = nil,
                lastCheck = -1000,
            }
            S.flights[gid] = F
            createWingmanMenu(F)
        end
    end
end

-- ============================================================
-- RANGE (60% of the EA-18G's effective range)
-- ============================================================

local function maxJamRangeNm(A)
    -- Reproduces the EA-18G's base formula (base * EA18G_RANGE_MUL)
    -- and applies the additional F-15E-specific factor on top. Under
    -- LOW POWER (partial overheat), range also drops. (v1.27: per
    -- aircraft - A is that aircraft's state.)
    local ea18gEffective = EA18G_BASE_NM * EA18G_RANGE_MUL
    local r = ea18gEffective * F15_RANGE_SCALE
    if A.lowPower then
        r = r * LOW_POWER_RANGE_MUL
    end
    return r
end

-- ============================================================
-- EMITTER SCAN (SAM domain: ground + naval unified)
-- ============================================================

local function unitIsEmitter(u)
    if not u or not safe(function() return u:isExist() end, false) then return false end
    if isExcluded(u) then return false end
    return hasAttr(u, "SAM SR") or hasAttr(u, "SAM TR") or hasAttr(u, "SAM STR")
end

-- v1.27: takes the ENEMY side explicitly (each aircraft may belong to
-- a different coalition; results are cached per side per tick).
local function scanEmitters(side)
    local emitters = {}
    if not side then return emitters end

    -- Ground and naval systems use the SAME SAM SR/TR/STR attributes
    -- in DCS - that's why they go in the same list, only the searched
    -- category differs.
    for _, catg in ipairs({Group.Category.GROUND, Group.Category.SHIP}) do
        local groups = safe(function()
            return coalition.getGroups(side, catg)
        end, {})

        for _, g in ipairs(groups or {}) do
            local units = safe(function() return g:getUnits() end, {})
            for _, u in ipairs(units or {}) do
                if unitIsEmitter(u) then
                    emitters[#emitters+1] = u
                    if #emitters >= MAX_EMITTERS_CONSIDERED then return emitters end
                end
            end
        end
    end
    return emitters
end

-- ============================================================
-- AIR THREAT SCAN (AIR domain: enemy fighters/bombers)
-- Aircraft have no SAM SR/TR/STR attribute - any enemy aircraft
-- within range is eligible; the tier in PRIORITY_TIER decides the
-- weight/danger of each specific type.
-- ============================================================

local function scanAirThreats(side)
    local airThreats = {}
    if not side then return airThreats end

    local groups = safe(function()
        return coalition.getGroups(side, Group.Category.AIRPLANE)
    end, {})

    for _, g in ipairs(groups or {}) do
        local units = safe(function() return g:getUnits() end, {})
        for _, u in ipairs(units or {}) do
            if u and safe(function() return u:isExist() end, false) then
                airThreats[#airThreats+1] = u
                if #airThreats >= MAX_EMITTERS_CONSIDERED then return airThreats end
            end
        end
    end
    return airThreats
end

-- ============================================================
-- SUPPRESSION (temporary ROE WEAPON_HOLD) - mechanism shared by
-- Sets 1 and 2, with different parameters (strength/frequency).
-- Supports two domains: "SAM" (ground/naval, AI.Option.Ground) and
-- "AIR" (enemy aircraft, AI.Option.Air) - same soft-kill technique,
-- different ROE API depending on the controller type.
-- ============================================================

local function safeSetWeaponHold(u)
    return safe(function()
        local ctrl = u:getController()
        if not ctrl then return false end
        ctrl:setOption(AI.Option.Ground.id.ROE, AI.Option.Ground.val.ROE.WEAPON_HOLD)
        return true
    end, false)
end

local function safeSetOpenFire(u)
    return safe(function()
        local ctrl = u:getController()
        if not ctrl then return false end
        ctrl:setOption(AI.Option.Ground.id.ROE, GROUND_ROE_RESTORE_VALUE)
        return true
    end, false)
end

local function safeSetAirWeaponHold(u)
    return safe(function()
        local ctrl = u:getController()
        if not ctrl then return false end
        ctrl:setOption(AI.Option.Air.id.ROE, AI.Option.Air.val.ROE.WEAPON_HOLD)
        return true
    end, false)
end

local function safeSetAirOpenFire(u)
    return safe(function()
        local ctrl = u:getController()
        if not ctrl then return false end
        ctrl:setOption(AI.Option.Air.id.ROE, AIR_ROE_RESTORE_VALUE)
        return true
    end, false)
end

-- Applies suppression with a resistance (ECCM) chance based on tier.
-- setLabel: "OFF" (set 1) or "SPT" (set 2), for debug purposes only.
-- domain: "SAM" (default) or "AIR" - decides which ROE API to use.
local function applySuppression(now, target, tier, holdMin, holdMax, resistBase, setLabel, domain)
    domain = domain or "SAM"
    local tkey = unitKey(target)
    local blkUntil = S.eccmBlock[tkey] or 0
    if now < blkUntil then
        dbg(string.format("[%s/%s] ECCM REACQ still active (%.1fs) tgt=%s", setLabel, domain, blkUntil - now, tkey))
        return
    end

    local roll = _rand()
    if roll < resistBase then
        -- the radar/RWR resisted this pulse: blocks further attempts for a while
        local block = randf(3, 8)
        if tier >= 3 then block = randf(6, 10) end
        S.eccmBlock[tkey] = now + block
        dbg(string.format("[%s/%s] RESIST roll=%.2f<thr=%.2f tier=%d -> reacq %.1fs", setLabel, domain, roll, resistBase, tier, block))
        return
    end

    local hold = randf(holdMin, holdMax)
    local applied
    if domain == "AIR" then
        applied = safeSetAirWeaponHold(target)
    else
        applied = safeSetWeaponHold(target)
    end
    if not applied then return end
    dbg(string.format("[%s/%s] SUPPRESS OK tier=%d hold=%.1fs", setLabel, domain, tier, hold))

    -- v1.23: single "held until" per unit. A new pulse only ever
    -- EXTENDS the hold; each pulse's timer re-opens fire only if no
    -- later pulse has pushed the hold further out (that later
    -- pulse's own timer will do the restore instead).
    local releaseAt = now + hold
    if (S.holdUntil[tkey] or 0) < releaseAt then
        S.holdUntil[tkey] = releaseAt
    end

    timer.scheduleFunction(function(param, t)
        local u = param
        local heldUntil = S.holdUntil[tkey]
        if heldUntil and t < heldUntil - 0.05 then
            return nil  -- a later pulse extended the hold; its timer restores
        end
        S.holdUntil[tkey] = nil
        if u and safe(function() return u:isExist() end, false) then
            if domain == "AIR" then
                safeSetAirOpenFire(u)
            else
                safeSetOpenFire(u)
            end
        end
        return nil
    end, target, releaseAt)
end

-- Applies the LOW POWER modifiers (if active) to the resistance
-- chance and hold duration, before calling applySuppression. Used by
-- Sets 1 and 2 (Set 3 has its own equivalent adjustment inside
-- runDefensive, since it doesn't use applySuppression).
local function lowPowerAdjust(A, resist, holdMin, holdMax)
    if not A.lowPower then return resist, holdMin, holdMax end
    local r = clamp(resist + LOW_POWER_RESIST_ADD, 0, 0.95)
    return r, holdMin * LOW_POWER_HOLD_MUL, holdMax * LOW_POWER_HOLD_MUL
end

-- ============================================================
-- SET 1 - OFFENSIVE: SEARCH radars (SAM SR) + all air threats within
-- range (aircraft have no searching/locked distinction in the DCS
-- API, so any one within range is eligible for this set's weak/broad
-- pulse).
-- ============================================================

local function runOffensive(A, now, emitters, airThreats, maxR)
    local jp = safe(function() return A.unit:getPoint() end, nil)
    if not jp then return false end

    local anyActive = false

    -- SAM domain (ground + naval) - search radars only (SAM SR)
    for _, e in ipairs(emitters) do
        if hasAttr(e, "SAM SR") and safe(function() return e:isExist() end, false) then
            local ep = safe(function() return e:getPoint() end, nil)
            if ep then
                local rangeNm = mToNm(dist2D(jp, ep))
                if rangeNm <= maxR then
                    anyActive = true
                    local tier = tierForUnit(e)
                    -- Offensive: weaker/spaced-out pulse, covers several
                    -- emitters "sweeping" at the same time.
                    local resist = clamp(0.35 + (tier - 1) * 0.10, 0.10, 0.85)
                    resist = clamp(resist + burnThroughAdd(rangeNm), 0, 0.95)
                    local hMin, hMax
                    resist, hMin, hMax = lowPowerAdjust(A, resist, 2, 5)
                    applySuppression(now, e, tier, hMin, hMax, resist, "OFF", "SAM")
                end
            end
        end
    end

    -- AIR domain - any enemy aircraft within range
    for _, a in ipairs(airThreats) do
        if safe(function() return a:isExist() end, false) then
            local ap = safe(function() return a:getPoint() end, nil)
            if ap then
                local rangeNm = mToNm(dist2D(jp, ap))
                if rangeNm <= maxR then
                    anyActive = true
                    local tier = tierForUnit(a)
                    local resist = clamp(0.35 + (tier - 1) * 0.10, 0.10, 0.85)
                    resist = clamp(resist + burnThroughAdd(rangeNm), 0, 0.95)
                    local hMin, hMax
                    resist, hMin, hMax = lowPowerAdjust(A, resist, 2, 5)
                    applySuppression(now, a, tier, hMin, hMax, resist, "OFF", "AIR")
                end
            end
        end
    end

    return anyActive
end

-- ============================================================
-- SET 2 - SPOT-ON: single highest-priority target.
-- DOMAIN PRIORITY: any AIR threat within range automatically beats
-- any SAM, ground or naval, regardless of tier/distance - as
-- specified. Only when no aircraft is within range does the
-- tier/distance formula decide between SAMs
-- (score = tierWeight[tier] / max(rangeNm, 1)).
-- ============================================================

local function bestByScore(jp, maxR, list, filterFn)
    local best, bestScore, bestRange, bestTier = nil, -1, nil, nil

    for _, e in ipairs(list) do
        if filterFn(e) and safe(function() return e:isExist() end, false) then
            local ep = safe(function() return e:getPoint() end, nil)
            if ep then
                local rangeNm = mToNm(dist2D(jp, ep))
                if rangeNm <= maxR then
                    local tier = tierForUnit(e)
                    local w = TIER_WEIGHT[tier] or TIER_WEIGHT[DEFAULT_TIER]
                    local score = w / math.max(rangeNm, 1)
                    if score > bestScore then
                        best, bestScore, bestRange, bestTier = e, score, rangeNm, tier
                    end
                end
            end
        end
    end

    return best, bestTier, bestRange
end

local function runSpotOn(A, now, emitters, airThreats, maxR)
    local jp = safe(function() return A.unit:getPoint() end, nil)
    if not jp then return nil end

    -- AIR domain first - wins whenever any eligible target exists.
    local bestAir, airTier, airRange = bestByScore(jp, maxR, airThreats, function() return true end)
    if bestAir then
        local resist = clamp(0.20 + (airTier - 1) * 0.08, 0.05, 0.60)
        resist = clamp(resist + burnThroughAdd(airRange), 0, 0.95)
        local hMin, hMax
        resist, hMin, hMax = lowPowerAdjust(A, resist, 4, 8)
        applySuppression(now, bestAir, airTier, hMin, hMax, resist, "SPT", "AIR")
        dbg(string.format("SPOT-ON [AIR] target=%s tier=%d rng=%.1fNM", unitKey(bestAir), airTier, airRange))
        return bestAir, airTier, airRange, "AIR"
    end

    -- No aircraft in range - fall back to the SAM domain (ground + naval)
    local bestSam, samTier, samRange = bestByScore(jp, maxR, emitters, function(e)
        return hasAttr(e, "SAM TR") or hasAttr(e, "SAM STR")
    end)
    if bestSam then
        local resist = clamp(0.20 + (samTier - 1) * 0.08, 0.05, 0.60)
        resist = clamp(resist + burnThroughAdd(samRange), 0, 0.95)
        local hMin, hMax
        resist, hMin, hMax = lowPowerAdjust(A, resist, 4, 8)
        applySuppression(now, bestSam, samTier, hMin, hMax, resist, "SPT", "SAM")
        dbg(string.format("SPOT-ON [SAM] target=%s tier=%d rng=%.1fNM", unitKey(bestSam), samTier, samRange))
        return bestSam, samTier, samRange, "SAM"
    end

    return nil
end

-- ============================================================
-- SET 3 - DEFENSIVE: missile disruption against the player
-- ============================================================

-- Fallback only (used when getDesc().guidance is unavailable):
-- known IR/optical missile name fragments, upper-case, plain match.
local IR_NAME_FRAGMENTS = {
    "AIM-9", "AIM_9", "R-73", "R-60", "R-27T", "R-27ET", "R-3S", "R-13",
    "MAGIC", "PYTHON", "IRIS", "ASRAAM", "MICA_T", "MICA-T", "PL-5", "PL-8",
    "IGLA", "STRELA", "STINGER", "MISTRAL", "9M333", "9M37",
}

local function isRadarGuided(weapon)
    local tn = safe(function() return weapon:getTypeName() end, "") or ""
    local guidance = safe(function()
        local d = weapon:getDesc()
        return d and d.guidance
    end, nil)

    if guidance ~= nil then
        local jammable = JAMMABLE_GUIDANCE[guidance] == true
        if not S.loggedGuidance[tn] then
            S.loggedGuidance[tn] = true
            env.info(string.format("F15E_JAMMER: weapon '%s' guidance=%s -> %s",
                tn, tostring(guidance), jammable and "JAMMABLE" or "ignored"))
        end
        return jammable
    end

    -- No descriptor: fall back to the name heuristic.
    local up = string.upper(tn)
    for _, frag in ipairs(IR_NAME_FRAGMENTS) do
        if string.find(up, frag, 1, true) then return false end
    end
    return true
end

local function missileKey(w) return tostring(w) end

local function scheduleMissileKill(weapon, now, delayMax)
    local delay = randf(0.0, delayMax or MISSILE_DISRUPT_DELAY_MAX)
    timer.scheduleFunction(function(param, t)
        local w = param
        if w and safe(function() return w:isExist() end, false) then
            safe(function() w:destroy() end, nil)
        end
        return nil
    end, weapon, now + delay)
end

local JammerEventHandler = {}
function JammerEventHandler:onEvent(e)
    if not e or e.id ~= world.event.S_EVENT_SHOT then return end
    if not e.weapon or not safe(function() return e.weapon:isExist() end, false) then return end
    if not isRadarGuided(e.weapon) then return end

    local tgt = safe(function() return e.weapon:getTarget() end, nil)
    if not tgt then return end

    -- Case 1: missile targets a tracked human F-15E (Set 3 behavior,
    -- ties into THAT aircraft's own heat/ICS system). v1.27: looked up
    -- among all tracked aircraft, not just a single player.
    local tgtKey = safe(function() return unitKey(tgt) end, nil)
    local A = tgtKey and S.aircraft[tgtKey]
    if A then
        A.trackedMissiles[missileKey(e.weapon)] = e.weapon
        dbg("MSL LAUNCH detected against " .. tostring(A.name))

        -- If the system is overheated, the master switch is off, or SET 3
        -- is in MAN with no manual window open (neither AUTO nor a CMD
        -- press within the last 60s), we still track the missile
        -- (bookkeeping), but don't announce "DEFENSIVE ON" - the system
        -- is genuinely offline at this moment.
        local set3Active = A.sw3 or (timer.getTime() < A.manualUntil3)
        if not A.overheated and A.swMaster and set3Active and not A.defState then
            A.defState = true
            reportStatus(A, "DEFENSIVE", true, not A.sw3)
        end
        return
    end

    -- Case 2: missile targets an eligible AI wingman - independent
    -- self-defense mechanic, gated only by the "Music" toggle (see
    -- Wingman EW section above). No thermal system, no ICS switches -
    -- this mirrors the real ALQ-135's always-available self-protection,
    -- not the player's own simulated/limited Set 3.
    -- v1.28: the wingman's OWN flight decides (its Music toggle), and
    -- only that flight is told.
    local gid = WINGMAN_ECM_ENABLED and tgtKey and S.wingmanOwner[tgtKey]
    local F = gid and S.flights[gid]
    if F and F.ecmOn and F.knownWingmen[tgtKey] then
        do
            S.wingmanTrackedMissiles[missileKey(e.weapon)] = {weapon = e.weapon, target = tgt, gid = gid}
            dbg("MSL LAUNCH detected against wingman " .. displayName(tgt))
            if STATUS_MESSAGES_ENABLED then
                trigger.action.outTextForGroup(gid,
                    "EW: Missile inbound on wingman " .. displayName(tgt) .. " - defense engaged",
                    STATUS_MSG_DURATION_SEC)
            end
        end
    end
end
world.addEventHandler(JammerEventHandler)

local function runDefensive(A, now)
    local jp = safe(function() return A.unit:getPoint() end, nil)
    if not jp then return end

    -- Low Power also reduces Set 3's range and success chance, at the
    -- same proportion as Sets 1/2.
    local rangeNm = MISSILE_DISRUPT_RANGE_NM
    local chance = MISSILE_DISRUPT_CHANCE
    if A.lowPower then
        rangeNm = rangeNm * LOW_POWER_RANGE_MUL
        chance = clamp(chance - LOW_POWER_RESIST_ADD, 0, 1)
    end

    for key, w in pairs(A.trackedMissiles) do
        if w and safe(function() return w:isExist() end, false) then
            local wp = safe(function() return w:getPoint() end, nil)
            if wp then
                local rngNm = mToNm(dist2D(jp, wp))
                if rngNm <= rangeNm and not A.missileRolls[key] then
                    A.missileRolls[key] = true
                    local roll = _rand()
                    local success = roll <= chance
                    if success then
                        scheduleMissileKill(w, now)
                    end
                    -- v1.33: unconditional log, same format as the
                    -- wingman one, so both success rates can be
                    -- compared in dcs.log while balancing.
                    env.info(string.format(
                        "F15E_JAMMER: %s Set 3 - missile '%s' at %.1f NM: roll=%.2f chance=%.2f%s -> %s",
                        tostring(A.name),
                        safe(function() return w:getTypeName() end, "?"),
                        rngNm, roll, chance, A.lowPower and " (LOW POWER)" or "",
                        success and "DISRUPT scheduled" or "failed - pilot must defend"))
                end
            end
        else
            A.trackedMissiles[key] = nil
            A.missileRolls[key] = nil
        end
    end

    -- All tracked missiles have resolved (destroyed, impacted, or
    -- otherwise ceased to exist) - Defensive goes back to OFF.
    if A.defState and next(A.trackedMissiles) == nil then
        A.defState = false
        reportStatus(A, "DEFENSIVE", false)
    end
end

-- ============================================================
-- SET 3 FOR WINGMEN - independent self-defense missile disruption
-- ============================================================
-- Deliberately separate from runDefensive() above (the player's own
-- Set 3): no heat, no ICS switches, no overheat lockout. Gated only
-- by S.wingmenEcmOn ("Music" in the F10 Wingman EW menu) - this is
-- meant to reinforce the wingman's real, always-on ALQ-135
-- self-protection, not to simulate a limited/heat-constrained system
-- the way the player's own F-15E does. Since v1.24 it uses its OWN
-- constants (WINGMAN_MISSILE_DISRUPT_RANGE_NM/CHANCE/DELAY_MAX, see
-- CONFIG near the top), so wingman survivability can be tuned
-- without touching the player's Set 3.
local function runWingmanMissileDefense(now)
    if not WINGMAN_ECM_ENABLED then return end

    for key, entry in pairs(S.wingmanTrackedMissiles) do
        local w, tgt = entry.weapon, entry.target
        -- v1.28: gated by the wingman's OWN flight Music toggle. If the
        -- flight is gone or Music is off, the roll simply doesn't
        -- happen (same as v1.22-v1.27 with Music off).
        local F = S.flights[entry.gid]
        if not (F and F.ecmOn) then w = nil end
        local wExists = w and safe(function() return w:isExist() end, false)
        local tgtExists = tgt and safe(function() return tgt:isExist() end, false)

        if wExists and tgtExists then
            local wp = safe(function() return w:getPoint() end, nil)
            local tp = safe(function() return tgt:getPoint() end, nil)
            if wp and tp then
                local rngNm = mToNm(dist2D(tp, wp))
                if rngNm <= WINGMAN_MISSILE_DISRUPT_RANGE_NM and not S.wingmanMissileRolls[key] then
                    S.wingmanMissileRolls[key] = true
                    local roll = _rand()
                    local success = roll <= WINGMAN_MISSILE_DISRUPT_CHANCE
                    if success then
                        scheduleMissileKill(w, now, WINGMAN_MISSILE_DISRUPT_DELAY_MAX)
                    end
                    -- Unconditional log (v1.24) - lets testers measure the
                    -- real success rate in dcs.log while tuning the
                    -- WINGMAN_MISSILE_DISRUPT_* constants.
                    env.info(string.format(
                        "F15E_JAMMER: wingman %s - missile '%s' at %.1f NM: roll=%.2f chance=%.2f -> %s",
                        displayName(tgt),
                        safe(function() return w:getTypeName() end, "?"),
                        rngNm, roll, WINGMAN_MISSILE_DISRUPT_CHANCE,
                        success and "DISRUPT scheduled" or "failed"))
                end
            end
        else
            S.wingmanTrackedMissiles[key] = nil
            S.wingmanMissileRolls[key] = nil
        end
    end
end

-- ============================================================
-- COCKPIT SWITCHES - reads the state file written by
-- F15E_Jammer_Switches_Export.lua (Export.lua) and updates
-- S.swMaster/sw1/sw2/sw3. If the file doesn't exist or can't be
-- read, keeps the last known state (or the "everything on" default).
-- ============================================================

-- v1.27: A = the aircraft the file belongs to (see findSwitchHost()),
-- or nil if none could be identified. The file is still read (and the
-- CMD counter still tracked) when A is nil, so a stale counter can
-- never "arm" sets later when a host aircraft appears.
local function updateSwitchState(now, A)
    if not SWITCH_STATE_FILE then return end  -- lfs unavailable in this environment
    if now - S.lastSwitchCheck < SWITCH_POLL_SEC then return end
    S.lastSwitchCheck = now

    local fOk, f, ferr = pcall(io.open, SWITCH_STATE_FILE, "r")
    if not fOk or not f then
        env.info("F15E_JAMMER: could not open " .. tostring(SWITCH_STATE_FILE) .. " error=" .. tostring(ferr))
        return
    end

    local content = safe(function()
        local c = f:read("*a")
        f:close()
        return c
    end, nil)
    if not content then return end

    -- Periodic log (once per poll, 1x/s) of the raw content read -
    -- temporary diagnostic point to compare against Export.lua's
    -- write logs and find where the information gets lost.
    -- (verbose log removed after confirming it works - v1.15 had
    -- this on for diagnostics, now resolved)

    local m, s1, s2, s3, cmdCount = content:match("(%d),(%d),(%d),(%d),(%d+)")
    if not m then
        env.info("F15E_JAMMER: content didn't match expected pattern -> '" .. tostring(content) .. "'")
        return
    end

    -- CMD press detection via the monotonic counter (avoids a race
    -- between the Export script's write rate and our read rate).
    -- Only compares after the first read, so we don't "arm"
    -- everything off a stale value the moment the mission loads.
    local count = tonumber(cmdCount)
    local cmdPressed = false
    if count then
        if S.lastCmdPressCount == nil then
            S.lastCmdPressCount = count
        elseif count > S.lastCmdPressCount then
            S.lastCmdPressCount = count
            cmdPressed = true
        end
    end

    if not A then return end  -- v1.27: no aircraft owns this file right now

    local prevMaster = A.swMaster
    A.swMaster = (m == "1")
    A.sw1 = (s1 == "1")
    A.sw2 = (s2 == "1")
    A.sw3 = (s3 == "1")
    A.switchesRead = true  -- v1.25: for the F10 status report

    -- Unconditional log (doesn't depend on DEBUG_MESSAGES) whenever
    -- the master switch changes state - helps diagnose whether the
    -- switch reading matches what the pilot actually did.
    if A.swMaster ~= prevMaster then
        env.info(string.format(
            "F15E_JAMMER: ICS master (%s) changed to %s (raw='%s', full line='%s')",
            tostring(A.name), tostring(A.swMaster), m, content))
    end

    if cmdPressed and A.swMaster then
        -- Each set in MAN gets armed/refreshed by this press;
        -- sets in AUTO are unaffected (they already work
        -- automatically, independent of CMD).
        if not A.sw1 then A.manualUntil1 = now + MANUAL_TRIGGER_DURATION_SEC end
        if not A.sw2 then A.manualArmed2 = true end
        if not A.sw3 then A.manualUntil3 = now + MANUAL_TRIGGER_DURATION_SEC end
        dbg("CMD pressed - arming sets in MAN")
    end
end

-- ============================================================
-- THERMAL MANAGEMENT - accumulates heat per active set, applies LOW
-- POWER and OVERHEAT (locks everything out, faithful to the original
-- EA-18G - confirmed with the user that Set 3 also stops during
-- lockout).
-- ============================================================

local function updateHeat(A, now)
    -- Already locked out: just wait it out, cooling down.
    if A.overheated then
        if now >= A.lockoutUntil then
            A.overheated = false
            A.lowPower = false
            reportStatus(A, "OVERHEAT", false)
        else
            A.heat = clamp(A.heat - HEAT_COOL_RATE * JAM_TICK_SEC, 0, 100)
            return
        end
    end

    local rate = 0
    if A.offState then rate = rate + HEAT_RATE_OFFENSIVE end
    if A.spotState then rate = rate + HEAT_RATE_SPOTON end
    if A.defState then rate = rate + HEAT_RATE_DEFENSIVE end
    if rate <= 0 then rate = -HEAT_COOL_RATE end

    A.heat = clamp(A.heat + rate * JAM_TICK_SEC, 0, 100)

    if DEBUG_MESSAGES then
        dbg(string.format("HEAT %.1f%% low=%s over=%s", A.heat, tostring(A.lowPower), tostring(A.overheated)))
    end

    if A.heat >= HEAT_OVERHEAT_THRESHOLD then
        A.overheated = true
        A.lockoutUntil = now + HEAT_LOCKOUT_SEC
        reportStatus(A, "OVERHEAT", true)

        -- Single shared system - everything locks out together,
        -- including Set 3.
        if A.offState then
            A.offState = false
            reportStatus(A, "OFFENSIVE", false)
        end
        if A.spotState then
            A.spotState = false
            A.spotTargetKey = nil
            reportStatus(A, "SPOT", false)
        end
        if A.defState then
            A.defState = false
            reportStatus(A, "DEFENSIVE", false)
        end

        A.lowPower = false
        return
    end

    if A.heat >= HEAT_LOW_POWER_THRESHOLD then
        if not A.lowPower then
            A.lowPower = true
            reportStatus(A, "LOWPOWER", true)
        end
    elseif A.heat < (HEAT_LOW_POWER_THRESHOLD - HEAT_LOW_POWER_HYSTERESIS) then
        if A.lowPower then
            A.lowPower = false
            reportStatus(A, "LOWPOWER", false)
        end
    end
end

-- ============================================================
-- MAIN LOOP
-- ============================================================

-- v1.27: the enemy scans are shared by every aircraft of the same
-- coalition within one tick (scanCache[enemySide] = {emitters, air}),
-- so N players don't mean N full scans.
local function getScan(scanCache, side)
    if not side then return {}, {} end
    local c = scanCache[side]
    if not c then
        c = { emitters = scanEmitters(side), air = scanAirThreats(side) }
        scanCache[side] = c
    end
    return c.emitters, c.air
end

-- v1.27: runs one jamming cycle for ONE aircraft (A). The tick counter
-- and the cockpit-switch read now happen once per tick in mainLoop.
local function jamCycle(A, now, scanCache)
    if not A.unit or not safe(function() return A.unit:isExist() end, false) then return end

    -- System fully locked out due to overheating - faithful to the
    -- original EA-18G, nothing runs (not even Set 3) until the
    -- cooldown finishes.
    if A.overheated then
        updateHeat(A, now)
        return
    end

    -- Master switch (ICS ON/OFF) off - all 3 sets stop together,
    -- same behavior as overheat, but without triggering a thermal
    -- lockout (it's just the pilot switching the system off).
    if not A.swMaster then
        if A.offState then A.offState = false; reportStatus(A, "OFFENSIVE", false) end
        if A.spotState then A.spotState = false; A.spotTargetKey = nil; reportStatus(A, "SPOT", false) end
        if A.defState then A.defState = false; reportStatus(A, "DEFENSIVE", false) end
        updateHeat(A, now)
        return
    end

    -- Each set is active if: (a) its switch is in AUTO, or (b) it's
    -- in MAN but was manually triggered via CMD and that trigger
    -- window is still valid (Sets 1/3: fixed 60s; Set 2: for as long
    -- as the "lock" lasts, see below).
    local set1Active = A.sw1 or (now < A.manualUntil1)
    local set3Active = A.sw3 or (now < A.manualUntil3)

    if (S.tickCount % SCAN_EVERY_N_TICKS) ~= 0 then
        -- still runs the defensive set every tick (missiles are
        -- urgent), if Set 3 is active (AUTO or within its manual window)
        if set3Active then
            runDefensive(A, now)
        elseif A.defState then
            A.defState = false
            reportStatus(A, "DEFENSIVE", false)
        end
        updateHeat(A, now)
        return
    end

    local maxR = maxJamRangeNm(A)
    local emitters, airThreats = getScan(scanCache, enemySideOf(A.unit))

    -- Set 1: AUTO always runs; in MAN, only runs within the 60s
    -- window opened by the last CMD press.
    local offActive = false
    if set1Active then
        offActive = runOffensive(A, now, emitters, airThreats, maxR)
    end

    -- Set 2: AUTO always runs; in MAN, only runs while A.manualArmed2
    -- is true (armed by the last CMD press). If no valid target is
    -- found this cycle, it disarms - the "duration" is the lock
    -- itself, no fixed timer.
    local spotTarget, spotTier, spotRange, spotDomain
    local set2Active = A.sw2 or A.manualArmed2
    if set2Active then
        spotTarget, spotTier, spotRange, spotDomain = runSpotOn(A, now, emitters, airThreats, maxR)
        if not A.sw2 and spotTarget == nil then
            A.manualArmed2 = false  -- the "lock" is gone, needs a fresh CMD to rearm
        end
    end

    if set3Active then
        runDefensive(A, now)
    elseif A.defState then
        A.defState = false
        reportStatus(A, "DEFENSIVE", false)
    end

    -- --------------------------------------------------------------
    -- ON/OFF messages - only on state transition (not every cycle)
    -- --------------------------------------------------------------

    if offActive ~= A.offState then
        A.offState = offActive
        reportStatus(A, "OFFENSIVE", offActive, not A.sw1)
    end

    local spotOn = spotTarget ~= nil
    if spotOn ~= A.spotState then
        A.spotState = spotOn
        if spotOn then
            A.spotTargetKey = unitKey(spotTarget)
            local desc = describeThreat(spotTarget, spotTier, spotRange, spotDomain)
            if not A.sw2 then desc = desc .. " (MANUAL)" end
            reportStatus(A, "SPOT", true, desc)
        else
            A.spotTargetKey = nil
            reportStatus(A, "SPOT", false)
        end
    elseif spotOn then
        -- Still ON, but the priority target changed (e.g. a more
        -- dangerous/closer threat took over, or an aircraft entered
        -- range and took priority over a SAM) - re-announce with the
        -- new name.
        local newKey = unitKey(spotTarget)
        if newKey ~= A.spotTargetKey then
            A.spotTargetKey = newKey
            local desc = describeThreat(spotTarget, spotTier, spotRange, spotDomain)
            if not A.sw2 then desc = desc .. " (MANUAL)" end
            reportStatus(A, "SPOT", true, desc)
        end
    end

    -- v1.25: remembered for the on-demand F10 status report (range is
    -- recomputed live when the report is requested).
    A.spotTarget, A.spotTier, A.spotDomain = spotTarget, spotTier, spotDomain

    updateHeat(A, now)
end

-- ============================================================
-- STATUS MESSAGES - controlled by the STATUS_MESSAGES_MODE flag at
-- the top of the file (ON/OFF). No F10 menu - direct script editing,
-- kept simple for the testing phase.
-- ============================================================

-- ============================================================
-- F10 "EW Status" REPORT (v1.25) - on-demand snapshot of the whole
-- system. Shown ONLY when the crew asks for it (F10 -> Other ->
-- "EW Status"), so it works even with STATUS_MESSAGES_MODE = "OFF"
-- and never adds screen clutter on its own.
-- ============================================================

local STATUS_MENU_NAME       = "EW Status"
local STATUS_REPORT_SEC      = 12   -- how long the report stays on screen

-- One line per set: mode (AUTO/MAN) + what it is doing right now.
local function setLine(n, name, isAuto, isActive, manualInfo, activeInfo)
    local mode = isAuto and "AUTO" or "MAN"
    local what
    if isActive then
        what = activeInfo or "ACTIVE"
        if not isAuto and manualInfo then what = what .. " (" .. manualInfo .. ")" end
    elseif not isAuto and manualInfo then
        what = manualInfo
    elseif isAuto then
        what = "standby"
    else
        what = "idle (press CMD)"
    end
    return string.format("SET %d %-10s %-4s - %s", n, name, mode, what)
end

-- v1.27: report block for ONE aircraft (A). When the group has more
-- than one tracked human F-15E, each block is headed by that
-- aircraft's player name, so every crew sees its OWN status.
local function buildAircraftReport(A, now, lines)
    local header = "EW STATUS"
    if (S.groupCounts[A.groupId] or 0) > 1 then
        header = header .. " - " .. tostring(A.name)
    end
    lines[#lines+1] = header

    -- System / thermal line
    local thermal
    if A.overheated then
        thermal = string.format("OVERHEAT - offline %ds", math.max(0, math.ceil(A.lockoutUntil - now)))
    elseif A.lowPower then
        thermal = "LOW POWER"
    else
        thermal = "NORMAL"
    end
    lines[#lines+1] = string.format("ICS %s | Heat %d%% %s | Range %.0f NM",
        A.swMaster and "ON" or "OFF", math.floor(A.heat + 0.5), thermal, maxJamRangeNm(A))

    if not A.swMaster then
        lines[#lines+1] = "All sets OFF (ICS master switch)"
    elseif A.overheated then
        lines[#lines+1] = "All sets OFF (thermal lockout)"
    else
        -- Set 1
        local man1 = (now < A.manualUntil1)
            and string.format("armed %ds", math.ceil(A.manualUntil1 - now)) or nil
        lines[#lines+1] = setLine(1, "OFFENSIVE", A.sw1, A.offState, man1, "ACTIVE")

        -- Set 2 (live range to the current spot target)
        local spotInfo
        if A.spotState and A.spotTarget and safe(function() return A.spotTarget:isExist() end, false) then
            local jp = safe(function() return A.unit:getPoint() end, nil)
            local tp = safe(function() return A.spotTarget:getPoint() end, nil)
            local rng = (jp and tp) and mToNm(dist2D(jp, tp)) or 0
            spotInfo = "ON " .. describeThreat(A.spotTarget, A.spotTier or DEFAULT_TIER, rng, A.spotDomain)
        end
        local man2 = A.manualArmed2 and "armed (until lock lost)" or nil
        lines[#lines+1] = setLine(2, "SPOT", A.sw2, A.spotState, man2, spotInfo)

        -- Set 3
        local nMsl = 0
        for _ in pairs(A.trackedMissiles) do nMsl = nMsl + 1 end
        local man3 = (now < A.manualUntil3)
            and string.format("armed %ds", math.ceil(A.manualUntil3 - now)) or nil
        lines[#lines+1] = setLine(3, "DEFENSIVE", A.sw3, A.defState, man3,
            string.format("ACTIVE - %d missile(s) tracked", nMsl))
    end

    -- Where the switch state comes from (helps spot an Export.lua
    -- that isn't installed/working, and explains multiplayer clients)
    if not SWITCH_STATE_FILE then
        lines[#lines+1] = "Switches: N/A (io/lfs sanitized) - all AUTO"
    elseif S.switchHostKey ~= A.key then
        lines[#lines+1] = "Switches: host only in multiplayer - all AUTO"
    elseif not A.switchesRead then
        lines[#lines+1] = "Switches: no data from Export.lua - all AUTO"
    end
end

-- Full report for one GROUP: one block per tracked human F-15E in it,
-- plus the Wingman EW line if this is the primary aircraft's group.
local function buildStatusReport(gid, now)
    local lines = {}
    for _, k in ipairs(sortedAircraftKeys()) do
        local A = S.aircraft[k]
        if A.groupId == gid then
            if #lines > 0 then lines[#lines+1] = "" end
            buildAircraftReport(A, now, lines)
        end
    end
    if #lines == 0 then return nil end

    -- Wingmen (independent of ICS/heat) - this flight's own (v1.28).
    local F = WINGMAN_ECM_ENABLED and S.flights[gid]
    if F then
        local nWing = 0
        for _ in pairs(F.knownWingmen) do nWing = nWing + 1 end
        lines[#lines+1] = string.format("Wingmen: %d | Music %s | Radar %s",
            nWing, F.ecmOn and "ON" or "OFF", F.radarOn and "ON" or "OFF")
    end

    return table.concat(lines, "\n")
end

local function onStatusRequest(gid)
    if not gid then return end
    local text = safe(function() return buildStatusReport(gid, timer.getTime()) end, nil)
    if not text then
        text = "EW STATUS: unavailable (see dcs.log)"
        env.info("F15E_JAMMER: buildStatusReport failed for groupId=" .. tostring(gid))
    end
    trigger.action.outTextForGroup(gid, text, STATUS_REPORT_SEC, true)
end

-- v1.27: one "EW Status" item per group that currently has at least
-- one tracked human F-15E. Items are created for new groups and
-- removed (v1.26 cleanup idea) from groups that no longer have one -
-- slot change, death, ejection, leaving the slot.
local function syncStatusMenus()
    local wanted = {}
    for _, A in pairs(S.aircraft) do
        if A.groupId then wanted[A.groupId] = true end
    end

    for gid, path in pairs(S.statusMenus) do
        if not wanted[gid] then
            safe(function() missionCommands.removeItemForGroup(gid, path) end, nil)
            S.statusMenus[gid] = nil
            env.info("F15E_JAMMER: 'EW Status' F10 item removed from groupId=" .. tostring(gid) ..
                " (no F-15E player left in it)")
        end
    end

    for gid in pairs(wanted) do
        if not S.statusMenus[gid] then
            local path = safe(function()
                return missionCommands.addCommandForGroup(gid, STATUS_MENU_NAME, nil, onStatusRequest, gid)
            end, nil)
            if path then
                S.statusMenus[gid] = path
                env.info("F15E_JAMMER: 'EW Status' F10 item created for groupId=" .. tostring(gid))
            else
                env.info("F15E_JAMMER: FAILED to create the 'EW Status' F10 item for groupId=" .. tostring(gid))
            end
        end
    end
end

-- v1.29/v1.30: the AutoLoader prepends F15E_JAMMER_TOKEN = '<token>'
-- (one per mission) to this file's code. We remember it and stop if a
-- different, newer token ever replaces ours (guarantees a single
-- running copy). Loaded manually via DO SCRIPT FILE, MY_TOKEN is
-- "manual" and nothing is ever stopped.
local MY_TOKEN = safe(function() return rawget(_G, "F15E_JAMMER_TOKEN") end, nil) or "manual"

local function stillCurrentCopy()
    if MY_TOKEN ~= "manual" then
        local current = safe(function() return rawget(_G, "F15E_JAMMER_TOKEN") end, nil)
        if current ~= nil and current ~= MY_TOKEN then
            env.info("F15E_JAMMER: superseded by a newer copy (token " .. tostring(current) ..
                ", mine " .. tostring(MY_TOKEN) .. ") - this copy stops")
            return false
        end
    end
    return true
end

local function mainLoop(_, time)
    if not stillCurrentCopy() then return nil end
    updatePlayers()

    -- v1.28: one Wingman EW menu per flight, then one EW Status item per
    -- group (both follow the tracked aircraft, and are removed when a
    -- group has no human F-15E left). Wingman menu first, to keep the
    -- F10 order of previous versions.
    syncFlights()
    syncStatusMenus()

    for _, F in pairs(S.flights) do
        refreshWingmenList(F, time)
    end
    runWingmanMissileDefense(time)

    if next(S.aircraft) then
        S.tickCount = S.tickCount + 1

        -- Cockpit switches: read once per tick, applied only to the
        -- aircraft the file belongs to (the host's).
        S.switchHostKey = findSwitchHost()
        updateSwitchState(time, S.switchHostKey and S.aircraft[S.switchHostKey] or nil)

        local scanCache = {}
        for _, k in ipairs(sortedAircraftKeys()) do
            jamCycle(S.aircraft[k], time, scanCache)
        end
    end

    return time + JAM_TICK_SEC
end

env.info("F15E_JAMMER: v1.33 script loaded in the mission environment (token " .. tostring(MY_TOKEN) ..
    "), searching for F-15E players")
timer.scheduleFunction(mainLoop, {}, timer.getTime() + 1)
