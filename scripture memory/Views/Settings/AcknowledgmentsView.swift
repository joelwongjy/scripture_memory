import SwiftUI

/// Dedicated screen for the scripture + content attributions, linked from
/// Settings → About. Keeps the required NIV copyright notice and the Topical
/// Memory System credit out of the main Settings footer (and makes them easy to
/// find).
struct AcknowledgmentsView: View {
    var body: some View {
        AppList {
            TitledSection("Scripture") {
                Text("Scripture quotations taken from The Holy Bible, New International Version® NIV®. Copyright © 1973, 1978, 1984, 2011 by Biblica, Inc.® All rights reserved worldwide.")
            }
            TitledSection("Topical Memory System") {
                Text("Verse selections are based on The Navigators' Topical Memory System®. This app is independent and is not affiliated with, endorsed by, or sponsored by The Navigators.")
            }
            TitledSection("Typeface") {
                Text("Figtree. Copyright © 2022 The Figtree Project Authors. Licensed under the SIL Open Font License, Version 1.1.")
            }
        }
        .navigationTitle("Acknowledgments")
        .bareBackButton()
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Acknowledgments") {
    NavigationStack { AcknowledgmentsView() }
}
