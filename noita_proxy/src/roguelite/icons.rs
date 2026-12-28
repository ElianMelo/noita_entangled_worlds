//! Pixel art icons of the upgrade tree.

use eframe::egui::{Color32, ColorImage};

const SIZE: usize = 12;

type Art = [&'static str; SIZE];

/// `None` is transparent. `L`, `M` and `D` are shades of the color of the branch.
fn color_of(pixel: char, branch: Color32) -> Option<Color32> {
    let shade = |light: f32| {
        let mix = |c: u8| {
            if light > 1.0 {
                (c as f32 + (255.0 - c as f32) * (light - 1.0)) as u8
            } else {
                (c as f32 * light) as u8
            }
        };
        Color32::from_rgb(mix(branch.r()), mix(branch.g()), mix(branch.b()))
    };
    Some(match pixel {
        'W' => Color32::WHITE,
        'L' => shade(1.5),
        'M' => branch,
        'D' => shade(0.55),
        'Y' => Color32::from_rgb(255, 214, 82),
        'O' => Color32::from_rgb(214, 140, 40),
        'B' => Color32::from_rgb(143, 92, 58),
        'G' => Color32::from_rgb(150, 150, 165),
        'K' => Color32::from_rgb(40, 34, 48),
        _ => return None,
    })
}

pub(super) fn draw(art: &Art, branch: Color32) -> ColorImage {
    let mut image = ColorImage::new([SIZE, SIZE], Color32::TRANSPARENT);
    for (y, row) in art.iter().enumerate() {
        for (x, pixel) in row.chars().enumerate() {
            if let Some(color) = color_of(pixel, branch) {
                image[(x, y)] = color;
            }
        }
    }
    image
}

pub(super) const COIN: Art = [
    "...OOOOOO...",
    "..OYYYYYYO..",
    ".OYYWWYYYYO.",
    "OYYWYYYYYYYO",
    "OYWYYOOYYYYO",
    "OYWYOYYOYYYO",
    "OYYYOYYOYYYO",
    "OYYYYOOYYYYO",
    "OYYYYYYYYYYO",
    ".OYYYYYYYYO.",
    "..OYYYYYYO..",
    "...OOOOOO...",
];

pub(super) const UNKNOWN: Art = [
    "............",
    "....MMMM....",
    "...MM..MM...",
    "...MM..MM...",
    ".......MM...",
    "......MM....",
    ".....MM.....",
    ".....MM.....",
    "............",
    ".....MM.....",
    ".....MM.....",
    "............",
];

/// By the id of the upgrade.
#[rustfmt::skip]
pub(super) const ICONS: &[(&str, Art)] = &[
    ("wand_offer", [
        "........W...",
        "......W.L.W.",
        ".......LML..",
        "......WMMMW.",
        ".......LML..",
        "......BBL.W.",
        ".....BB.W...",
        "....BB......",
        "...BB.......",
        "..BB........",
        ".BB.........",
        "............",
    ]),
    ("offer_choices", [
        "..L...L...L.",
        ".LML.LML.LML",
        "..L...L...L.",
        "..B...B...B.",
        "..B...B...B.",
        "..B...B...B.",
        "..B...B...B.",
        "..B...B...B.",
        "..B...B...B.",
        "..B...B...B.",
        "..B...B...B.",
        "............",
    ]),
    ("offer_tier", [
        ".....YY.....",
        "....YYYY....",
        "YY.YYYYYY.YY",
        ".YYYYWWYYYY.",
        "..YYYYYYYY..",
        ".....LL.....",
        "....LMML....",
        ".....LL.....",
        ".....BB.....",
        ".....BB.....",
        ".....BB.....",
        ".....BB.....",
    ]),
    ("start_spells", [
        "DDDDDDDD....",
        "DLLLLLLD....",
        "DLWWLLLDDDD.",
        "DLWMMLLDMMD.",
        "DLLMMMLDMMD.",
        "DLLLMMLDMMD.",
        "DLLLLLLDMMD.",
        "DDDDDDDDMMD.",
        "...DMMMMMMD.",
        "...DMMMMMMD.",
        "...DDDDDDDD.",
        "............",
    ]),
    ("mana_max", [
        "....KKKK....",
        ".....WW.....",
        ".....WW.....",
        "....W..W....",
        "...W....W...",
        "..W......W..",
        ".WMMLMMMMMW.",
        ".WMMMMMLMMW.",
        ".WMMMMMMMMW.",
        ".WDMMMMMMDW.",
        "..WDDDDDDW..",
        "...WWWWWW...",
    ]),
    ("mana_charge", [
        ".....L......",
        "....LML.....",
        "....LML.....",
        "...LMMML....",
        "..LMMMMML...",
        ".LMMWMMMML..",
        ".LMWMMMMMLW.",
        ".LMMMMMMMWWW",
        "..LMMMMML.W.",
        "...LLLLL.WWW",
        "..........W.",
        "............",
    ]),
    ("cast_speed", [
        "............",
        ".......LL...",
        ".DDDD.LMML..",
        ".....LMWWML.",
        "DDDDDMMWWMML",
        ".....LMMMMML",
        "..DDDLMMMML.",
        "......LMML..",
        ".DDDD..LL...",
        "............",
        "............",
        "............",
    ]),
    ("wand_slots", [
        "............",
        "GGGGG.GGGGG.",
        "G...G.G...G.",
        "G.M.G.G.M.G.",
        "G...G.G...G.",
        "GGGGG.GGGGG.",
        "............",
        "GGGGG...W...",
        "G...G...W...",
        "G.M.G.WWWWW.",
        "G...G...W...",
        "GGGGG...W...",
    ]),
    ("max_health", [
        "............",
        "..MMM..MMM..",
        ".MWWMMMMMMM.",
        "MWWMMMMMMMMM",
        "MWMMMMMMMMMM",
        "MMMMMMMMMMMD",
        ".MMMMMMMMMD.",
        "..MMMMMMMD..",
        "...MMMMMD...",
        "....MMMD....",
        ".....MD.....",
        "............",
    ]),
    ("resist", [
        "............",
        ".GGGGGGGGGG.",
        ".GLLLLMMMMG.",
        ".GLWLLMMMMG.",
        ".GLWLLMMMMG.",
        ".GLLLLMMMMG.",
        ".GMMMMDDDDG.",
        ".GMMMMDDDDG.",
        "..GMMMDDDG..",
        "...GMMDDG...",
        "....GMDG....",
        ".....GG.....",
    ]),
    ("levitation", [
        ".....LL.....",
        "....LMML....",
        "...LMMMML...",
        "..LMMMMMML..",
        ".LLLMMMMLLL.",
        "...LMMMML...",
        "...LMMMML...",
        "............",
        "....LMML....",
        "............",
        ".....DD.....",
        ".....DD.....",
    ]),
    ("move_speed", [
        "............",
        "....BBBB....",
        "....BMMB....",
        "D...BMMB....",
        ".DD.BMMB....",
        "....BMMBB...",
        "DDD.BMMMMBB.",
        "....BMMMMMMB",
        ".DD.BMMMMMMB",
        "D...KKKKKKKK",
        "............",
        "............",
    ]),
    ("start_potion", [
        "....BBB.....",
        "....WWW.....",
        "....W.W.....",
        "....W.W.....",
        "...W...W....",
        "..W.....W...",
        ".WLMMMMMMW..",
        ".WMMWMMMMW..",
        ".WMMMMMWMW..",
        ".WDMMMMMDW..",
        "..WDDDDDW...",
        "...WWWWW....",
    ]),
    ("damage", [
        ".........WWW",
        "........WLLW",
        ".......WLLW.",
        "......WLLW..",
        ".....WLLW...",
        "....WLLW....",
        ".B.WLLW.....",
        ".BBLLW......",
        "..BBW.......",
        ".BBBB.......",
        "BBB.BB......",
        "BB..........",
    ]),
    ("crit", [
        ".....MM.....",
        "...MMMMMM...",
        "..MM.MM.MM..",
        ".MM..MM..MM.",
        ".M........M.",
        "MMMM.WW.MMMM",
        "MMMM.WW.MMMM",
        ".M........M.",
        ".MM..MM..MM.",
        "..MM.MM.MM..",
        "...MMMMMM...",
        ".....MM.....",
    ]),
    ("bounty", [
        "..WWWWWWW...",
        ".WWWWWWWWW..",
        "WWWWWWWWWWW.",
        "WKKWWWWKKWW.",
        "WKMKWWKMKWW.",
        "WKKWWWWKKWW.",
        "WWWWKWWWWWW.",
        ".WWWWWWWW...",
        "..WGWGWG.OO.",
        "..WGWGW.OYYO",
        "........OYYO",
        ".........OO.",
    ]),
    ("start_gold", [
        "............",
        "............",
        ".....YY.....",
        "....YWYY....",
        "...YWYYYO...",
        "...OOOOOO...",
        "............",
        ".YYY...YYY..",
        "YWYYY.YWYYY.",
        "YYYYO.YYYYO.",
        "OOOOO.OOOOO.",
        "............",
    ]),
    ("gold_bonus", [
        "........W...",
        "...YYY..W...",
        "..YWYYWWWWW.",
        ".YWYYYY.W...",
        ".YYYYYO.W...",
        ".OOOOOO.....",
        "............",
        "....YYYY....",
        "...YWYYYY...",
        "..YWYYYYYO..",
        "..YYYYYYOO..",
        "..OOOOOOOO..",
    ]),
    ("perk_reroll", [
        "...MMMMMM...",
        "..MM....MM.M",
        ".MM......MMM",
        ".M......MMMM",
        "............",
        "....WWWW....",
        "....WWWW....",
        "............",
        "MMMM......M.",
        "MMM......MM.",
        "M.MM....MM..",
        "...MMMMMM...",
    ]),
    ("extra_perk", [
        "....LLLL....",
        "..LLMMMMLL..",
        ".LMMWWMMMML.",
        ".LMWMMMMMML.",
        "LMMMMWWMMMML",
        "LMMMMWWMMMML",
        "LMMWWWWWWMML",
        "LMMWWWWWWMML",
        ".LMMMWWMMML.",
        ".LMMMWWMMML.",
        "..LLMMMMLL..",
        "....LLLL....",
    ]),
    ("start_perk", [
        ".....YY.....",
        ".....YY.....",
        "....YWYY....",
        "....YWYY....",
        "YYYYYWYYYYYY",
        ".YYYWWYYYYY.",
        "..YYYYYYYY..",
        "...YYYYYY...",
        "...YYYYYY...",
        "..YYYYYYYY..",
        "..YYO..OYY..",
        ".YO......OY.",
    ]),
    ("coin_gain", [
        "...OOOO.....",
        "..OYYYYO....",
        ".OYWYYYYO...",
        ".OYWYYYYO...",
        ".OYYYYYYO...",
        "..OYYYYOOOO.",
        "...OOOOYYYYO",
        "....OYWYYYYO",
        "....OYWYYYYO",
        "....OYYYYYYO",
        ".....OYYYYO.",
        "......OOOO..",
    ]),
    ("level_coins", [
        "............",
        "GGGG........",
        "GMMG........",
        "GGGGGGG.....",
        "...GMMG.....",
        "...GGGGGGG..",
        "......GMMG..",
        ".OO...GGGG..",
        "OYYO........",
        "OYYO.WWWWWW.",
        ".OO...WWWW..",
        ".......WW...",
    ]),
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn icons_have_the_right_size_and_known_colors() {
        let others = [("coin", COIN), ("unknown", UNKNOWN)];
        for (id, art) in ICONS.iter().chain(&others) {
            for row in art {
                assert_eq!(row.len(), SIZE, "{id}: {row}");
                for pixel in row.chars().filter(|p| *p != '.') {
                    assert!(color_of(pixel, Color32::RED).is_some(), "{id}: {pixel}");
                }
            }
        }
    }
}
