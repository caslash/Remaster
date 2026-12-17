//
//  SeasonSelector.swift
//  Remaster
//
//  Created by Cameron Slash on 12/14/26.
//

import SwiftUI
import OrderedCollections

struct SeasonSelector: View {
    var seasons: Binding<OrderedSet<Int>>
    var numOfSeasons: Int?
    
    @State var adjustableNumOfSeasons: Int

    var maxDisplayedSeasons: Int {
        numOfSeasons ?? adjustableNumOfSeasons
    }
    
    var body: some View {
        VStack(alignment: .leading) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
                ForEach(1...maxDisplayedSeasons, id: \.self) { index in
                    SeasonCard(number: index, isSelected: isSelected(index))
                        .accessibilityLabel("Season \(index)")
                        .accessibilityIdentifier("card.season.\(index)")
                        .accessibilityAddTraits(seasons.wrappedValue.contains(index) ? [.isButton, .isSelected] : .isButton)
                }
            }
            
            if numOfSeasons == nil {
                Divider()
                
                Button {
                    adjustableNumOfSeasons += 6
                } label: {
                    Label("Show Seasons \(maxDisplayedSeasons + 1)–\(maxDisplayedSeasons + 6)", systemImage: "plus.circle")
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
                .accessibilityIdentifier("selector.season.showMore")
            }
        }
    }
    
    init(seasons: Binding<OrderedSet<Int>>, numOfSeasons: Int? = nil) {
        self.seasons = seasons
        self.numOfSeasons = numOfSeasons
        self._adjustableNumOfSeasons = State(initialValue: max(seasons.wrappedValue.max() ?? 0, 12))
    }
    
    private func isSelected(_ number: Int) -> Binding<Bool> {
        Binding {
            seasons.wrappedValue.contains(number)
        } set: { selected in
            if selected {
                seasons.wrappedValue.append(number)
            } else {
                seasons.wrappedValue.remove(number)
            }
        }
    }
    
    private struct SeasonCard: View {
        var number: Int
        @Binding var isSelected: Bool
        
        var body: some View {
            Button {
                isSelected.toggle()
            } label: {
                Text("\(number)")
                    .font(.title2.weight(.medium))
                    .frame(width: 48, height: 48)
                    .background(isSelected ? .blue : Color(.systemGray5))
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9).weight(.heavy))
                                .padding(.trailing, 5)
                                .padding(.top, 5)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(isSelected ? .white : .primary)
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    @Previewable @State var seasons: OrderedSet<Int> = [1]
    
    SeasonSelector(seasons: $seasons, numOfSeasons: 10)
}

#Preview("Nil numOfSeasons") {
    @Previewable @State var seasons: OrderedSet<Int> = [15]
    
    SeasonSelector(seasons: $seasons)
}
