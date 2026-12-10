// Sasy welcome lines for the after-login screen. Fixed for now; later Sasy AI can rewrite this file
// (the installed copy is ~/.local/share/plasma/look-and-feel/org.sasy.royal/contents/splash/welcome.js).
.pragma library

var name = "boss"

// the big line: by time of day
function greeting(hour) {
    if (hour < 5)  return "Still up, " + name + "?"
    if (hour < 12) return "Good morning, " + name
    if (hour < 17) return "Good afternoon, " + name
    if (hour < 22) return "Good evening, " + name
    return "Late night, " + name
}

// the small line under it: follows the sword's charge (0..1)
var steps = [
    [0.00, "Waking the wolf"],
    [0.30, "Charging the blade"],
    [0.65, "Almost ready"],
    [1.00, "Welcome back"]
]
function status(charge) {
    var line = steps[0][1]
    for (var i = 0; i < steps.length; i++) if (charge >= steps[i][0]) line = steps[i][1]
    return line
}
