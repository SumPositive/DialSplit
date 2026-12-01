// compose.swift
// fastlane snapshot の画面写真に、言葉と背景を付けて App Store 用の画像を作る
//
// 使い方（リポジトリ直下で）:
//   xcrun swift Scripts/StoreScreenshots/compose.swift [--only ja] [--out フォルダ]
// 入力: fastlane/screenshots/<言語>/<機種>-<カット>.png
//       DialSplit/Resources/Assets.xcassets/leather_*.imageset（背景の革）
// 出力: fastlane/screenshots_store/<言語>/<機種>-<番号><名前>.png
//
// 文字組みは HTML(WebKit) に任せ、書き出しは App Store の指定サイズ・透過なしにそろえる
// 体調メモ（Condition）・クレメモ（CreditMemo）の同名スクリプトが元。見た目は「革と真鍮」:
// アプリと同じレザーの地に白いステッチ、真鍮ダイアルの飾りと金の銘板（場面名）
// 言葉は azukid.com の取扱説明（docs/*/sumpo/DialSplit/dialsplit.html の前段）と同じにする

import AppKit
import WebKit

// MARK: - 内容

/// 1枚分の言葉
struct Copy { let tab, title, text: String }

/// 場面（並び順がそのまま App Store の並び順になる）
enum Scene: Int, CaseIterable {
    case main, settings, style

    var fileName: String { ["01Main", "02Settings", "03PanelStyle"][rawValue] }
    /// 革に重ねる色（取扱説明の前段と同じ）
    var tone: String { ["#7a4a26", "#2b2724", "#8a3a2a"][rawValue] }
    /// 背景の革（アプリの背景と同じ画像）
    var leather: String { ["leather_brown", "leather_black", "leather_brown"][rawValue] }
    /// 端末に映す元画像
    var screen: String { ["01MainScreen", "02Settings", "03PanelStyle"][rawValue] }
}

/// 折り返してよい位置は <wbr> で示す。韓国語は離したくない語を &nbsp; でつなぐ
// BEGIN copies（azukid.com の tools/dialsplit_front.py --swift で書き出す。手で直さない）
let copies: [String: [Copy]] = [
    "ja": [
        Copy(tab: "主画面", title: "回すだけで<wbr>割り勘", text: "合計を入れて<wbr>人数ダイアルを<wbr>回すだけ。<wbr>B/C/Dの金額を決めれば、<wbr>残りはAに<wbr>自動で割り当てます"),
        Copy(tab: "設定", title: "区分名は<wbr>プリセットから", text: "大富豪・社長・金・特上など。<wbr>文字サイズや<wbr>外観モードも<wbr>選べます"),
        Copy(tab: "パネルスタイル", title: "好みの<wbr>見た目に", text: "明るさ・文字の色・濃淡と<wbr>背景のレザーを<wbr>その場で<wbr>変えられます"),
    ],
    "en-US": [
        Copy(tab: "Main screen", title: "Just turn the dial", text: "Enter the total and turn the people dials. Set the amounts for B/C/D, and the rest goes to A automatically."),
        Copy(tab: "Settings", title: "Tier names from presets", text: "VIP, Exec, Gold, Premium and more. Pick the font size and appearance mode, too."),
        Copy(tab: "Panel Style", title: "Make it your own", text: "Change the brightness, text color, tone and leather background on the spot."),
    ],
    "de-DE": [
        Copy(tab: "Hauptbildschirm", title: "Einfach am Regler drehen", text: "Gesamtbetrag eingeben und die Personenregler drehen. Beträge für B/C/D festlegen – der Rest geht automatisch an A."),
        Copy(tab: "Einstellungen", title: "Stufennamen aus Vorlagen", text: "VIP, Chef, Gold, Premium und mehr. Auch Schriftgröße und Erscheinungsbild sind wählbar."),
        Copy(tab: "Panel-Stil", title: "Ganz nach deinem Geschmack", text: "Helligkeit, Textfarbe, Ton und Lederhintergrund direkt anpassen."),
    ],
    "es-ES": [
        Copy(tab: "Pantalla principal", title: "Solo gira el dial", text: "Introduce el total y gira los diales de personas. Fija los importes de B/C/D y el resto se asigna solo a A."),
        Copy(tab: "Ajustes", title: "Nombres con preajustes", text: "VIP, Jefe, Oro, Premium y más. También el tamaño de fuente y el modo de apariencia."),
        Copy(tab: "Estilo del panel", title: "A tu gusto", text: "Cambia el brillo, el color del texto, el tono y el fondo de cuero al momento."),
    ],
    "fr-FR": [
        Copy(tab: "Écran principal", title: "Il suffit de tourner", text: "Saisissez le total et tournez les molettes des personnes. Fixez les montants de B/C/D, le reste revient automatiquement à A."),
        Copy(tab: "Réglages", title: "Des noms tout prêts", text: "VIP, PDG, Or, Premium et d’autres. Choisissez aussi la taille du texte et le mode d’apparence."),
        Copy(tab: "Style du panneau", title: "À votre goût", text: "Changez la luminosité, la couleur du texte, la teinte et le fond en cuir sur-le-champ."),
    ],
    "it": [
        Copy(tab: "Schermata principale", title: "Basta girare la ghiera", text: "Inserisci il totale e gira le ghiere delle persone. Fissa gli importi di B/C/D e il resto va ad A in automatico."),
        Copy(tab: "Impostazioni", title: "Nomi dai preset", text: "VIP, Capo, Oro, Premium e altri. Anche dimensione del testo e modalità aspetto."),
        Copy(tab: "Stile pannello", title: "Come piace a te", text: "Cambia luminosità, colore del testo, tono e sfondo in pelle all’istante."),
    ],
    "ko": [
        Copy(tab: "메인 화면", title: "돌리기만 하면 정산", text: "합계를 넣고 인원수 다이얼을 돌리기만 하면 됩니다. B/C/D 금액을 정하면 나머지는 A에 자동으로 배정됩니다"),
        Copy(tab: "설정", title: "구분 이름은 프리셋에서", text: "대부호·사장·금·특상 등. 글자 크기와 화면 모드도 고를&nbsp;수&nbsp;있습니다"),
        Copy(tab: "패널 스타일", title: "취향에 맞는 모습으로", text: "밝기·글자 색상·농담과 가죽 배경을 그 자리에서 바꿀&nbsp;수&nbsp;있습니다"),
    ],
    "zh-Hant": [
        Copy(tab: "主畫面", title: "轉一轉<wbr>就分好帳", text: "輸入合計，<wbr>轉動人數轉盤即可。<wbr>決定B/C/D的金額後，<wbr>餘額自動<wbr>分配給A"),
        Copy(tab: "設定", title: "級別名稱<wbr>從預設選擇", text: "大富豪、社長、金、特級等。<wbr>文字大小與<wbr>外觀模式<wbr>也能選"),
        Copy(tab: "面板樣式", title: "換成<wbr>喜歡的樣子", text: "亮度、文字顏色、濃淡<wbr>與皮革背景，<wbr>當場就能變更"),
    ],
]
// END copies

/// 機種ごとの大きさと配置（数値は書き出し画像のピクセル）
struct Device {
    let name: String
    let width, height: Int
    let pad, pill, title, body: Int       // 余白と文字の大きさ
    let textHeight: Int                   // 文字部分の最低の高さ（全場面で端末の位置をそろえる）
    let screenWidth, bezel, radius: Int   // 端末の幅・縁の太さ・角丸
    /// この機種の画面写真がまだ無いときに代わりに使う機種
    var fallback: String? = nil
}

let devices = [
    Device(name: "iPhone 17 Pro Max", width: 1320, height: 2868,
           pad: 96, pill: 50, title: 116, body: 54, textHeight: 900,
           screenWidth: 1080, bezel: 24, radius: 150),
    Device(name: "iPad Pro 13-inch (M5)", width: 2064, height: 2752,
           pad: 150, pill: 62, title: 150, body: 66, textHeight: 1000,
           screenWidth: 1600, bezel: 36, radius: 90),
    // 縦が短いので文字を小さめにし、端末の下は切り落とす
    Device(name: "iPhone Duo", width: 1398, height: 2034,
           pad: 90, pill: 40, title: 96, body: 44, textHeight: 690,
           screenWidth: 1060, bezel: 24, radius: 110,
           fallback: "iPhone 17 Pro Max"),
]

// MARK: - 引数

func option(_ name: String) -> String? {
    guard let i = CommandLine.arguments.firstIndex(of: name),
          i + 1 < CommandLine.arguments.count else { return nil }
    return CommandLine.arguments[i + 1]
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let source = root.appendingPathComponent("fastlane/screenshots")
let assets = root.appendingPathComponent("DialSplit/Resources/Assets.xcassets")
let output = option("--out").map { URL(fileURLWithPath: $0) }
    ?? root.appendingPathComponent("fastlane/screenshots_store")
let locales = option("--only").map { [$0] }
    ?? ["ja", "en-US", "de-DE", "es-ES", "fr-FR", "it", "ko", "zh-Hant"]
let work = FileManager.default.temporaryDirectory
    .appendingPathComponent("store-screenshots-\(ProcessInfo.processInfo.processIdentifier)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

// MARK: - 画像

func loadImage(_ url: URL) -> CGImage {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fail("画像がありません: \(url.path)\n先に fastlane screenshots を実行してください")
    }
    return image
}

func writePNG(_ image: CGImage, _ url: URL) {
    guard let dst = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
        fail("書き出せません: \(url.path)")
    }
    CGImageDestinationAddImage(dst, image, nil)
    guard CGImageDestinationFinalize(dst) else { fail("書き出せません: \(url.path)") }
}

/// 透過なしの決まった大きさへ描き直す
func flatten(_ image: CGImage, width: Int, height: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return ctx.makeImage()!
}

/// アプリの革の画像を上下左右に鏡写しで4枚並べ、継ぎ目の出ない敷き詰め用の画像にする
func writeLeatherTile(_ name: String) {
    let dir = assets.appendingPathComponent("\(name).imageset")
    guard let file = try? FileManager.default.contentsOfDirectory(atPath: dir.path)
            .first(where: { $0.hasSuffix(".png") }) else { fail("革の画像がありません: \(dir.path)") }
    let image = loadImage(dir.appendingPathComponent(file))
    let w = image.width, h = image.height
    let ctx = CGContext(data: nil, width: w * 2, height: h * 2, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    for (fx, fy) in [(false, false), (true, false), (false, true), (true, true)] {
        ctx.saveGState()
        ctx.translateBy(x: fx ? CGFloat(w * 2) : 0, y: fy ? CGFloat(h * 2) : 0)
        ctx.scaleBy(x: fx ? -1 : 1, y: fy ? -1 : 1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.restoreGState()
    }
    writePNG(ctx.makeImage()!, work.appendingPathComponent("\(name).png"))
}

/// 元の画面写真。この機種の分が無ければ代わりの機種の分を使う（一度だけ知らせる）
var warned = Set<String>()
func shot(_ name: String, _ d: Device, _ locale: String) -> URL {
    let own = source.appendingPathComponent("\(locale)/\(d.name)-\(name).png")
    guard let other = d.fallback, !FileManager.default.fileExists(atPath: own.path) else { return own }
    if warned.insert("\(locale) \(d.name)").inserted {
        print("注意: \(locale) の \(d.name) の画面写真が無いので \(other) の分で代用します")
    }
    return source.appendingPathComponent("\(locale)/\(other)-\(name).png")
}

// MARK: - HTML

func html(_ scene: Scene, _ d: Device, _ locale: String) -> String {
    let copy = copies[locale]![scene.rawValue]
    // 別ボリュームの画像は WebKit が読めないことがあるので、作業フォルダへ写す
    let file = "\(locale)-\(d.width)-\(scene.rawValue).png"
    writePNG(loadImage(shot(scene.screen, d, locale)), work.appendingPathComponent(file))
    // ラテン文字の言語は見出しが長いので、1行に収まりやすい大きさにする
    let latin = !["ja", "ko", "zh-Hant"].contains(locale)
    let title = latin ? Int(Double(d.title) * 0.8) : d.title
    let stitch = Int(Double(d.pad) * 0.32)       // ステッチの内側への寄せ
    let dialW = Int(Double(d.width) * 0.34), dialH = Int(Double(d.pill) * 1.15)
    let number = String(format: "No.%02d", scene.rawValue + 1)
    return """
    <!DOCTYPE html><html lang="\(locale)"><meta charset="utf-8"><style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: \(d.width)px; height: \(d.height)px; overflow: hidden; }
    /* 革の地。場面の色を重ね、下ほど暗くする */
    body {
      --tone: \(scene.tone);
      --brass: linear-gradient(180deg, #f8e6a6 0%, #dcb860 38%, #a9822f 70%, #7a5a1c 100%);
      position: relative;
      font-family: -apple-system, "Hiragino Sans", sans-serif;
      color: #fbf3e4; text-align: center;
      background:
        linear-gradient(180deg,
          color-mix(in srgb, var(--tone) 30%, transparent) 0%,
          color-mix(in srgb, var(--tone) 45%, rgba(20,10,4,.35)) 50%,
          color-mix(in srgb, var(--tone) 55%, rgba(14,7,2,.7)) 100%),
        url('\(scene.leather).png') 0 0 / \(d.width / 2 + d.width / 4)px auto;
      word-break: keep-all; overflow-wrap: anywhere;
    }
    /* アプリの背景と同じ、縁の白いステッチ */
    body::before {
      content: ""; position: absolute; inset: \(stitch)px; z-index: 3; pointer-events: none;
      border: \(max(4, d.pad / 22))px dashed rgba(255,240,220,.26); border-radius: \(stitch * 2)px;
    }
    .text { min-height: \(d.textHeight)px; padding: \(Int(Double(d.pad) * 0.95))px \(d.pad)px \(Int(Double(d.pad) * 0.45))px; }
    /* 真鍮のダイアル（アプリのダイアルと同じ縦の刻み） */
    .dial {
      width: \(dialW)px; height: \(dialH)px; margin: 0 auto \(Int(Double(d.pad) * 0.42))px;
      border-radius: \(dialH / 3)px; border: \(max(5, dialH / 9))px solid #1e1409;
      background:
        linear-gradient(90deg, rgba(0,0,0,.75) 0%, transparent 22%, transparent 78%, rgba(0,0,0,.75) 100%),
        linear-gradient(180deg, rgba(0,0,0,.35), transparent 35%, transparent 65%, rgba(0,0,0,.45)),
        repeating-linear-gradient(90deg, #2a1e0c 0 \(dialH / 7)px, #8c6a28 \(dialH / 7)px \(dialH / 5)px,
          #f2d98a \(dialH / 5)px \(dialH * 2 / 7)px, #a47c32 \(dialH * 2 / 7)px \(dialH * 3 / 8)px);
      box-shadow: 0 \(dialH / 6)px \(dialH / 3)px rgba(0,0,0,.55);
    }
    /* 金の銘板に番号と場面名 */
    .plate {
      display: inline-flex; gap: .7em; align-items: baseline;
      padding: .32em 1.1em .36em; border-radius: .5em;
      background: var(--brass); color: #3b2710;
      font-size: \(d.pill)px; font-weight: 800; line-height: 1.2;
      text-shadow: 0 2px 0 rgba(255,245,210,.55);
      box-shadow: inset 0 2px 0 rgba(255,250,225,.8), inset 0 -3px 0 rgba(70,45,10,.45), 0 10px 22px rgba(0,0,0,.45);
    }
    .no { font-family: "SF Mono", Menlo, monospace; letter-spacing: .04em; opacity: .75; }
    h1 { margin-top: .4em; font-size: \(title)px; font-weight: 800; line-height: 1.22; text-wrap: balance;
         text-shadow: 0 4px 14px rgba(0,0,0,.55); }
    p { margin-top: .55em; font-size: \(d.body)px; font-weight: 600; line-height: 1.5; color: #ecdcc2;
        text-wrap: balance; text-shadow: 0 2px 8px rgba(0,0,0,.6); }
    img { display: block; width: 100%; }
    /* 端末は黒い縁に真鍮の細い輪 */
    .screen {
      width: \(d.screenWidth)px; margin: 0 auto; overflow: hidden; background: #000;
      border: \(d.bezel)px solid #1d1d1f; border-radius: \(d.radius)px;
      box-shadow: 0 0 0 \(max(4, d.bezel / 4))px #b8913f, 0 40px 90px rgba(0,0,0,.6);
    }
    </style><body>
    <div class="text">
      <div class="dial"></div>
      <div class="plate"><span class="no">\(number)</span><span>\(copy.tab)</span></div>
      <h1>\(copy.title)</h1><p>\(copy.text)</p>
    </div>
    <main><div class="screen"><img src="\(file)"></div></main>
    </body></html>
    """
}

// MARK: - 書き出し

/// 1枚ずつ順に読み込んで撮る
final class Renderer: NSObject, WKNavigationDelegate {
    private var jobs: [(Scene, Device, String)] = []
    private let web = WKWebView(frame: .zero)
    private var count = 0

    override init() {
        super.init()
        web.navigationDelegate = self
        for name in Set(Scene.allCases.map(\.leather)) { writeLeatherTile(name) }
        for locale in locales {
            guard copies[locale] != nil else { fail("未対応の言語です: \(locale)") }
            for d in devices { for s in Scene.allCases { jobs.append((s, d, locale)) } }
        }
    }

    func next() {
        guard let (scene, d, locale) = jobs.first else {
            try? FileManager.default.removeItem(at: work)
            print("\(count) 枚を書き出しました: \(output.path)")
            exit(0)
        }
        web.setFrameSize(NSSize(width: d.width, height: d.height))
        let page = work.appendingPathComponent("page.html")
        try! html(scene, d, locale).write(to: page, atomically: true, encoding: .utf8)
        web.loadFileURL(page, allowingReadAccessTo: work)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let (scene, d, locale) = jobs.removeFirst()
        // 文字が想定より高いと端末の位置がずれるので知らせる。画像の読み込み漏れは失敗にする
        let js = """
        [[...document.images].every(i => i.complete && 0 < i.naturalWidth),
         document.querySelector('.text').offsetHeight]
        """
        webView.evaluateJavaScript(js) { result, _ in
            let values = result as? [Any] ?? []
            guard values.first as? Bool == true else { fail("画像を読み込めません: \(locale) \(d.name) \(scene.fileName)") }
            if let height = values.last as? Int, d.textHeight < height {
                print("注意: 文字が \(height - d.textHeight)px はみ出して端末が下がります: \(locale) \(d.name) \(scene.fileName)")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                webView.takeSnapshot(with: nil) { image, error in
                    guard let cg = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                        fail("撮影に失敗しました: \(String(describing: error))")
                    }
                    let dir = output.appendingPathComponent(locale)
                    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    writePNG(flatten(cg, width: d.width, height: d.height),
                             dir.appendingPathComponent("\(d.name)-\(scene.fileName).png"))
                    self.count += 1
                    self.next()
                }
            }
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let renderer = Renderer()
renderer.next()
app.run()
