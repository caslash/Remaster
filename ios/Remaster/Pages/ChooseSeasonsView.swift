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
    
    @Binding var seasonType: SeasonScope?
    @Binding var seasonSelection: OrderedSet<Int>
    
    private var parsedSeasonType: SeasonScope? {
        guard let upcTitle else { return nil }
        
        return SeasonScope(upcTitle: upcTitle)
    }
    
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
                    get: { seasonType?.tag },
                    set: { newValue in
                        guard newValue?.tag != seasonType?.tag else { return }
                        seasonType = newValue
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
                if let seasonType, let parsedSeasonType, seasonType.isSameChoice(as: parsedSeasonType) {
                    Text("\(Text("\(Image(systemName: "text.document")) From the retail title.").bold()) Check it's right before you add it.")
                }
            }
            
            if case .specific = seasonType {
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
                            
                            if !seasonSelection.isEmpty, let seasonType {
                                Text(seasonType.selectionText)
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
    @Previewable @State var seasonType: SeasonScope? = SeasonScope(upcTitle: edition.upcTitle)
    
    NavigationStack {
        ChooseSeasonsView(
            numberOfSeasons: 8,
            upcTitle: edition.upcTitle,
            titleName: edition.title?.name,
            isLoadingSeasons: false,
            seasonType: $seasonType,
            seasonSelection: $seasonSelection
        )
    }
}

#Preview("Loading State") {
    @Previewable @State var seasonSelection: OrderedSet<Int> = []
    @Previewable @State var seasonType: SeasonScope? = SeasonScope(upcTitle: Edition.rickAndMorty.upcTitle)
    
    NavigationStack {
        ChooseSeasonsView(
            numberOfSeasons: 8,
            upcTitle: Edition.rickAndMorty.upcTitle,
            titleName: Edition.rickAndMorty.title?.name,
            isLoadingSeasons: true,
            seasonType: $seasonType,
            seasonSelection: $seasonSelection
        )
    }
}

#Preview("Empty State") {
    @Previewable @State var seasonSelection: OrderedSet<Int> = []
    @Previewable @State var seasonType: SeasonScope? = SeasonScope(upcTitle: Edition.rickAndMorty.upcTitle)
    
    NavigationStack {
        ChooseSeasonsView(
            numberOfSeasons: nil,
            upcTitle: Edition.rickAndMorty.upcTitle,
            titleName: Edition.rickAndMorty.title?.name,
            isLoadingSeasons: false,
            seasonType: $seasonType,
            seasonSelection: $seasonSelection
        )
    }
}
