#include "character_map.h"

#include <algorithm>
#include <cstddef>
#include <optional>
#include <string_view>

namespace omapress {

const std::vector<CharacterMapping> &defaultCharacterMappings() {
    static const std::vector<CharacterMapping> mappings{
        {"a", {"à", "á", "â", "ä", "æ", "ã", "å", "ā", "ă", "ą"}},
        {"c", {"ç", "ć", "č", "ĉ", "ċ"}},
        {"d", {"ď", "đ", "ð"}},
        {"e", {"è", "é", "ê", "ë", "ē", "ė", "ę", "ě", "ĕ"}},
        {"g", {"ĝ", "ğ", "ġ", "ģ"}},
        {"h", {"ĥ", "ħ"}},
        {"i", {"ì", "í", "î", "ï", "ī", "į", "ı", "ĭ"}},
        {"j", {"ĵ"}},
        {"k", {"ķ"}},
        {"l", {"ł", "ľ", "ĺ", "ļ"}},
        {"n", {"ñ", "ń", "ň", "ņ", "ŋ"}},
        {"o", {"ò", "ó", "ô", "ö", "õ", "ø", "ō", "œ", "ő", "ŏ"}},
        {"r", {"ř", "ŕ", "ŗ"}},
        {"s", {"ß", "ś", "š", "ş", "ŝ"}},
        {"t", {"ť", "ţ", "ŧ", "þ"}},
        {"u", {"ù", "ú", "û", "ü", "ū", "ů", "ű", "ų", "ŭ"}},
        {"w", {"ŵ"}},
        {"y", {"ý", "ÿ", "ŷ"}},
        {"z", {"ź", "ż", "ž"}},
        {"A", {"À", "Á", "Â", "Ä", "Æ", "Ã", "Å", "Ā", "Ă", "Ą"}},
        {"C", {"Ç", "Ć", "Č", "Ĉ", "Ċ"}},
        {"D", {"Ď", "Đ", "Ð"}},
        {"E", {"È", "É", "Ê", "Ë", "Ē", "Ė", "Ę", "Ě", "Ĕ"}},
        {"G", {"Ĝ", "Ğ", "Ġ", "Ģ"}},
        {"H", {"Ĥ", "Ħ"}},
        {"I", {"Ì", "Í", "Î", "Ï", "Ī", "Į", "İ", "Ĭ"}},
        {"J", {"Ĵ"}},
        {"K", {"Ķ"}},
        {"L", {"Ł", "Ľ", "Ĺ", "Ļ"}},
        {"N", {"Ñ", "Ń", "Ň", "Ņ", "Ŋ"}},
        {"O", {"Ò", "Ó", "Ô", "Ö", "Õ", "Ø", "Ō", "Œ", "Ő", "Ŏ"}},
        {"R", {"Ř", "Ŕ", "Ŗ"}},
        {"S", {"Ś", "Š", "Ş", "Ŝ"}},
        {"T", {"Ť", "Ţ", "Ŧ", "Þ"}},
        {"U", {"Ù", "Ú", "Û", "Ü", "Ū", "Ů", "Ű", "Ų", "Ŭ"}},
        {"W", {"Ŵ"}},
        {"Y", {"Ý", "Ÿ", "Ŷ"}},
        {"Z", {"Ź", "Ż", "Ž"}},
    };
    return mappings;
}

const CharacterMap &characterMap() {
    static const CharacterMap map = [] {
        CharacterMap result;
        for (const auto &[base, candidates] : defaultCharacterMappings()) {
            result.emplace(base, candidates);
        }
        return result;
    }();
    return map;
}

static char hexDigit(unsigned char value) {
    return value < 10 ? static_cast<char>('0' + value)
                      : static_cast<char>('a' + value - 10);
}

static std::string hexEncode(std::string_view value) {
    std::string result;
    result.reserve(value.size() * 2);
    for (const unsigned char byte : value) {
        result.push_back(hexDigit(byte >> 4));
        result.push_back(hexDigit(byte & 0x0f));
    }
    return result;
}

static std::optional<unsigned char> hexValue(char value) {
    if (value >= '0' && value <= '9') {
        return static_cast<unsigned char>(value - '0');
    }
    if (value >= 'a' && value <= 'f') {
        return static_cast<unsigned char>(value - 'a' + 10);
    }
    if (value >= 'A' && value <= 'F') {
        return static_cast<unsigned char>(value - 'A' + 10);
    }
    return std::nullopt;
}

static std::optional<std::string> hexDecode(std::string_view value) {
    if (value.size() % 2 != 0) {
        return std::nullopt;
    }

    std::string result;
    result.reserve(value.size() / 2);
    for (std::size_t index = 0; index < value.size(); index += 2) {
        const auto high = hexValue(value[index]);
        const auto low = hexValue(value[index + 1]);
        if (!high || !low) {
            return std::nullopt;
        }
        result.push_back(static_cast<char>((*high << 4) | *low));
    }
    return result;
}

std::string serializeCharacterMapping(
    const std::string &base, const std::vector<std::string> &candidates,
    bool enabled) {
    std::string result = enabled ? "" : "!";
    result += hexEncode(base) + "=";
    for (std::size_t index = 0; index < candidates.size(); ++index) {
        if (index > 0) {
            result.push_back(',');
        }
        result += hexEncode(candidates[index]);
    }
    return result;
}

std::vector<std::string> serializedDefaultCharacterMap() {
    std::vector<std::string> result;
    result.reserve(defaultCharacterMappings().size());
    for (const auto &[base, candidates] : defaultCharacterMappings()) {
        result.push_back(serializeCharacterMapping(base, candidates));
    }
    return result;
}

CharacterMap characterMapFromConfig(
    const std::vector<std::string> &serializedMappings) {
    CharacterMap result;
    for (const auto &serialized : serializedMappings) {
        const bool enabled = !serialized.starts_with('!');
        const std::string_view mapping = enabled
            ? std::string_view(serialized)
            : std::string_view(serialized).substr(1);
        const auto separator = mapping.find('=');
        if (separator == std::string::npos) {
            continue;
        }

        const auto base = hexDecode(mapping.substr(0, separator));
        if (!base || base->empty()) {
            continue;
        }

        if (!enabled) {
            result.erase(*base);
            continue;
        }

        std::vector<std::string> candidates;
        std::string_view remaining = mapping.substr(separator + 1);
        while (!remaining.empty()) {
            const auto comma = remaining.find(',');
            const auto encoded = remaining.substr(0, comma);
            const auto candidate = hexDecode(encoded);
            if (candidate && !candidate->empty() && candidates.size() < 10 &&
                std::find(candidates.begin(), candidates.end(), *candidate) ==
                    candidates.end()) {
                candidates.push_back(*candidate);
            }
            if (comma == std::string_view::npos) {
                break;
            }
            remaining.remove_prefix(comma + 1);
        }
        result[*base] = std::move(candidates);
    }
    return result;
}

const std::vector<std::string> *candidatesFor(const std::string &base) {
    return candidatesFor(characterMap(), base);
}

const std::vector<std::string> *candidatesFor(const CharacterMap &map,
                                               const std::string &base) {
    const auto iter = map.find(base);
    return iter == map.end() ? nullptr : &iter->second;
}

std::string candidateDisplay(const std::string &value,
                             const std::string &selectionKey,
                             bool numbersBelow) {
    return numbersBelow ? value + "\n" + selectionKey : value;
}

} // namespace omapress
