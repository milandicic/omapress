#include "selection_keys.h"

namespace omapress {

bool commitsHighlightedCandidate(FcitxKeySym sym) {
    return sym == FcitxKey_space || sym == FcitxKey_KP_Space ||
           sym == FcitxKey_Return || sym == FcitxKey_KP_Enter;
}

} // namespace omapress
