// Sasy shell for KDE Plasma: the Sasy OS bar, dock, Dynamic Island, home clock and control centre.
// Stand-alone (no end-4 or Hyprland parts). Start: `qs -c sasy-shell` (Plasma autostart does it).
import Quickshell

ShellRoot {
    Bar { cc: cc; launchpad: lp; calendar: cal }
    CalendarPop { id: cal }
    Dock { launchpad: lp }
    Island {}
    HomeClock {}
    ControlCenter { id: cc }
    Launchpad { id: lp }
    Screenshot {}
    PowerMenu {}
    QuickLook {}
    ThemeSwitch {}
    Settings { cc: cc }
    StartMenu { launchpad: lp }
}
