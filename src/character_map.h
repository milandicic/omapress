#pragma once

#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

namespace omapress {

using CharacterMap =
    std::unordered_map<std::string, std::vector<std::string>>;
using CharacterMapping =
    std::pair<std::string, std::vector<std::string>>;

const std::vector<CharacterMapping> &defaultCharacterMappings();
const CharacterMap &characterMap();
std::vector<std::string> serializedDefaultCharacterMap();
std::string serializeCharacterMapping(
    const std::string &base, const std::vector<std::string> &candidates,
    bool enabled = true);
CharacterMap characterMapFromConfig(
    const std::vector<std::string> &serializedMappings);
const std::vector<std::string> *candidatesFor(const std::string &base);
const std::vector<std::string> *candidatesFor(const CharacterMap &map,
                                               const std::string &base);
std::string candidateDisplay(const std::string &value,
                             const std::string &selectionKey,
                             bool numbersBelow);

} // namespace omapress
