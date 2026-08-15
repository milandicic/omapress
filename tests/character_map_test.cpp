#include "character_map.h"
#include "selection_keys.h"

#include <algorithm>
#include <cassert>
#include <string>

int main() {
    const auto *lowerE = omapress::candidatesFor("e");
    assert(lowerE);
    assert(std::find(lowerE->begin(), lowerE->end(), "é") != lowerE->end());

    const auto *lowerC = omapress::candidatesFor("c");
    assert(lowerC);
    assert(std::find(lowerC->begin(), lowerC->end(), "č") != lowerC->end());
    assert(std::find(lowerC->begin(), lowerC->end(), "ć") != lowerC->end());

    const auto *upperC = omapress::candidatesFor("C");
    assert(upperC);
    assert(std::find(upperC->begin(), upperC->end(), "Č") != upperC->end());

    assert(omapress::candidatesFor("q") == nullptr);
    assert(omapress::candidatesFor("1") == nullptr);

    assert(omapress::candidateDisplay("é", "2", true) == "é\n2");
    assert(omapress::candidateDisplay("é", "2", false) == "é");

    const auto serializedDefaults = omapress::serializedDefaultCharacterMap();
    const auto configuredMap =
        omapress::characterMapFromConfig(serializedDefaults);
    const auto *configuredLowerE =
        omapress::candidatesFor(configuredMap, "e");
    assert(configuredLowerE && *configuredLowerE == *lowerE);

    const auto customMapping = omapress::serializeCharacterMapping(
        "e", {"ę", "é", "€"});
    const auto customMap =
        omapress::characterMapFromConfig({customMapping, "invalid"});
    const auto *customLowerE = omapress::candidatesFor(customMap, "e");
    assert(customLowerE);
    assert(*customLowerE == std::vector<std::string>({"ę", "é", "€"}));
    assert(omapress::characterMapFromConfig(
               {omapress::serializeCharacterMapping("e", {})})
               .at("e")
               .empty());
    assert(omapress::characterMapFromConfig(
               {omapress::serializeCharacterMapping("e", {"é"}, false)})
               .count("e") == 0);

    assert(omapress::commitsHighlightedCandidate(FcitxKey_space));
    assert(omapress::commitsHighlightedCandidate(FcitxKey_KP_Space));
    assert(omapress::commitsHighlightedCandidate(FcitxKey_Return));
    assert(omapress::commitsHighlightedCandidate(FcitxKey_KP_Enter));
    assert(!omapress::commitsHighlightedCandidate(FcitxKey_Escape));
    return 0;
}
