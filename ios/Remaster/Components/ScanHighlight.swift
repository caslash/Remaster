//
//  ScanHighlight.swift
//  Remaster
//
//  Created by Cameron Slash on 12/3/26.
//

import SwiftUI
import VisionKit

enum ScanFeedback: Equatable {
    case idle
    case processing
    case success
    case failure

    var isResult: Bool { self == .success || self == .failure }
}

struct Quad: Equatable {
    var topLeft, topRight, bottomRight, bottomLeft: CGPoint

    init(topLeft: CGPoint, topRight: CGPoint, bottomRight: CGPoint, bottomLeft: CGPoint) {
        self.topLeft = topLeft
        self.topRight = topRight
        self.bottomRight = bottomRight
        self.bottomLeft = bottomLeft
    }

    init(_ bounds: RecognizedItem.Bounds) {
        self.init(
            topLeft: bounds.topLeft,
            topRight: bounds.topRight,
            bottomRight: bounds.bottomRight,
            bottomLeft: bounds.bottomLeft
        )
    }

    var center: CGPoint {
        CGPoint(
            x: (topLeft.x + topRight.x + bottomRight.x + bottomLeft.x) / 4,
            y: (topLeft.y + topRight.y + bottomRight.y + bottomLeft.y) / 4
        )
    }
}

struct QuadShape: Shape {
    var quad: Quad

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: quad.topLeft)
            path.addLine(to: quad.topRight)
            path.addLine(to: quad.bottomRight)
            path.addLine(to: quad.bottomLeft)
            path.closeSubpath()
        }
    }
}

struct ScanHighlight: View {
    let feedback: ScanFeedback
    let quad: Quad?

    private var color: Color {
        switch feedback {
        case .success: .green
        case .failure: .red
        case .idle, .processing: .white
        }
    }

    var body: some View {
        ZStack {
            if let quad, feedback != .idle {
                QuadShape(quad: quad)
                    .fill(color)
                    .phaseAnimator([0.15, 0.55, 0.15], trigger: feedback.isResult) { content, opacity in
                        content.opacity(opacity)
                    } animation: { _ in
                        .easeInOut(duration: 0.15)
                    }

                QuadShape(quad: quad)
                    .stroke(color, style: StrokeStyle(lineWidth: 3, lineJoin: .round))

                if feedback == .processing {
                    ProgressView()
                        .controlSize(.large)
                        .tint(.white)
                        .padding(14)
                        .background(.ultraThinMaterial, in: Circle())
                        .position(quad.center)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityIdentifier("page.scanning.progress")
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: feedback)
        .allowsHitTesting(false)
    }
}

#Preview("Highlight states") {
    @Previewable @State var feedback: ScanFeedback = .processing
    let quad = Quad(
        topLeft: .init(x: 90, y: 220), topRight: .init(x: 290, y: 210),
        bottomRight: .init(x: 295, y: 310), bottomLeft: .init(x: 95, y: 320)
    )

    VStack {
        Rectangle()
            .fill(.black.gradient)
            .overlay { ScanHighlight(feedback: feedback, quad: quad) }
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .padding()

        Picker("State", selection: $feedback) {
            Text("Idle").tag(ScanFeedback.idle)
            Text("Processing").tag(ScanFeedback.processing)
            Text("Success").tag(ScanFeedback.success)
            Text("Failure").tag(ScanFeedback.failure)
        }
        .pickerStyle(.segmented)
        .padding()
    }
}
