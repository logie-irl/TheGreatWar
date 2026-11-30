# Asset and content licences

Personal, non-commercial project: not for sale or distribution. *Commands & Colors: The Great War* and all related rights belong to PSC Games and Richard Borg (see README).

| Asset | Source | Licence |
|---|---|---|
| Terrain art, unit figures, effects | Procedural vector drawing in `Rendering/` (original code): `SoldierArt`, `TrenchArt`, `CraterArt`, `Effects`, `SoftTextures` | Project-owned |
| Union Jack and Iron Cross emblems | Drawn in code in `Rendering/Emblems.swift` from the public-domain national designs | Public domain designs, project-owned drawing |
| Combat card faces | SwiftUI gradients and SF Symbols in `UserInterface/CombatCardViews.swift`; effect text paraphrased | Project-owned |
| Command card illustrations and frames | Procedural SwiftUI Canvas drawing in `UserInterface/CardViews.swift` (original) | Project-owned |
| Card titles | Base-game card titles (short names, used as identifiers so user photos map to cards). Effect text is paraphrased, and no publisher wording or art is included | Titles only |
| Card rules text (`Cards.swift`, `CombatCards.swift`) | The owner's own paraphrase of each card's effect; no publisher wording | Project-owned text; the underlying game belongs to PSC Games / Richard Borg |
| Demo scenario "Ridge 104" | Original, fictional | Project-owned |
| UI icons | Apple SF Symbols through `Image(systemName:)` | Apple SF Symbols licence (for use in apps on Apple platforms) |
| Fonts | System serif (New York) | Apple system font |
| App icon (`Tools/app/AppIcon-1024.png`) | Original: a poppy in a brass hexagon, drawn by script | Project-owned |
| Sound effects | Synthesised in code at launch (`Audio/SoundFX.swift`): noise, filters and decaying tones | Project-owned |

Rulebook scenario layouts are transcribed by the owner's request from their own copy of the rulebook, for personal use. They live in `LocalContent/Scenarios` (git-ignored) or `~/Library/Application Support/TheGreatWar/Scenarios`, never in the repository or app bundle. Their briefings and rule notes are paraphrased.

User-supplied card photos and `cards.json` live only in `~/Library/Application Support/TheGreatWar/CardArt/`, for the owner's personal use. They are not part of the repository or app bundle, and `CardArt/` is git-ignored.

No artwork, card wording, rulebook text or scenario layouts from any published board game are included. Record any licensed content added later here, with its source and terms.
