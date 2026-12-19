import SwiftUI
import CoreImage

enum StudioStyle {
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.34, green: 0.76, blue: 1, alpha: 1) : UIColor(red: 0.06, green: 0.32, blue: 0.84, alpha: 1)
    })
    static let brand = LinearGradient(colors: [Color(red: 0.12, green: 0.42, blue: 0.98), Color(red: 0.18, green: 0.19, blue: 0.76)], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct EmptyLibraryBrand: View {
    var body: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 22) {
                ZStack {
                    Circle().fill(.blue.opacity(0.08)).frame(width: 182, height: 182)
                    RoundedRectangle(cornerRadius: 14).fill(StudioStyle.brand)
                        .frame(width: 105, height: 138).rotationEffect(.degrees(-14)).offset(x: -10)
                    VStack(alignment: .leading, spacing: 9) {
                        Image(systemName: "doc.viewfinder").font(.title).foregroundStyle(StudioStyle.brand)
                        ForEach([68, 51, 62, 39], id: \.self) { length in
                            Capsule().fill(Color.blue.opacity(0.17)).frame(width: CGFloat(length), height: 5)
                        }
                    }
                    .frame(width: 106,height: 138).background(.white, in: RoundedRectangle(cornerRadius: 14))
                    .shadow(color: .indigo.opacity(0.17), radius: 11, y: 6)
                    .rotationEffect(.degrees(6)).offset(x: 10)
                    Capsule().fill(Color.cyan).frame(width: 154,height: 3)
                        .shadow(color: .cyan, radius: 6).offset(y: 8)
                }
                Text(studio("Ваш первый скан","Your first scan")).font(.title2.bold())
                Text(studio("Снимите документ камерой или выберите снимок из галереи.", "Scan a page with the camera or choose a photo."))
                    .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 280)
            }.fixedSize(horizontal: false, vertical: true)
            Label(AppLanguage.text("library.empty"), systemImage: "doc.viewfinder").foregroundStyle(.secondary)
        }.allowsHitTesting(false)
    }
}
