//
//  SeasonSelector.swift
//  Remaster
//
//  Created by Cameron Slash on 12/14/26.
//

import SwiftUI
import OrderedCollections

struct SeasonSelector: View {
    @Binding var seasons: OrderedSet<Int>
    var numOfSeasons: Int
    
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
            ForEach(1...numOfSeasons, id: \.self) { index in
                SeasonCard(number: index, isSelected: isSelected(index))
                    .accessibilityLabel("Season \(index)")
                    .accessibilityIdentifier("card.season.\(index)")
                    .accessibilityAddTraits(seasons.contains(index) ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
    
    private func isSelected(_ number: Int) -> Binding<Bool> {
        Binding {
            seasons.contains(number)
        } set: { selected in
            if selected {
                seasons.append(number)
            } else {
                seasons.remove(number)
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
