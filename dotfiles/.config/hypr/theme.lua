-- Managed by Quickshell apply_theme.py (preset: elite-crimson)
hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(ff3333ff)", "rgba(ff333333)" }, angle = 45 },
            inactive_border = "rgba(26262eaa)",
        },
    },
    decoration = {
        rounding     = 8,
        dim_inactive = true,
        dim_strength = 0.15,
        blur = {
            enabled           = true,
            size              = 8,
            passes            = 3,
            new_optimizations = true,
            ignore_opacity    = true,
            noise             = 0.015,
            contrast          = 1.05,
            vibrancy          = 0.22,
        },
        shadow = {
            enabled      = true,
            range        = 14,
            render_power = 3,
            color        = "rgba(00000088)",
        },
    },
    group = {
        col = {
            border_active   = { colors = { "rgba(ff3333ff)", "rgba(ff333333)" }, angle = 45 },
            border_inactive = "rgba(26262eaa)",
        },
        groupbar = {
            col = {
                active   = "rgba(ff3333ff)",
                inactive = "rgba(26262eaa)",
            },
        },
    },
})

hl.layer_rule({
    name = "quickshell-glass-blur",
    match = { namespace = "^(quickshell.*)$" },
    blur = true,
    ignore_alpha = 0.2,
})

hl.layer_rule({
    name = "rofi-glass-blur",
    match = { namespace = "^(rofi)$" },
    blur = true,
    ignore_alpha = 0.2,
})
