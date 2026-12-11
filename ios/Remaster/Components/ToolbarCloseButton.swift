//
//  ToolbarCloseButton.swift
//  Remaster
//
//  Created by Cameron Slash on 11/27/26.
//

import SwiftUI

struct ToolbarCloseButton: ToolbarContent {
    var accessibilityIdentifier: String
    let hasPrimaryAction: Bool
    var closeAction: () -> Void
    
    var body: some ToolbarContent {
        if #available(anyAppleOS 27.1, *) {
            ToolbarItem(placement: hasPrimaryAction ? .cancellationAction : .automatic) {
                Button(role: .close) {
                    closeAction()
                }
                .accessibilityIdentifier(accessibilityIdentifier)
            }
            .axisBehavior(.verticalPreferred)
        } else {
            ToolbarItem(placement: hasPrimaryAction ? .cancellationAction : .automatic) {
                Button(role: .close) {
                    closeAction()
                }
                .accessibilityIdentifier(accessibilityIdentifier)
            }
        }
    }
    
    init(accessibilityIdentifier: String, hasPrimaryAction: Bool = false, closeAction: @escaping () -> Void) {
        self.accessibilityIdentifier = accessibilityIdentifier
        self.hasPrimaryAction = hasPrimaryAction
        self.closeAction = closeAction
    }
}

#Preview {
    NavigationStack {
        Color.clear
            .toolbar {
                ToolbarCloseButton(accessibilityIdentifier: "preview.dismiss") { }
            }
    }
}
