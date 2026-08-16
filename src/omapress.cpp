#include "character_map.h"
#include "selection_keys.h"

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <memory>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

#include <time.h>

#include <fcitx-config/configuration.h>
#include <fcitx-config/enum.h>
#include <fcitx-config/iniparser.h>
#include <fcitx-config/option.h>
#include <fcitx-utils/capabilityflags.h>
#include <fcitx-utils/event.h>
#include <fcitx-utils/handlertable.h>
#include <fcitx-utils/i18n.h>
#include <fcitx-utils/key.h>
#include <fcitx-utils/keysym.h>
#include <fcitx/addonfactory.h>
#include <fcitx/addoninstance.h>
#include <fcitx/addonmanager.h>
#include <fcitx/candidatelist.h>
#include <fcitx/event.h>
#include <fcitx/inputcontext.h>
#include <fcitx/inputmethodentry.h>
#include <fcitx/inputpanel.h>
#include <fcitx/instance.h>
#include <fcitx/text.h>
#include <fcitx/userinterface.h>

namespace omapress {

FCITX_CONFIG_ENUM(PopupSize, Compact, Normal, Large)

FCITX_CONFIGURATION(
    OmaPressConfig,
    fcitx::Option<bool> enabled{this, "Enabled", _("Enable OmaPress"), true};
    fcitx::Option<int, fcitx::IntConstrain> holdDelay{
        this, "HoldDelay", _("Hold delay in milliseconds"), 300,
        fcitx::IntConstrain(120, 1200)};
    fcitx::Option<bool> numbersBelow{
        this, "NumbersBelow", _("Show selection numbers below characters"),
        true};
    fcitx::Option<PopupSize> popupSize{
        this, "PopupSize", _("Candidate popup size"), PopupSize::Normal};
    fcitx::Option<bool> allowTerminals{
        this, "AllowTerminals", _("Enable in terminal fields"), false};
    fcitx::Option<std::vector<std::string>> characterMappings{
        this, "CharacterMappings", _("Long-press character mappings"),
        serializedDefaultCharacterMap()};
    fcitx::Option<std::vector<std::string>> blocklist{
        this,
        "Blocklist",
        _("Applications disabled for OmaPress"),
        {"Alacritty", "com.mitchellh.ghostty", "foot", "kitty", "konsole",
         "org.kde.konsole"}};);

class OmaPress;

class OmaPressCandidate final : public fcitx::CandidateWord {
public:
    OmaPressCandidate(OmaPress *owner, std::string value, std::string display)
        : CandidateWord(fcitx::Text(std::move(display))), owner_(owner),
          value_(std::move(value)) {}

    void select(fcitx::InputContext *inputContext) const override;

private:
    OmaPress *owner_;
    std::string value_;
};

enum class HoldPhase { Pressed, Selecting };

struct ContextState {
    HoldPhase phase = HoldPhase::Pressed;
    std::string base;
    std::unique_ptr<fcitx::EventSourceTime> timer;
};

class OmaPress final : public fcitx::AddonInstance {
public:
    explicit OmaPress(fcitx::Instance *instance) : instance_(instance) {
        reloadConfig();

        watchers_.emplace_back(instance_->watchEvent(
            fcitx::EventType::InputContextKeyEvent,
            fcitx::EventWatcherPhase::PreInputMethod,
            [this](fcitx::Event &event) {
                handleKey(static_cast<fcitx::KeyEvent &>(event));
            }));

        for (const auto type : {fcitx::EventType::InputContextFocusIn,
                                fcitx::EventType::InputContextReset}) {
            watchers_.emplace_back(instance_->watchEvent(
                type, fcitx::EventWatcherPhase::Default,
                [this](fcitx::Event &event) {
                    auto &contextEvent =
                        static_cast<fcitx::InputContextEvent &>(event);
                    markCursorRefreshPending(contextEvent.inputContext());
                }));
        }

        for (const auto type : {fcitx::EventType::InputContextFocusOut,
                                fcitx::EventType::InputContextReset,
                                fcitx::EventType::InputContextSwitchInputMethod,
                                fcitx::EventType::InputContextCapabilityAboutToChange}) {
            watchers_.emplace_back(instance_->watchEvent(
                type, fcitx::EventWatcherPhase::Default,
                [this](fcitx::Event &event) {
                    auto &contextEvent =
                        static_cast<fcitx::InputContextEvent &>(event);
                    resetContext(contextEvent.inputContext());
                    if (event.type() == fcitx::EventType::InputContextFocusOut) {
                        cursorRefreshPending_.erase(
                            contextEvent.inputContext());
                    }
                }));
        }

        watchers_.emplace_back(instance_->watchEvent(
            fcitx::EventType::InputContextDestroyed,
            fcitx::EventWatcherPhase::Default,
            [this](fcitx::Event &event) {
                auto &contextEvent =
                    static_cast<fcitx::InputContextEvent &>(event);
                states_.erase(contextEvent.inputContext());
                cursorRefreshPending_.erase(contextEvent.inputContext());
            }));
    }

    ~OmaPress() override { cancelAll(); }

    void reloadConfig() override {
        cancelAll();
        fcitx::readAsIni(config_, configFile);
        rebuildCharacterMap();
        rebuildBlocklist();
    }

    const fcitx::Configuration *getConfig() const override { return &config_; }

    void setConfig(const fcitx::RawConfig &rawConfig) override {
        cancelAll();
        config_.load(rawConfig, true);
        fcitx::safeSaveAsIni(config_, configFile);
        rebuildCharacterMap();
        rebuildBlocklist();
    }

    void commitCandidate(fcitx::InputContext *inputContext,
                         std::string value) {
        clearPanel(inputContext);
        states_.erase(inputContext);
        inputContext->commitString(value);
    }

private:
    static constexpr const char *configFile = "conf/omapress.conf";

    static std::string lowercase(std::string value) {
        std::transform(value.begin(), value.end(), value.begin(),
                       [](unsigned char ch) {
                           return static_cast<char>(std::tolower(ch));
                       });
        return value;
    }

    void rebuildBlocklist() {
        blockedPrograms_.clear();
        for (const auto &program : *config_.blocklist) {
            blockedPrograms_.insert(lowercase(program));
        }
    }

    void rebuildCharacterMap() {
        characterMap_ = characterMapFromConfig(*config_.characterMappings);
    }

    bool contextIsEligible(fcitx::InputContext *inputContext) const {
        if (!*config_.enabled || !inputContext || !inputContext->hasFocus()) {
            return false;
        }

        const auto flags = inputContext->capabilityFlags();
        if (!flags.test(fcitx::CapabilityFlag::Preedit) ||
            flags.testAny(fcitx::CapabilityFlag::PasswordOrSensitive) ||
            flags.test(fcitx::CapabilityFlag::Disable) ||
            (!*config_.allowTerminals &&
             flags.test(fcitx::CapabilityFlag::Terminal))) {
            return false;
        }

        const auto *entry = instance_->inputMethodEntry(inputContext);
        if (!entry || !entry->isKeyboard()) {
            return false;
        }

        return !blockedPrograms_.count(lowercase(inputContext->program()));
    }

    static bool hasCommandModifier(const fcitx::Key &key) {
        const fcitx::KeyStates commandModifiers{
            fcitx::KeyState::Ctrl,  fcitx::KeyState::Alt,
            fcitx::KeyState::Super, fcitx::KeyState::Super2,
            fcitx::KeyState::Hyper, fcitx::KeyState::Meta};
        return key.states().testAny(commandModifiers);
    }

    static std::string keyString(const fcitx::KeyEvent &event) {
        return fcitx::Key::keySymToUTF8(event.key().sym());
    }

    void markCursorRefreshPending(fcitx::InputContext *inputContext) {
        if (inputContext && inputContext->frontendName() == "wayland_v2") {
            cursorRefreshPending_.insert(inputContext);
        }
    }

    void refreshCursorBeforeFirstHold(fcitx::InputContext *inputContext) {
        if (!cursorRefreshPending_.erase(inputContext)) {
            return;
        }

        // The compositor positions Wayland input-method popups from the
        // client's cursor rectangle. A newly focused client may not publish
        // that rectangle until it receives its first input-method transaction.
        // An empty commit creates that transaction without inserting text or
        // exposing a client preedit mark.
        inputContext->commitString("");
    }

    void clearPanel(fcitx::InputContext *inputContext) {
        if (!inputContext) {
            return;
        }
        inputContext->inputPanel().reset();
        inputContext->updateUserInterface(
            fcitx::UserInterfaceComponent::InputPanel);
    }

    bool beginHold(fcitx::InputContext *inputContext,
                   const fcitx::KeyEvent &event) {
        if (event.isRelease() ||
            event.rawKey().states().test(fcitx::KeyState::Repeat) ||
            hasCommandModifier(event.key()) || !contextIsEligible(inputContext)) {
            return false;
        }

        const auto base = keyString(event);
        if (!candidatesFor(characterMap_, base)) {
            return false;
        }

        refreshCursorBeforeFirstHold(inputContext);

        auto &state = states_[inputContext];
        state.phase = HoldPhase::Pressed;
        state.base = base;

        const auto deadline =
            fcitx::now(CLOCK_MONOTONIC) +
            static_cast<uint64_t>(*config_.holdDelay) * 1000;
        state.timer = instance_->eventLoop().addTimeEvent(
            CLOCK_MONOTONIC, deadline, 0,
            [this, inputContext](fcitx::EventSourceTime *, uint64_t) {
                showCandidates(inputContext);
                return true;
            });
        state.timer->setOneShot();
        return true;
    }

    void showCandidates(fcitx::InputContext *inputContext) {
        const auto stateIter = states_.find(inputContext);
        if (stateIter == states_.end() ||
            stateIter->second.phase != HoldPhase::Pressed ||
            !contextIsEligible(inputContext)) {
            resetContext(inputContext);
            return;
        }

        const auto *candidates =
            candidatesFor(characterMap_, stateIter->second.base);
        if (!candidates || candidates->empty()) {
            commitBase(inputContext);
            return;
        }

        stateIter->second.phase = HoldPhase::Selecting;
        inputContext->inputPanel().reset();

        auto candidateList = std::make_unique<fcitx::CommonCandidateList>();
        std::vector<std::string> labels;
        labels.reserve(candidates->size());

        for (std::size_t index = 0; index < candidates->size(); ++index) {
            const auto selectionKey =
                index == 9 ? "0" : std::to_string(index + 1);
            labels.emplace_back(*config_.numbersBelow ? "" : selectionKey);
            candidateList->append<OmaPressCandidate>(
                this, candidates->at(index),
                candidateDisplay(candidates->at(index), selectionKey,
                                 *config_.numbersBelow));
        }

        candidateList->setLabels(labels);
        candidateList->setPageSize(static_cast<int>(candidates->size()));
        candidateList->setLayoutHint(fcitx::CandidateLayoutHint::Horizontal);
        candidateList->setCursorIncludeUnselected(true);
        candidateList->setGlobalCursorIndex(0);
        inputContext->inputPanel().setCandidateList(std::move(candidateList));
        inputContext->updateUserInterface(
            fcitx::UserInterfaceComponent::InputPanel);
    }

    void commitBase(fcitx::InputContext *inputContext) {
        const auto stateIter = states_.find(inputContext);
        if (stateIter == states_.end()) {
            return;
        }
        const auto base = stateIter->second.base;
        clearPanel(inputContext);
        states_.erase(stateIter);
        inputContext->commitString(base);
    }

    void resetContext(fcitx::InputContext *inputContext) {
        const auto stateIter = states_.find(inputContext);
        if (stateIter == states_.end()) {
            return;
        }
        clearPanel(inputContext);
        states_.erase(stateIter);
    }

    void cancelAll() {
        for (const auto &[inputContext, state] : states_) {
            (void)state;
            clearPanel(inputContext);
        }
        states_.clear();
    }

    bool selectIndex(fcitx::InputContext *inputContext, int index) {
        const auto list = inputContext->inputPanel().candidateList();
        if (!list || index < 0 || index >= list->size()) {
            return false;
        }
        list->candidate(index).select(inputContext);
        return true;
    }

    bool handleSelectingKey(fcitx::KeyEvent &event) {
        auto *inputContext = event.inputContext();
        const auto sym = event.key().sym();

        if (event.key().isDigit()) {
            const int digit = event.key().digit();
            const int index = digit == 0 ? 9 : digit - 1;
            if (selectIndex(inputContext, index)) {
                return true;
            }
        }

        auto list = inputContext->inputPanel().candidateList();
        auto *movable = list ? list->toCursorMovable() : nullptr;
        if (sym == FcitxKey_Left && movable) {
            movable->prevCandidate();
            inputContext->updateUserInterface(
                fcitx::UserInterfaceComponent::InputPanel);
            return true;
        }
        if (sym == FcitxKey_Right && movable) {
            movable->nextCandidate();
            inputContext->updateUserInterface(
                fcitx::UserInterfaceComponent::InputPanel);
            return true;
        }
        if (commitsHighlightedCandidate(sym)) {
            const int index = list ? std::max(0, list->cursorIndex()) : 0;
            return selectIndex(inputContext, index);
        }
        if (sym == FcitxKey_Escape) {
            commitBase(inputContext);
            return true;
        }
        if (sym == FcitxKey_BackSpace) {
            resetContext(inputContext);
            return true;
        }
        return false;
    }

    void handleKey(fcitx::KeyEvent &event) {
        auto *inputContext = event.inputContext();
        auto stateIter = states_.find(inputContext);

        if (stateIter == states_.end()) {
            if (beginHold(inputContext, event)) {
                event.filterAndAccept();
            }
            return;
        }

        const auto currentBase = stateIter->second.base;
        const auto currentKey = keyString(event);
        const bool sameKey = currentKey == currentBase;
        const bool repeat =
            event.rawKey().states().test(fcitx::KeyState::Repeat);

        if (event.isRelease()) {
            if (!sameKey) {
                return;
            }
            if (stateIter->second.phase == HoldPhase::Pressed) {
                commitBase(inputContext);
            }
            event.filterAndAccept();
            return;
        }

        if (sameKey && repeat) {
            event.filterAndAccept();
            return;
        }

        if (stateIter->second.phase == HoldPhase::Selecting &&
            handleSelectingKey(event)) {
            event.filterAndAccept();
            return;
        }

        // A different key ends the current hold. If the new key is itself
        // eligible, immediately begin a new hold; otherwise let it continue
        // through the normal Fcitx/application pipeline.
        commitBase(inputContext);
        if (beginHold(inputContext, event)) {
            event.filterAndAccept();
        }
    }

    fcitx::Instance *instance_;
    OmaPressConfig config_;
    CharacterMap characterMap_;
    std::unordered_set<std::string> blockedPrograms_;
    std::unordered_map<fcitx::InputContext *, ContextState> states_;
    std::unordered_set<fcitx::InputContext *> cursorRefreshPending_;
    std::vector<
        std::unique_ptr<fcitx::HandlerTableEntry<fcitx::EventHandler>>>
        watchers_;
};

void OmaPressCandidate::select(fcitx::InputContext *inputContext) const {
    owner_->commitCandidate(inputContext, value_);
}

class OmaPressFactory final : public fcitx::AddonFactory {
public:
    fcitx::AddonInstance *create(fcitx::AddonManager *manager) override {
        return new OmaPress(manager->instance());
    }
};

} // namespace omapress

FCITX_ADDON_FACTORY_V2(omapress, omapress::OmaPressFactory);
