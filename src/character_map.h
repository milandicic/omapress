#pragma once

#include <string>
#include <unordered_map>
#include <vector>

namespace omapress {

using CharacterMap =
    std::unordered_map<std::string, std::vector<std::string>>;

const CharacterMap &characterMap();
const std::vector<std::string> *candidatesFor(const std::string &base);
std::string candidateDisplay(const std::string &value,
                             const std::string &selectionKey,
                             bool numbersBelow);

} // namespace omapress
