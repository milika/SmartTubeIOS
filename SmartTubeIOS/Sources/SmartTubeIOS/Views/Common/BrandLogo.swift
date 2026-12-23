import SwiftUI

// MARK: - BrandLogo

/// Logos of other projects, drawn from the paths in their official SVG files.
/// Credits are in README.md.
struct BrandLogo: Sendable {
    struct Layer: Sendable {
        let color: Color
        /// Absolute SVG path commands. Only M, L, C and Z are supported.
        let path: String
    }

    /// Side of the square that the layers' coordinates are in.
    let side: CGFloat
    let layers: [Layer]

    static let sponsorBlock = BrandLogo(
        side: 568,
        layers: [
            Layer(
                color: Color(red: 1, green: 0, blue: 0),
                path: """
                    M 282.58 568 C 270.52 568.01 258.7 564.66 248.44 558.34 C 95.41 463.94 2.54 300.46 0 121
                    C -0.38 96.81 12.73 74.43 34 62.91 C 189.11 -20.97 376.05 -20.97 531.16 62.91
                    C 552.44 74.43 565.55 96.83 565.16 121.03 C 562.63 300.46 469.76 463.94 316.74 558.33
                    C 306.47 564.66 294.64 568.01 282.58 568 Z M 282.58 19.69
                    C 199.06 19.67 116.85 40.47 43.4 80.22 C 28.56 88.26 19.43 103.88 19.7 120.75
                    C 22.14 293.42 111.51 450.75 258.77 541.58 C 273.42 550.39 291.73 550.39 306.38 541.58
                    C 453.64 450.73 543 293.42 545.45 120.75 C 545.73 103.87 536.59 88.25 521.75 80.21
                    C 448.3 40.47 366.1 19.67 282.58 19.69 Z
                    """
            ),
            Layer(
                color: Color(red: 1, green: 0, blue: 0),
                path: """
                    M 284.71 42.69 C 204.3 42.34 125.1 62.19 54.37 100.42
                    C 47.08 104.42 42.58 112.11 42.67 120.42 C 45.07 290.26 135.67 438.64 270.83 522.01
                    C 278.04 526.43 287.11 526.43 294.32 522.01 C 429.48 438.64 520.08 290.26 522.48 120.42
                    C 522.57 112.1 518.07 104.42 510.78 100.42 C 441.32 62.87 363.66 43.04 284.71 42.69 Z
                    """
            ),
            Layer(
                color: Color(red: 1, green: 1, blue: 1),
                path: """
                    M 220.41 145.74 L 411.28 255.94 L 220.41 366.14 L 220.41 145.74 Z
                    """
            ),
        ]
    )

    static let deArrow = BrandLogo(
        side: 36,
        layers: [
            Layer(
                color: Color(red: 0.071, green: 0.075, blue: 0.741),
                path: """
                    M 36 18.302 C 36 23.283 33.54 27.5 30.345 30.764
                    C 27.15 34.028 23.022 35.916 18.146 35.916 C 13.27 35.916 8.382 34.804 5.187 31.54
                    C 1.992 28.276 0 23.283 0 18.302 C 0 13.321 2.574 8.922 5.769 5.658
                    C 8.964 2.394 13.271 0 18.146 0 C 23.021 0 27.54 2.178 30.735 5.442
                    C 33.931 8.706 36 13.322 36 18.302 Z
                    """
            ),
            Layer(
                color: Color(red: 0.533, green: 0.788, blue: 0.976),
                path: """
                    M 30.394 18.41 C 30.394 21.879 29.251 25.276 26.978 27.548
                    C 24.704 29.821 21.308 30.477 17.84 30.477 C 14.372 30.477 11.466 29.33 9.193 27.057
                    C 6.919 24.785 5.606 21.879 5.606 18.41 C 5.606 14.941 6.548 11.664 8.82 9.391
                    C 11.093 7.117 14.371 5.439 17.84 5.439 C 21.309 5.439 24.333 7.371 26.606 9.644
                    C 28.88 11.916 30.394 14.941 30.394 18.41 Z
                    """
            ),
            Layer(
                color: Color(red: 0.039, green: 0.384, blue: 0.647),
                path: """
                    M 23.958 17.818 C 23.958 20.972 21.313 23.626 18.16 23.626
                    C 15.006 23.626 12.56 20.972 12.56 17.818 C 12.56 14.665 15.006 12.097 18.16 12.097
                    C 21.313 12.097 23.958 14.665 23.958 17.818 Z
                    """
            ),
        ]
    )
}

// MARK: - BrandLogoView

/// Draws a logo in the size it is given.
struct BrandLogoView: View {
    let logo: BrandLogo

    var body: some View {
        ZStack {
            ForEach(logo.layers.indices, id: \.self) { index in
                BrandLogoShape(commands: logo.layers[index].path, side: logo.side)
                    .fill(logo.layers[index].color, style: FillStyle(eoFill: true))
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private struct BrandLogoShape: Shape {
    let commands: String
    let side: CGFloat

    func path(in rect: CGRect) -> Path {
        var result = Path()
        var command: Substring = ""
        var numbers: [CGFloat] = []

        func point(_ index: Int) -> CGPoint {
            CGPoint(
                x: rect.minX + numbers[index] / side * rect.width,
                y: rect.minY + numbers[index + 1] / side * rect.height
            )
        }

        for token in commands.split(whereSeparator: \.isWhitespace) {
            if let number = Double(token) {
                numbers.append(CGFloat(number))
            } else {
                command = token
                numbers = []
            }
            switch (command, numbers.count) {
            case ("M", 2): result.move(to: point(0))
            case ("L", 2): result.addLine(to: point(0))
            case ("C", 6): result.addCurve(to: point(4), control1: point(0), control2: point(2))
            case ("Z", 0): result.closeSubpath()
            default: break
            }
        }
        return result
    }
}
