//
//  ChooseSeasonsView.swift
//  Remaster
//
//  Created by Cameron Slash on 12/14/26.
//

import FactoryKit
import OrderedCollections
import SwiftUI

struct ChooseSeasonsView: View {
    let numberOfSeasons: Int?
    let upcTitle: String?
    let titleName: String?
    let isLoadingSeasons: Bool
    let parsedSeasonScope: SeasonScope?
    
    @Binding var seasonScope: SeasonScope?
    @Binding var seasonSelection: OrderedSet<Int>
    
    var body: some View {
        Form {
            VStack(alignment: .leading) {
                Text(titleName ?? "")
                    .font(.title2.weight(.semibold))
                
                if let upcTitle {
                    Text("Retail title: \(upcTitle)")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Added by title search")
                        .foregroundStyle(.secondary)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(.bottom, 0)
            
            Section {
                Picker("Show Season Type", selection: Binding(
                    get: { seasonScope?.tag },
                    set: { newValue in
                        guard newValue?.tag != seasonScope?.tag else { return }
                        seasonScope = newValue
                    }
                )) {
                    ForEach(SeasonScope.allCases, id: \.self) { scope in
                        VStack(alignment: .leading) {
                            Text(scope.displayName)
                                .font(.title2)

                            Text(scope.displaySubtext)
                                .foregroundStyle(.secondary)
                        }
                        .tag(scope)
                        .accessibilityIdentifier("page.chooseSeasons.scope.\(scope.accessibilityId)")
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                if let seasonScope, let parsedSeasonScope, seasonScope.isSameChoice(as: parsedSeasonScope) {
                    Text("\(Text("\(Image(systemName: "text.document")) From the retail title.").bold()) Check it's right before you add it.")
                }
            }
            
            if case .specific = seasonScope {
                if isLoadingSeasons {
                    Section {
                        ProgressView("Loading Seasons...")
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    Section {
                        SeasonSelector(seasons: $seasonSelection, numOfSeasons: numberOfSeasons)
                    } header: {
                        HStack {
                            Text("Seasons in this case")
                                .textCase(.uppercase)
                                .font(.callout)
                            
                            Spacer()
                            
                            if !seasonSelection.isEmpty, let seasonScope {
                                Text(seasonScope.selectionText)
                                    .font(.callout)
                            }
                        }
                    } footer: {
                        if let titleName, let numberOfSeasons {
                            Text("\(titleName) has ^[\(numberOfSeasons) season](inflect: true).")
                        } else if numberOfSeasons == nil {
                            Text("Couldn't get the number of seasons. Show more if your set goes further.")
                        }
                    }
                }
            }
        }
        .navigationTitle("Seasons")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview(arguments: [Edition.rickAndMorty, Edition.hoppers]) { edition in
    @Previewable @State var seasonSelection: OrderedSet<Int> = []
    @Previewable @State var seasonScope: SeasonScope? = SeasonScope(upcTitle: edition.upcTitle)
    @Previewable @State var parsedSeasonScope: SeasonScope? = SeasonScope(upcTitle: Edition.rickAndMorty.upcTitle)
    
    NavigationStack {
        ChooseSeasonsView(
            numberOfSeasons: 8,
            upcTitle: edition.upcTitle,
            titleName: edition.title?.name,
            isLoadingSeasons: false,
            parsedSeasonScope: parsedSeasonScope,
            seasonScope: $seasonScope,
            seasonSelection: $seasonSelection
        )
    }
}

#Preview("Loading State") {
    @Previewable @State var seasonSelection: OrderedSet<Int> = []
    @Previewable @State var seasonScope: SeasonScope? = SeasonScope(upcTitle: Edition.rickAndMorty.upcTitle)
    @Previewable @State var parsedSeasonScope: SeasonScope? = SeasonScope(upcTitle: Edition.rickAndMorty.upcTitle)
    
    NavigationStack {
        ChooseSeasonsView(
            numberOfSeasons: 8,
            upcTitle: Edition.rickAndMorty.upcTitle,
            titleName: Edition.rickAndMorty.title?.name,
            isLoadingSeasons: true,
            parsedSeasonScope: parsedSeasonScope,
            seasonScope: $seasonScope,
            seasonSelection: $seasonSelection
        )
    }
}

#Preview("Empty State") {
    @Previewable @State var seasonSelection: OrderedSet<Int> = []
    @Previewable @State var seasonScope: SeasonScope? = SeasonScope(upcTitle: Edition.rickAndMorty.upcTitle)
    @Previewable @State var parsedSeasonScope: SeasonScope? = SeasonScope(upcTitle: Edition.rickAndMorty.upcTitle)
    
    NavigationStack {
        ChooseSeasonsView(
            numberOfSeasons: nil,
            upcTitle: Edition.rickAndMorty.upcTitle,
            titleName: Edition.rickAndMorty.title?.name,
            isLoadingSeasons: false,
            parsedSeasonScope: parsedSeasonScope,
            seasonScope: $seasonScope,
            seasonSelection: $seasonSelection
        )
    }
}
