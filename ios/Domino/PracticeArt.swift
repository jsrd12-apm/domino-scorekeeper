import SwiftUI

enum MesaColor {
  static let mint = Color(red: 0.33, green: 1, blue: 0.8)
  static let gold = Color(red: 1, green: 0.8, blue: 0.3)
  static let night = Color(red: 0.025, green: 0.125, blue: 0.12)
  static let felt = Color(red: 0.035, green: 0.31, blue: 0.245)
}

// Fixed overhead light, including when a tile turns. Draw all the pips in a
// single canvas so a full table doesn't need hundreds of individual views.
struct Bone: View {
  let a: Int, b: Int, size: CGFloat
  var vertical = false
  var ring: Color? = nil
  private static let dots = [
    [Int](), [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8],
  ]
  var body: some View {
    let width = vertical ? size : size * 2
    let height = vertical ? size * 2 : size
    let depth = size * 0.085
    let shape = RoundedRectangle(cornerRadius: size * 0.145, style: .continuous)
    ZStack {
      shape.fill(
        LinearGradient(
          colors: [.brown, Color(white: 0.78), Color(red: 0.65, green: 0.57, blue: 0.45)],
          startPoint: .leading, endPoint: .trailing)
      )
      .offset(y: depth).shadow(color: .black.opacity(0.58), radius: size * 0.06, y: depth)
      shape.fill(
        LinearGradient(
          colors: [
            .white, Color(red: 1, green: 0.98, blue: 0.9), Color(red: 0.9, green: 0.85, blue: 0.74),
          ], startPoint: .topLeading, endPoint: .bottomTrailing))
      shape.strokeBorder(.white.opacity(0.85), lineWidth: size * 0.035)
      Canvas { ctx, frame in
        let s = size
        for (index, n) in [a, b].enumerated() {
          let x = s * (0.5 + (vertical ? 0 : CGFloat(index)))
          let y = s * (0.5 + (vertical ? CGFloat(index) : 0))
          for k in Self.dots[n] {
            let col = CGFloat(k % 3 - 1)
            let row = CGFloat(k / 3 - 1)
            let center = CGPoint(
              x: x + (vertical ? col : row) * s * 0.277, y: y + (vertical ? row : col) * s * 0.277)
            let rect = CGRect(
              x: center.x - s * 0.099, y: center.y - s * 0.099, width: s * 0.198, height: s * 0.198)
            ctx.fill(Path(ellipseIn: rect.offsetBy(dx: 0, dy: s * 0.022)), with: .color(.white))
            ctx.fill(
              Path(ellipseIn: rect),
              with: .linearGradient(
                Gradient(colors: [.black, Color(white: 0.21)]),
                startPoint: CGPoint(x: center.x, y: rect.minY),
                endPoint: CGPoint(x: center.x, y: rect.maxY)))
          }
        }
        let mid = CGPoint(x: frame.width / 2, y: frame.height / 2)
        let divider =
          vertical
          ? CGRect(x: s * 0.09, y: s * 0.985, width: s * 0.82, height: s * 0.03)
          : CGRect(x: s * 0.985, y: s * 0.09, width: s * 0.03, height: s * 0.82)
        ctx.fill(Path(divider), with: .color(.black.opacity(0.55)))
        let pin = CGRect(
          x: mid.x - s * 0.065, y: mid.y - s * 0.065, width: s * 0.13, height: s * 0.13)
        ctx.fill(
          Path(ellipseIn: pin),
          with: .radialGradient(
            Gradient(colors: [.white, MesaColor.gold, .brown]),
            center: CGPoint(x: mid.x - s * 0.02, y: mid.y - s * 0.02), startRadius: 0,
            endRadius: s * 0.085))
      }
      if let ring {
        shape.inset(by: -2).stroke(ring, lineWidth: 2.8)
          .shadow(color: ring.opacity(0.55), radius: 4)
      }
    }.frame(width: width, height: height)
  }
}

struct Rail: View {
  var body: some View {
    let wood = RoundedRectangle(cornerRadius: 27, style: .continuous)
    let rim = RoundedRectangle(cornerRadius: 21, style: .continuous)
    ZStack {
      wood.fill(
        LinearGradient(
          colors: [
            Color(red: 0.36, green: 0.17, blue: 0.08),
            Color(red: 0.78, green: 0.5, blue: 0.24), Color(red: 0.44, green: 0.22, blue: 0.1),
            Color(red: 0.65, green: 0.38, blue: 0.18),
          ], startPoint: .topLeading, endPoint: .bottomTrailing))
      wood.strokeBorder(.white.opacity(0.3), lineWidth: 1)
      wood.inset(by: 3).stroke(.black.opacity(0.25), lineWidth: 1)
      rim.fill(
        RadialGradient(
          colors: [
            Color(red: 0.08, green: 0.43, blue: 0.335), MesaColor.felt,
            Color(red: 0.015, green: 0.20, blue: 0.16),
          ], center: .center, startRadius: 5, endRadius: 290)
      )
      .overlay {
        Canvas { ctx, size in
          var pattern = Path()
          for j in 0..<Int(size.height / 3) {
            for i in 0..<Int(size.width / 4) {
              let x = CGFloat(i * 4 + (j % 2) * 2)
              let y = CGFloat(j * 3)
              pattern.move(to: CGPoint(x: x, y: y))
              pattern.addLine(to: CGPoint(x: x + 1.4, y: y + 1))
            }
          }
          ctx.stroke(pattern, with: .color(.white.opacity(0.066)), lineWidth: 0.65)
        }.clipShape(rim)
      }
      .overlay(rim.strokeBorder(.black.opacity(0.53), lineWidth: 2))
      .overlay(
        rim.inset(by: 5).stroke(
          .white.opacity(0.19), style: StrokeStyle(lineWidth: 0.8, dash: [3, 3]))
      )
      .padding(7)
    }.allowsHitTesting(false)
  }
}

struct Rack: View {
  let liftIndex: Int?
  let name: String, count: Int, active: Bool, last: Bool, width: CGFloat
  var body: some View {
    let s = min(17, (width - CGFloat(max(0, count - 1)) * 2) / CGFloat(max(1, count)))
    let color = active ? MesaColor.mint : (last ? MesaColor.gold : .white)
    VStack(spacing: 5) {
      HStack(spacing: 5) {
        if active { Image(systemName: "arrowtriangle.down.fill").font(.caption2) }
        Text(name).font(.system(size: 13, weight: .semibold))
        Text("\(count)").font(.system(size: 12, weight: .bold, design: .rounded))
          .foregroundStyle(MesaColor.night).frame(minWidth: 19, minHeight: 18)
          .background(color, in: Capsule())
      }.foregroundStyle(active ? MesaColor.night : color)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(active ? MesaColor.mint : Color.clear, in: Capsule())
      HStack(spacing: 2) {
        ForEach(0..<count, id: \.self) { k in
          let lifting = liftIndex == k
          TileBack(s: s)
            .opacity(lifting ? 0 : 1)
            .anchorPreference(key: Takeoff.self, value: .bounds) { lifting ? $0 : nil }
        }
      }
      .background {
        if active {
          RoundedRectangle(cornerRadius: 7).fill(MesaColor.mint.opacity(0.46)).padding(-4)
        }
      }
      .overlay {
        if active {
          RoundedRectangle(cornerRadius: 7).strokeBorder(MesaColor.mint, lineWidth: 3).padding(-5)
            .shadow(color: MesaColor.mint.opacity(0.85), radius: 5)
        }
      }
    }.frame(width: width).accessibilityElement(children: .ignore)
      .accessibilityLabel("\(name), \(count) fichas" + (active ? ", juega" : ""))
  }
}

struct Takeoff: PreferenceKey {
  static var defaultValue: Anchor<CGRect>? { nil }
  static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
    if let next = nextValue() { value = next }
  }
}

struct TileBack: View {
  let s: CGFloat
  var body: some View {
    RoundedRectangle(cornerRadius: 3).fill(
      LinearGradient(
        colors: [
          Color(red: 0.18, green: 0.29, blue: 0.36),
          Color(red: 0.045, green: 0.09, blue: 0.15),
        ], startPoint: .topLeading, endPoint: .bottomTrailing)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 3).strokeBorder(paper.opacity(0.88), lineWidth: 1)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 1).inset(by: 2.5).stroke(
        MesaColor.gold.opacity(0.42), lineWidth: 0.5)
    )
    .overlay(
      Rectangle().fill(MesaColor.gold).frame(width: s * 0.25, height: s * 0.25)
        .rotationEffect(.degrees(45))
    )
    .frame(width: s, height: s * 1.8)
    .shadow(color: .black.opacity(0.7), radius: 1, y: 2)
  }
}
