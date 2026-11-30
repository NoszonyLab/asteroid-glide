//! `org.asteroidos.Glide1`. Positions are text and answers are JSON: the QML
//! side reads them with one call.

use std::time::Duration;

use serde_json::json;
use zbus::{Connection, fdo, interface};

use crate::{
    clock,
    engine::{Engine, Key},
};

pub const NAME: &str = "org.asteroidos.Glide";
pub const PATH: &str = "/org/asteroidos/Glide";
const WORD_MAX: usize = 64;

pub struct Glide {
    pub engine: Engine,
    used: Duration,
}

impl Glide {
    pub fn idle(&self) -> Duration {
        clock::now().saturating_sub(self.used)
    }

    fn state(&self) -> String {
        json!({ "installed": self.engine.installed(), "active": self.engine.active() }).to_string()
    }
}

#[interface(name = "org.asteroidos.Glide1")]
impl Glide {
    fn languages(&mut self) -> String {
        self.used = clock::now();
        self.state()
    }

    /// Codes with spaces between them; none means all.
    fn set_languages(&mut self, codes: &str) -> fdo::Result<String> {
        self.used = clock::now();
        self.engine
            .set_active(&codes.split_whitespace().collect::<Vec<_>>())
            .map_err(|error| fdo::Error::Failed(format!("{error:#}")))?;
        Ok(self.state())
    }

    /// `keys` is `letter,x,y;…` and `trace` is `x,y,ms;…`, in key widths.
    fn swipe(&mut self, keys: &str, trace: &str, previous: &str) -> String {
        self.used = clock::now();
        json!(self.engine.swipe(&parse_keys(keys), &parse_trace(trace), word(previous))).to_string()
    }

    /// `taps` is `x,y;…`, one for each letter.
    fn complete(&mut self, keys: &str, typed: &str, taps: &str, previous: &str) -> String {
        self.used = clock::now();
        let taps: Vec<(f32, f32)> =
            rows(taps).filter_map(|row| if let [x, y] = row[..] { Some((x, y)) } else { None }).collect();
        json!(self.engine.complete(&parse_keys(keys), word(typed), &taps, word(previous))).to_string()
    }

    fn forget(&mut self) -> fdo::Result<()> {
        self.used = clock::now();
        self.engine.forget().map_err(|error| fdo::Error::Failed(format!("{error:#}")))
    }

    /// Not to be called for passwords and the like.
    fn learn(&mut self, written: &str, previous: &str) {
        self.used = clock::now();
        let written = word(written);
        if !written.is_empty() {
            self.engine.learn(written, word(previous));
        }
    }
}

fn word(text: &str) -> &str {
    let text = text.trim();
    if text.chars().count() <= WORD_MAX && !text.chars().any(char::is_control) { text } else { "" }
}

fn rows(text: &str) -> impl Iterator<Item = Vec<f32>> {
    text.split(';')
        .map(|row| row.split(',').filter_map(|number| number.parse().ok()).collect::<Vec<f32>>())
        .filter(|row| row.iter().all(|number| number.is_finite()))
}

fn parse_keys(text: &str) -> Vec<Key> {
    text.split(';')
        .filter_map(|key| {
            let mut parts = key.split(',');
            let letter = parts.next()?.chars().next()?;
            let x: f32 = parts.next()?.parse().ok()?;
            let y: f32 = parts.next()?.parse().ok()?;
            (x.is_finite() && y.is_finite()).then_some((letter, x, y))
        })
        .collect()
}

fn parse_trace(text: &str) -> Vec<(f32, f32, f32)> {
    rows(text).filter_map(|row| if let [x, y, t] = row[..] { Some((x, y, t)) } else { None }).collect()
}

pub async fn serve(engine: Engine) -> zbus::Result<Connection> {
    zbus::connection::Builder::session()?
        .serve_at(PATH, Glide { engine, used: clock::now() })?
        .name(NAME)?
        .build()
        .await
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn positions_that_are_not_numbers_are_left_out() {
        assert_eq!(parse_keys("q,0.5,1;w,x,1;e,NaN,1;r"), vec![('q', 0.5, 1.0)]);
        assert_eq!(parse_trace("1,2,3;4,5;inf,1,1;"), vec![(1.0, 2.0, 3.0)]);
    }

    #[test]
    fn a_word_too_long_or_with_control_characters_is_none() {
        assert_eq!(word("a\tb"), "");
        assert_eq!(word(" dom "), "dom");
        assert_eq!(word(&"a".repeat(65)), "");
    }
}
