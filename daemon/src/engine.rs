//! The languages, and what they make of a gesture or of typed letters.

use std::{
    fs,
    path::{Path, PathBuf},
};

use glissando_core::text::capitalize;
use glissando_lang::{
    dict::Dict,
    model::{Language, LanguageDetector, Ranker},
    search::SpatialModel,
    user::UserModel,
};
use glissando_swipe::{KeyMap, Pt, ShapeDecoder, clean_trace_timed};

const WORDS: usize = 8;
const COMPLETIONS: usize = 4;
/// Shorter steps of the finger only add noise, in key widths.
const STEP: f32 = 0.05;
const TRACE_MAX: usize = 4000;

/// A key in key widths.
pub type Key = (char, f32, f32);

pub struct Engine {
    dicts: PathBuf,
    user: PathBuf,
    /// Those that write with the active alphabet, the first one first.
    languages: Vec<Language>,
    detector: LanguageDetector,
    decoder: ShapeDecoder,
}

impl Engine {
    pub fn new(dicts: &Path, user: &Path) -> Engine {
        let mut decoder = ShapeDecoder::default();
        // Wider than on a phone: the keys of a watch are smaller than a finger.
        decoder.params.pass_radius = 1.6;
        decoder.params.end_radius = 2.0;
        let mut engine = Engine {
            dicts: dicts.into(),
            user: user.into(),
            languages: Vec::new(),
            detector: LanguageDetector::new(0),
            decoder,
        };
        let chosen = fs::read_to_string(engine.settings()).unwrap_or_default();
        let chosen: Vec<&str> = chosen.split_whitespace().collect();
        engine.load(&chosen);
        engine
    }

    fn settings(&self) -> PathBuf {
        self.user.join("languages")
    }

    /// The codes of the dictionaries that can be used.
    pub fn installed(&self) -> Vec<String> {
        let mut codes: Vec<String> = fs::read_dir(&self.dicts)
            .into_iter()
            .flatten()
            .flatten()
            .filter_map(|entry| {
                let code = entry.file_name().to_str()?.strip_suffix(".gld")?.to_string();
                Dict::open(&entry.path()).inspect_err(|error| eprintln!("{code}: {error}")).ok()?;
                Some(code)
            })
            .collect();
        codes.sort();
        codes
    }

    pub fn active(&self) -> Vec<String> {
        self.languages.iter().map(|language| language.code.clone()).collect()
    }

    /// Those asked for, or all if there is none of them.
    fn load(&mut self, codes: &[&str]) {
        self.save();
        let installed = self.installed();
        let mut wanted: Vec<String> =
            codes.iter().map(|code| code.to_string()).filter(|code| installed.contains(code)).collect();
        wanted.dedup();
        if wanted.is_empty() {
            wanted = installed;
        }
        self.languages = wanted
            .iter()
            .filter_map(|code| {
                let dict = Dict::open(&self.dicts.join(format!("{code}.gld")))
                    .inspect_err(|error| eprintln!("{code}: {error}"))
                    .ok()?;
                let user = UserModel::load(&self.user.join(format!("user/{code}.tsv")));
                Some(Language::new(code, Some(dict), user))
            })
            .collect();
        self.detector = LanguageDetector::new(self.languages.len());
    }

    pub fn set_active(&mut self, codes: &[&str]) -> anyhow::Result<()> {
        self.load(codes);
        fs::create_dir_all(&self.user)?;
        fs::write(self.settings(), self.active().join(" "))?;
        Ok(())
    }

    fn priors(&self) -> Vec<(usize, f32)> {
        self.detector.log_priors().into_iter().enumerate().collect()
    }

    pub fn swipe(&self, keys: &[Key], trace: &[(f32, f32, f32)], previous: &str) -> Vec<String> {
        if keys.is_empty() || trace.len() > TRACE_MAX {
            return Vec::new();
        }
        let keys = KeyMap::new(keys.iter().copied());
        let (points, times): (Vec<Pt>, Vec<f32>) = clean_trace_timed(trace, STEP);
        let previous = Some(previous).filter(|word| !word.is_empty());
        self.decoder
            .decode_timed(&points, Some(&times), &keys, &self.languages, &self.priors(), previous)
            .into_iter()
            .map(|candidate| candidate.word)
            .take(WORDS)
            .collect()
    }

    /// What the letters typed so far may become. `taps` says where they were
    /// tapped and may be shorter than the word.
    pub fn complete(&self, keys: &[Key], typed: &str, taps: &[(f32, f32)], previous: &str) -> Vec<String> {
        let spatial = SpatialModel::new(keys.to_vec());
        let input: Vec<_> = typed
            .chars()
            .enumerate()
            .map(|(at, letter)| spatial.input_char(letter, taps.get(at).copied()))
            .collect();
        let priors = self.priors();
        let ranker = Ranker { langs: &self.languages, active: &priors };
        let previous = Some(previous).filter(|word| !word.is_empty());
        let capital = typed.chars().next().is_some_and(char::is_uppercase);
        ranker
            .candidates(&input, previous, COMPLETIONS + 1)
            .into_iter()
            .map(|candidate| if capital { capitalize(&candidate.text) } else { candidate.text })
            .filter(|word| word != typed)
            .take(COMPLETIONS)
            .collect()
    }

    /// A word was written, so it and its language are more likely next time.
    pub fn learn(&mut self, word: &str, previous: &str) {
        let known: Vec<bool> = self.languages.iter().map(|language| language.knows(word)).collect();
        self.detector.observe(&known);
        let best = self
            .detector
            .probs()
            .iter()
            .enumerate()
            .max_by(|a, b| a.1.total_cmp(b.1))
            .map(|(index, _)| index);
        let Some(index) = known.iter().position(|known| *known).or(best) else { return };
        let index = match best {
            Some(best) if known[best] => best,
            _ => index,
        };
        let language = &mut self.languages[index];
        // The capital of a sentence is not part of the word.
        let lower = word.to_lowercase();
        let word = if language.dict_logf(&lower).is_some() { lower.as_str() } else { word };
        language.user.learn(word, Some(previous).filter(|word| !word.is_empty()));
    }

    /// All that was learned, in every language.
    pub fn forget(&mut self) -> std::io::Result<()> {
        for language in &mut self.languages {
            language.user.clear();
        }
        self.detector = LanguageDetector::new(self.languages.len());
        let files = match fs::read_dir(self.user.join("user")) {
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(()),
            files => files?,
        };
        // As much as can be.
        let mut result = Ok(());
        for file in files {
            result = result.and(file.and_then(|file| fs::remove_file(file.path())));
        }
        result
    }

    pub fn save(&mut self) {
        for language in &mut self.languages {
            if let Err(error) = language.user.save() {
                eprintln!("{}: {error}", language.code);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use glissando_lang::dict::DictBuilder;
    use glissando_swipe::synth_gesture;

    struct Place(PathBuf);

    impl Place {
        fn new(name: &str) -> Place {
            let dir = std::env::temp_dir().join(format!("glide-{name}-{}", std::process::id()));
            let _ = fs::remove_dir_all(&dir);
            fs::create_dir_all(dir.join("dict")).unwrap();
            Place(dir)
        }

        fn dict(&self, code: &str, words: &[(&str, u8)]) {
            let mut builder = DictBuilder::default();
            for (word, frequency) in words {
                builder.add_word(word, *frequency);
            }
            fs::write(self.0.join(format!("dict/{code}.gld")), builder.build()).unwrap();
        }

        fn engine(&self) -> Engine {
            Engine::new(&self.0.join("dict"), &self.0.join("user"))
        }
    }

    impl Drop for Place {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }

    fn keys() -> Vec<Key> {
        let mut keys = Vec::new();
        for (row, letters) in ["qwertyuiop", "asdfghjkl", "zxcvbnm"].iter().enumerate() {
            for (at, letter) in letters.chars().enumerate() {
                keys.push((letter, at as f32 + [0.5, 1.0, 2.0][row], row as f32 * 1.5 + 0.5));
            }
        }
        keys
    }

    fn trace(word: &str) -> Vec<(f32, f32, f32)> {
        let points = synth_gesture(word, &KeyMap::new(keys()), 0.1, 1);
        points.iter().enumerate().map(|(at, point)| (point.x, point.y, at as f32 * 10.0)).collect()
    }

    #[test]
    fn a_gesture_over_plain_letters_gives_the_word_with_its_marks() {
        let place = Place::new("marks");
        place.dict("pl", &[("żółw", 120), ("później", 150), ("dom", 180), ("łódź", 110)]);
        let engine = place.engine();
        for (path, word) in [("zolw", "żółw"), ("pozniej", "później"), ("lodz", "łódź"), ("dom", "dom")] {
            assert_eq!(engine.swipe(&keys(), &trace(path), "")[0], word);
        }
    }

    #[test]
    fn bad_gestures_give_nothing() {
        let place = Place::new("bad");
        place.dict("pl", &[("dom", 180)]);
        let engine = place.engine();
        assert!(engine.swipe(&keys(), &[], "").is_empty());
        assert!(engine.swipe(&[], &trace("dom"), "").is_empty());
        assert!(engine.swipe(&keys(), &vec![(1.0, 1.0, 1.0); TRACE_MAX + 1], "").is_empty());
    }

    #[test]
    fn all_languages_are_active_until_some_are_chosen() {
        let place = Place::new("choice");
        place.dict("en", &[("meeting", 150)]);
        place.dict("pl", &[("dom", 180)]);
        let mut engine = place.engine();
        assert_eq!(engine.active(), ["en", "pl"]);
        assert_eq!(engine.swipe(&keys(), &trace("meeting"), "")[0], "meeting");
        engine.set_active(&["pl", "xx"]).unwrap();
        assert_eq!(engine.active(), ["pl"]);
        assert_eq!(place.engine().active(), ["pl"]);
        engine.set_active(&[]).unwrap();
        assert_eq!(engine.active(), ["en", "pl"]);
    }

    #[test]
    fn typed_letters_are_completed_and_keep_their_capital() {
        let place = Place::new("complete");
        place.dict("pl", &[("samochód", 150), ("sama", 120)]);
        let engine = place.engine();
        assert!(engine.complete(&keys(), "samoc", &[], "").contains(&"samochód".to_string()));
        assert!(engine.complete(&keys(), "Samoc", &[], "").contains(&"Samochód".to_string()));
        assert!(!engine.complete(&keys(), "sama", &[], "").contains(&"sama".to_string()));
    }

    #[test]
    fn learned_words_are_kept_without_the_capital_of_a_sentence() {
        let place = Place::new("learn");
        place.dict("pl", &[("dom", 180)]);
        let mut engine = place.engine();
        engine.learn("Dom", "");
        engine.learn("perigram", "dom");
        engine.learn("perigram", "dom");
        engine.learn("hasło123", "");
        engine.save();
        let written = fs::read_to_string(place.0.join("user/user/pl.tsv")).unwrap();
        assert!(written.contains("w\tdom\t"), "{written}");
        assert!(!written.contains("Dom"), "{written}");
        assert!(!written.contains("123"), "{written}");
        assert!(place.engine().complete(&keys(), "perig", &[], "").contains(&"perigram".to_string()));
    }

    #[test]
    fn what_was_learned_is_forgotten_in_every_language() {
        let place = Place::new("forget");
        place.dict("en", &[("meeting", 150)]);
        place.dict("pl", &[("dom", 180)]);
        let mut engine = place.engine();
        engine.forget().unwrap();
        engine.set_active(&["en"]).unwrap();
        engine.learn("meeting", "");
        engine.set_active(&["pl"]).unwrap();
        engine.learn("perigram", "dom");
        engine.learn("perigram", "dom");
        engine.save();
        engine.learn("perigram", "dom");
        engine.forget().unwrap();
        assert!(!engine.complete(&keys(), "perig", &[], "").contains(&"perigram".to_string()));
        engine.save();
        assert_eq!(fs::read_dir(place.0.join("user/user")).unwrap().count(), 0);
        assert_eq!(place.engine().active(), ["pl"]);
        fs::create_dir(place.0.join("user/user/a")).unwrap();
        engine.learn("perigram", "dom");
        engine.save();
        assert!(engine.forget().is_err());
        assert!(!place.0.join("user/user/pl.tsv").exists());
    }

    #[test]
    fn a_broken_dictionary_is_not_offered() {
        let place = Place::new("broken");
        place.dict("pl", &[("dom", 180)]);
        fs::write(place.0.join("dict/en.gld"), b"GLDICT01").unwrap();
        assert_eq!(place.engine().installed(), ["pl"]);
    }

    #[test]
    fn no_dictionaries_are_no_failure() {
        let place = Place::new("none");
        let mut engine = place.engine();
        assert!(engine.swipe(&keys(), &trace("dom"), "").is_empty());
        engine.learn("dom", "");
        engine.save();
    }
}
