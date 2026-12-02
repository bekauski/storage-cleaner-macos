import StorageCore
import SwiftUI

struct SizeCell: View {
    let size: Int64
    let fraction: Double

    var body: some View {
        HStack(spacing: 8) {
            ShareBar(fraction: fraction).frame(minWidth: 30, maxWidth: 60)
            Text(size.formattedBytes)
                .monospacedDigit()
                .frame(minWidth: 64, alignment: .trailing)
        }
    }
}
