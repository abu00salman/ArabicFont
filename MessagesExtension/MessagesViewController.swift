import Messages
import UIKit

final class MessagesViewController: MSMessagesAppViewController, MSStickerBrowserViewDataSource {
    private var stickers:[MSSticker] = []
    private lazy var browser = MSStickerBrowserViewController(stickerSize:.regular)
    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(browser); browser.view.frame = view.bounds; browser.view.autoresizingMask = [.flexibleWidth,.flexibleHeight]
        view.addSubview(browser.view);browser.didMove(toParent:self);browser.stickerBrowserView.dataSource = self
        reload()
    }
    override func willBecomeActive(with conversation:MSConversation) {super.willBecomeActive(with:conversation);reload()}
    private func reload() {
        var result:[MSSticker] = []
        if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.com.iramzi.arabicfont"),
           let files = try? FileManager.default.contentsOfDirectory(at:group.appendingPathComponent("Stickers"),includingPropertiesForKeys:nil) {
            for url in files.filter({$0.pathExtension == "png"}).sorted(by:{$0.lastPathComponent < $1.lastPathComponent}) {
                if let sticker = try? MSSticker(contentsOfFileURL:url,localizedDescription:"Arabic Font Pro") {result.append(sticker)}
            }
        }
        let phrases = [("السلام عليكم",UIColor(red:0.1,green:0.38,blue:0.34,alpha:1)),("الحمد لله",UIColor.systemBlue),("صباح الخير",UIColor.systemOrange),("مبروك!",UIColor.systemPink),("شكراً",UIColor.systemPurple)]
        let cache = FileManager.default.temporaryDirectory.appendingPathComponent("BuiltInStickers",isDirectory:true)
        try? FileManager.default.createDirectory(at:cache,withIntermediateDirectories:true)
        for (i,pair) in phrases.enumerated() {
            let url = cache.appendingPathComponent("starter-\(i).png")
            let format = UIGraphicsImageRendererFormat();format.scale = 1
            let image = UIGraphicsImageRenderer(size:CGSize(width:360,height:360),format:format).image { _ in
                let paragraph = NSMutableParagraphStyle();paragraph.alignment = .center;paragraph.baseWritingDirection = .rightToLeft
                let font = UIFont.systemFont(ofSize:49,weight:.heavy)
                let text = NSAttributedString(string:pair.0,attributes:[.font:font,.foregroundColor:UIColor.white,.paragraphStyle:paragraph])
                let h = max(72,text.boundingRect(with:CGSize(width:310,height:200),options:[.usesLineFragmentOrigin,.usesFontLeading],context:nil).height+24)
                let rect = CGRect(x:12,y:(360-h)/2,width:336,height:h)
                pair.1.setFill();UIBezierPath(roundedRect:rect,cornerRadius:h/2).fill()
                text.draw(with:rect.insetBy(dx:10,dy:12),options:[.usesLineFragmentOrigin,.usesFontLeading],context:nil)
            }
            if let data = image.pngData() {try? data.write(to:url,options:.atomic)}
            if let sticker = try? MSSticker(contentsOfFileURL:url,localizedDescription:pair.0){result.append(sticker)}
        }
        stickers = result;browser.stickerBrowserView.reloadData()
    }
    func numberOfStickers(in stickerBrowserView:MSStickerBrowserView)->Int{stickers.count}
    func stickerBrowserView(_ stickerBrowserView:MSStickerBrowserView,stickerAt index:Int)->MSSticker{stickers[index]}
}
