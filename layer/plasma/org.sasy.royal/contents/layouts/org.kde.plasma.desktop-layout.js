// Sasy Royal layout: the Sasy wallpaper. Runs on the first Plasma start
// (or when "Sasy Royal" is applied with its layout in System Settings > Global Theme).
var home = "SASY_HOME"; // filled in by sasy.sh
var wallpaper = "file:///opt/sasy/wallpapers/sasy-royal-v1.png";

desktopsForActivity(currentActivity()).forEach(function (d) {
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", wallpaper);
    d.writeConfig("FillMode", "2");
});

// No Plasma panels: the Sasy shell (qs -c sasy-shell) draws Sasy's bar and dock.
