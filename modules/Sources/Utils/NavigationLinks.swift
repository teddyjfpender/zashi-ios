import SwiftUI

extension View {
    public func navigationLink<Destination: View>(
        isActive: Binding<Bool>,
        destination: @escaping () -> Destination
    ) -> some View {
        #if os(macOS)
        // On macOS this helper is unused; return self to avoid deprecated NavigationLink API warnings.
        self
        #else
        NavigationLink(isActive: isActive, destination: destination, label: { self })
        #endif
    }

    public func navigationLinkEmpty<Destination: View>(
        isActive: Binding<Bool>,
        destination: @escaping () -> Destination
    ) -> some View {
        #if os(macOS)
        self
        #else
        self.overlay(
            NavigationLink<EmptyView, Destination>(
                isActive: isActive,
                destination: destination,
                label: { EmptyView() }
            )
        )
        #endif
    }
}
