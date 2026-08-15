#include "character_map.h"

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
    return 0;
}
