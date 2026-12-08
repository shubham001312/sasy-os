#!/usr/bin/env python3
# Sasy touchpad gestures (like Windows), started by the Sasy shell (Bridge.qml):
#   3 fingers up   -> KWin Overview (all windows and workspaces, like Task View)
#   3 fingers down -> KWin "Peek at Desktop" (minimise all; again brings them back)
# Reads only the touchpad's own events (needs the "input" group) and only acts while exactly three fingers
# are down; it does not see the keyboard. Fires once per swipe, as soon as the fingers have moved far enough.
import fcntl, glob, os, struct, subprocess, sys, time

EV_KEY, EV_ABS = 1, 3
ABS_X, ABS_Y = 0, 1
BTN_TOOL_TRIPLETAP, BTN_TOOL_QUADTAP, BTN_TOOL_QUINTTAP = 334, 335, 328
EVENT = struct.Struct("llHHi")
ACTIONS = {"up": "Overview", "down": "Show Desktop"}

def touchpad():
    for name_file in sorted(glob.glob("/sys/class/input/event*/device/name")):
        try:
            if "touchpad" in open(name_file).read().lower():
                return "/dev/input/" + name_file.split("/")[4]
        except OSError:
            pass
    return None

def abs_range(fd, axis):
    buf = bytearray(24)                                   # struct input_absinfo: 6 x int32
    fcntl.ioctl(fd, 0x80184540 + axis, buf)
    _, lo, hi, *_ = struct.unpack("6i", buf)
    return max(1, hi - lo)

def act(direction):
    subprocess.Popen(["gdbus", "call", "--session", "-d", "org.kde.kglobalaccel", "-o", "/component/kwin",
                      "-m", "org.kde.kglobalaccel.Component.invokeShortcut", ACTIONS[direction]],
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def main():
    dev = touchpad()
    if not dev:
        print("no touchpad found", file=sys.stderr); time.sleep(3600); return
    with open(dev, "rb", buffering=0) as f:
        fd = f.fileno()
        need_y = abs_range(fd, ABS_Y) * 0.12             # move about 12% of the pad's height
        x = y = 0
        three = False; start = None; done = False
        while True:
            data = f.read(EVENT.size)
            if len(data) < EVENT.size:
                return
            _, _, typ, code, val = EVENT.unpack(data)
            if typ == EV_ABS and code == ABS_X:
                x = val
            elif typ == EV_ABS and code == ABS_Y:
                y = val
                if three and not done and start is not None:
                    dx, dy = x - start[0], y - start[1]
                    if abs(dy) > need_y and abs(dy) > 1.5 * abs(dx):
                        act("down" if dy > 0 else "up")
                        done = True
            elif typ == EV_KEY and code == BTN_TOOL_TRIPLETAP:
                three = val == 1
                start = (x, y) if three else None
                done = False
            elif typ == EV_KEY and code in (BTN_TOOL_QUADTAP, BTN_TOOL_QUINTTAP) and val == 1:
                three = False; start = None                  # four or five fingers: not ours

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
