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
    let edition: Edition
    let numberOfSeasons: Int?
    
    @Binding var seasonType: ShowSeasonType?
    @Binding var seasonSelection: OrderedSet<Int>
    
    var body: some View {
        Form {
            VStack(alignment: .leading) {
                Text(edition.title?.name ?? "")
                    .font(.title2.weight(.semibold))
                
                Text("Retail title: \(edition.upcTitle)")
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(.bottom, 0)
            
            Section {
                Picker("Show Season Type", selection: $seasonType) {
                    ForEach(ShowSeasonType.allCases, id: \.self) { type in
                        VStack(alignment: .leading) {
                            Text(type.displayName)
                                .font(.title2)
                            
                            Text(type.displaySubtext)
                                .foregroundStyle(.secondary)
                        }
                        .tag(type)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                Text("\(Text("\(Image(systemName: "text.document")) From the retail title.").bold()) Check it's right before you add it.")
            }
            
            if seasonType == .specific, let numberOfSeasons {
                Section {
                    SeasonSelector(seasons: $seasonSelection, numOfSeasons: numberOfSeasons)
                } header: {
                    HStack {
                        Text("Seasons in this case")
                            .textCase(.uppercase)
                            .font(.callout)
                        
                        Spacer()
                        
                        if !seasonSelection.isEmpty {
                            Text(seasonSelection.count == 1 ?
                                 "Season \(seasonSelection.rangeLabel)" :
                                    "Seasons \(seasonSelection.rangeLabel)"
                            )
                            .font(.callout)
                        }
                    }
                } footer: {
                    if let title = edition.title {
                        Text("\(title.name) has \(numberOfSeasons).")
                    }
                }
            }
        }
        .navigationTitle("Seasons")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    @Previewable @State var seasonSelection: OrderedSet<Int> = []
    @Previewable @State var seasonType: ShowSeasonType? = .complete
    
    NavigationStack {
        ChooseSeasonsView(edition: Edition.rickAndMorty, numberOfSeasons: 8, seasonType: $seasonType, seasonSelection: $seasonSelection)
    }
}
