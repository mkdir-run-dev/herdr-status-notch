import AppKit

/// 칩 폭·라벨 잘림 계산의 단일 출처. SlotStore의 폭 예산 선정과
/// ChipBarManager의 렌더링이 같은 식을 쓰게 한다(두 계산이 어긋나면
/// 예산이 맞아도 실제 칩이 넘친다).
enum ChipMetrics {
    static let font = NSFont.systemFont(ofSize: 13, weight: .medium)
    /// 라벨 그리기·측정 공용 속성. 폰트가 같아야 폭 계산이 유효하다.
    static let labelAttributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.labelColor,
    ]

    static let dot: CGFloat = 8
    static let innerGap: CGFloat = 6
    static let hPadding: CGFloat = 10
    static let height: CGFloat = 18
    /// 라벨 상한의 천장(pt). 여유가 있어도 칩 하나가 스트립을 독점하지 않는다.
    /// 잘린 라벨의 전체 이름은 칩 tooltip에서 본다.
    static let maxLabelWidth: CGFloat = 200
    /// 라벨 상한의 바닥(pt). 이 밑으로는 자르지 않는다.
    static let minLabelWidth: CGFloat = 36
    /// 라벨 바깥 고정폭(좌우 패딩 + 점 + 간격).
    static var fixedWidth: CGFloat { ceil(hPadding * 2 + dot + innerGap) }

    /// 라벨들이 함께 예산 안에 들어가는 가장 넓은 라벨 상한. 예산이 여유 있으면
    /// 가장 긴 라벨까지 그대로 두고, 바닥까지 줄여도 안 들어가면 바닥이다.
    static func labelCap(labels: [String], budget: CGFloat) -> CGFloat {
        guard !labels.isEmpty else { return maxLabelWidth }
        let widths = labels.map { width(of: $0) }
        func total(_ cap: CGFloat) -> CGFloat {
            widths.reduce(0) { $0 + fixedWidth + min($1, cap) }
        }
        let ceiling = min(maxLabelWidth, widths.max() ?? maxLabelWidth)
        if total(ceiling) <= budget { return ceiling }
        if total(minLabelWidth) > budget { return minLabelWidth }
        var low = minLabelWidth
        var high = ceiling
        for _ in 0..<24 {
            let mid = (low + high) / 2
            if total(mid) <= budget { low = mid } else { high = mid }
        }
        return low
    }

    /// 라벨의 측정 폭.
    static func width(of label: String) -> CGFloat {
        ceil((label as NSString).size(withAttributes: labelAttributes).width)
    }

    /// 라벨을 상한 안에 들어가게 끝을 "…"로 자른 값. 이미 들어가면 그대로
    /// 돌려준다. 자르는 자리가 단어 한가운데면 가까운 구분자 자리로 물러난다.
    static func truncatedLabel(_ label: String, to limit: CGFloat = ChipMetrics.maxLabelWidth) -> String {
        guard width(of: label) > limit else { return label }
        var head = Substring(label)
        while !head.isEmpty, width(of: head + "…") > limit { head = head.dropLast() }
        if let cut = head.lastIndex(where: wordBreaks.contains) {
            let word = head[head.startIndex..<cut]
            if word.count * 2 >= head.count { return word + "…" }
        }
        return head + "…"
    }

    private static let wordBreaks: Set<Character> = ["-", "_", ".", " "]

    /// 칩 전체 폭. 좌우 패딩 + (점이 있으면 점·간격) + 라벨.
    /// renderChip의 이미지 폭과 정확히 같은 식이어야 한다.
    static func chipWidth(label: String, hasDot: Bool) -> CGFloat {
        ceil(hPadding + (hasDot ? dot + innerGap : 0) + width(of: label) + hPadding)
    }
}
