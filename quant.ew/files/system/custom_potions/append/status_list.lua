-- New ones always have to be last, the order is used in saved games.
table.insert(status_effects, {
    id = "EW_JUMPSCARE",
    ui_name = "$status_ew_jumpscare",
    ui_description = "$statusdesc_ew_jumpscare",
    ui_icon = "mods/quant.ew/files/system/custom_potions/jumpscare_icon.png",
    effect_entity = "mods/quant.ew/files/system/custom_potions/effect_jumpscare.xml",
    is_harmful = true,
})
table.insert(status_effects, {
    id = "EW_HEAL",
    ui_name = "$status_ew_heal",
    ui_description = "$statusdesc_ew_heal",
    ui_icon = "data/ui_gfx/status_indicators/hp_regeneration.png",
    effect_entity = "mods/quant.ew/files/system/custom_potions/effect_heal.xml",
})
