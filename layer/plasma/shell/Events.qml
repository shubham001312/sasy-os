pragma Singleton
// Small message hub: parts of the shell tell the island about things that happened.
import QtQuick
import Quickshell

Singleton {
    signal screenshot(string path)
    signal level(string kind, real value)
    signal info(string icon, string title, string sub)     // a short island pop-up for a switch you flipped
    signal themeToggle()                                   // animated dark / light switch (ThemeSwitch.qml)      // show a level pop-up in the island ("bri", 0..1)
}
