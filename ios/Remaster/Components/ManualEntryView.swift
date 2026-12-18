import SwiftUI
import Vision

struct ManualEntryView: View {
    @Environment(\.closeScanner) private var closeScanner
    @State private var upc: String = ""
    @FocusState private var isSearchFocused: Bool
    @State private var selectedTitle: TMDBTitle? = nil
    @State private var isNotFoundAlertPresented = false
    
    var isFetching: Bool = false
    var error: (any Error)?
    @Binding var networkError: NetworkError?
    @Binding var isTitleSearchPresented: Bool
    let onSuccess: (Copy, SaveType) -> Void
    let onSubmit: (String, VNBarcodeSymbology?) -> Void
    
    private var errorTitle: String? {
        guard let error else { return nil }
        return (error as? any LocalizedError)?.errorDescription ?? error.localizedDescription
    }
    
    private var errorSuggestion: String? {
        (error as? any LocalizedError)?.recoverySuggestion
    }
    
    var body: some View {
        Form {
            Section {
                BarcodeTextField(searchText: $upc, isFocused: $isSearchFocused)
                    .disabled(isFetching)
            } header: {
                Text("Barcode Number")
                    .textCase(.uppercase)
                    .font(.footnote)
            } footer: {
                if let errorTitle {
                    VStack(alignment: .leading, spacing: 2) {
                        Label(errorTitle, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote.bold())
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("page.scanning.manualEntry.error")
                        
                        if let errorSuggestion {
                            Text(errorSuggestion)
                                .font(.footnote)
                                .accessibilityIdentifier("page.scanning.manualEntry.error.suggestion")
                        }
                    }
                } else {
                    Text("Digits only, no spaces or dashes")
                        .font(.footnote)
                }
            }
            
            Button {
                isSearchFocused = false
                onSubmit(upc, nil)
            } label: {
                if isFetching {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Looking Up…")
                    }
                } else {
                    Text("Look Up")
                }
            }
            .fontWeight(.bold)
            .buttonSizing(.flexible)
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .disabled(upc.isEmpty || isFetching)
            .accessibilityIdentifier("page.scanning.manualEntry.search")
            
            Section {
                HStack {
                    Image(.barcodeExample)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 104, height: 72)
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Type the numbers under the bars")
                            .font(.subheadline.bold())
                            .multilineTextAlignment(.leading)
                        
                        Text("They're on the back of the case. Most discs have a 12-digit UPC or a 13-digit EAN; small labels have 8.")
                            .font(.footnote)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("Only the barcode number is sent to look up the disc.")
                    .font(.footnote)
            }
        }
        .onChange(of: isFetching) { _, isFetching in
            if !isFetching && error == nil {
                upc = ""
            }
        }
        .navigationTitle("Enter Barcode")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarCloseButton(accessibilityIdentifier: "page.scanning.manualEntry.dismiss", closeAction: closeScanner.callAsFunction)
        }
        .onChange(of: isNotFound) { _, isNotFound in
            isNotFoundAlertPresented = isNotFound
        }
        .alert(error: notFoundAlert) {
            Button("Search by Title") {
                isTitleSearchPresented = true
            }
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("page.scanning.manualEntry.alert.searchByTitle")
            
            Button("OK", role: .close) { }
                .accessibilityIdentifier("page.scanning.manualEntry.alert.ok")
        }
    }
    
    private var isNotFound: Bool {
        if case .notFound = networkError { true } else { false }
    }

    private var notFoundAlert: Binding<NetworkError?> {
        Binding(
            get: { isNotFoundAlertPresented && isNotFound ? networkError : nil },
            set: { newValue in
                if newValue == nil { isNotFoundAlertPresented = false }
            }
        )
    }
}

#Preview {
    NavigationStack {
    }
    .sheet(isPresented: .constant(true)) {
        NavigationStack {
            ManualEntryView(
                networkError: .constant(nil),
                isTitleSearchPresented: .constant(false),
                onSuccess: { _, _ in },
                onSubmit: { _, _ in }
            )
        }
    }
}
