-- xmonad (X11). Recompiled by `xmonad --recompile`; super+alt+w recompiles,
-- restarts xmonad in place (windows stay) and reloads the bar.
--
-- Pieces around it:
--   ~/.config/xmonad/autostart   session programs (picom, quickshell, dunst, ...)
--   ~/.config/picom/picom.conf   animations, shadows, rounded corners, blur
--   ~/.config/quickshell/        top bar + launcher; reads the state that
--                                barLog (bottom of this file) publishes
--
-- super+s opens the key overview (quickshell/Help.qml). Keys are in `myKeys`.

import XMonad
import qualified XMonad.StackSet as W

import XMonad.Actions.DynamicProjects
import XMonad.Actions.CycleWS (nextWS, prevWS, toggleOrView, toggleWS)
import XMonad.Actions.Navigation2D
import XMonad.Actions.UpdatePointer (updatePointer)
import XMonad.Hooks.EwmhDesktops (addEwmhWorkspaceSort, ewmh, ewmhFullscreen)
import XMonad.Hooks.InsertPosition (Focus (Newer), Position (End), insertPosition)
import XMonad.Hooks.ManageDocks (ToggleStruts (..), avoidStruts, docks)
import XMonad.Hooks.ManageHelpers (doCenterFloat, doFullFloat, isDialog)
import XMonad.Hooks.SetWMName (setWMName)
import XMonad.Hooks.StatusBar (xmonadPropLog')
import XMonad.Hooks.WindowSwallowing (swallowEventHook)
import XMonad.Hooks.UrgencyHook (NoUrgencyHook (..), focusUrgent, readUrgents, withUrgencyHook)
import XMonad.Layout.MultiToggle (Toggle (..), mkToggle, single)
import XMonad.Layout.MultiToggle.Instances (StdTransformers (NBFULL))
import XMonad.Layout.NoBorders (smartBorders)
import XMonad.Layout.Renamed (Rename (Replace), renamed)
import XMonad.Layout.ResizableTile (MirrorResize (..), ResizableTall (..))
import XMonad.Layout.Spacing (Border (..), spacingRaw, toggleScreenSpacingEnabled, toggleWindowSpacingEnabled)
import XMonad.Layout.ThreeColumns (ThreeCol (..))
import XMonad.Prompt
import XMonad.Prompt.FuzzyMatch (fuzzyMatch, fuzzySort)
import XMonad.Util.EZConfig (mkKeymap, readKeySequence)
import XMonad.Util.NamedScratchpad
import XMonad.Util.WorkspaceCompare (filterOutWs, getSortByIndex)

import Control.Exception (SomeException, try)
import Control.Monad (forM, unless, when)
import Data.Char (isSpace, ord, toLower)
import Data.List (elemIndex, intercalate, sortOn)
import Data.Monoid (All (..))
import qualified Data.Map as M
import Data.Maybe (fromMaybe, isNothing, listToMaybe)
import System.Directory (doesFileExist, doesPathExist)
import System.Environment (lookupEnv, setEnv)
import System.Exit (exitSuccess)
import System.Posix.Process (executeFile)
import Text.Printf (printf)

-- ---- look --------------------------------------------------------------------
-- black/grey/red theme, same palette as wezterm / quickshell / dunst

colBorder, colFocused :: String
colBorder  = "#1c1c1c"
colFocused = "#c42a30"

myWorkspaces :: [WorkspaceId]
myWorkspaces = map show [1 .. 9 :: Int]

-- ---- layouts -----------------------------------------------------------------
-- tall: master left, stack right | wide: master on top | cols: master in the
-- middle | full: one window at a time. super+m / super+space cycles them; the
-- new layout's name pops up in the middle of the screen (layoutOsd).

myLayout =
  avoidStruts . mkToggle (single NBFULL) . smartBorders . gaps $
    renamed [Replace "tall"] tall
      ||| renamed [Replace "wide"] (Mirror tall)
      ||| renamed [Replace "cols"] (ThreeColMid 1 (3 / 100) (1 / 2))
      ||| renamed [Replace "full"] Full
  where
    tall = ResizableTall 1 (3 / 100) (1 / 2) []
    -- 12px between windows and around the screen edge, like the bspwm setup
    gaps = spacingRaw False (Border 6 6 6 6) True (Border 6 6 6 6) True

-- ---- scratchpads -------------------------------------------------------------
-- Floating windows that drop down over everything and hide again with the
-- same key: a terminal (super+` or super+'), btop (super+b), today's notes
-- (super+o), a calculator (super+c) and Slack (super+shift+n).
-- --always-new-process: a wezterm started while another one runs would
-- otherwise open its window in the running process, without the --class,
-- and xmonad would never recognise it as the scratchpad.

scratchpads :: [NamedScratchpad]
scratchpads =
  [ NS "term" "wezterm start --always-new-process --class scratch-term" (isClass "scratch-term") (centered 0.6 0.55)
  , NS "btop" "wezterm start --always-new-process --class scratch-btop -- btop" (isClass "scratch-btop") (centered 0.7 0.7)
  , -- today's notes: ~/notes/YYYY-MM-DD.md in nvim
    NS "notes" (wez "scratch-notes" "sh -c 'mkdir -p \"$HOME/notes\" && exec nvim \"$HOME/notes/$(date +%F).md\"'") (isClass "scratch-notes") (centered 0.55 0.7)
  , NS "calc" (wez "scratch-calc" "qalc") (isClass "scratch-calc") (centered 0.35 0.45)
  , -- Slack as a drop-down instead of a tiled window
    NS "slack" "slack" (className =? "Slack") (centered 0.8 0.8)
  ]
  where
    wez cls cmd = "wezterm start --always-new-process --class " ++ cls ++ " -- " ++ cmd
    isClass c = className =? c <||> appName =? c
    centered w h = customFloating $ W.RationalRect ((1 - w) / 2) ((1 - h) / 2) w h

-- ---- window rules ------------------------------------------------------------

myManageHook :: ManageHook
myManageHook =
  composeAll
    [ title =? "qs-launcher" --> doFullFloat -- quickshell launcher overlay
    , title =? "qs-help" --> doFullFloat -- quickshell key overview (super+s)
    , title =? "qs-clip" --> doFullFloat -- quickshell clipboard history (super+v)
    , title =? "qs-dmenu" --> doFullFloat -- quickshell picker for scripts (bin/qs-dmenu)
    , className =? "Pavucontrol" --> doCenterFloat
    , className =? "pavucontrol" --> doCenterFloat
    , className =? "Blueman-manager" --> doCenterFloat
    , className =? "flameshot" --> doFullFloat
    , isDialog --> doCenterFloat
    ]
    <> namedScratchpadManageHook scratchpads
    -- new windows go to the end of the stack instead of replacing the master
    <> insertPosition End Newer

-- ---- keys --------------------------------------------------------------------
-- super = M, alt = M1. Commands run under /bin/sh. Punctuation keys are
-- written as the character ("M-[", "M-`"); EZConfig silently drops names it
-- does not know (<grave>, <bracketleft>, ...), so the startup hook runs
-- checkKeys, which pops up a message about any such binding.

myKeys :: [(String, X ())]
myKeys =
  -- apps
  [ ("M-<Return>", spawn "wezterm")
  , ("M-q", spawn "qutebrowser || firefox-esr")
  , ("M-r", spawn "quickshell ipc call launcher toggle")
  , ("M-s", spawn "quickshell ipc call help toggle")
  -- Slack drop-down (starts it if needed). super+n itself stays free:
  -- wezterm opens a new window in the current directory with it
  , ("M-S-n", namedScratchpadAction scratchpads "slack")
  , ("M-o", namedScratchpadAction scratchpads "notes")
  , ("M-c", namedScratchpadAction scratchpads "calc")
  , ("M-v", spawn "quickshell ipc call clipboard toggle") -- clipboard history
  , -- focus mode: pause / resume all notifications (bar shows it)
    ("M-d", spawn "dunstctl set-paused toggle")
  , -- projects (~/.config/xmonad/projects): switch / send the window there
    ("M-S-p", switchProjectPrompt promptConf)
  , ("M-C-p", shiftToProjectPrompt promptConf)
  , ("M-`", namedScratchpadAction scratchpads "term")
  , ("M-'", namedScratchpadAction scratchpads "term")
  , ("M-b", namedScratchpadAction scratchpads "btop")
  , -- Bitwarden to the clipboard, entry picked by name (bin/bw-copy)
    ("M-S-b", spawn "bw-copy")
  , ("M-C-b", spawn "bw-copy user")
  , ("M-M1-b", spawn "bw-copy totp")
  , -- session
    ("M-S-e", io exitSuccess)
  , ("M-M1-w", spawn reload)
  , ("M-M1-l", spawn "i3lock -n -c 0a0a0a")
  , ("M-M1-t", spawn "touchpad-toggle")
  , ("<XF86TouchpadToggle>", spawn "touchpad-toggle")
  , -- focus
    ("M-h", windowGo L False)
  , ("M-l", windowGo R False)
  , ("M-<Left>", windowGo L False)
  , ("M-<Right>", windowGo R False)
  , ("M-<Up>", windowGo U False)
  , ("M-<Down>", windowGo D False)
  , ("M-k", windowGo U False) -- the window above / below (never sideways)
  , ("M-j", windowGo D False)
  , ("M-<Tab>", toggleWS)
  , ("M-u", focusUrgent) -- jump to the window that asked for attention
  , -- move
    ("M-S-h", windowSwap L False)
  , ("M-S-l", windowSwap R False)
  , ("M-S-<Left>", windowSwap L False)
  , ("M-S-<Right>", windowSwap R False)
  , ("M-S-<Up>", windowSwap U False)
  , ("M-S-<Down>", windowSwap D False)
  , ("M-S-k", prevWS) -- previous / next workspace
  , ("M-S-j", nextWS)
  , ("M-S-<Return>", windows W.swapMaster)
  , -- windows
    ("M-S-c", kill)
  , ("M-t", toggleFloat)
  , ("M-f", layoutOsd $ sendMessage (Toggle NBFULL) >> sendMessage ToggleStruts)
  , ("M-m", layoutOsd $ sendMessage NextLayout)
  , ("M-<Space>", layoutOsd $ sendMessage NextLayout)
  , ("M-S-<Space>", layoutOsd $ asks (layoutHook . config) >>= setLayout)
  , ("M-g", toggleScreenSpacingEnabled >> toggleWindowSpacingEnabled)
  , ("M-[", sendMessage Shrink)
  , ("M-]", sendMessage Expand)
  , ("M-S-[", sendMessage MirrorShrink)
  , ("M-S-]", sendMessage MirrorExpand)
  , ("M-=", sendMessage (IncMasterN 1))
  , ("M--", sendMessage (IncMasterN (-1)))
  , -- screenshots / recording / tools
    -- (`grab`: wait a moment so the selection tools are not fighting the
    -- key that is still held down, or each other on key repeat)
    ("M-S-s", grab "shot region")
  , ("M-C-S-s", grab "flameshot gui || shot region")
  , ("<Print>", grab "shot region")
  , ("M-C-s", spawn "shot window")
  , ("M-S-r", grab "screenrec region")
  , ("M-C-r", spawn "screenrec output")
  , ("M-M1-r", grab "screenrec region audio")
  , ("M-p", grab "grabc 2>/dev/null | tr -d '\\n' | xclip -selection clipboard")
  , ("M-.", spawn "quickshell ipc call launcher emoji")
  , ("M-S-t", grab "ocr-clip")
  , ("M-S-a", spawn "pkill -x pw-loopback || pw-loopback")
  , -- media keys
    ("<XF86AudioRaiseVolume>", spawn "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+")
  , ("<XF86AudioLowerVolume>", spawn "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%-")
  , ("<XF86AudioMute>", spawn "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
  , ("<XF86AudioMicMute>", spawn "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")
  , ("<XF86AudioPlay>", spawn "playerctl play-pause")
  , ("<XF86AudioNext>", spawn "playerctl next")
  , ("<XF86AudioPrev>", spawn "playerctl previous")
  , ("<XF86MonBrightnessUp>", spawn "brightnessctl set 5%+")
  , ("<XF86MonBrightnessDown>", spawn "brightnessctl set 5%-")
  ]
    -- monitors: focus / send the window to the screen in that direction
    ++ [ (m ++ k, f d False)
       | (k, d) <- dirs
       , (m, f) <- [("M-C-", screenGo), ("M-S-C-", \d' w -> windowToScreen d' w >> screenGo d' w)]
       ]
    -- workspaces: super+N shows N (again: back to the previous one),
    -- super+shift+N sends the window there
    ++ [ (m ++ ws, f ws)
       | ws <- myWorkspaces
       , (m, f) <- [("M-", toggleOrView), ("M-S-", windows . W.shift)]
       ]
  where
    dirs =
      [ ("h", L), ("l", R), ("k", U), ("j", D)
      , ("<Left>", L), ("<Right>", R), ("<Up>", U), ("<Down>", D)
      ]
    reload =
      "monitors; xmonad --recompile && xmonad --restart;"
        ++ " quickshell ipc call shell reload || setsid -f quickshell >/dev/null 2>&1"

-- selection tools (slop, maim -s, flameshot, grabc) grab the pointer and
-- keyboard; start them once the shortcut is released
grab :: String -> X ()
grab cmd = spawn ("sleep 0.25; " ++ cmd)

-- run a layout change, then show the new layout's name on screen
layoutOsd :: X () -> X ()
layoutOsd act = do
  act
  name <- gets (layoutName . W.workspace . W.current . windowset)
  spawn ("quickshell ipc call osd layout " ++ name)

-- "Spacing tall" -> "tall"; the fullscreen toggle reports "Full"
layoutName :: W.Workspace WorkspaceId (Layout Window) Window -> String
layoutName = maybe "" (map toLower) . listToMaybe . reverse . words . description . W.layout

-- Unparseable or duplicate bindings in myKeys -> xmessage. (EZConfig's own
-- checkKeymap in xmonad-contrib 0.18.0 reports every key as a duplicate.)
checkKeys :: X ()
checkKeys = do
  let conf = def {modMask = mod4Mask}
      parsed = [(k, readKeySequence conf k) | (k, _) <- myKeys]
      bad = [k | (k, Nothing) <- parsed]
      dups = [k | (k, Just s) <- parsed, length [() | (_, Just s') <- parsed, s' == s] > 1]
      line name ks = if null ks then "" else name ++ ": " ++ unwords ks ++ "\n"
  unless (null bad && null dups) $
    xmessage ("xmonad.hs keybindings\n" ++ line "unknown" bad ++ line "duplicate" dups)

-- ---- projects ------------------------------------------------------------------
-- ~/.config/xmonad/projects (not in the repo, see projects.example), one per line:
--   name | directory | command; command
-- super+shift+p jumps to a project's workspace (created on demand); on an
-- empty one the commands run, and every terminal started there opens in the
-- project's directory. Typing a new name in the prompt creates a project.

loadProjects :: IO [Project]
loadProjects = do
  home <- fromMaybe "" <$> lookupEnv "HOME"
  let file = home ++ "/.config/xmonad/projects"
      expand ('~' : rest) = home ++ rest
      expand d = d
      parse l = case map trim (splitOn '|' l) of
        (name : dir : rest) | not (null name), not (null dir) ->
          let cmds = filter (not . null) (map trim (splitOn ';' (concat rest)))
           in [ Project
                  { projectName = name
                  , projectDirectory = expand dir
                  , projectStartHook = if null cmds then Nothing else Just (mapM_ spawn cmds)
                  }
              ]
        _ -> []
  exists <- doesFileExist file
  fromFile <-
    if not exists
      then pure []
      else do
        content <- readFile file
        length content `seq` pure (concatMap parse [l | l <- lines content, take 1 (trim l) /= "#"])
  -- workspaces 1-9 are projects too (home directory unless the file says
  -- otherwise): DynamicProjects deletes an empty workspace that is not a
  -- project when you switch to a project from it
  let named = map projectName fromFile
      numbered = [Project ws home Nothing | ws <- myWorkspaces, ws `notElem` named]
  pure (fromFile ++ numbered)
  where
    trim = dropWhile isSpace . reverse . dropWhile isSpace . reverse
    splitOn c str = case break (== c) str of
      (a, []) -> [a]
      (a, _ : rest) -> a : splitOn c rest

-- xmonad's own prompt (projects), in the theme colours
promptConf :: XPConfig
promptConf =
  def
    { font = "xft:Iosevka Nerd Font:size=12"
    , bgColor = "#0a0a0a"
    , fgColor = "#d4d4d4"
    , bgHLight = "#c42a30"
    , fgHLight = "#f0f0f0"
    , borderColor = "#c42a30"
    , promptBorderWidth = 2
    , height = 36
    , position = CenteredAt 0.3 0.4
    , alwaysHighlight = True
    , searchPredicate = fuzzyMatch
    , sorter = fuzzySort
    }

toggleFloat :: X ()
toggleFloat = withFocused $ \w -> do
  floating <- gets (M.member w . W.floating . windowset)
  windows $
    if floating
      then W.sink w
      else W.float w (W.RationalRect 0.15 0.15 0.7 0.7)

-- super + drag: left moves, right resizes (xmonad default);
-- super + scroll switches workspaces
myMouse :: XConfig Layout -> M.Map (KeyMask, Button) (Window -> X ())
myMouse c =
  M.fromList
    [ ((mod4Mask, button4), const prevWS)
    , ((mod4Mask, button5), const nextWS)
    ]
    <> mouseBindings def c

-- ---- focus follows the mouse onto empty monitors -----------------------------
-- xmonad only changes screen when the pointer enters a window, so on an empty
-- monitor the focus (and every new window) stayed on the previous one. With
-- pointer motion selected on the root window (rootMask in main), moving over
-- the bare desktop of another monitor focuses that monitor.

screenUnderMouse :: Event -> X All
screenUnderMouse MotionEvent {ev_window = w, ev_x = x, ev_y = y} = do
  root <- asks theRoot
  when (w == root) $ do
    under <- pointScreen (fromIntegral x) (fromIntegral y)
    cur <- gets (W.screen . W.current . windowset)
    case under of
      Just s | W.screen s /= cur -> windows (W.view (W.tag (W.workspace s)))
      _ -> pure ()
  pure (All True)
screenUnderMouse _ = pure (All True)

-- The pointer follows the focus only when a window has it. With nothing
-- focused, updatePointer sent the pointer to the middle of the "current"
-- screen; the warp's motion event made screenUnderMouse switch screens, which
-- warped again: on two monitors the pointer bounced between their centres
-- and the mouse seemed dead until the first window opened.
pointerFollowsFocus :: X ()
pointerFollowsFocus = do
  focused <- gets (W.peek . windowset)
  when (focused /= Nothing) $ updatePointer (0.5, 0.5) (0, 0)

-- ---- bar state ---------------------------------------------------------------
-- Published as JSON in the _XMONAD_LOG property of the root window on every
-- change; quickshell reads it with `xprop -spy` (quickshell/Xmonad.qml).
-- Everything outside printable ASCII is \u-escaped so xprop never mangles it.

barLog :: X ()
barLog = do
  ws <- gets windowset
  urgent <- readUrgents
  let shown = [(W.tag (W.workspace s), sid) | s <- W.screens ws, let S sid = W.screen s]
  -- same order and filter as the EWMH desktop list (see main), so the bar's
  -- index for `xdotool set_desktop` points at the same workspace
  sortWs <- getSortByIndex
  let real = filterOutWs [scratchpadWorkspaceTag] (sortWs (W.workspaces ws))
  wsJson <- forM real $ \w -> do
    let wins = W.integrate' (W.stack w)
    apps <- mapM (runQuery className) wins
    pure $
      obj
        [ ("name", jstr (W.tag w))
        , ("screen", show (fromMaybe (-1) (lookup (W.tag w) shown)))
        , ("urgent", jbool (any (`elem` urgent) wins))
        , ("apps", jarr (map jstr apps))
        ]
  (winTitle, winClass) <- case W.peek ws of
    Just w -> (,) <$> runQuery title w <*> runQuery className w
    Nothing -> pure ("", "")
  let S cur = W.screen (W.current ws)
      screen s =
        let Rectangle x y w h = screenRect (W.screenDetail s)
            S sid = W.screen s
         in obj
              [ ("id", show sid)
              , ("x", show x)
              , ("y", show y)
              , ("w", show w)
              , ("h", show h)
              , ("ws", jstr (W.tag (W.workspace s)))
              , ("layout", jstr (layoutName (W.workspace s)))
              ]
  xmonadPropLog' "_XMONAD_LOG" $
    obj
      [ ("focusedScreen", show cur)
      , ("title", jstr winTitle)
      , ("class", jstr winClass)
      , ("screens", jarr (map screen (W.screens ws)))
      , ("workspaces", jarr wsJson)
      ]

obj :: [(String, String)] -> String
obj kvs = "{" ++ intercalate "," [jstr k ++ ":" ++ v | (k, v) <- kvs] ++ "}"

jarr :: [String] -> String
jarr xs = "[" ++ intercalate "," xs ++ "]"

jbool :: Bool -> String
jbool b = if b then "true" else "false"

jstr :: String -> String
jstr s = "\"" ++ concatMap esc s ++ "\""
  where
    esc '"' = "\\\""
    esc '\\' = "\\\\"
    esc c
      | c >= ' ' && c < '\DEL' = [c]
      | ord c > 0xFFFF = let n = ord c - 0x10000 in u (0xD800 + n `div` 0x400) ++ u (0xDC00 + n `mod` 0x400)
      | otherwise = u (ord c)
    u :: Int -> String
    u = printf "\\u%04x"

-- ---- main --------------------------------------------------------------------

-- The session must not depend on how xmonad was started (startx with or
-- without ~/.xinitrc, a display manager, ...):
--  * ~/.local/bin (shot, screenrec, monitors, ...) goes on PATH for every
--    program xmonad starts
--  * without a session D-Bus (flameshot, notifications, the tray need it)
--    xmonad re-executes itself under dbus-run-session; a systemd user bus
--    ($XDG_RUNTIME_DIR/bus) counts as one
sessionEnv :: IO ()
sessionEnv = do
  home <- fromMaybe "" <$> lookupEnv "HOME"
  path <- fromMaybe "/usr/local/bin:/usr/bin:/bin" <$> lookupEnv "PATH"
  let bin = home ++ "/.local/bin"
  unless (bin `elem` splitPath path) $ setEnv "PATH" (bin ++ ":" ++ path)
  bus <- lookupEnv "DBUS_SESSION_BUS_ADDRESS"
  runtime <- lookupEnv "XDG_RUNTIME_DIR"
  userBus <- maybe (pure False) (doesPathExist . (++ "/bus")) runtime
  when (maybe True null bus && not userBus) $ do
    -- only returns if dbus-run-session is missing: carry on without a bus
    _ <- try (executeFile "dbus-run-session" True ["--", "xmonad"] Nothing) :: IO (Either SomeException ())
    pure ()
  where
    splitPath p = case break (== ':') p of
      (a, []) -> [a]
      (a, _ : rest) -> a : splitPath rest

main :: IO ()
main = do
  sessionEnv
  projects <- loadProjects
  xmonad
      . ewmhFullscreen
      . addEwmhWorkspaceSort (pure (filterOutWs [scratchpadWorkspaceTag]))
      . ewmh
      . docks
      . dynamicProjects projects
      . withUrgencyHook NoUrgencyHook
      -- sideNavigation: the default line navigation casts a line from the
      -- middle of the window, which with gaps lands between two stacked
      -- windows and finds nothing (super+l from the master did nothing)
      . withNavigation2DConfig def {defaultTiledNavigation = sideNavigation}
      $ def
        { modMask = mod4Mask
        , terminal = "wezterm"
        , workspaces = myWorkspaces
        , borderWidth = 2
        , normalBorderColor = colBorder
        , focusedBorderColor = colFocused
        , focusFollowsMouse = True
        , clickJustFocuses = False
        , layoutHook = myLayout
        , manageHook = myManageHook
        , keys = (`mkKeymap` myKeys)
        , mouseBindings = myMouse
        , -- updatePointer: after the focus moves without the mouse (new window,
          -- layout change, super+j/k, ...) the pointer jumps to the middle of
          -- the focused window, unless it is already inside it. Focus and
          -- pointer then always agree, so super+f, super+shift+c etc. never
          -- hit a different window than the one under the mouse.
          logHook = barLog >> pointerFollowsFocus
        , -- swallowing: a GUI program started from a wezterm window takes the
          -- terminal's place until it exits (image viewer, PDF, ...)
          handleEventHook =
            screenUnderMouse
              <> swallowEventHook
                (className =? "org.wezfurlong.wezterm")
                (not <$> (className =? "org.wezfurlong.wezterm" <||> isDialog))
        , rootMask = rootMask def .|. pointerMotionMask
        , -- LG3D: Java (JetBrains etc.) draws grey windows under unknown WMs
          startupHook = do
            checkKeys
            setWMName "LG3D"
            spawn "\"$HOME/.config/xmonad/autostart\""
        }
