use std::{
    path::PathBuf,
    sync::{Arc, atomic::Ordering},
    thread::{self, JoinHandle},
    time::Duration,
};

use eframe::egui::{
    Align, Button, CentralPanel, Color32, Context, Layout, ProgressBar, RichText, ScrollArea,
    Spinner, TopBottomPanel, Ui, ViewportCommand, Visuals,
};
use eyre::eyre;

use crate::{
    install::Install,
    noita,
    release::{Manifest, Progress, Source},
    version::Version,
};

const GREEN: Color32 = Color32::from_rgb(46, 125, 60);
const RED_TEXT: Color32 = Color32::from_rgb(240, 120, 110);

type Task<T> = JoinHandle<eyre::Result<T>>;

enum Latest {
    Checking(Task<Manifest>),
    Known(Manifest),
    /// Playing the installed version is still possible.
    Failed(String),
}

pub struct App {
    source: Option<Source>,
    install: Option<Install>,
    /// Cached, as finding it out means reading files.
    installed: Option<Version>,
    latest: Latest,
    update: Option<Task<()>>,
    progress: Arc<Progress>,
    error: Option<String>,
    launcher_exe: Option<PathBuf>,
}

/// Like `JoinHandle::join`, but a panic is an error too.
fn finish<T>(task: Task<T>) -> eyre::Result<T> {
    task.join()
        .unwrap_or_else(|_| Err(eyre!("Something went wrong in the launcher")))
}

fn error_text(err: &eyre::Report) -> String {
    let causes: Vec<String> = err.chain().map(|cause| cause.to_string()).collect();
    causes.join(": ")
}

fn check(source: Option<Source>, ctx: &Context) -> Latest {
    let ctx = ctx.clone();
    Latest::Checking(thread::spawn(move || {
        let result = source
            .ok_or_else(|| eyre!("Couldn't set up the connection"))
            .and_then(|source| source.latest());
        ctx.request_repaint();
        result
    }))
}

impl App {
    pub fn new(ctx: &Context) -> Self {
        let install = noita::find_noita().map(|noita| Install { noita });
        // Replacing the launcher while it's being developed isn't useful.
        let launcher_exe = std::env::current_exe()
            .ok()
            .filter(|_| !cfg!(debug_assertions));
        Self::with(ctx, Source::new().ok(), install, launcher_exe)
    }

    pub fn with(
        ctx: &Context,
        source: Option<Source>,
        install: Option<Install>,
        launcher_exe: Option<PathBuf>,
    ) -> Self {
        ctx.set_visuals(Visuals::dark());
        Self {
            latest: check(source.clone(), ctx),
            installed: install.as_ref().and_then(|install| install.version()),
            source,
            install,
            update: None,
            progress: Arc::default(),
            error: None,
            launcher_exe,
        }
    }

    fn set_install(&mut self, install: Install) {
        self.installed = install.version();
        self.install = Some(install);
        self.error = None;
    }

    fn poll_tasks(&mut self, ctx: &Context) {
        if let Latest::Checking(task) = &self.latest {
            if task.is_finished() {
                let checking = Latest::Failed(String::new());
                let Latest::Checking(task) = std::mem::replace(&mut self.latest, checking) else {
                    unreachable!()
                };
                self.latest = match finish(task) {
                    Ok(manifest) => Latest::Known(manifest),
                    Err(err) => Latest::Failed(error_text(&err)),
                };
            } else {
                ctx.request_repaint_after(Duration::from_millis(100));
            }
        }
        if let Some(task) = self.update.take_if(|task| task.is_finished()) {
            self.error = finish(task).err().map(|err| error_text(&err));
            self.installed = self.install.as_ref().and_then(|install| install.version());
        }
        if self.update.is_some() {
            ctx.request_repaint_after(Duration::from_millis(50));
        }
    }

    fn start_update(&mut self, ctx: &Context, manifest: Manifest) {
        let (Some(source), Some(install)) = (self.source.clone(), self.install.clone()) else {
            return;
        };
        self.error = None;
        let progress = self.progress.clone();
        progress.done.store(0, Ordering::Relaxed);
        progress.total.store(0, Ordering::Relaxed);
        let launcher_exe = self.launcher_exe.clone();
        let ctx = ctx.clone();
        self.update = Some(thread::spawn(move || {
            let result = install.update(&source, &manifest, &progress, launcher_exe.as_deref());
            ctx.request_repaint();
            result
        }));
    }

    fn play(&mut self, ctx: &Context) {
        let Some(install) = &self.install else {
            return;
        };
        match install.play() {
            Ok(()) => ctx.send_viewport_cmd(ViewportCommand::Close),
            Err(err) => self.error = Some(error_text(&err)),
        }
    }

    fn pick_noita(&mut self) {
        let Some(exe) = rfd::FileDialog::new()
            .add_filter("noita.exe", &["exe"])
            .set_title("Where is noita.exe?")
            .pick_file()
        else {
            return;
        };
        let noita = exe.parent().map(PathBuf::from).unwrap_or_default();
        if noita::is_noita_dir(&noita) {
            noita::save_picked_dir(&noita).ok();
            self.set_install(Install { noita });
        } else {
            self.error = Some("There is no noita.exe in this folder.".to_string());
        }
    }

    fn header(&self, ui: &mut Ui) {
        ui.add_space(8.0);
        ui.label(RichText::new("Noita Entangled Worlds").size(26.0).strong());
        ui.horizontal(|ui| {
            let installed = match (&self.install, self.installed) {
                (None, _) => "Noita wasn't found".to_string(),
                (Some(_), None) => "Not installed yet".to_string(),
                (Some(_), Some(version)) => format!("Installed: {version}"),
            };
            ui.label(installed);
            ui.separator();
            match &self.latest {
                Latest::Checking(_) => {
                    ui.label("Checking for updates...");
                    ui.add(Spinner::new().size(12.0));
                }
                Latest::Known(manifest) if self.installed >= Some(manifest.version) => {
                    ui.label("You have the latest version");
                }
                Latest::Known(manifest) => {
                    ui.label(RichText::new(format!("Latest: {}", manifest.version)).strong());
                }
                Latest::Failed(reason) => {
                    ui.colored_label(RED_TEXT, "Couldn't check for updates")
                        .on_hover_text(reason);
                }
            }
        });
        ui.add_space(6.0);
    }

    fn footer(&mut self, ui: &mut Ui) {
        ui.add_space(8.0);
        if let Some(error) = &self.error {
            ui.colored_label(RED_TEXT, error);
            ui.add_space(4.0);
        }
        if self.update.is_some() {
            let done = self.progress.done.load(Ordering::Relaxed);
            let total = self.progress.total.load(Ordering::Relaxed);
            let text = if total == 0 {
                "Preparing...".to_string()
            } else if done >= total {
                "Installing...".to_string()
            } else {
                let mb = |bytes: u64| bytes as f32 / 1_000_000.0;
                format!("Downloading: {:.1} of {:.1} MB", mb(done), mb(total))
            };
            let fraction = done as f32 / total.max(1) as f32;
            ui.add(ProgressBar::new(fraction).text(text));
            ui.add_space(4.0);
        }
        ui.horizontal(|ui| {
            self.main_button(ui);
            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                let button = Button::new("Change Noita folder").small();
                let button = ui.add_enabled(self.update.is_none(), button);
                let button = match &self.install {
                    Some(install) => button.on_hover_text(install.noita.display().to_string()),
                    None => button,
                };
                if button.clicked() {
                    self.pick_noita();
                }
                if !matches!(self.latest, Latest::Checking(_)) && self.update.is_none() {
                    let button = ui.add(Button::new("Check for updates").small());
                    if button.clicked() {
                        self.error = None;
                        self.latest = check(self.source.clone(), ui.ctx());
                    }
                }
            });
        });
        ui.add_space(8.0);
    }

    fn main_button(&mut self, ui: &mut Ui) {
        let mut button = |text: &str, enabled: bool| {
            let text = RichText::new(text).size(18.0).color(Color32::WHITE);
            let button = Button::new(text).fill(GREEN).min_size([170.0, 42.0].into());
            ui.add_enabled(enabled, button).clicked()
        };
        if self.update.is_some() {
            button("Updating...", false);
            return;
        }
        if self.install.is_none() {
            if button("Find Noita", true) {
                self.pick_noita();
            }
            return;
        }
        let newer = match &self.latest {
            Latest::Known(manifest) if self.installed < Some(manifest.version) => {
                Some(manifest.clone())
            }
            _ => None,
        };
        match (newer, self.installed) {
            (Some(manifest), installed) => {
                let text = if installed.is_some() {
                    "Update"
                } else {
                    "Install"
                };
                if button(text, true) {
                    self.start_update(ui.ctx(), manifest);
                }
            }
            (None, Some(_)) => {
                if button("Play", true) {
                    self.play(ui.ctx());
                }
            }
            (None, None) => {
                button("Install", false);
            }
        }
    }

    pub fn show(&mut self, ctx: &Context) {
        self.poll_tasks(ctx);
        TopBottomPanel::top("header").show(ctx, |ui| self.header(ui));
        TopBottomPanel::bottom("footer").show(ctx, |ui| self.footer(ui));
        CentralPanel::default().show(ctx, |ui| {
            if let Latest::Known(manifest) = &self.latest {
                ScrollArea::vertical()
                    .auto_shrink(false)
                    .show(ui, |ui| show_notes(ui, &manifest.notes));
            }
        });
    }
}

impl eframe::App for App {
    fn update(&mut self, ctx: &Context, _frame: &mut eframe::Frame) {
        self.show(ctx);
    }
}

/// Release notes only use headings, lists, bold text and links.
fn show_notes(ui: &mut Ui, notes: &str) {
    for line in notes.lines() {
        let line = line.trim_end();
        if let Some(heading) = line.strip_prefix("## ") {
            ui.add_space(6.0);
            ui.label(RichText::new(plain_text(heading)).size(17.0).strong());
        } else if let Some(item) = line.strip_prefix("- ") {
            ui.horizontal_top(|ui| {
                ui.label("•");
                ui.vertical(|ui| ui.label(plain_text(item)));
            });
        } else if !line.is_empty() {
            ui.label(plain_text(line));
        }
    }
}

fn plain_text(markdown: &str) -> String {
    let text = markdown.replace("**", "").replace('`', "");
    let mut result = String::new();
    let mut rest = text.as_str();
    // [text](url) -> text
    while let Some((before, link)) = rest.split_once('[') {
        let Some((text, after)) = link.split_once("](") else {
            break;
        };
        let Some((_, after)) = after.split_once(')') else {
            break;
        };
        result.push_str(before);
        result.push_str(text);
        rest = after;
    }
    result + rest
}

#[cfg(test)]
mod test {
    use super::plain_text;

    #[test]
    fn notes_are_readable_without_markdown() {
        assert_eq!(
            plain_text("New **mode** in `x`, see [the page](https://a.b/c) and [this](d)."),
            "New mode in x, see the page and this."
        );
        assert_eq!(
            plain_text("a [note] without a link"),
            "a [note] without a link"
        );
    }
}
