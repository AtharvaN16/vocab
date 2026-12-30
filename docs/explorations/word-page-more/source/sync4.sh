set -e
S=/private/tmp/claude-501/-Users-atharvanayak-Developer-Vocab-Model/21af27c8-ffd8-4b19-a050-86d52e2b7f4d/scratchpad; W=/private/tmp/claude-501/-Users-atharvanayak-Developer-Vocab-Model/21af27c8-ffd8-4b19-a050-86d52e2b7f4d/scratchpad/x/app; V=$S/stage
rsync -rlc --delete --exclude='*.plist' --exclude='*.entitlements' $W/Vocab/ $V/
sed -i '' '/^@main/d' $V/VocabApp.swift
echo 'enum DemoArgs { static var pile = PileTrack(cards: CardTrack()); static var writer = CardWriter() }' > $V/DemoArgs.swift
sed -i '' 's/@State private var pile = PileTrack(cards: CardTrack())/@State private var pile = DemoArgs.pile/' $V/WordDetailView.swift
sed -i '' 's/@State private var ready = false/@State private var ready = true/' $V/WordPile.swift
sed -i '' 's/private(set) var/var/' $V/PageOpening.swift
sed -i '' 's/Image(paper.rawValue)/Image(paper.rawValue, bundle: .module)/' $V/Theme.swift
sed -i '' 's/Image("CardGrain")/Image("CardGrain", bundle: .module)/' $V/IslandSearch.swift
sed -i '' 's/screen = KeyWindow.metrics.size.height/screen: CGFloat = 812/' $V/WordPile.swift
sed -i '' 's/@State private var writer = CardWriter()/@State private var writer = DemoArgs.writer/' $V/WordDetailView.swift
sed -i '' 's/ShaderLibrary\./ShaderLibrary.bundle(.module)./' $V/*.swift
sed -i '' 's/Image(tile.flag.asset)/Image(tile.flag.asset, bundle: .module)/' $V/RootLanguage.swift
sed -i '' 's/Image(language.flag.asset)/Image(language.flag.asset, bundle: .module)/' $V/FlagMark.swift
sed -i '' 's/@ObservationIgnored private var reach/@ObservationIgnored var reach/' $V/PileTrack.swift
rsync -rlc --delete $V/ $S/pkg/Sources/Vocab/
mkdir -p $S/tests2; rsync -rlc --delete $W/VocabTests/ $S/tests2/; cp $S/PageShots.swift $S/LabShots.swift $S/tests2/
rsync -rlc --delete --exclude='*.plist' $S/tests2/ $S/pkg/Tests/VocabTests/
