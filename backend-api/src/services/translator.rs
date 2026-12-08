/// Instant Fleet & Chauffeur Domain Multilingual Translator (`vi` <-> `en` <-> `ja`).
/// Provides zero-latency offline phrase translation for high-frequency driver/passenger
/// interactions, with clean fallback tagging ready for external translation API hooks.
pub struct TranslatedText {
    pub detected_lang: String,
    pub vi: String,
    pub en: String,
    pub ja: String,
}

const PHRASE_BOOK: &[(&str, &str, &str)] = &[
    (
        "Em đã đến điểm đón rồi ạ.",
        "I have arrived at the pickup point.",
        "お迎え場所に到着いたしました。",
    ),
    (
        "Xe đang di chuyển đến điểm đón, khoảng 5 phút nữa tới ạ.",
        "The car is on the way, arriving in about 5 minutes.",
        "お迎えに向かっております。あと約5分で到着します。",
    ),
    (
        "5 phút nữa tôi xuống nhé.",
        "I will come down in 5 minutes.",
        "あと5分で降ります。",
    ),
    (
        "Tôi đang ra xe ngay bây giờ.",
        "I am coming out to the car right now.",
        "今すぐ車に向かいます。",
    ),
    (
        "Đường đang hơi đông, mong Quý khách thông cảm chờ thêm ít phút ạ.",
        "Traffic is slightly heavy, thank you for waiting a few extra minutes.",
        "道路が少し混雑しております。少々お待ちいただけますようお願いいたします。",
    ),
    (
        "Dạ em đã rõ ạ! Cảm ơn Quý khách.",
        "Understood! Thank you very much.",
        "承知いたしました！ありがとうございます。",
    ),
    (
        "Cảm ơn bác tài nhiều nhé!",
        "Thank you very much, driver!",
        "運転手さん、どうもありがとうございました！",
    ),
    (
        "Hôm nay vui lòng đợi tôi ở bãi đỗ xe nhé.",
        "Please wait for me at the parking area today.",
        "本日は駐車場で待機してください。",
    ),
];

pub fn detect_language(text: &str, hint: Option<&str>) -> String {
    if text.chars().any(|c| {
        ('\u{3040}'..='\u{30ff}').contains(&c) || ('\u{4e00}'..='\u{9faf}').contains(&c)
    }) {
        return "ja".to_string();
    }
    let vi_chars = "ăâđêôơưáàảãạấầẩẫậắằẳẵặéèẻẽẹếềểễệíìỉĩịóòỏõọốồổỗộớờởỡợúùủũụứừửữựýỳỷỹỵ";
    let lower = text.to_lowercase();
    if lower.chars().any(|c| vi_chars.contains(c)) {
        return "vi".to_string();
    }
    match hint {
        Some("ja") => "ja".to_string(),
        Some("vi") => "vi".to_string(),
        Some("en") => "en".to_string(),
        _ => "en".to_string(),
    }
}

pub fn auto_translate(text: &str, sender_lang_hint: Option<&str>) -> TranslatedText {
    let trimmed = text.trim();
    for (vi, en, ja) in PHRASE_BOOK {
        if trimmed.eq_ignore_ascii_case(vi)
            || trimmed.eq_ignore_ascii_case(en)
            || trimmed == *ja
        {
            return TranslatedText {
                detected_lang: detect_language(trimmed, sender_lang_hint),
                vi: (*vi).to_string(),
                en: (*en).to_string(),
                ja: (*ja).to_string(),
            };
        }
    }

    let lang = detect_language(trimmed, sender_lang_hint);
    let lower = trimmed.to_lowercase();

    // High-utility keyword smart adaptation when free-form messages are sent
    if lang == "vi" {
        let en = if lower.contains("đến") || lower.contains("tới") {
            format!("Driver update: {} (Arrived / Approaching)", trimmed)
        } else if lower.contains("phút") {
            format!("ETA update: {}", trimmed)
        } else {
            format!("[VI→EN] {}", trimmed)
        };
        let ja = if lower.contains("đến") || lower.contains("tới") {
            format!("【到着連絡】{}", trimmed)
        } else if lower.contains("phút") {
            format!("【到着予定連絡】{}", trimmed)
        } else {
            format!("【自動翻訳 VI→JA】{}", trimmed)
        };
        TranslatedText {
            detected_lang: lang,
            vi: trimmed.to_string(),
            en,
            ja,
        }
    } else if lang == "ja" {
        let vi = if trimmed.contains("到着") {
            format!("Đã đến nơi ({})", trimmed)
        } else if trimmed.contains("分") {
            format!("Thông báo thời gian ({})", trimmed)
        } else if trimmed.contains("ありがとう") {
            format!("Cảm ơn bạn! ({})", trimmed)
        } else {
            format!("[Dịch JA→VI] {}", trimmed)
        };
        let en = if trimmed.contains("ありがとう") {
            format!("Thank you! ({})", trimmed)
        } else {
            format!("[JA→EN] {}", trimmed)
        };
        TranslatedText {
            detected_lang: lang,
            vi,
            en,
            ja: trimmed.to_string(),
        }
    } else {
        TranslatedText {
            detected_lang: "en".to_string(),
            vi: format!("[Dịch EN→VI] {}", trimmed),
            en: trimmed.to_string(),
            ja: format!("【自動翻訳 EN→JA】{}", trimmed),
        }
    }
}
