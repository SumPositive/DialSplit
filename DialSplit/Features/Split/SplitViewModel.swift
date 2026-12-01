//
//  SplitViewModel.swift
//  DialSplit
//
//  4段階割勘モデル（A=大富豪 / B=富豪 / C=平民 / D=貧民）
//  - B/C/D は1人あたり金額をダイアルで設定
//  - A（最上位）は残余を最小通貨単位で切上げて自動計算
//
//  NOTE: @Observable + didSet でプロパティを再代入すると無限再帰になるため
//  @ObservationIgnored バッキングストレージ + 手動 access/withMutation を使用する
//

import SwiftUI

// MARK: - A区分（大富豪）の計算ステータス

enum Split0Status {
    case exact    /// 割り切れた（黄色）
    case rounded  /// 切上あり（青）
    case negative /// マイナス（赤）
}

// MARK: - SplitViewModel

@Observable
final class SplitViewModel {

    // MARK: - Backing storage（observation 追跡を手動管理するため ignore）

    @ObservationIgnored private var _totalRaw:      Int = 0
    @ObservationIgnored private var _persons0:      Int = 1   // A（大富豪）
    @ObservationIgnored private var _persons1:      Int = 0   // B（富豪）
    @ObservationIgnored private var _persons2:      Int = 0   // C（平民）
    @ObservationIgnored private var _persons3:      Int = 0   // D（貧民）
    @ObservationIgnored private var _split1:        Int = 1_000
    @ObservationIgnored private var _split2:        Int = 1_000
    @ObservationIgnored private var _split3:        Int = 1_000
    @ObservationIgnored private var _dialUnit: Int = 1_000

    // MARK: - Observable properties（クランプ・スナップをセッタで完結）

    var totalRaw: Int {
        get { access(keyPath: \.totalRaw); return _totalRaw }
        set { withMutation(keyPath: \.totalRaw) { _totalRaw = max(0, newValue) }; saveState() }
    }

    /// A（大富豪）人数（min 1）
    var persons0: Int {
        get { access(keyPath: \.persons0); return _persons0 }
        set { withMutation(keyPath: \.persons0) { _persons0 = max(1, newValue) }; saveState() }
    }

    /// B（富豪）人数（min 0）
    var persons1: Int {
        get { access(keyPath: \.persons1); return _persons1 }
        set { withMutation(keyPath: \.persons1) { _persons1 = max(0, newValue) }; saveState() }
    }

    /// C（平民）人数（min 0）
    var persons2: Int {
        get { access(keyPath: \.persons2); return _persons2 }
        set { withMutation(keyPath: \.persons2) { _persons2 = max(0, newValue) }; saveState() }
    }

    /// D（貧民）人数（min 0）
    var persons3: Int {
        get { access(keyPath: \.persons3); return _persons3 }
        set { withMutation(keyPath: \.persons3) { _persons3 = max(0, newValue) }; saveState() }
    }

    /// B（富豪）1人あたり金額
    var split1: Int {
        get { access(keyPath: \.split1); return _split1 }
        set { withMutation(keyPath: \.split1) { _split1 = max(0, newValue) }; saveState() }
    }

    /// C（平民）1人あたり金額
    var split2: Int {
        get { access(keyPath: \.split2); return _split2 }
        set { withMutation(keyPath: \.split2) { _split2 = max(0, newValue) }; saveState() }
    }

    /// D（貧民）1人あたり金額
    var split3: Int {
        get { access(keyPath: \.split3); return _split3 }
        set { withMutation(keyPath: \.split3) { _split3 = max(0, newValue) }; saveState() }
    }

    /// 金額ダイアルステップ（実値で保持: 1/10/100/500/1000）
    var dialUnit: Int {
        get { access(keyPath: \.dialUnit); return _dialUnit }
        set {
            withMutation(keyPath: \.dialUnit) { _dialUnit = newValue }
            withMutation(keyPath: \.split1) { _split1 = (_split1 / newValue) * newValue }
            withMutation(keyPath: \.split2) { _split2 = (_split2 / newValue) * newValue }
            withMutation(keyPath: \.split3) { _split3 = (_split3 / newValue) * newValue }
            saveState()
        }
    }

    /// A（大富豪）1人あたり（最小通貨単位切上・自動計算）
    /// WariKan互換: B/C/D への分配後の残余をAで均等割り、端数はAが最小通貨単位で被る
    var split0: Int {
        let sum0 = split0Remainder
        let p0   = max(1, persons0)
        let q    = sum0 / p0
        let r    = sum0 % p0
        return r > 0 ? q + 1 : q
    }

    /// B/C/D へ分配した後に A へ残る総額（丸める前・最小通貨単位）
    private var split0Remainder: Int {
        totalRaw - persons1 * split1 - persons2 * split2 - persons3 * split3
    }

    var split0Status: Split0Status {
        let sum0 = split0Remainder
        let p0   = max(1, persons0)
        // 負数の判定は丸める前の残額で行う。
        // 切り上げ後の split0 で見ると、−0.5 のようなわずかな超過が 0 になって見逃される
        if sum0 < 0            { return .negative }
        if split0 * p0 == sum0 { return .exact }
        return .rounded
    }

    /// A 区分の「切り上げ前」の実数値（最小通貨単位）
    /// 例：JPY で sum0=86500, p0=3 → 28833.333...
    var split0RealMinor: Double {
        Double(split0Remainder) / Double(max(1, persons0))
    }

    var totalPersons: Int { persons0 + persons1 + persons2 + persons3 }

    /// B/C/D 合計 > 0 のとき A は編集可（再配分できる相手がいる）
    var canEditA: Bool {
        persons1 * split1 + persons2 * split2 + persons3 * split3 > 0
    }

    /// A の1人あたり目標額をセットし、B/C/D を最小通貨単位で比例縮小。端数は A に戻る。
    func adjustA(_ newSplit0: Int) {
        let bcdTotal = persons1 * split1 + persons2 * split2 + persons3 * split3
        guard bcdTotal > 0 else { return }

        let remaining = totalRaw - persons0 * newSplit0

        if remaining <= 0 {
            // A が合計以上を占めるなら B/C/D をゼロに
            withMutation(keyPath: \.split1) { _split1 = 0 }
            withMutation(keyPath: \.split2) { _split2 = 0 }
            withMutation(keyPath: \.split3) { _split3 = 0 }
        } else {
            // 最小通貨単位で比例縮小（dialUnit への丸めは行わない）
            let scale = Double(remaining) / Double(bcdTotal)
            withMutation(keyPath: \.split1) { _split1 = max(0, Int((Double(_split1) * scale).rounded())) }
            withMutation(keyPath: \.split2) { _split2 = max(0, Int((Double(_split2) * scale).rounded())) }
            withMutation(keyPath: \.split3) { _split3 = max(0, Int((Double(_split3) * scale).rounded())) }
        }
        saveState()
    }

    // MARK: - Init & Persistence

    /// 永続化先（テストで suite を注入して本番設定を汚さない）
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let d = defaults
        let storageVersion = d.integer(forKey: "sv_moneyStorageVersion")
        let needsMinorUnitMigration = storageVersion < 1
        let scale = MoneyFormat.minorUnitScale

        // 前回保存した時の最小単位。地域を変えると通貨が変わり、
        // 同じ整数でも表す金額が変わってしまうため、読み戻しで換算し直す。
        // （例: 円で 10,000 を保存 → 米国へ変更すると 10000 は $100.00 と読まれる）
        let storedScale = d.integer(forKey: "sv_moneyMinorUnitScale")
        // マイグレーション前・初回起動は換算しない（この後 scale が書き込まれる）
        let needsCurrencyRescale = !needsMinorUnitMigration
            && 0 < storedScale
            && storedScale != scale

        /// 保存時の通貨から現在の通貨へ、最小単位の桁を合わせる
        func rescaled(_ minorValue: Int) -> Int {
            guard needsCurrencyRescale else { return minorValue }
            return Int((Double(minorValue) / Double(storedScale) * Double(scale)).rounded())
        }

        func storedAmount(forKey key: String, defaultMajorValue: Int) -> Int {
            guard d.object(forKey: key) != nil else {
                return defaultMajorValue * scale
            }
            let stored = d.integer(forKey: key)
            return needsMinorUnitMigration ? stored * scale : rescaled(stored)
        }

        let rawObj = d.object(forKey: "sv_totalRaw")
        _totalRaw = rawObj != nil
            ? storedAmount(forKey: "sv_totalRaw", defaultMajorValue: 10_000)
            : ((MoneyFormat.currencyCode == "JPY" ? 10_000 : 100) * scale)

        let p0 = d.integer(forKey: "sv_persons0")
        _persons0 = p0 > 0 ? p0 : 1

        let p1obj = d.object(forKey: "sv_persons1")
        _persons1 = p1obj != nil ? d.integer(forKey: "sv_persons1") : 2
        _persons2 = d.integer(forKey: "sv_persons2")
        _persons3 = d.integer(forKey: "sv_persons3")

        let defaultSplit1Major = MoneyFormat.currencyCode == "JPY" ? 2_500 : 25
        let defaultSplitMajor = MoneyFormat.currencyCode == "JPY" ? 1_000 : 10
        // 保存値が無いときの初期値は storedAmount が返す。
        // 0 は「無料の参加者」として入力・保存できる正しい値なので、そのまま復元する
        // （初期値へ戻すのは、ありえない負の値が入っていた時だけ）
        _split1 = storedAmount(forKey: "sv_split1", defaultMajorValue: defaultSplit1Major)
        if _split1 < 0 { _split1 = defaultSplit1Major * scale }
        _split2 = storedAmount(forKey: "sv_split2", defaultMajorValue: defaultSplitMajor)
        if _split2 < 0 { _split2 = defaultSplitMajor * scale }
        _split3 = storedAmount(forKey: "sv_split3", defaultMajorValue: defaultSplitMajor)
        if _split3 < 0 { _split3 = defaultSplitMajor * scale }

        if let _ = d.object(forKey: "sv_dialUnit") {
            // 新形式: 実値で保存済み
            let stored = d.integer(forKey: "sv_dialUnit")
            if needsMinorUnitMigration {
                _dialUnit = stored * scale
            } else if needsCurrencyRescale {
                // 単純に換算すると 500円 → 5ドルのような半端な刻みになるので、
                // 換算値にいちばん近い候補へ寄せる
                let converted = rescaled(stored)
                let candidates = MoneyFormat.dialStepCandidates
                _dialUnit = candidates.min {
                    abs($0 - converted) < abs($1 - converted)
                } ?? MoneyFormat.defaultDialStep
            } else {
                _dialUnit = stored
            }
        } else if let _ = d.object(forKey: "sv_dialUnitIndex") {
            // 旧形式からの移行: index → 実値 (旧: 0=100, 1=500, 2=1000)
            let oldUnits = [100, 500, 1_000]
            let idx = d.integer(forKey: "sv_dialUnitIndex")
            _dialUnit = (idx < oldUnits.count ? oldUnits[idx] : 1_000) * scale
        } else {
            _dialUnit = MoneyFormat.defaultDialStep
        }
        if _dialUnit <= 0 || _dialUnit > MoneyFormat.maxMinorValue {
            _dialUnit = MoneyFormat.defaultDialStep
        }

        if needsMinorUnitMigration || needsCurrencyRescale {
            d.set(1, forKey: "sv_moneyStorageVersion")
            saveState()
        }
    }

    private func saveState() {
        let d = defaults
        d.set(_totalRaw,      forKey: "sv_totalRaw")
        d.set(_persons0,      forKey: "sv_persons0")
        d.set(_persons1,      forKey: "sv_persons1")
        d.set(_persons2,      forKey: "sv_persons2")
        d.set(_persons3,      forKey: "sv_persons3")
        d.set(_split1,        forKey: "sv_split1")
        d.set(_split2,        forKey: "sv_split2")
        d.set(_split3,        forKey: "sv_split3")
        d.set(_dialUnit,      forKey: "sv_dialUnit")
        // どの通貨の最小単位で保存したのかを必ず残す。
        // これが無いと、次回起動時に換算が要るかどうか判断できない
        d.set(MoneyFormat.minorUnitScale, forKey: "sv_moneyMinorUnitScale")
    }

}

#if DEBUG
extension SplitViewModel {
    /// テスト用ファクトリ。本番 UserDefaults を汚さないインメモリ suite を使う。
    /// 金額はすべて最小通貨単位（minor）の整数で指定する。
    static func makeForTest(
        totalRaw: Int,
        persons0: Int = 1,
        persons1: Int = 0,
        persons2: Int = 0,
        persons3: Int = 0,
        split1: Int = 0,
        split2: Int = 0,
        split3: Int = 0,
        dialUnit: Int = 1
    ) -> SplitViewModel {
        let suite = UserDefaults(suiteName: "DialSplitTest-\(UUID().uuidString)")!
        let vm = SplitViewModel(defaults: suite)
        vm.dialUnit = dialUnit
        vm.totalRaw = totalRaw
        vm.persons0 = persons0
        vm.persons1 = persons1
        vm.persons2 = persons2
        vm.persons3 = persons3
        vm.split1 = split1
        vm.split2 = split2
        vm.split3 = split3
        return vm
    }
}
#endif
