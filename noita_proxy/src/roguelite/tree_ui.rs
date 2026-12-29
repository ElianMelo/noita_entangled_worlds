//! Shows the upgrade tree, in the style of incremental games: it starts with a single upgrade in the middle, and grows
//! out of it in all directions as upgrades are bought.

use std::collections::HashMap;

use eframe::egui::{
    self, Align2, Color32, FontId, Id, Pos2, Rect, RichText, Sense, Shape, Stroke, StrokeKind,
    TextureHandle, TextureOptions, Ui, Vec2, pos2, vec2,
};

use super::{Branch, CantBuy, Levels, NODES, Node, Progress, Reset, get_node, icons};
use crate::lang::{tr, tr_a};

const SPACING: Vec2 = vec2(124.0, 118.0);
const TILE: f32 = 60.0;

const GOLD: Color32 = Color32::from_rgb(255, 214, 82);
const BACKGROUND: Color32 = Color32::from_rgb(14, 11, 20);
const LOCKED: Color32 = Color32::from_rgb(92, 86, 106);
const MISSING: Color32 = Color32::from_rgb(232, 98, 98);

const MIN_ZOOM: f32 = 0.35;
const MAX_ZOOM: f32 = 1.8;

impl Branch {
    fn color(self) -> Color32 {
        match self {
            Self::Root => Color32::from_rgb(186, 140, 255),
            Self::Magic => Color32::from_rgb(88, 156, 255),
            Self::Body => Color32::from_rgb(240, 84, 104),
            Self::Combat => Color32::from_rgb(255, 146, 64),
            Self::Fortune => Color32::from_rgb(88, 208, 130),
            Self::Coins => Color32::from_rgb(236, 190, 70),
        }
    }
}

/// What the screen shows. Made from `NetManager` on every frame.
pub(crate) struct TreeState {
    pub(crate) enabled: bool,
    pub(crate) progress: Progress,
    /// Upgrades that work in the current run.
    pub(crate) run_levels: Levels,
    pub(crate) run_started: bool,
    pub(crate) is_host: bool,
}

#[derive(Debug, PartialEq)]
pub(crate) enum TreeAction {
    Buy(&'static str),
    SetEnabled(bool),
    Reset(Reset),
}

#[derive(Clone, Copy, PartialEq)]
enum Visibility {
    Shown,
    /// Next to something that can be bought, so only the place of it is shown.
    Unknown,
    Hidden,
}

fn visibility(node: &Node, progress: &Progress) -> Visibility {
    let is_shown = |node: &Node| node.parent.is_none_or(|parent| progress.is_bought(parent));
    // A level of the upgrade can only be there without its parent if the file was edited.
    if is_shown(node) || progress.is_bought(node.id) {
        Visibility::Shown
    } else if node.parent.and_then(get_node).is_some_and(is_shown) {
        Visibility::Unknown
    } else {
        Visibility::Hidden
    }
}

/// An animation of an upgrade that was bought by the host, or that couldn't be bought.
struct Effect {
    node: &'static str,
    started: f64,
    bought: bool,
}

const EFFECT_SECONDS: f64 = 0.7;

struct Gain {
    amount: i64,
    started: f64,
}

const GAIN_SECONDS: f64 = 1.6;

#[derive(Default)]
pub(crate) struct TreeView {
    /// Where the root is, relative to the middle of the screen.
    pan: Vec2,
    zoom: f32,
    /// Moved by hand, so don't follow the tree as it grows.
    moved: bool,
    icons: HashMap<&'static str, TextureHandle>,
    effects: Vec<Effect>,
    gains: Vec<Gain>,
    /// Coins as they were on the last frame.
    last_coins: Option<u32>,
    /// Levels as they were on the last frame.
    last_levels: Option<Levels>,
    /// Counts up to the real number.
    shown_coins: f32,
    /// The host clicked on the reset button, and has to choose what to reset.
    asks_about_reset: bool,
}

/// Fluent marks where the inserted text starts and ends with symbols our fonts don't have.
pub(super) fn tr_value(
    id: &str,
    value: impl Into<fluent_templates::fluent_bundle::FluentValue<'static>>,
) -> String {
    tr_a(id, &[("v".to_string(), value.into())]).replace(['\u{2068}', '\u{2069}'], "")
}

fn name_of(id: &str) -> String {
    tr(&format!("tree_{id}"))
}

fn fade(color: Color32, alpha: f32) -> Color32 {
    color.gamma_multiply(alpha.clamp(0.0, 1.0))
}

fn blend(a: Color32, b: Color32, t: f32) -> Color32 {
    a.lerp_to_gamma(b, t.clamp(0.0, 1.0))
}

impl TreeView {
    pub(crate) fn ui(&mut self, ui: &mut Ui, state: &TreeState) -> Option<TreeAction> {
        let time = ui.input(|input| input.time);
        self.count_coins(ui, state, time);
        self.effects
            .retain(|effect| time - effect.started < EFFECT_SECONDS);
        self.notice_bought(state, time);
        let mut action = self.header(ui, state, time);
        if let Some(bought) = self.tree(ui, state, time) {
            action = Some(TreeAction::Buy(bought));
        }
        // The tree is always moving a bit.
        ui.ctx().request_repaint_after_secs(1.0 / 60.0);
        action
    }

    /// Everyone in the lobby sees what the host buys.
    fn notice_bought(&mut self, state: &TreeState, time: f64) {
        let levels = &state.progress.levels;
        if let Some(last) = &self.last_levels {
            for node in NODES {
                if node.level(levels) > node.level(last) {
                    self.effects.push(Effect {
                        node: node.id,
                        started: time,
                        bought: true,
                    });
                }
            }
        }
        if self.last_levels.as_ref() != Some(levels) {
            self.last_levels = Some(levels.clone());
        }
    }

    fn count_coins(&mut self, ui: &Ui, state: &TreeState, time: f64) {
        let coins = state.progress.coins;
        match self.last_coins {
            None => self.shown_coins = coins as f32,
            Some(last) if last != coins => self.gains.push(Gain {
                amount: coins as i64 - last as i64,
                started: time,
            }),
            _ => {}
        }
        self.last_coins = Some(coins);
        self.gains.retain(|gain| time - gain.started < GAIN_SECONDS);
        let dt = ui.input(|input| input.stable_dt).min(0.1);
        let left = coins as f32 - self.shown_coins;
        self.shown_coins += left * (dt * 10.0).min(1.0);
        if left.abs() < 0.5 {
            self.shown_coins = coins as f32;
        }
    }

    fn icon(&mut self, ui: &Ui, id: &'static str, color: Color32) -> TextureHandle {
        self.icons
            .entry(id)
            .or_insert_with(|| {
                let art = match id {
                    "coin" => &icons::COIN,
                    id => icons::ICONS
                        .iter()
                        .find(|(name, _)| *name == id)
                        .map_or(&icons::UNKNOWN, |(_, art)| art),
                };
                ui.ctx().load_texture(
                    format!("upgrade_{id}"),
                    icons::draw(art, color),
                    TextureOptions::NEAREST,
                )
            })
            .clone()
    }

    fn header(&mut self, ui: &mut Ui, state: &TreeState, time: f64) -> Option<TreeAction> {
        let mut action = None;
        ui.horizontal(|ui| {
            let (rect, _) = ui.allocate_exact_size(vec2(170.0, 40.0), Sense::hover());
            let coin = self.icon(ui, "coin", GOLD);
            let bump = self
                .gains
                .iter()
                .filter(|gain| gain.amount > 0)
                .map(|gain| 1.0 - ((time - gain.started) / 0.25).min(1.0) as f32)
                .fold(0.0, f32::max);
            let coin_rect = Rect::from_center_size(
                rect.left_center() + vec2(20.0, 0.0),
                Vec2::splat(32.0 + bump * 6.0),
            );
            draw_icon(ui.painter(), &coin, coin_rect, Color32::WHITE);
            let number = ui.painter().text(
                rect.left_center() + vec2(44.0, 0.0),
                Align2::LEFT_CENTER,
                format!("{:.0}", self.shown_coins),
                FontId::proportional(28.0 + bump * 3.0),
                GOLD,
            );
            for gain in &self.gains {
                let age = ((time - gain.started) / GAIN_SECONDS) as f32;
                let color = if gain.amount > 0 { GOLD } else { MISSING };
                ui.painter().text(
                    number.right_center() + vec2(10.0, -14.0 * age),
                    Align2::LEFT_CENTER,
                    format!("{:+}", gain.amount),
                    FontId::proportional(17.0),
                    fade(color, 2.0 - age * 2.0),
                );
            }

            ui.vertical(|ui| {
                let nodes = || NODES.iter().filter(|node| !node.is_root());
                let bought: u32 = nodes().map(|n| n.level(&state.progress.levels)).sum();
                let all: u32 = nodes().map(|n| n.max_level()).sum();
                ui.label(format!(
                    "{}: {bought}/{all}    {}: {}",
                    tr("tree_upgrades"),
                    tr("tree_total_earned"),
                    state.progress.total_earned
                ));
                ui.horizontal(|ui| {
                    if state.is_host {
                        let mut enabled = state.enabled;
                        if ui
                            .checkbox(&mut enabled, tr("tree_use"))
                            .on_hover_text(tr("roguelite_desc"))
                            .changed()
                        {
                            action = Some(TreeAction::SetEnabled(enabled));
                        }
                    }
                    if self.moved && ui.button(tr("tree_reset_view")).clicked() {
                        self.moved = false;
                    }
                    if state.is_host
                        && ui
                            .add_enabled(
                                !state.progress.is_empty(),
                                egui::Button::new(tr("tree_reset")),
                            )
                            .clicked()
                    {
                        self.asks_about_reset = !self.asks_about_reset;
                    }
                });
            });
        });
        if self.asks_about_reset {
            if let Some(reset) = self.ask_about_reset(ui, state) {
                action = Some(TreeAction::Reset(reset));
            }
        }

        let hint = |ui: &mut Ui, color: Color32, id: &str| {
            ui.label(RichText::new(tr(id)).color(color));
        };
        match state {
            TreeState { enabled: false, .. } => {
                let id = match (state.is_host, state.run_started) {
                    (true, true) => "tree_off_until_next_run",
                    (true, false) => "tree_off",
                    (false, _) => "tree_off_client",
                };
                hint(ui, Color32::YELLOW, id);
            }
            TreeState { is_host: false, .. } => hint(ui, Color32::GRAY, "tree_client"),
            TreeState {
                run_started: true, ..
            } => hint(ui, Color32::GRAY, "tree_next_run"),
            _ => hint(ui, Color32::GRAY, "tree_before_run"),
        }
        action
    }

    fn ask_about_reset(&mut self, ui: &mut Ui, state: &TreeState) -> Option<Reset> {
        let mut result = None;
        if !state.is_host || state.progress.is_empty() {
            self.asks_about_reset = false;
            return None;
        }
        ui.horizontal_wrapped(|ui| {
            ui.label(RichText::new(tr("tree_reset_ask")).color(Color32::YELLOW));
            let spent = state.progress.spent();
            if spent > 0
                && ui
                    .button(tr_value("tree_reset_upgrades", spent))
                    .on_hover_text(tr("tree_reset_upgrades_desc"))
                    .clicked()
            {
                result = Some(Reset::Upgrades);
            }
            if ui
                .button(RichText::new(tr("tree_reset_everything")).color(MISSING))
                .on_hover_text(tr("tree_reset_everything_desc"))
                .clicked()
            {
                result = Some(Reset::Everything);
            }
            if ui.button(tr("tree_reset_cancel")).clicked() {
                self.asks_about_reset = false;
            }
        });
        if result.is_some() {
            self.asks_about_reset = false;
            // The tree gets small again.
            self.moved = false;
        }
        result
    }

    /// Moves the view, so that everything that is shown fits.
    fn follow(&mut self, area: Rect, dt: f32, state: &TreeState) {
        let mut bounds = Rect::NOTHING;
        for node in NODES {
            if visibility(node, &state.progress) != Visibility::Hidden {
                bounds.extend_with(grid_pos(node).to_pos2());
            }
        }
        let bounds = bounds.expand2(vec2(80.0, 72.0));
        let zoom = (area.width() / bounds.width())
            .min(area.height() / bounds.height())
            .clamp(MIN_ZOOM, 1.25);
        let pan = -bounds.center().to_vec2() * zoom;
        if self.zoom == 0.0 {
            self.zoom = zoom;
            self.pan = pan;
        }
        let speed = (dt * 5.0).min(1.0);
        self.zoom += (zoom - self.zoom) * speed;
        self.pan += (pan - self.pan) * speed;
    }

    fn move_by_hand(&mut self, ui: &Ui, response: &egui::Response, area: Rect) {
        if response.dragged() {
            self.pan += response.drag_delta();
            self.moved = true;
        }
        let Some(pointer) = ui
            .input(|input| input.pointer.hover_pos())
            .filter(|pos| area.contains(*pos))
        else {
            return;
        };
        let (scroll, pinch) = ui.input(|input| (input.smooth_scroll_delta.y, input.zoom_delta()));
        let factor = (scroll * 0.004).exp() * pinch;
        if (factor - 1.0).abs() > 0.0001 {
            let zoom = (self.zoom * factor).clamp(MIN_ZOOM, MAX_ZOOM);
            // The place under the cursor stays where it is.
            let from_root = pointer - area.center() - self.pan;
            self.pan += from_root * (1.0 - zoom / self.zoom);
            self.zoom = zoom;
            self.moved = true;
        }
        // Don't let the tree get lost.
        let limit = area.size() / 2.0 + SPACING * 2.0 * self.zoom;
        self.pan = self.pan.clamp(-limit, limit);
    }

    fn tree(&mut self, ui: &mut Ui, state: &TreeState, time: f64) -> Option<&'static str> {
        let (area, response) = ui.allocate_exact_size(ui.available_size(), Sense::click_and_drag());
        if !self.moved {
            let dt = ui.input(|input| input.stable_dt).min(0.1);
            self.follow(area, dt, state);
        }
        self.move_by_hand(ui, &response, area);

        let mut ui = ui.new_child(egui::UiBuilder::new().max_rect(area));
        ui.set_clip_rect(area.intersect(ui.clip_rect()));
        let center = area.center() + self.pan;
        let zoom = self.zoom;
        let to_screen = |node: &Node| center + grid_pos(node) * zoom;
        draw_background(ui.painter(), area, self.pan, time);

        for node in NODES {
            if let Some(parent) = node.parent.and_then(get_node)
                && visibility(node, &state.progress) != Visibility::Hidden
            {
                self.draw_link(
                    ui.painter(),
                    node,
                    [to_screen(parent), to_screen(node)],
                    state,
                    time,
                );
            }
        }
        let mut bought = None;
        for node in NODES {
            let pos = to_screen(node);
            match visibility(node, &state.progress) {
                Visibility::Shown => {
                    if self.show_node(&mut ui, node, pos, state, time) {
                        bought = Some(node.id);
                    }
                }
                Visibility::Unknown => {
                    let rect = Rect::from_center_size(pos, Vec2::splat(TILE * 0.7 * self.zoom));
                    let rounding = 8.0 * self.zoom;
                    ui.painter().rect(
                        rect,
                        rounding,
                        fade(BACKGROUND, 0.9),
                        Stroke::new(1.5 * self.zoom, fade(LOCKED, 0.5)),
                        StrokeKind::Inside,
                    );
                    let icon = self.icon(&ui, "unknown", LOCKED);
                    draw_icon(
                        ui.painter(),
                        &icon,
                        rect.shrink(rect.width() * 0.2),
                        fade(Color32::WHITE, 0.6),
                    );
                }
                Visibility::Hidden => {}
            }
        }
        for effect in self.effects.iter().filter(|effect| effect.bought) {
            if let Some(node) = get_node(effect.node) {
                let age = ((time - effect.started) / EFFECT_SECONDS) as f32;
                draw_burst(
                    ui.painter(),
                    to_screen(node),
                    node.branch.color(),
                    age,
                    self.zoom,
                );
            }
        }
        bought
    }

    fn draw_link(
        &self,
        painter: &egui::Painter,
        node: &Node,
        ends: [Pos2; 2],
        state: &TreeState,
        time: f64,
    ) {
        let color = node.branch.color();
        let zoom = self.zoom;
        if visibility(node, &state.progress) == Visibility::Unknown {
            painter.extend(Shape::dashed_line(
                &ends,
                Stroke::new(1.5 * zoom, fade(LOCKED, 0.45)),
                5.0 * zoom,
                6.0 * zoom,
            ));
            return;
        }
        painter.line_segment(ends, Stroke::new(9.0 * zoom, Color32::from_rgb(28, 24, 38)));
        if state.progress.is_bought(node.id) {
            painter.line_segment(ends, Stroke::new(9.0 * zoom, fade(color, 0.18)));
            painter.line_segment(ends, Stroke::new(3.0 * zoom, color));
        } else {
            painter.line_segment(ends, Stroke::new(3.0 * zoom, fade(color, 0.3)));
        }
        if state.progress.can_buy(node).is_ok() {
            // Something flows to upgrades that can be bought.
            for i in 0..3 {
                let along = ((time * 0.6 + i as f64 / 3.0) % 1.0) as f32;
                painter.circle_filled(
                    ends[0].lerp(ends[1], along),
                    3.2 * zoom,
                    blend(color, Color32::WHITE, 0.6),
                );
            }
        }
    }

    /// Returns `true` if the upgrade should be bought.
    fn show_node(
        &mut self,
        ui: &mut Ui,
        node: &'static Node,
        pos: Pos2,
        state: &TreeState,
        time: f64,
    ) -> bool {
        let zoom = self.zoom;
        let level = node.level(&state.progress.levels);
        let can_buy = state.progress.can_buy(node);
        let is_max = can_buy == Err(CantBuy::MaxLevel);
        let color = node.branch.color();

        let hitbox = Rect::from_center_size(pos, Vec2::splat(TILE * zoom));
        let response = ui.interact(hitbox, Id::new(("upgrade", node.id)), Sense::click());
        let mut scale = ui.ctx().animate_value_with_time(
            response.id,
            if response.hovered() { 1.08 } else { 1.0 },
            0.08,
        );
        let mut shift = 0.0;
        for effect in self.effects.iter().filter(|effect| effect.node == node.id) {
            let age = ((time - effect.started) / EFFECT_SECONDS) as f32;
            if effect.bought {
                scale += 0.25 * (1.0 - (age * 3.0).min(1.0));
            } else {
                shift = (age * 40.0).sin() * 5.0 * (1.0 - (age * 2.0).min(1.0));
            }
        }
        let rect = Rect::from_center_size(
            pos + vec2(shift * zoom, 0.0),
            Vec2::splat(TILE * zoom * scale),
        );
        let rounding = 9.0 * zoom;
        let painter = ui.painter();

        if can_buy.is_ok() {
            let pulse = 0.5 + 0.5 * (time * 3.0).sin() as f32;
            for i in 1..=4 {
                let glow = rect.expand((i as f32 * 2.5 + pulse * 2.0) * zoom);
                let alpha = (0.20 - 0.04 * i as f32) * (0.6 + 0.4 * pulse);
                painter.rect_filled(glow, rounding + i as f32 * 2.0, fade(color, alpha));
            }
        }
        let fill = if level > 0 {
            blend(BACKGROUND, color, 0.32)
        } else {
            blend(BACKGROUND, color, 0.1)
        };
        let border = if is_max {
            GOLD
        } else if level > 0 || can_buy.is_ok() {
            color
        } else {
            LOCKED
        };
        painter.rect(
            rect,
            rounding,
            fill,
            Stroke::new(2.5 * zoom, border),
            StrokeKind::Inside,
        );

        let icon = self.icon(ui, node.id, color);
        let painter = ui.painter();
        let icon_rect = Rect::from_center_size(
            rect.center() - vec2(0.0, 5.0 * zoom),
            Vec2::splat(rect.width() * 0.6),
        );
        let tint = if level > 0 || can_buy.is_ok() {
            Color32::WHITE
        } else {
            Color32::from_gray(120)
        };
        draw_icon(painter, &icon, icon_rect, tint);

        // One square for each level.
        let max = node.max_level();
        let step = (rect.width() * 0.8 / max as f32).min(9.0 * zoom);
        for i in 0..max {
            let x = rect.center().x + (i as f32 - (max - 1) as f32 / 2.0) * step;
            let square = Rect::from_center_size(
                pos2(x, rect.bottom() - 9.0 * zoom),
                vec2(step * 0.72, 5.0 * zoom),
            );
            let filled = i < level;
            let color = match (filled, is_max) {
                (true, true) => GOLD,
                (true, false) => blend(color, Color32::WHITE, 0.25),
                _ => Color32::from_rgb(52, 47, 64),
            };
            painter.rect_filled(square, 1.0, color);
        }

        if zoom > 0.55 {
            let layout = |text: String, size: f32, color: Color32| {
                painter.layout_no_wrap(text, FontId::proportional((size * zoom).max(9.0)), color)
            };
            let name_color = Color32::from_gray(if tint == Color32::WHITE { 225 } else { 140 });
            let name = layout(name_of(node.id), 12.5, name_color);
            let cost = node.costs.get(level as usize);
            let (text, color) = match cost {
                None => (tr("tree_max"), GOLD),
                Some(cost) if can_buy.is_ok() => (cost.to_string(), GOLD),
                Some(cost) => (cost.to_string(), Color32::from_gray(130)),
            };
            let price = layout(text, 13.0, color);
            let coin_size = if cost.is_some() { 12.0 * zoom } else { 0.0 };
            let coin_space = coin_size * 1.25;

            let top = pos.y + (TILE / 2.0 + 5.0) * zoom;
            let name_rect = Align2::CENTER_TOP.anchor_size(pos2(pos.x, top), name.size());
            let price_rect = Align2::CENTER_TOP.anchor_size(
                pos2(pos.x, name_rect.bottom() + zoom),
                price.size() + vec2(coin_space, 0.0),
            );
            // Links go behind the text.
            for rect in [name_rect, price_rect] {
                painter.rect_filled(rect.expand(2.0), 4.0, fade(BACKGROUND, 0.85));
            }
            painter.galley(name_rect.min, name, name_color);
            painter.galley(price_rect.min + vec2(coin_space, 0.0), price, color);
            if cost.is_some() {
                let coin = self.icon(ui, "coin", GOLD);
                let coin_rect = Rect::from_min_size(
                    price_rect.left_center() - vec2(0.0, coin_size / 2.0),
                    Vec2::splat(coin_size),
                );
                let tint = if can_buy.is_ok() { 255 } else { 130 };
                draw_icon(ui.painter(), &coin, coin_rect, Color32::from_gray(tint));
            }
        }

        let clicked = response.clicked();
        if state.is_host && can_buy.is_ok() {
            response
                .clone()
                .on_hover_cursor(egui::CursorIcon::PointingHand);
        }
        // `on_hover_ui` waits until the mouse is still, and hides it after a click.
        if response.hovered() {
            response.show_tooltip_ui(|ui| describe(ui, node, state));
        }
        if !clicked || !state.is_host {
            return false;
        }
        if can_buy.is_err() {
            self.effects.push(Effect {
                node: node.id,
                started: time,
                bought: false,
            });
        }
        can_buy.is_ok()
    }
}

/// Position in the tree, in pixels, when it's not zoomed.
fn grid_pos(node: &Node) -> Vec2 {
    vec2(node.pos.0 as f32, node.pos.1 as f32) * SPACING
}

fn draw_icon(painter: &egui::Painter, icon: &TextureHandle, rect: Rect, tint: Color32) {
    let uv = Rect::from_min_max(pos2(0.0, 0.0), pos2(1.0, 1.0));
    painter.image(icon.id(), rect, uv, tint);
}

fn draw_background(painter: &egui::Painter, area: Rect, pan: Vec2, time: f64) {
    painter.rect_filled(area, 6.0, BACKGROUND);
    // Stars, those that are further away move slower.
    for i in 0..90u32 {
        let random = |n: u32| {
            let hash = (i.wrapping_mul(7919) ^ n.wrapping_mul(104_729)).wrapping_mul(2_654_435_761);
            (hash >> 8) as f32 / (1 << 24) as f32
        };
        let depth = 0.15 + 0.35 * random(3);
        let x = (random(1) * area.width() + pan.x * depth).rem_euclid(area.width());
        let y = (random(2) * area.height() + pan.y * depth).rem_euclid(area.height());
        let twinkle = 0.55 + 0.45 * ((time as f32) * (0.5 + random(4)) + random(5) * 6.3).sin();
        painter.rect_filled(
            Rect::from_center_size(area.min + vec2(x, y), Vec2::splat(1.0 + 3.0 * depth)),
            0.0,
            fade(Color32::from_rgb(150, 130, 200), depth * twinkle),
        );
    }
}

/// `age` goes from 0 to 1.
fn draw_burst(painter: &egui::Painter, pos: Pos2, color: Color32, age: f32, zoom: f32) {
    let away = 1.0 - (1.0 - age).powi(3);
    let alpha = 1.0 - age;
    painter.circle_stroke(
        pos,
        (TILE * 0.5 + 50.0 * away) * zoom,
        Stroke::new(4.0 * alpha * zoom, fade(color, alpha)),
    );
    for i in 0..14 {
        let direction = Vec2::angled(i as f32 / 14.0 * std::f32::consts::TAU + 0.2);
        let speed = 55.0 + 25.0 * (i % 3) as f32;
        painter.rect_filled(
            Rect::from_center_size(
                pos + direction * (TILE * 0.4 + speed * away) * zoom,
                Vec2::splat(6.0 * alpha * zoom),
            ),
            0.0,
            fade(if i % 2 == 0 { GOLD } else { color }, alpha),
        );
    }
}

/// Contents of the tooltip.
fn describe(ui: &mut Ui, node: &Node, state: &TreeState) {
    ui.set_max_width(270.0);
    let level = node.level(&state.progress.levels);
    let color = blend(node.branch.color(), Color32::WHITE, 0.25);
    ui.horizontal(|ui| {
        ui.label(
            RichText::new(name_of(node.id))
                .size(17.0)
                .strong()
                .color(color),
        );
        ui.label(RichText::new(format!("{level}/{}", node.max_level())).weak());
    });
    ui.label(tr(&format!("tree_{}_desc", node.id)));
    ui.separator();

    let effect = |level: u32| tr_value(&format!("tree_{}_effect", node.id), level * node.per_level);
    if level > 0 {
        ui.label(format!("{}: {}", tr("tree_now"), effect(level)));
    }
    if level < node.max_level() {
        let text = format!("{}: {}", tr("tree_next"), effect(level + 1));
        ui.label(RichText::new(text).color(color));
    }
    if level != node.level(&state.run_levels) && state.enabled {
        ui.label(RichText::new(tr("tree_pending")).color(Color32::YELLOW));
    }

    let (text, color) = match state.progress.can_buy(node) {
        Ok(cost) if state.is_host => (tr_value("tree_buy", cost), GOLD),
        Ok(cost) => (tr_value("tree_cost", cost), GOLD),
        Err(CantBuy::MaxLevel) if node.is_root() => (tr("tree_unlocked"), GOLD),
        Err(CantBuy::MaxLevel) => (tr("tree_max_desc"), GOLD),
        Err(CantBuy::Locked(parent)) => (tr_value("tree_locked", name_of(parent)), MISSING),
        Err(CantBuy::NotEnoughCoins { missing }) => (tr_value("tree_missing", missing), MISSING),
    };
    ui.label(RichText::new(text).color(color));
}

#[cfg(test)]
mod tests {
    use super::*;
    use eframe::egui::{CentralPanel, Context, Event, Modifiers, PointerButton, RawInput};

    struct Screen {
        ctx: Context,
        view: TreeView,
        state: TreeState,
        time: f64,
        shapes: Vec<Shape>,
    }

    impl Screen {
        fn new(coins: u32, bought: &[(&str, u32)]) -> Self {
            let mut screen = Self {
                ctx: Context::default(),
                view: TreeView::default(),
                state: TreeState {
                    enabled: true,
                    progress: Progress {
                        coins,
                        levels: bought.iter().map(|(id, n)| (id.to_string(), *n)).collect(),
                        ..Default::default()
                    },
                    run_levels: Levels::new(),
                    run_started: false,
                    is_host: true,
                },
                time: 0.0,
                shapes: vec![],
            };
            screen.frame(vec![]);
            screen
        }

        fn frame(&mut self, events: Vec<Event>) -> (Option<TreeAction>, String) {
            self.time += 0.1;
            let input = RawInput {
                screen_rect: Some(Rect::from_min_size(Pos2::ZERO, vec2(1000.0, 800.0))),
                time: Some(self.time),
                events,
                ..Default::default()
            };
            let mut action = None;
            let output = self.ctx.run(input, |ctx| {
                CentralPanel::default().show(ctx, |ui| {
                    action = self.view.ui(ui, &self.state);
                });
            });
            fn collect(shape: &Shape, texts: &mut String) {
                match shape {
                    Shape::Text(text) => {
                        texts.push_str(text.galley.text());
                        texts.push('\n');
                    }
                    Shape::Vec(shapes) => shapes.iter().for_each(|shape| collect(shape, texts)),
                    _ => {}
                }
            }
            let mut texts = String::new();
            for clipped in &output.shapes {
                collect(&clipped.shape, &mut texts);
            }
            self.shapes = output
                .shapes
                .into_iter()
                .map(|clipped| clipped.shape)
                .collect();
            (action, texts)
        }

        fn find(&mut self, text: &str) -> Option<Pos2> {
            fn find(shape: &Shape, wanted: &str) -> Option<Pos2> {
                match shape {
                    Shape::Text(text) if text.galley.text() == wanted => {
                        Some(text.visual_bounding_rect().center())
                    }
                    Shape::Vec(shapes) => shapes.iter().find_map(|shape| find(shape, wanted)),
                    _ => None,
                }
            }
            self.frame(vec![]);
            self.shapes.iter().find_map(|shape| find(shape, text))
        }

        /// Clicks on the button with this text, returns what it does.
        fn click_button(&mut self, text: &str) -> Option<TreeAction> {
            let pos = self
                .find(text)
                .unwrap_or_else(|| panic!("{text:?} isn't on the screen"));
            self.click_at(pos)
        }

        /// Clicks on the upgrade, returns what it does.
        fn click(&mut self, id: &'static str) -> Option<TreeAction> {
            // Let the view settle.
            for _ in 0..60 {
                self.frame(vec![]);
            }
            let hitbox = self
                .ctx
                .read_response(Id::new(("upgrade", id)))
                .unwrap_or_else(|| panic!("{id} isn't on the screen"));
            self.click_at(hitbox.rect.center())
        }

        fn click_at(&mut self, pos: Pos2) -> Option<TreeAction> {
            let mut result = None;
            for pressed in [true, false] {
                let button = Event::PointerButton {
                    pos,
                    button: PointerButton::Primary,
                    pressed,
                    modifiers: Modifiers::NONE,
                };
                result = result.or(self.frame(vec![Event::PointerMoved(pos), button]).0);
            }
            result
        }
    }

    #[test]
    fn affordable_upgrades_are_bought_with_a_click() {
        let mut screen = Screen::new(12, &[]);
        assert_eq!(screen.click("mana_max"), Some(TreeAction::Buy("mana_max")));
        // Costs 15.
        assert_eq!(screen.click("damage"), None);
        // Everybody has it from the start.
        assert_eq!(screen.click("wand_offer"), None);
    }

    #[test]
    fn only_the_host_buys_upgrades() {
        let mut screen = Screen::new(100, &[]);
        screen.state.is_host = false;
        assert_eq!(screen.click("mana_max"), None);
        let (_, texts) = screen.frame(vec![]);
        assert!(texts.contains(&tr("tree_client")), "{texts}");
        assert!(!texts.contains(&tr("tree_use")), "{texts}");
        assert!(texts.contains("0/83"), "{texts}");
    }

    #[test]
    fn reset_has_to_be_confirmed() {
        let mut screen = Screen::new(5, &[("mana_max", 2)]);
        let upgrades = tr_value("tree_reset_upgrades", 30);
        assert_eq!(screen.find(&upgrades), None);

        assert_eq!(screen.click_button(&tr("tree_reset")), None);
        assert_eq!(screen.click_button(&tr("tree_reset_cancel")), None);
        assert_eq!(screen.find(&upgrades), None);

        for (button, reset) in [
            (upgrades, Reset::Upgrades),
            (tr("tree_reset_everything"), Reset::Everything),
        ] {
            assert_eq!(screen.click_button(&tr("tree_reset")), None);
            let action = screen.click_button(&button);
            assert_eq!(action, Some(TreeAction::Reset(reset)));
            assert_eq!(screen.find(&button), None);
        }
    }

    #[test]
    fn only_the_host_can_reset_the_tree() {
        let mut screen = Screen::new(5, &[("mana_max", 2)]);
        assert!(screen.find(&tr("tree_reset")).is_some());
        screen.state.is_host = false;
        assert_eq!(screen.find(&tr("tree_reset")), None);
    }

    #[test]
    fn empty_tree_cant_be_reset() {
        let mut screen = Screen::new(0, &[]);
        screen.click_button(&tr("tree_reset"));
        assert_eq!(screen.find(&tr("tree_reset_everything")), None);
    }

    #[test]
    fn everyone_sees_what_the_host_buys() {
        let mut screen = Screen::new(30, &[("mana_max", 1)]);
        screen.state.is_host = false;
        screen.frame(vec![]);
        assert!(screen.view.effects.is_empty() && screen.view.gains.is_empty());

        screen.state.progress.coins = 10;
        screen.state.progress.levels.insert("mana_max".into(), 2);
        let (_, texts) = screen.frame(vec![]);
        assert!(texts.contains("-20") && texts.contains("2/83"), "{texts}");
        let bought: Vec<_> = screen
            .view
            .effects
            .iter()
            .map(|e| (e.node, e.bought))
            .collect();
        assert_eq!(bought, [("mana_max", true)]);
        for _ in 0..10 {
            screen.frame(vec![]);
        }
        assert!(screen.view.effects.is_empty());
    }

    #[test]
    fn tree_grows_as_upgrades_are_bought() {
        let shown = |bought: &[(&str, u32)], expected: Visibility| {
            let progress = Screen::new(0, bought).state.progress;
            NODES
                .iter()
                .filter(|node| visibility(node, &progress) == expected)
                .map(|node| node.id)
                .collect::<Vec<_>>()
        };
        assert_eq!(
            shown(&[], Visibility::Shown),
            [
                "wand_offer",
                "offer_choices",
                "mana_max",
                "max_health",
                "damage",
                "start_gold"
            ]
        );
        assert!(shown(&[], Visibility::Unknown).contains(&"crit"));
        assert!(shown(&[], Visibility::Hidden).contains(&"extra_perk"));
        assert!(shown(&[("damage", 1)], Visibility::Shown).contains(&"crit"));
    }

    #[test]
    fn tooltip_tells_what_the_upgrade_does() {
        let mut screen = Screen::new(12, &[("mana_max", 2)]);
        screen.click("mana_max");
        for _ in 0..20 {
            screen.frame(vec![]);
        }
        let (_, texts) = screen.frame(vec![]);
        for expected in [
            "Now: +20% max mana",
            "Next level: +30% max mana",
            "You need 23 more coins",
            "Starts working in the next run",
        ] {
            assert!(texts.contains(expected), "{expected:?} isn't in {texts}");
        }
    }

    #[test]
    fn it_says_when_the_tree_is_off() {
        let mut screen = Screen::new(0, &[]);
        screen.state.enabled = false;
        for (started, id) in [(false, "tree_off"), (true, "tree_off_until_next_run")] {
            screen.state.run_started = started;
            let (_, texts) = screen.frame(vec![]);
            assert!(texts.contains(&tr(id)), "{texts}");
        }
    }
}
