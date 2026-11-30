//! `glided`: turns gestures into words, for the keyboard of AsteroidOS.

mod clock;
mod engine;
mod service;

use std::{path::PathBuf, time::Duration};

use anyhow::{Context as _, Result};
use tokio::signal::unix::{SignalKind, signal};

use crate::engine::Engine;

/// The dictionaries are files mapped into memory, so starting again is cheap.
const IDLE_LIMIT: Duration = Duration::from_secs(60);
const CHECK: Duration = Duration::from_secs(10);

fn data_dir() -> PathBuf {
    std::env::var_os("GLIDE_DICT_DIR").map_or_else(|| "/usr/share/glide".into(), PathBuf::from)
}

fn user_dir() -> Option<PathBuf> {
    let absolute = |name: &str| std::env::var_os(name).map(PathBuf::from).filter(|p| p.is_absolute());
    absolute("XDG_DATA_HOME")
        .or_else(|| absolute("HOME").map(|home| home.join(".local/share")))
        .map(|dir| dir.join("glide"))
}

#[tokio::main(flavor = "current_thread")]
async fn main() -> Result<()> {
    // What was learned is for nobody else on the watch.
    // SAFETY: cannot fail.
    unsafe { libc::umask(0o077) };
    let engine = Engine::new(&data_dir(), &user_dir().context("no place for files")?);
    let connection = service::serve(engine).await.context("D-Bus")?;
    let keyboard = connection.object_server().interface::<_, service::Glide>(service::PATH).await?;

    let mut terminate = signal(SignalKind::terminate())?;
    let mut interrupt = signal(SignalKind::interrupt())?;
    let mut check = tokio::time::interval(CHECK);
    loop {
        tokio::select! {
            _ = terminate.recv() => break,
            _ = interrupt.recv() => break,
            _ = check.tick() => {
                let mut glide = keyboard.get_mut().await;
                glide.engine.save();
                if glide.idle() > IDLE_LIMIT {
                    break;
                }
            }
        }
    }
    // The name goes first: a call that comes now starts another daemon.
    connection.release_name(service::NAME).await.ok();
    keyboard.get_mut().await.engine.save();
    Ok(())
}
