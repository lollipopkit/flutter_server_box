//! Lightweight locale parsing and string lookup helpers for Wasm plugins.

/// Supported ServerBox UI languages aligned with `lib/l10n/*.arb`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
pub enum Lang {
    #[default]
    En,
    Zh,
    ZhTw,
    Az,
    De,
    Es,
    Fa,
    Fr,
    Id,
    It,
    Ja,
    Ko,
    Nl,
    Pt,
    Ru,
    Tr,
    Uk,
}

impl Lang {
    /// Parses a BCP 47 locale tag (case-insensitive, `-` or `_` separator).
    /// Unknown tags fall back to [`Lang::En`].
    pub fn from_tag(tag: &str) -> Self {
        let norm = tag.trim().replace('_', "-").to_ascii_lowercase();
        if norm.is_empty() {
            return Self::En;
        }
        let mut parts = norm.split('-');
        let primary = parts.next().unwrap_or("");
        if primary == "zh" {
            let mut script: Option<&str> = None;
            let mut region: Option<&str> = None;
            for subtag in parts {
                // Stop at BCP 47 extension / private-use singletons (`-u-`, `-x-`, etc.).
                if subtag.len() == 1 {
                    break;
                }
                if script.is_none() && subtag.len() == 4 {
                    script = Some(subtag);
                } else if region.is_none() && (subtag.len() == 2 || subtag.len() == 3) {
                    region = Some(subtag);
                }
            }
            return match script {
                Some("hant") => Self::ZhTw,
                Some("hans") => Self::Zh,
                _ => match region {
                    Some("tw" | "hk" | "mo") => Self::ZhTw,
                    _ => Self::Zh,
                },
            };
        }
        match primary {
            "az" => Self::Az,
            "de" => Self::De,
            "es" => Self::Es,
            "fa" => Self::Fa,
            "fr" => Self::Fr,
            "id" => Self::Id,
            "it" => Self::It,
            "ja" => Self::Ja,
            "ko" => Self::Ko,
            "nl" => Self::Nl,
            "pt" => Self::Pt,
            "ru" => Self::Ru,
            "tr" => Self::Tr,
            "uk" => Self::Uk,
            _ => Self::En,
        }
    }

    pub const fn tag(self) -> &'static str {
        match self {
            Self::En => "en",
            Self::Zh => "zh",
            Self::ZhTw => "zh-TW",
            Self::Az => "az",
            Self::De => "de",
            Self::Es => "es",
            Self::Fa => "fa",
            Self::Fr => "fr",
            Self::Id => "id",
            Self::It => "it",
            Self::Ja => "ja",
            Self::Ko => "ko",
            Self::Nl => "nl",
            Self::Pt => "pt",
            Self::Ru => "ru",
            Self::Tr => "tr",
            Self::Uk => "uk",
        }
    }
}

/// Looks up `lang` in `table`, falling back from `ZhTw` to `Zh`, then to `en`.
pub fn pick<'a>(lang: Lang, table: &[(Lang, &'a str)], en: &'a str) -> &'a str {
    if lang == Lang::En {
        return en;
    }
    if let Some((_, s)) = table.iter().find(|(l, _)| *l == lang) {
        return s;
    }
    if lang == Lang::ZhTw
        && let Some((_, s)) = table.iter().find(|(l, _)| *l == Lang::Zh)
    {
        return s;
    }
    en
}

/// Picks between English and Simplified/Traditional Chinese text.
pub fn pick_zh<'a>(lang: Lang, en: &'a str, zh: &'a str) -> &'a str {
    match lang {
        Lang::Zh | Lang::ZhTw => zh,
        _ => en,
    }
}

/// Picks between English, Simplified Chinese, and Traditional Chinese text.
pub fn pick_zh_tw<'a>(lang: Lang, en: &'a str, zh: &'a str, zh_tw: &'a str) -> &'a str {
    match lang {
        Lang::Zh => zh,
        Lang::ZhTw => zh_tw,
        _ => en,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_bcp47_tags() {
        assert_eq!(Lang::from_tag("en"), Lang::En);
        assert_eq!(Lang::from_tag("en-US"), Lang::En);
        assert_eq!(Lang::from_tag("zh"), Lang::Zh);
        assert_eq!(Lang::from_tag("zh_CN"), Lang::Zh);
        assert_eq!(Lang::from_tag("zh-Hans-CN"), Lang::Zh);
        assert_eq!(Lang::from_tag("zh_TW"), Lang::ZhTw);
        assert_eq!(Lang::from_tag("zh-TW"), Lang::ZhTw);
        assert_eq!(Lang::from_tag("zh-Hant-HK"), Lang::ZhTw);
        assert_eq!(Lang::from_tag("zh-TW-x-demo"), Lang::ZhTw);
        assert_eq!(Lang::from_tag("zh-HK-u-nu-latn"), Lang::ZhTw);
        assert_eq!(Lang::from_tag("zh-MO-x-foo"), Lang::ZhTw);
        assert_eq!(Lang::from_tag("zh-Hans-TW"), Lang::Zh);
        assert_eq!(Lang::from_tag("zh-Hant-CN"), Lang::ZhTw);
        assert_eq!(Lang::from_tag("zh-x-foo"), Lang::Zh);
        assert_eq!(Lang::from_tag("ja-JP"), Lang::Ja);
        assert_eq!(Lang::from_tag("pt_BR"), Lang::Pt);
        assert_eq!(Lang::from_tag("xx-unknown"), Lang::En);
    }

    #[test]
    fn pick_falls_back_zhtw_to_zh_then_en() {
        let table = [(Lang::Zh, "电池"), (Lang::Ja, "バッテリー")];
        assert_eq!(pick(Lang::En, &table, "Battery"), "Battery");
        assert_eq!(pick(Lang::Zh, &table, "Battery"), "电池");
        assert_eq!(pick(Lang::ZhTw, &table, "Battery"), "电池");
        assert_eq!(pick(Lang::Ja, &table, "Battery"), "バッテリー");
        assert_eq!(pick(Lang::De, &table, "Battery"), "Battery");
    }
}
