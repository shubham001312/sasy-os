-- Keyboard, touchpad and gestures.
hl.config({
    input = {
        kb_layout          = "us",
        follow_mouse       = 1,
        numlock_by_default = true,
        repeat_rate        = 40,
        repeat_delay       = 300,
        sensitivity        = 0,

        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
        },
    },
    -- The pointer stays where you put it: focusing a window (dock, Alt + Tab, keys) never moves the mouse.
    cursor = {
        no_warps = true,
        persistent_warps = false,
    },
})

-- Three-finger swipe left/right switches workspace.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
